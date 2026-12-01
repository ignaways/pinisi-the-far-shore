extends Node2D
## Battle controller: turn order (CT), player input, enemy AI, UI and rendering.
## Prototype: placeholder art drawn in code, one skirmish map.

signal battle_finished(result: String)

const Grid = preload("res://scripts/battle/battle_grid.gd")
const Unit = preload("res://scripts/battle/battle_unit.gd")
const AI = preload("res://scripts/battle/battle_ai.gd")
const GameData = preload("res://scripts/data/game_data.gd")

enum State { BUSY, MENU, MOVE, TARGET, ENDED }

const CT_READY := 100
const MAX_TURNS := 400

const COL_WATER := Color("2a3b5c")
const COL_TILE_A := Color("4a3f63")
const COL_TILE_B := Color("54476f")
const COL_EDGE := Color("7a6a99")
const COL_OBST_TOP := Color("2e2842")
const COL_OBST_SIDE := Color("1f1a2e")
const COL_MOVE := Color(0.35, 0.6, 1.0, 0.45)
const COL_RANGE := Color(1.0, 0.45, 0.45, 0.18)
const COL_TARGET := Color(1.0, 0.35, 0.35, 0.55)
const COL_ALLY_TARGET := Color(0.4, 1.0, 0.5, 0.5)
const COL_ACTIVE := Color("ffd27a")

## When true the player side is also controlled by the AI (for testing).
@export var auto_play_players := false
## Animation speed multiplier. 0 = instant (used by headless tests).
@export var anim_speed := 1.0
## RNG seed. 0 = random.
@export var rng_seed := 0
## Print the battle log to stdout.
@export var verbose := false

var grid: Grid
var units: Array = []
var active = null
var state := State.BUSY
var has_moved := false
var has_acted := false
var pending_action := ""
var highlight: Dictionary = {} # Vector2i -> Color
var target_cells: Dictionary = {} # Vector2i -> true
var finished := false
var result := ""
var turn_count := 0
var rng := RandomNumberGenerator.new()
var log_lines: Array = []

var ui_layer: CanvasLayer
var info_label: Label
var order_label: Label
var log_label: Label
var banner_label: Label
var btn_move: Button
var btn_attack: Button
var btn_skill: Button
var btn_wait: Button
var btn_auto: Button
var btn_restart: Button


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1d1830"))
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	_build_ui()
	setup_battle(GameData.PROTOTYPE_MAP)


# --- Setup -----------------------------------------------------------------

func setup_battle(map: Dictionary) -> void:
	for u in units:
		u.queue_free()
	units.clear()
	active = null
	grid = Grid.new(map["width"], map["height"])
	grid.origin = Vector2(640, 150)
	for o in map["obstacles"]:
		grid.obstacles[Vector2i(o[0], o[1])] = true
	for spawn in map["players"]:
		_spawn(GameData.PLAYER_UNITS[spawn["id"]], "player", Vector2i(spawn["cell"][0], spawn["cell"][1]))
	var counts := {}
	for spawn in map["enemies"]:
		var data: Dictionary = GameData.ENEMY_UNITS[spawn["id"]].duplicate(true)
		var n: int = counts.get(spawn["id"], 0)
		counts[spawn["id"]] = n + 1
		data["name"] = "%s %s" % [data["name"], char(65 + n)]
		_spawn(data, "enemy", Vector2i(spawn["cell"][0], spawn["cell"][1]))
	finished = false
	result = ""
	turn_count = 0
	log_lines.clear()
	state = State.BUSY
	_clear_highlight()
	if banner_label:
		banner_label.visible = false
	_log("%s — defeat all the Drowned." % map["name"])
	call_deferred("_next_turn")


func _spawn(data: Dictionary, team: String, cell: Vector2i) -> void:
	var u = Unit.new()
	u.setup(data, team, cell)
	u.position = grid.grid_to_world(cell)
	u.update_depth()
	u.ct = rng.randi_range(0, 30)
	add_child(u)
	units.append(u)


# --- Queries (also used by the AI) ------------------------------------------

func other_team(team: String) -> String:
	return "enemy" if team == "player" else "player"


func alive_units(team: String) -> Array:
	return units.filter(func(u): return u.alive and u.team == team)


func unit_at(c: Vector2i):
	for u in units:
		if u.alive and u.cell == c:
			return u
	return null


func cells_of_team(team: String) -> Dictionary:
	var out := {}
	for u in alive_units(team):
		out[u.cell] = true
	return out


func cells_of_all() -> Dictionary:
	var out := {}
	for u in units:
		if u.alive:
			out[u.cell] = true
	return out


## Cells that `u` could target with `action` ("attack"/"skill") if standing on `from_cell`.
func action_targets(u, action: String, from_cell: Vector2i) -> Array:
	var rmin: int = u.range_min
	var rmax: int = u.range_max
	var kind := "enemy"
	if action == "skill":
		rmin = u.skill["range"][0]
		rmax = u.skill["range"][1]
		kind = u.skill["target"]
	if kind == "self":
		return [from_cell]
	var out: Array = []
	for c in grid.cells_in_range(from_cell, rmin, rmax):
		if c == from_cell:
			if kind == "ally":
				out.append(c)
			continue
		var t = unit_at(c)
		if t == null or t == u:
			continue
		if kind == "enemy" and t.team != u.team:
			out.append(c)
		elif kind == "ally" and t.team == u.team:
			out.append(c)
	return out


func expected_damage(attacker, defender, power: float) -> int:
	return maxi(1, roundi(attacker.atk * power - defender.effective_defense() * 0.6))


func calc_damage(attacker, defender, power: float) -> int:
	var base: float = attacker.atk * power - defender.effective_defense() * 0.6
	return maxi(1, roundi(base * rng.randf_range(0.9, 1.1)))


func calc_heal(u, power: float) -> int:
	return roundi(u.mag * power)


# --- Turn flow --------------------------------------------------------------

func _pick_ready(cands: Array, cts: Dictionary):
	var best = null
	for u in cands:
		if best == null:
			best = u
			continue
		var a: int = cts[u]
		var b: int = cts[best]
		if a > b or (a == b and (u.spd > best.spd or (u.spd == best.spd and u.team == "player" and best.team != "player"))):
			best = u
	return best


func _advance_ct():
	var living: Array = units.filter(func(u): return u.alive)
	while true:
		var cts := {}
		for u in living:
			if u.ct >= CT_READY:
				cts[u] = u.ct
		if not cts.is_empty():
			return _pick_ready(cts.keys(), cts)
		for u in living:
			u.ct += u.spd


## Predicts the next `n` actors (the active unit first).
func predict_order(n: int) -> Array:
	var living: Array = units.filter(func(u): return u.alive)
	var cts := {}
	for u in living:
		cts[u] = u.ct
	var out: Array = []
	if active != null and active.alive:
		out.append(active)
		cts[active] -= CT_READY
	var guard := 0
	while out.size() < n and guard < 5000:
		guard += 1
		var ready: Array = []
		for u in living:
			if cts[u] >= CT_READY:
				ready.append(u)
		if ready.is_empty():
			for u in living:
				cts[u] += u.spd
			continue
		var next = _pick_ready(ready, cts)
		out.append(next)
		cts[next] -= CT_READY
	return out


func _next_turn() -> void:
	if finished or _check_end():
		return
	if turn_count >= MAX_TURNS:
		_finish("draw")
		return
	active = _advance_ct()
	turn_count += 1
	for u in units:
		u.set_active(u == active)
	active.start_turn()
	queue_redraw()
	has_moved = false
	has_acted = false
	pending_action = ""
	_update_info(active)
	_update_order()
	if active.team == "enemy" or auto_play_players:
		state = State.BUSY
		_refresh_buttons()
		await _run_ai_turn(active)
		_end_turn()
	else:
		state = State.MENU
		_clear_highlight()
		_refresh_buttons()


func _run_ai_turn(u) -> void:
	var plan: Dictionary = AI.plan(self, u, not has_moved, not has_acted)
	await _pause(0.25)
	if plan["move_to"] != u.cell:
		var path := grid.find_path(u.cell, plan["move_to"], cells_of_team(other_team(u.team)))
		await u.move_along(path, grid, anim_speed)
		has_moved = true
		queue_redraw()
	if plan["action"] != "":
		await _pause(0.15)
		await _perform(u, plan["action"], plan["target"])
		has_acted = true


func _end_turn() -> void:
	if finished:
		return
	if active != null and active.alive:
		# Waiting without acting gets you your next turn sooner.
		active.ct -= 60 + (20 if has_moved else 0) + (20 if has_acted else 0)
		active.end_turn()
	_clear_highlight()
	state = State.BUSY
	if _check_end():
		return
	call_deferred("_next_turn")


func _check_end() -> bool:
	if finished:
		return true
	if alive_units("enemy").is_empty():
		_finish("victory")
		return true
	if alive_units("player").is_empty():
		_finish("defeat")
		return true
	return false


func _finish(r: String) -> void:
	finished = true
	result = r
	state = State.ENDED
	for u in units:
		u.set_active(false)
	if banner_label:
		banner_label.text = {"victory": "VICTORY", "defeat": "DEFEAT", "draw": "DRAW"}[r]
		banner_label.visible = true
	_log("Battle over: %s after %d turns." % [r, turn_count])
	_refresh_buttons()
	queue_redraw()
	battle_finished.emit(r)


# --- Actions ----------------------------------------------------------------

func _perform(u, action: String, target_cell: Vector2i) -> void:
	var target = unit_at(target_cell)
	if action == "attack":
		await _lunge(u, target_cell)
		var dmg := calc_damage(u, target, 1.0)
		target.apply_damage(dmg)
		_popup(target, str(dmg), Color.WHITE)
		_log("%s attacks %s for %d." % [u.display_name, target.display_name, dmg])
	elif action == "skill":
		var sk: Dictionary = u.skill
		u.skill_cd = sk["cooldown"] + 1 # +1 because it ticks down at the start of this unit's next turn
		match sk["type"]:
			"damage", "pin":
				await _lunge(u, target_cell)
				var dmg := calc_damage(u, target, sk["power"])
				target.apply_damage(dmg)
				_popup(target, str(dmg), Color("ffd27a"))
				var extra := ""
				if sk["type"] == "pin" and target.alive:
					target.pinned_turns = 1
					target.queue_redraw()
					extra = " It is pinned."
				_log("%s uses %s on %s for %d.%s" % [u.display_name, sk["name"], target.display_name, dmg, extra])
			"heal":
				var gained: int = target.apply_heal(calc_heal(u, sk["power"]))
				_popup(target, "+%d" % gained, Color("7fe08a"))
				_log("%s uses %s on %s (+%d HP)." % [u.display_name, sk["name"], target.display_name, gained])
			"guard":
				u.guarding = true
				u.queue_redraw()
				_popup(u, "GUARD", Color("9fd3ff"))
				_log("%s raises %s." % [u.display_name, sk["name"]])
	if target != null and not target.alive:
		_on_unit_died(target)


func _on_unit_died(u) -> void:
	_log("%s falls." % u.display_name)
	if anim_speed <= 0.0:
		u.visible = false
		return
	var tw := create_tween()
	tw.tween_property(u, "modulate:a", 0.0, 0.4 * anim_speed)
	tw.tween_callback(func(): u.visible = false)


func _lunge(u, target_cell: Vector2i) -> void:
	if anim_speed <= 0.0:
		return
	var start: Vector2 = u.position
	var dir: Vector2 = (grid.grid_to_world(target_cell) - start).normalized() * 14.0
	var tw := create_tween()
	tw.tween_property(u, "position", start + dir, 0.08 * anim_speed)
	tw.tween_property(u, "position", start, 0.1 * anim_speed)
	await tw.finished


func _pause(seconds: float) -> void:
	if anim_speed <= 0.0:
		return
	await get_tree().create_timer(seconds * anim_speed).timeout


func _popup(u, text: String, color: Color) -> void:
	if anim_speed <= 0.0:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.position = u.position + Vector2(-24, -120)
	l.z_index = 500
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 30.0, 0.8 * anim_speed)
	tw.tween_property(l, "modulate:a", 0.0, 0.8 * anim_speed)
	tw.chain().tween_callback(l.queue_free)


# --- Player input -----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var c: Vector2i = grid.world_to_grid(get_global_mouse_position())
	match state:
		State.MENU:
			var t = unit_at(c)
			if t != null:
				_update_info(t)
			elif c == active.cell or not grid.in_bounds(c):
				_update_info(active)
		State.MOVE:
			if highlight.has(c):
				_do_player_move(c)
			else:
				_cancel()
		State.TARGET:
			if target_cells.has(c):
				_do_player_action(c)
			else:
				_cancel()


func _on_move_pressed() -> void:
	if state != State.MENU or has_moved:
		return
	state = State.MOVE
	_clear_highlight()
	var reach: Dictionary = grid.reachable(active.cell, active.get_move(), cells_of_team("enemy"), cells_of_all())
	for c in reach:
		highlight[c] = COL_MOVE
	_refresh_buttons()
	queue_redraw()


func _on_attack_pressed() -> void:
	if state != State.MENU or has_acted:
		return
	_begin_target("attack")


func _on_skill_pressed() -> void:
	if state != State.MENU or has_acted or not active.has_skill() or active.skill_cd > 0:
		return
	if active.skill["target"] == "self":
		_do_player_action_with("skill", active.cell)
		return
	_begin_target("skill")


func _on_wait_pressed() -> void:
	if state in [State.MENU, State.MOVE, State.TARGET]:
		_log("%s waits." % active.display_name)
		_end_turn()


func _on_auto_toggled(pressed: bool) -> void:
	auto_play_players = pressed
	if pressed and state in [State.MENU, State.MOVE, State.TARGET]:
		_clear_highlight()
		state = State.BUSY
		_refresh_buttons()
		await _run_ai_turn(active)
		_end_turn()


func _on_restart_pressed() -> void:
	if state == State.BUSY and not finished:
		return
	setup_battle(GameData.PROTOTYPE_MAP)


func _begin_target(action: String) -> void:
	pending_action = action
	_clear_highlight()
	var rmin: int = active.range_min
	var rmax: int = active.range_max
	var ally := false
	if action == "skill":
		rmin = active.skill["range"][0]
		rmax = active.skill["range"][1]
		ally = active.skill["target"] == "ally"
	for c in grid.cells_in_range(active.cell, rmin, rmax):
		if grid.is_walkable(c):
			highlight[c] = COL_RANGE
	for c in action_targets(active, action, active.cell):
		target_cells[c] = true
		highlight[c] = COL_ALLY_TARGET if ally else COL_TARGET
	if target_cells.is_empty():
		_log("No targets in range.")
	state = State.TARGET
	_refresh_buttons()
	queue_redraw()


func _do_player_move(c: Vector2i) -> void:
	state = State.BUSY
	_clear_highlight()
	_refresh_buttons()
	if c != active.cell:
		var path := grid.find_path(active.cell, c, cells_of_team("enemy"))
		await active.move_along(path, grid, anim_speed)
		has_moved = true
	_after_action()


func _do_player_action(c: Vector2i) -> void:
	_do_player_action_with(pending_action, c)


func _do_player_action_with(action: String, c: Vector2i) -> void:
	state = State.BUSY
	_clear_highlight()
	_refresh_buttons()
	await _perform(active, action, c)
	has_acted = true
	_after_action()


func _after_action() -> void:
	if _check_end():
		return
	if has_moved and has_acted:
		_end_turn()
		return
	state = State.MENU
	_update_info(active)
	_refresh_buttons()
	queue_redraw()


func _cancel() -> void:
	state = State.MENU
	_clear_highlight()
	_refresh_buttons()


func _clear_highlight() -> void:
	highlight.clear()
	target_cells.clear()
	queue_redraw()


# --- Rendering --------------------------------------------------------------

func _diamond(center: Vector2, grow: float = 0.0) -> PackedVector2Array:
	var hw := Grid.TILE_W * 0.5 + grow
	var hh := Grid.TILE_H * 0.5 + grow * 0.5
	return PackedVector2Array([
		center + Vector2(0, -hh), center + Vector2(hw, 0),
		center + Vector2(0, hh), center + Vector2(-hw, 0),
	])


func _closed(poly: PackedVector2Array) -> PackedVector2Array:
	var p := poly.duplicate()
	p.append(poly[0])
	return p


func _draw() -> void:
	if grid == null:
		return
	# Sea around the map: one big diamond slightly larger than the board.
	var top := grid.grid_to_world(Vector2i(0, 0))
	var right := grid.grid_to_world(Vector2i(grid.width - 1, 0))
	var bottom := grid.grid_to_world(Vector2i(grid.width - 1, grid.height - 1))
	var left := grid.grid_to_world(Vector2i(0, grid.height - 1))
	var pad := 70.0
	draw_colored_polygon(PackedVector2Array([
		top + Vector2(0, -pad * 0.5 - Grid.TILE_H * 0.5), right + Vector2(pad + Grid.TILE_W * 0.5, 0),
		bottom + Vector2(0, pad * 0.5 + Grid.TILE_H * 0.5), left + Vector2(-pad - Grid.TILE_W * 0.5, 0),
	]), COL_WATER)

	for y in grid.height:
		for x in grid.width:
			var c := Vector2i(x, y)
			var center: Vector2 = grid.grid_to_world(c)
			var poly := _diamond(center)
			if grid.is_obstacle(c):
				_draw_block(center)
				continue
			draw_colored_polygon(poly, COL_TILE_A if (x + y) % 2 == 0 else COL_TILE_B)
			if highlight.has(c):
				draw_colored_polygon(poly, highlight[c])
			draw_polyline(_closed(poly), COL_EDGE, 1.0)

	if active != null and active.alive and not finished:
		draw_polyline(_closed(_diamond(grid.grid_to_world(active.cell))), COL_ACTIVE, 3.0)


func _draw_block(center: Vector2) -> void:
	var h := 16.0
	var base := _diamond(center)
	var up := Vector2(0, -h)
	# Side faces (left and right), then the raised top.
	draw_colored_polygon(PackedVector2Array([base[3] + up, base[2] + up, base[2], base[3]]), COL_OBST_SIDE)
	draw_colored_polygon(PackedVector2Array([base[2] + up, base[1] + up, base[1], base[2]]), COL_OBST_SIDE.lightened(0.08))
	var top_face := PackedVector2Array([base[0] + up, base[1] + up, base[2] + up, base[3] + up])
	draw_colored_polygon(top_face, COL_OBST_TOP)
	draw_polyline(_closed(top_face), COL_EDGE.darkened(0.3), 1.0)


# --- UI ---------------------------------------------------------------------

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.05, 0.11, 0.85)
	panel_style.set_content_margin_all(12)
	panel_style.set_corner_radius_all(6)

	# Bottom bar: unit info + action buttons.
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", panel_style)
	ui_layer.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -118
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	bottom.add_child(hb)
	info_label = Label.new()
	info_label.custom_minimum_size = Vector2(440, 0)
	info_label.add_theme_font_size_override("font_size", 17)
	hb.add_child(info_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	btn_move = _make_button("Move", _on_move_pressed)
	btn_attack = _make_button("Attack", _on_attack_pressed)
	btn_skill = _make_button("Skill", _on_skill_pressed)
	btn_wait = _make_button("Wait", _on_wait_pressed)
	for b in [btn_move, btn_attack, btn_skill, btn_wait]:
		hb.add_child(b)

	# Turn order (top left).
	var order_panel := PanelContainer.new()
	order_panel.add_theme_stylebox_override("panel", panel_style)
	ui_layer.add_child(order_panel)
	order_panel.position = Vector2(12, 12)
	order_label = Label.new()
	order_label.add_theme_font_size_override("font_size", 16)
	order_panel.add_child(order_label)

	# Auto + Restart (top right).
	var top_right := HBoxContainer.new()
	top_right.add_theme_constant_override("separation", 8)
	ui_layer.add_child(top_right)
	btn_auto = Button.new()
	btn_auto.text = "Auto"
	btn_auto.toggle_mode = true
	btn_auto.custom_minimum_size = Vector2(110, 56)
	btn_auto.add_theme_font_size_override("font_size", 20)
	btn_auto.toggled.connect(_on_auto_toggled)
	top_right.add_child(btn_auto)
	btn_restart = _make_button("Restart", _on_restart_pressed)
	btn_restart.custom_minimum_size = Vector2(120, 56)
	top_right.add_child(btn_restart)
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)

	# Battle log (top centre).
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 15)
	log_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_layer.add_child(log_label)
	log_label.anchor_left = 0.5
	log_label.anchor_right = 0.5
	log_label.offset_left = -300
	log_label.offset_right = 300
	log_label.offset_top = 10

	# Victory / defeat banner.
	banner_label = Label.new()
	banner_label.add_theme_font_size_override("font_size", 72)
	banner_label.add_theme_color_override("font_color", COL_ACTIVE)
	banner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	banner_label.add_theme_constant_override("outline_size", 10)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.custom_minimum_size = Vector2(600, 0)
	banner_label.visible = false
	ui_layer.add_child(banner_label)
	banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 84)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(callback)
	return b


func _refresh_buttons() -> void:
	if btn_move == null:
		return
	var player_turn := state in [State.MENU, State.MOVE, State.TARGET] and active != null
	btn_move.disabled = not player_turn or has_moved
	btn_attack.disabled = not player_turn or has_acted
	btn_wait.disabled = not player_turn
	if active != null and active.has_skill():
		btn_skill.text = active.skill["name"]
		if active.skill_cd > 0:
			btn_skill.text += " (%d)" % active.skill_cd
		btn_skill.disabled = not player_turn or has_acted or active.skill_cd > 0
	else:
		btn_skill.text = "Skill"
		btn_skill.disabled = true
	btn_restart.disabled = state == State.BUSY and not finished


func _update_info(u) -> void:
	if info_label == null or u == null:
		return
	var status: Array = []
	if u.guarding:
		status.append("Guarding")
	if u.pinned_turns > 0:
		status.append("Pinned")
	var text := "%s — %s%s\nHP %d/%d   ATK %d   DEF %d   MAG %d\nSPD %d   MOVE %d   RANGE %d-%d" % [
		u.display_name, u.job_name, ("  [%s]" % ", ".join(status)) if not status.is_empty() else "",
		u.hp, u.max_hp, u.atk, u.defense, u.mag, u.spd, u.get_move(), u.range_min, u.range_max,
	]
	if u.has_skill():
		text += "\n%s: %s" % [u.skill["name"], u.skill["desc"]]
	info_label.text = text


func _update_order() -> void:
	if order_label == null:
		return
	var lines: Array = ["Turn order"]
	var i := 1
	for u in predict_order(7):
		lines.append("%d. %s%s" % [i, u.display_name, "  (foe)" if u.team == "enemy" else ""])
		i += 1
	order_label.text = "\n".join(lines)


func _log(text: String) -> void:
	if verbose:
		print(text)
	log_lines.append(text)
	while log_lines.size() > 3:
		log_lines.pop_front()
	if log_label != null:
		log_label.text = "\n".join(log_lines)

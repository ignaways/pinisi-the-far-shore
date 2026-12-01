extends Node2D
## Battle controller: turn order (CT), player input, enemy AI and board rendering.
## UI lives in battle_hud.gd; data (units, maps) in game_data.gd.

signal battle_finished(result: String)

const Grid = preload("res://scripts/battle/battle_grid.gd")
const Unit = preload("res://scripts/battle/battle_unit.gd")
const AI = preload("res://scripts/battle/battle_ai.gd")
const Hud = preload("res://scripts/battle/battle_hud.gd")
const GameData = preload("res://scripts/data/game_data.gd")

enum State { BUSY, MENU, MOVE, TARGET, ENDED }

const CT_READY := 100
const MAX_TURNS := 400
const DMG_VARIANCE := 0.1

const COL_WATER := Color("2a3b5c")
const COL_WATER_TILE := Color("34507a")
const COL_TILE_A := Color("4a3f63")
const COL_TILE_B := Color("54476f")
const COL_EDGE := Color("7a6a99")
const COL_OBST_TOP := Color("2e2842")
const COL_OBST_SIDE := Color("1f1a2e")
const COL_MOVE := Color(0.35, 0.6, 1.0, 0.45)
const COL_RANGE := Color(1.0, 0.45, 0.45, 0.18)
const COL_TARGET := Color(1.0, 0.35, 0.35, 0.55)
const COL_ALLY_TARGET := Color(0.4, 1.0, 0.5, 0.5)
const COL_SELECTED := Color(1.0, 0.85, 0.4, 0.75)
const COL_ACTIVE := Color("ffd27a")

## When true the player side is also controlled by the AI (for testing).
@export var auto_play_players := false
## Animation speed multiplier. 0 = instant (used by headless tests).
@export var anim_speed := 1.0
## RNG seed. 0 = random.
@export var rng_seed := 0
## Print the battle log to stdout.
@export var verbose := false
## Index into GameData.MAPS to start with.
@export var map_index := 0

var grid: Grid
var hud: Hud
var units: Array = []
var active = null
var state := State.BUSY
var has_moved := false
var has_acted := false
var move_origin := Vector2i.ZERO
var pending_action := ""
var selected_target := Vector2i(-1, -1)
var highlight: Dictionary = {} # Vector2i -> Color
var target_cells: Dictionary = {} # Vector2i -> true
var fast_ai_turns := false
var finished := false
var result := ""
var turn_count := 0
var rng := RandomNumberGenerator.new()
var log_lines: Array = []
var current_map: Dictionary = {}


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1d1830"))
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	hud = Hud.new()
	add_child(hud)
	hud.move_pressed.connect(_on_move_pressed)
	hud.attack_pressed.connect(_on_attack_pressed)
	hud.skill_pressed.connect(_on_skill_pressed)
	hud.wait_pressed.connect(_on_wait_pressed)
	hud.confirm_pressed.connect(_on_confirm_pressed)
	hud.auto_toggled.connect(_on_auto_toggled)
	hud.speed_toggled.connect(func(on): fast_ai_turns = on)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.retry_pressed.connect(func(): load_map(map_index))
	hud.continue_pressed.connect(func(): load_map((map_index + 1) % GameData.MAPS.size()))
	get_viewport().size_changed.connect(_layout_board)
	load_map(map_index)


# --- Setup -----------------------------------------------------------------

func load_map(index: int) -> void:
	map_index = clampi(index, 0, GameData.MAPS.size() - 1)
	setup_battle(GameData.MAPS[map_index])


func setup_battle(map: Dictionary) -> void:
	for u in units:
		u.queue_free()
	units.clear()
	active = null
	current_map = map
	grid = Grid.new()
	grid.load_layout(map["layout"])
	_layout_board()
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
	hud.hide_result()
	hud.hide_forecast()
	_log("%s — %s" % [map["name"], map["objective"]])
	call_deferred("_next_turn")


func _spawn(data: Dictionary, team: String, cell: Vector2i) -> void:
	var u = Unit.new()
	u.setup(data, team, cell)
	u.position = grid.grid_to_world(cell)
	u.update_depth()
	u.ct = rng.randi_range(0, 30)
	add_child(u)
	units.append(u)


## Centres the board in the space between the top HUD and the bottom bar.
func _layout_board() -> void:
	if grid == null:
		return
	var vp := get_viewport_rect().size
	var board_h := (grid.width + grid.height - 2) * Grid.TILE_H * 0.5
	var top_space := 100.0 # room for unit heads + HP bars above the top tile
	var free_h := vp.y - Hud.BOTTOM_BAR_H - top_space
	grid.origin = Vector2(vp.x * 0.5, top_space + maxf(0.0, (free_h - board_h) * 0.5))
	for u in units:
		u.position = grid.grid_to_world(u.cell)
	queue_redraw()


# --- Queries (also used by the AI and tests) --------------------------------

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


func _raw_damage(attacker, defender, power: float) -> float:
	return attacker.atk * power - defender.effective_defense() * 0.6


func expected_damage(attacker, defender, power: float) -> int:
	return maxi(1, roundi(_raw_damage(attacker, defender, power)))


## Lowest and highest damage this hit can roll (x = min, y = max).
func damage_range(attacker, defender, power: float) -> Vector2i:
	var base := _raw_damage(attacker, defender, power)
	return Vector2i(maxi(1, roundi(base * (1.0 - DMG_VARIANCE))), maxi(1, roundi(base * (1.0 + DMG_VARIANCE))))


func calc_damage(attacker, defender, power: float) -> int:
	var base := _raw_damage(attacker, defender, power)
	return maxi(1, roundi(base * rng.randf_range(1.0 - DMG_VARIANCE, 1.0 + DMG_VARIANCE)))


func calc_heal(u, power: float) -> int:
	return roundi(u.mag * power)


## Forecast text for `u` using `action` on the unit at `target_cell`.
func forecast_text(u, action: String, target_cell: Vector2i) -> String:
	var target = unit_at(target_cell)
	if target == null:
		return ""
	var title: String = "Attack" if action == "attack" else u.skill["name"]
	var lines: Array = ["%s → %s" % [title, target.display_name]]
	var kind: String = "damage" if action == "attack" else String(u.skill["type"])
	var power: float = 1.0 if action == "attack" else float(u.skill["power"])
	match kind:
		"damage", "pin":
			var r := damage_range(u, target, power)
			var dmg_text := str(r.x) if r.x == r.y else "%d–%d" % [r.x, r.y]
			lines.append("Damage %s" % dmg_text)
			lines.append("HP %d → %s" % [target.hp, _hp_after(target.hp, r)])
			if r.x >= target.hp:
				lines.append("Defeats the target")
			elif r.y >= target.hp:
				lines.append("May defeat the target")
			if kind == "pin":
				lines.append("Pins: MOVE -2 next turn")
		"heal":
			var amount := calc_heal(u, power)
			var after: int = mini(target.max_hp, target.hp + amount)
			lines.append("Heal +%d" % (after - target.hp))
			lines.append("HP %d → %d" % [target.hp, after])
	return "\n".join(lines)


func _hp_after(hp: int, r: Vector2i) -> String:
	var lo := maxi(0, hp - r.y)
	var hi := maxi(0, hp - r.x)
	return str(lo) if lo == hi else "%d–%d" % [lo, hi]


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


func _ai_controls(u) -> bool:
	return u.team == "enemy" or auto_play_players


## Animation time multiplier for the active turn (Speed x2 halves AI turns).
func _anim() -> float:
	if anim_speed <= 0.0:
		return 0.0
	if fast_ai_turns and active != null and _ai_controls(active):
		return anim_speed * 0.5
	return anim_speed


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
	has_moved = false
	has_acted = false
	move_origin = active.cell
	pending_action = ""
	selected_target = Vector2i(-1, -1)
	queue_redraw()
	_update_info(active)
	_update_order()
	if _ai_controls(active):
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
		await u.move_along(path, grid, _anim())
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
	hud.hide_forecast()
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
	_clear_highlight()
	hud.hide_forecast()
	_log("Battle over: %s after %d turns." % [r, turn_count])
	_refresh_buttons()
	queue_redraw()
	var fallen := units.filter(func(u): return u.team == "player" and not u.alive).size()
	var subtitle := "%s — %d %s, %d %s fell" % [
		current_map["name"], turn_count, "turn" if turn_count == 1 else "turns",
		fallen, "ally" if fallen == 1 else "allies"]
	var is_last := map_index >= GameData.MAPS.size() - 1
	hud.show_result(
		{"victory": "VICTORY", "defeat": "DEFEAT", "draw": "DRAW"}[r], subtitle,
		r == "victory", "Back to first map" if is_last else "Continue")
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
	var t := _anim()
	if t <= 0.0:
		u.visible = false
		return
	var tw := create_tween()
	tw.tween_property(u, "modulate:a", 0.0, 0.4 * t)
	tw.tween_callback(func(): u.visible = false)


func _lunge(u, target_cell: Vector2i) -> void:
	var t := _anim()
	if t <= 0.0:
		return
	var start: Vector2 = u.position
	var dir: Vector2 = (grid.grid_to_world(target_cell) - start).normalized() * 14.0
	var tw := create_tween()
	tw.tween_property(u, "position", start + dir, 0.08 * t)
	tw.tween_property(u, "position", start, 0.1 * t)
	await tw.finished


func _pause(seconds: float) -> void:
	var t := _anim()
	if t <= 0.0:
		return
	await get_tree().create_timer(seconds * t).timeout


func _popup(u, text: String, color: Color) -> void:
	var t := _anim()
	if t <= 0.0:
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
	tw.tween_property(l, "position:y", l.position.y - 30.0, 0.8 * t)
	tw.tween_property(l, "modulate:a", 0.0, 0.8 * t)
	tw.chain().tween_callback(l.queue_free)


# --- Player input -----------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if grid == null or active == null:
		return
	handle_tap(grid.world_to_grid(get_global_mouse_position()))


## Board tap at grid cell `c` (public so tests can drive input).
func handle_tap(c: Vector2i) -> void:
	match state:
		State.MENU:
			var t = unit_at(c)
			_update_info(t if t != null else active)
		State.MOVE:
			if highlight.has(c):
				_do_player_move(c)
			else:
				_cancel()
		State.TARGET:
			if not target_cells.has(c):
				_cancel()
			elif c == selected_target:
				_on_confirm_pressed() # second tap on the same target confirms
			else:
				_select_target(c)


func _on_move_pressed() -> void:
	if state != State.MENU:
		return
	if has_moved and not has_acted:
		_undo_move()
		return
	if has_moved:
		return
	state = State.MOVE
	_clear_highlight()
	var reach: Dictionary = grid.reachable(active.cell, active.get_move(), cells_of_team("enemy"), cells_of_all())
	for c in reach:
		highlight[c] = COL_MOVE
	_refresh_buttons()
	queue_redraw()


func _undo_move() -> void:
	active.cell = move_origin
	active.position = grid.grid_to_world(move_origin)
	active.update_depth()
	has_moved = false
	_log("%s returns to where they stood." % active.display_name)
	_update_info(active)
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


func _on_confirm_pressed() -> void:
	if state == State.TARGET and target_cells.has(selected_target):
		_do_player_action_with(pending_action, selected_target)


func _on_auto_toggled(pressed: bool) -> void:
	auto_play_players = pressed
	if pressed and state in [State.MENU, State.MOVE, State.TARGET]:
		_clear_highlight()
		hud.hide_forecast()
		state = State.BUSY
		_refresh_buttons()
		await _run_ai_turn(active)
		_end_turn()


func _on_restart_pressed() -> void:
	if state == State.BUSY and not finished:
		return
	load_map(map_index)


func _begin_target(action: String) -> void:
	pending_action = action
	selected_target = Vector2i(-1, -1)
	_clear_highlight()
	var rmin: int = active.range_min
	var rmax: int = active.range_max
	if action == "skill":
		rmin = active.skill["range"][0]
		rmax = active.skill["range"][1]
	for c in grid.cells_in_range(active.cell, rmin, rmax):
		if grid.in_bounds(c) and grid.terrain_at(c) != "block":
			highlight[c] = COL_RANGE
	for c in action_targets(active, action, active.cell):
		target_cells[c] = true
	_paint_targets()
	if target_cells.is_empty():
		_log("No targets in range.")
	state = State.TARGET
	_refresh_buttons()
	queue_redraw()


func _paint_targets() -> void:
	var ally: bool = pending_action == "skill" and active.skill["target"] == "ally"
	for c in target_cells:
		if c == selected_target:
			highlight[c] = COL_SELECTED
		else:
			highlight[c] = COL_ALLY_TARGET if ally else COL_TARGET


func _select_target(c: Vector2i) -> void:
	selected_target = c
	_paint_targets()
	var t = unit_at(c)
	if t != null:
		_update_info(t)
	hud.show_forecast(forecast_text(active, pending_action, c))
	queue_redraw()


func _do_player_move(c: Vector2i) -> void:
	state = State.BUSY
	_clear_highlight()
	_refresh_buttons()
	if c != active.cell:
		move_origin = active.cell
		var path := grid.find_path(active.cell, c, cells_of_team("enemy"))
		await active.move_along(path, grid, _anim())
		has_moved = true
	_after_action()


func _do_player_action_with(action: String, c: Vector2i) -> void:
	state = State.BUSY
	_clear_highlight()
	hud.hide_forecast()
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
	selected_target = Vector2i(-1, -1)
	_clear_highlight()
	hud.hide_forecast()
	_update_info(active)
	_refresh_buttons()


func _clear_highlight() -> void:
	highlight.clear()
	target_cells.clear()
	queue_redraw()


# --- Rendering --------------------------------------------------------------

func _diamond(center: Vector2) -> PackedVector2Array:
	var hw := Grid.TILE_W * 0.5
	var hh := Grid.TILE_H * 0.5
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
			match grid.terrain_at(c):
				"block":
					_draw_block(center)
					continue
				"water":
					draw_colored_polygon(poly, COL_WATER_TILE)
					draw_line(center + Vector2(-18, -2), center + Vector2(-4, -6), Color(1, 1, 1, 0.18), 2.0)
					draw_line(center + Vector2(4, 6), center + Vector2(18, 2), Color(1, 1, 1, 0.18), 2.0)
				_:
					draw_colored_polygon(poly, COL_TILE_A if (x + y) % 2 == 0 else COL_TILE_B)
			if highlight.has(c):
				draw_colored_polygon(poly, highlight[c])
			draw_polyline(_closed(poly), COL_EDGE, 1.0)

	if active != null and active.alive and not finished:
		draw_polyline(_closed(_diamond(grid.grid_to_world(active.cell))), COL_ACTIVE, 3.0)
		if has_moved and not has_acted and state == State.MENU:
			# Ghost marker where the unit started, so Undo is easy to read.
			draw_polyline(_closed(_diamond(grid.grid_to_world(move_origin))), Color(COL_ACTIVE, 0.4), 2.0)


func _draw_block(center: Vector2) -> void:
	var h := 16.0
	var base := _diamond(center)
	var up := Vector2(0, -h)
	draw_colored_polygon(PackedVector2Array([base[3] + up, base[2] + up, base[2], base[3]]), COL_OBST_SIDE)
	draw_colored_polygon(PackedVector2Array([base[2] + up, base[1] + up, base[1], base[2]]), COL_OBST_SIDE.lightened(0.08))
	var top_face := PackedVector2Array([base[0] + up, base[1] + up, base[2] + up, base[3] + up])
	draw_colored_polygon(top_face, COL_OBST_TOP)
	draw_polyline(_closed(top_face), COL_EDGE.darkened(0.3), 1.0)


# --- HUD sync ---------------------------------------------------------------

func _refresh_buttons() -> void:
	if hud == null:
		return
	var player_turn: bool = state in [State.MENU, State.MOVE, State.TARGET] and active != null
	var skill_text := "Skill"
	var skill_enabled := false
	if active != null and active.has_skill():
		skill_text = active.skill["name"]
		if active.skill_cd > 0:
			skill_text += " (%d)" % active.skill_cd
		skill_enabled = not has_acted and active.skill_cd == 0
	hud.update_buttons({
		"player_turn": player_turn,
		"can_move": not has_moved or not has_acted,
		"move_is_undo": has_moved and not has_acted,
		"can_act": not has_acted,
		"skill_text": skill_text,
		"skill_enabled": skill_enabled,
		"can_restart": state != State.BUSY or finished,
	})


func _update_info(u) -> void:
	if hud == null or u == null:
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
	hud.set_info(text)


func _update_order() -> void:
	if hud == null:
		return
	var lines: Array = ["Turn order"]
	var i := 1
	for u in predict_order(7):
		lines.append("%d. %s%s" % [i, u.display_name, "  (foe)" if u.team == "enemy" else ""])
		i += 1
	hud.set_order(lines)


func _log(text: String) -> void:
	if verbose:
		print(text)
	log_lines.append(text)
	while log_lines.size() > 3:
		log_lines.pop_front()
	if hud != null:
		hud.set_log(log_lines)

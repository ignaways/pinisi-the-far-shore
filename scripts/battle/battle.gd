extends Node2D
## Battle controller: turn order (CT), player input, enemy AI and board rendering.
## UI lives in battle_hud.gd; data (units, maps) in game_data.gd.

signal battle_finished(result: String)

const Grid = preload("res://scripts/battle/battle_grid.gd")
const Unit = preload("res://scripts/battle/battle_unit.gd")
const AI = preload("res://scripts/battle/battle_ai.gd")
const Hud = preload("res://scripts/battle/battle_hud.gd")
const GameData = preload("res://scripts/data/game_data.gd")
const ParryPrompt = preload("res://scripts/battle/parry_prompt.gd")

enum State { BUSY, MENU, MOVE, TARGET, ENDED }

const CT_READY := 100
const MAX_TURNS := 400
const DMG_VARIANCE := 0.1

const COL_EDGE := Color(1, 1, 1, 0.07)
const DEFAULT_PALETTE := {"tile": "8a7a8f", "rock": "6e617d", "sea": "27365a", "water": "355a86",
	"sky": ["191329", "33244a", "6b3f58", "b86d55"]}

# Board colours, set per map from its palette.
var COL_TILE := Color("8a7a8f")
var COL_ROCK := Color("6e617d")
var COL_SEA := Color("27365a")
var COL_SEA_EDGE := Color("3a5580")
var COL_WATER_TILE := Color("355a86")
var backdrop: TextureRect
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
## Story mode: the result screen hands control back to main.gd instead of
## loading the next map. Set `map_id` before adding the node.
@export var story_mode := false
@export var map_id := ""
## Extra skill ids for Tama (learned from crew). Filled from GameState if empty.
var extra_tama_skills: Array = []
## Tests only: forces every parry to this result ("perfect", "good", "miss").
var parry_override := ""
## Tests: in story mode, hand the result back as soon as the battle ends.
var auto_continue := false

signal story_done(result: String)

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
	_make_backdrop()
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	hud = Hud.new()
	add_child(hud)
	hud.move_pressed.connect(_on_move_pressed)
	hud.attack_pressed.connect(_on_attack_pressed)
	hud.wait_pressed.connect(_on_wait_pressed)
	hud.confirm_pressed.connect(_on_confirm_pressed)
	hud.auto_toggled.connect(_on_auto_toggled)
	hud.speed_toggled.connect(func(on): fast_ai_turns = on)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.retry_pressed.connect(func(): load_map(map_index))
	hud.continue_pressed.connect(_on_continue_pressed)
	hud.skill_chosen.connect(_on_skill_chosen)
	get_viewport().size_changed.connect(_layout_board)
	var gs = get_node_or_null("/root/GameState")
	if extra_tama_skills.is_empty() and gs != null:
		extra_tama_skills = gs.tama_extra_skills()
	if map_id != "":
		for i in GameData.MAPS.size():
			if GameData.MAPS[i]["id"] == map_id:
				map_index = i
	load_map(map_index)


func _on_continue_pressed() -> void:
	if story_mode:
		story_done.emit("victory" if result == "victory" else "retreat")
	else:
		load_map((map_index + 1) % GameData.MAPS.size())


# --- Setup -----------------------------------------------------------------

## Dusk sky behind the board: a soft vertical gradient (placeholder for painted art).
func _make_backdrop() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	backdrop = TextureRect.new()
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_palette(DEFAULT_PALETTE)


func _apply_palette(pal: Dictionary) -> void:
	COL_TILE = Color(pal.get("tile", DEFAULT_PALETTE["tile"]))
	COL_ROCK = Color(pal.get("rock", DEFAULT_PALETTE["rock"]))
	COL_SEA = Color(pal.get("sea", DEFAULT_PALETTE["sea"]))
	COL_SEA_EDGE = COL_SEA.lightened(0.18)
	COL_WATER_TILE = Color(pal.get("water", DEFAULT_PALETTE["water"]))
	var sky: Array = pal.get("sky", DEFAULT_PALETTE["sky"])
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in sky.size():
		offs.append([0.0, 0.5, 0.82, 1.0][i] if sky.size() == 4 else float(i) / (sky.size() - 1))
		cols.append(Color(sky[i]))
	g.offsets = offs
	g.colors = cols
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 256
	if backdrop != null:
		backdrop.texture = tex


func load_map(index: int) -> void:
	map_index = clampi(index, 0, GameData.MAPS.size() - 1)
	setup_battle(GameData.MAPS[map_index])


func setup_battle(map: Dictionary) -> void:
	for u in units:
		u.queue_free()
	units.clear()
	active = null
	current_map = map
	_apply_palette(map.get("palette", DEFAULT_PALETTE))
	grid = Grid.new()
	grid.load_layout(map["layout"])
	_layout_board()
	for spawn in map["players"]:
		var pdata: Dictionary = GameData.PLAYER_UNITS[spawn["id"]]
		var skill_ids: Array = pdata["skills"].duplicate()
		if spawn["id"] == "tama":
			skill_ids += extra_tama_skills
		_spawn(pdata, "player", Vector2i(spawn["cell"][0], spawn["cell"][1]), skill_ids)
	var counts := {}
	for spawn in map["enemies"]:
		var data: Dictionary = GameData.ENEMY_UNITS[spawn["id"]].duplicate(true)
		var n: int = counts.get(spawn["id"], 0)
		counts[spawn["id"]] = n + 1
		data["name"] = "%s %s" % [data["name"], char(65 + n)]
		_spawn(data, "enemy", Vector2i(spawn["cell"][0], spawn["cell"][1]), data["skills"])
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


func _spawn(data: Dictionary, team: String, cell: Vector2i, skill_ids: Array) -> void:
	var list: Array = []
	for id in skill_ids:
		list.append(GameData.SKILLS[id])
	var u = Unit.new()
	u.setup(data, team, cell, list)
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
	var top_space := Hud.BOARD_TOP_RESERVE + 20.0 # room for unit heads + HP bars above the top tile
	var free_h := vp.y - Hud.BOARD_BOTTOM_RESERVE - top_space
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


## Skill dictionary for an action string "skill:<index>" ({} for "attack").
func skill_of(u, action: String) -> Dictionary:
	if not action.begins_with("skill:"):
		return {}
	var i := int(action.substr(6))
	return u.skills[i] if i >= 0 and i < u.skills.size() else {}


## Actions `u` can use right now: "attack" plus "skill:<i>" for every ready skill.
func available_actions(u) -> Array:
	var out: Array = ["attack"]
	for i in u.skills.size():
		if u.skill_ready(i):
			out.append("skill:%d" % i)
	return out


## Cells that `u` could target with `action` ("attack" / "skill:<i>") if standing on `from_cell`.
func action_targets(u, action: String, from_cell: Vector2i) -> Array:
	var rmin: int = u.range_min
	var rmax: int = u.range_max
	var kind := "enemy"
	if action != "attack":
		var sk := skill_of(u, action)
		rmin = sk["range"][0]
		rmax = sk["range"][1]
		kind = sk["target"]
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


func calc_heal(u, power: float, flat: int = 0) -> int:
	return roundi(u.mag * power) + flat


## Forecast text for `u` using `action` on the unit at `target_cell`.
func forecast_text(u, action: String, target_cell: Vector2i) -> String:
	return "\n".join(forecast(u, action, target_cell)["lines"])


## Forecast: {"lines": Array, "hp_after": Vector2i(worst, best)}.
func forecast(u, action: String, target_cell: Vector2i) -> Dictionary:
	var target = unit_at(target_cell)
	if target == null:
		return {"lines": [], "hp_after": Vector2i(-1, -1)}
	var hp_after := Vector2i(target.hp, target.hp)
	var sk := skill_of(u, action)
	var title: String = "Attack" if sk.is_empty() else sk["name"]
	var lines: Array = ["%s → %s" % [title, target.display_name]]
	var kind: String = "damage" if sk.is_empty() else String(sk["type"])
	var power: float = 1.0 if sk.is_empty() else float(sk["power"])
	match kind:
		"damage", "pin", "drain":
			var r := damage_range(u, target, power)
			var dmg_text := str(r.x) if r.x == r.y else "%d–%d" % [r.x, r.y]
			lines.append("Damage %s" % dmg_text)
			lines.append("HP %d → %s" % [target.hp, _hp_after(target.hp, r)])
			hp_after = Vector2i(maxi(0, target.hp - r.y), maxi(0, target.hp - r.x))
			if r.x >= target.hp:
				lines.append("Defeats the target")
			elif r.y >= target.hp:
				lines.append("May defeat the target")
			if kind == "pin":
				lines.append("Pins: MOVE -2 next turn")
			if kind == "drain":
				lines.append("Heals the user for half")
		"heal":
			var amount := calc_heal(u, power, sk.get("flat", 0))
			var after: int = mini(target.max_hp, target.hp + amount)
			lines.append("Heal +%d" % (after - target.hp))
			lines.append("HP %d → %d" % [target.hp, after])
			hp_after = Vector2i(after, after)
	return {"lines": lines, "hp_after": hp_after}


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
	hud.set_target_card({})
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
	var title: String = {"victory": "VICTORY", "defeat": "DEFEAT", "draw": "DRAW"}[r]
	if story_mode:
		hud.show_result(title, subtitle, true, "Continue" if r == "victory" else "Return to map")
		if auto_continue:
			call_deferred("_on_continue_pressed")
	else:
		hud.show_result(title, subtitle, r == "victory", "Back to first map" if is_last else "Continue")
	battle_finished.emit(r)


# --- Actions ----------------------------------------------------------------

func _perform(u, action: String, target_cell: Vector2i) -> void:
	var target = unit_at(target_cell)
	var sk := skill_of(u, action)
	if not sk.is_empty():
		# +1 because cooldowns tick down at the start of this unit's next turn.
		u.skill_cds[int(action.substr(6))] = sk["cooldown"] + 1
	var kind: String = "damage" if sk.is_empty() else String(sk["type"])
	var power: float = 1.0 if sk.is_empty() else float(sk["power"])
	var verb: String = "attacks" if sk.is_empty() else "uses %s on" % sk["name"]
	match kind:
		"damage", "pin", "drain":
			var parry := "none"
			if _can_parry(u, target):
				parry = await _parry(target)
			await _lunge(u, target_cell)
			var dmg := calc_damage(u, target, power)
			if parry == "perfect":
				dmg = 0
			elif parry == "good":
				dmg = ceili(dmg * 0.5)
			var extra := ""
			if dmg > 0:
				target.apply_damage(dmg)
				_popup(target, str(dmg), Color.WHITE if sk.is_empty() else Color("ffd27a"))
				if kind == "pin" and target.alive:
					target.pinned_turns = 1
					target.queue_redraw()
					extra = " It is pinned."
				if kind == "drain":
					var healed: int = u.apply_heal(dmg / 2)
					extra = " It drinks %d HP." % healed
			_log("%s %s %s for %d.%s%s" % [u.display_name, verb, target.display_name, dmg, extra,
				{"perfect": " Perfect parry!", "good": " Parried.", "miss": "", "none": ""}[parry]])
			if parry == "perfect" and target.alive and u.alive:
				var d := Grid.distance(target.cell, u.cell)
				if d >= target.range_min and d <= target.range_max:
					await _pause(0.15)
					await _lunge(target, u.cell)
					var counter := calc_damage(target, u, 0.6)
					u.apply_damage(counter)
					_popup(u, str(counter), Color("9fd3ff"))
					_log("%s counters for %d." % [target.display_name, counter])
					if not u.alive:
						_on_unit_died(u)
		"heal":
			var gained: int = target.apply_heal(calc_heal(u, power, sk.get("flat", 0)))
			_popup(target, "+%d" % gained, Color("7fe08a"))
			_log("%s %s %s (+%d HP)." % [u.display_name, verb, target.display_name, gained])
		"guard":
			u.guarding = true
			u.queue_redraw()
			_popup(u, "GUARD", Color("9fd3ff"))
			_log("%s raises %s." % [u.display_name, sk["name"]])
	if target != null and not target.alive:
		_on_unit_died(target)


## Player units may parry attacks from the enemy side when a human is playing.
func _can_parry(attacker, target) -> bool:
	if target == null or attacker.team == target.team or target.team != "player":
		return false
	if parry_override != "":
		return true
	return not auto_play_players and anim_speed > 0.0


func _parry(target) -> String:
	if parry_override != "":
		return parry_override
	var p = ParryPrompt.new()
	var gs = get_node_or_null("/root/GameState")
	p.window_scale = gs.parry_window_scale() if gs != null else 1.0
	p.position = target.position + Vector2(0, -28)
	p.z_index = 700
	add_child(p)
	var r: String = await p.resolved
	_popup(target, {"perfect": "PERFECT", "good": "GOOD", "miss": "MISS"}[r],
		{"perfect": Color("ffd27a"), "good": Color("9fd3ff"), "miss": Color(1, 1, 1, 0.6)}[r])
	return r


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
	handle_tap(pick_cell(get_global_mouse_position()))


## Turns a screen tap into a grid cell. Taps on a unit's body count for that
## unit's tile, so units standing in front of each other stay easy to select.
func pick_cell(pos: Vector2) -> Vector2i:
	var tile := grid.world_to_grid(pos)
	var body = null
	var best_z := -1
	for u in units:
		if not u.alive or not u.visible:
			continue
		if u.body_rect().has_point(pos - u.position) and u.z_index > best_z:
			body = u
			best_z = u.z_index
	match state:
		State.MOVE:
			# An empty highlighted tile under the finger wins over a unit drawn on top of it.
			if highlight.has(tile) and (unit_at(tile) == null or tile == active.cell):
				return tile
		State.TARGET:
			if body != null and target_cells.has(body.cell):
				return body.cell
			return tile
	return body.cell if body != null else tile


## Board tap at grid cell `c` (public so tests can drive input).
func handle_tap(c: Vector2i) -> void:
	match state:
		State.MENU:
			var t = unit_at(c)
			hud.set_target_card(card_data(t) if t != null and t != active else {})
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


## Called by the HUD with the index of the chosen skill.
func _on_skill_chosen(index: int) -> void:
	if state == State.TARGET:
		_cancel()
	if state != State.MENU or has_acted or not active.skill_ready(index):
		return
	var action := "skill:%d" % index
	if skill_of(active, action)["target"] == "self":
		_do_player_action_with(action, active.cell)
		return
	_begin_target(action)


func _on_wait_pressed() -> void:
	if state in [State.MENU, State.MOVE, State.TARGET]:
		_log("%s stands by." % active.display_name)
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
	hud.set_target_card({})
	_clear_highlight()
	var rmin: int = active.range_min
	var rmax: int = active.range_max
	if action != "attack":
		var sk := skill_of(active, action)
		rmin = sk["range"][0]
		rmax = sk["range"][1]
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
	var ally: bool = skill_of(active, pending_action).get("target", "enemy") == "ally"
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
		hud.set_target_card(card_data(t))
	var f := forecast(active, pending_action, c)
	hud.show_forecast(f["lines"], f["hp_after"])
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
	hud.set_target_card({})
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
	hud.set_target_card({})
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


## Deterministic 0..1 noise per tile, so facets keep their shade between frames.
func _hash(c: Vector2i, k: int) -> float:
	return fposmod(sin(c.x * 12.9898 + c.y * 78.233 + k * 37.719) * 43758.5453, 1.0)


## Low-poly tile: four triangles around the centre, lit from the upper left,
## with a little per-tile variation and two faint brush strokes (painterly hint).
func _draw_faceted(c: Vector2i, center: Vector2, base: Color, strokes: bool) -> void:
	var d := _diamond(center)
	var v := (_hash(c, 1) - 0.5) * 0.08
	var shades: Array[float] = [0.05, 0.0, -0.07, 0.02] # top-right, bottom-right, bottom-left, top-left
	for k in 4:
		var col := base.lightened(maxf(0.0, shades[k] + v)) if shades[k] + v >= 0.0 else base.darkened(-(shades[k] + v))
		draw_colored_polygon(PackedVector2Array([center, d[k], d[(k + 1) % 4]]), col)
	if strokes:
		for k in 2:
			var a := Vector2(_hash(c, 10 + k) - 0.5, _hash(c, 20 + k) - 0.5) * Vector2(Grid.TILE_W * 0.5, Grid.TILE_H * 0.5)
			var dir := Vector2(1.0, -0.5 + _hash(c, 30 + k)).normalized() * (10.0 + 10.0 * _hash(c, 40 + k))
			draw_line(center + a - dir, center + a + dir, Color(1, 1, 1, 0.05), 3.0, true)


func _draw() -> void:
	if grid == null:
		return
	# Sea around the map: a faceted diamond slightly larger than the board.
	var top := grid.grid_to_world(Vector2i(0, 0))
	var right := grid.grid_to_world(Vector2i(grid.width - 1, 0))
	var bottom := grid.grid_to_world(Vector2i(grid.width - 1, grid.height - 1))
	var left := grid.grid_to_world(Vector2i(0, grid.height - 1))
	var pad := 70.0
	var sea := PackedVector2Array([
		top + Vector2(0, -pad * 0.5 - Grid.TILE_H * 0.5), right + Vector2(pad + Grid.TILE_W * 0.5, 0),
		bottom + Vector2(0, pad * 0.5 + Grid.TILE_H * 0.5), left + Vector2(-pad - Grid.TILE_W * 0.5, 0),
	])
	var mid := (sea[0] + sea[2]) * 0.5
	for k in 4:
		var shade: float = [0.04, -0.04, -0.1, 0.0][k]
		var col := COL_SEA.lightened(shade) if shade >= 0.0 else COL_SEA.darkened(-shade)
		draw_colored_polygon(PackedVector2Array([mid, sea[k], sea[(k + 1) % 4]]), col)
	var rim := sea.duplicate()
	rim.append(sea[0])
	draw_polyline(rim, COL_SEA_EDGE, 2.0, true)
	# Board edge thickness (cliff) below the bottom two sides.
	var depth := Vector2(0, 14)
	var bl := left + Vector2(-Grid.TILE_W * 0.5, 0)
	var bb := bottom + Vector2(0, Grid.TILE_H * 0.5)
	var br := right + Vector2(Grid.TILE_W * 0.5, 0)
	draw_colored_polygon(PackedVector2Array([bl, bb, bb + depth, bl + depth]), COL_TILE.darkened(0.45))
	draw_colored_polygon(PackedVector2Array([bb, br, br + depth, bb + depth]), COL_TILE.darkened(0.6))

	for y in grid.height:
		for x in grid.width:
			var c := Vector2i(x, y)
			var center: Vector2 = grid.grid_to_world(c)
			var poly := _diamond(center)
			match grid.terrain_at(c):
				"block":
					_draw_faceted(c, center, COL_TILE.darkened(0.1), false)
					_draw_block(c, center)
					continue
				"water":
					_draw_faceted(c, center, COL_WATER_TILE, false)
					var shine := Color(1, 1, 1, 0.16)
					draw_line(center + Vector2(-18, -2), center + Vector2(-4, -6), shine, 2.0, true)
					draw_line(center + Vector2(4, 6), center + Vector2(18, 2), shine, 2.0, true)
				_:
					_draw_faceted(c, center, COL_TILE, true)
			if highlight.has(c):
				draw_colored_polygon(poly, highlight[c])
			draw_polyline(_closed(poly), COL_EDGE, 1.0)

	if active != null and active.alive and not finished:
		draw_polyline(_closed(_diamond(grid.grid_to_world(active.cell))), COL_ACTIVE, 3.0, true)
		if has_moved and not has_acted and state == State.MENU:
			# Ghost marker where the unit started, so Undo is easy to read.
			draw_polyline(_closed(_diamond(grid.grid_to_world(move_origin))), Color(COL_ACTIVE, 0.4), 2.0, true)


## Low-poly rock: a faceted boulder standing on the tile, lit from the upper left.
func _draw_block(c: Vector2i, center: Vector2) -> void:
	var h := 30.0 + 10.0 * _hash(c, 3)
	var rock := COL_ROCK.lightened((_hash(c, 5) - 0.5) * 0.12)
	# Ground shadow.
	draw_set_transform(center + Vector2(4, 4), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, Grid.TILE_W * 0.36, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Footprint (slightly inset diamond) and a flattened top facet.
	var foot: Array = []
	for p in _diamond(center):
		foot.append(center + (p - center) * 0.72)
	var lean := Vector2((_hash(c, 4) - 0.5) * 8.0, 0)
	var top: Array = []
	for p in foot:
		top.append(center + lean + (p - center) * 0.42 + Vector2(0, -h))
	# Only the two front sides and the top are visible from this camera.
	draw_colored_polygon(PackedVector2Array([foot[3], foot[2], top[2], top[3]]), rock.lightened(0.06))  # front-left
	draw_colored_polygon(PackedVector2Array([foot[2], foot[1], top[1], top[2]]), rock.darkened(0.25))   # front-right
	draw_colored_polygon(PackedVector2Array([foot[3], top[3], top[0]]), rock.lightened(0.14))            # left shoulder
	draw_colored_polygon(PackedVector2Array([foot[1], top[0], top[1]]), rock.darkened(0.12))             # right shoulder
	draw_colored_polygon(PackedVector2Array([top[0], top[1], top[2], top[3]]), rock.lightened(0.28))     # top
	draw_line(top[2], foot[2], Color(0, 0, 0, 0.12), 1.0, true)


# --- HUD sync ---------------------------------------------------------------

const SKILL_ICONS := {"damage": "burst", "heal": "heal", "guard": "shield", "pin": "harpoon", "drain": "burst"}


func card_data(u) -> Dictionary:
	var status: Array = []
	if u.guarding:
		status.append("Guarding")
	if u.pinned_turns > 0:
		status.append("Pinned")
	return {
		"name": u.display_name, "job": u.job_name, "hp": u.hp, "max_hp": u.max_hp,
		"team": u.team, "color": u.body_color.to_html(false), "letter": u.display_name.substr(0, 1),
		"status": " · ".join(status),
		"stats": "ATK %d · DEF %d · MAG %d · SPD %d · MOVE %d · RNG %d-%d" % [
			u.atk, u.defense, u.mag, u.spd, u.get_move(), u.range_min, u.range_max],
	}


func _refresh_buttons() -> void:
	if hud == null:
		return
	var player_turn: bool = state in [State.MENU, State.MOVE, State.TARGET] and active != null
	var cfg := {
		"player_turn": player_turn,
		"can_move": not has_moved or not has_acted,
		"move_is_undo": has_moved and not has_acted,
		"can_act": not has_acted,
		"skills": [],
		"can_restart": state != State.BUSY or finished,
	}
	if active != null:
		for i in active.skills.size():
			var sk: Dictionary = active.skills[i]
			cfg["skills"].append({
				"label": sk.get("short", sk["name"]), "name": sk["name"],
				"icon": SKILL_ICONS.get(sk["type"], "burst"), "cd": active.skill_cds[i],
				"enabled": not has_acted and active.skill_ready(i),
			})
	hud.update_buttons(cfg)


func _update_info(u) -> void:
	if hud == null or u == null:
		return
	hud.set_active_card(card_data(u))


func _update_order() -> void:
	if hud == null:
		return
	var entries: Array = []
	for u in predict_order(8):
		entries.append({"letter": u.display_name.substr(0, 1), "color": u.body_color.to_html(false), "team": u.team})
	hud.set_order(entries)


func _log(text: String) -> void:
	if verbose:
		print(text)
	log_lines.append(text)
	while log_lines.size() > 3:
		log_lines.pop_front()
	if hud != null:
		hud.set_log(log_lines)

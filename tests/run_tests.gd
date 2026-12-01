extends SceneTree
## Headless test runner.
## Usage: godot --headless --path . --script res://tests/run_tests.gd [-- sims=60]
## 1. Unit tests: grid, map data, damage forecast.
## 2. Scripted player-input test: move, undo, targeting.
## 3. AI-vs-AI simulations on every map: crashes, stalls, balance.

const Grid = preload("res://scripts/battle/battle_grid.gd")
const GameData = preload("res://scripts/data/game_data.gd")
const BattleScene = preload("res://scenes/battle/battle.tscn")

var failures := 0
var sims_total := 60
var phase := "interaction"
var battle = null
var frames := 0
var sim_index := 0
var sim_map := 0
var per_map: Array = [] # [{victory, defeat, draw, turns, count}]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("sims="):
			sims_total = int(arg.substr(5))
	for i in GameData.MAPS.size():
		per_map.append({"victory": 0, "defeat": 0, "draw": 0, "turns": 0, "count": 0})
	_test_grid()
	_test_maps()
	_start_interaction_test()


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _test_grid() -> void:
	print("Grid tests")
	var g = Grid.new(9, 9)
	g.origin = Vector2(640, 150)
	var ok := true
	for y in 9:
		for x in 9:
			var c := Vector2i(x, y)
			if g.world_to_grid(g.grid_to_world(c)) != c:
				ok = false
			if g.world_to_grid(g.grid_to_world(c) + Vector2(20, 5)) != c:
				ok = false
	_check(ok, "world <-> grid round trip, incl. off-centre taps")
	g.obstacles[Vector2i(1, 0)] = true
	var reach: Dictionary = g.reachable(Vector2i(0, 0), 2, {}, {})
	_check(not reach.has(Vector2i(1, 0)), "obstacles are not reachable")
	_check(reach.has(Vector2i(0, 2)) and not reach.has(Vector2i(0, 3)), "reach respects move")
	var occupied := {Vector2i(0, 1): true}
	reach = g.reachable(Vector2i(0, 0), 3, {}, occupied)
	_check(reach.has(Vector2i(0, 2)) and not reach.has(Vector2i(0, 1)), "can pass allies but not stop on them")
	reach = g.reachable(Vector2i(0, 0), 3, occupied, occupied)
	_check(not reach.has(Vector2i(0, 2)), "cannot pass through enemies")
	var path: Array = g.find_path(Vector2i(0, 0), Vector2i(2, 0), {})
	_check(path.size() == 4 and path.back() == Vector2i(2, 0), "path walks around obstacle")
	_check(g.cells_in_range(Vector2i(4, 4), 2, 4).size() == 36, "ranged band 2-4 has 36 cells")
	var lg = Grid.new()
	lg.load_layout([".#~", "..."])
	_check(lg.width == 3 and lg.height == 2, "layout sets size")
	_check(lg.terrain_at(Vector2i(1, 0)) == "block" and lg.terrain_at(Vector2i(2, 0)) == "water", "layout terrain types")
	_check(not lg.is_walkable(Vector2i(2, 0)) and lg.is_walkable(Vector2i(0, 1)), "water blocks walking")


func _test_maps() -> void:
	print("Map data tests")
	for m in GameData.MAPS:
		var g = Grid.new()
		g.load_layout(m["layout"])
		var rows_ok := true
		for r in m["layout"]:
			if String(r).length() != g.width:
				rows_ok = false
		_check(rows_ok, "%s: all rows have the same width" % m["id"])
		var seen := {}
		var spawns_ok := true
		for s in m["players"] + m["enemies"]:
			var c := Vector2i(s["cell"][0], s["cell"][1])
			var known: bool = GameData.PLAYER_UNITS.has(s["id"]) or GameData.ENEMY_UNITS.has(s["id"])
			if not g.is_walkable(c) or seen.has(c) or not known:
				spawns_ok = false
			seen[c] = true
		_check(spawns_ok, "%s: spawns are on free floor tiles with known units" % m["id"])
		var p: Array = m["players"]
		var e: Array = m["enemies"]
		var start := Vector2i(p[0]["cell"][0], p[0]["cell"][1])
		var goal := Vector2i(e[0]["cell"][0], e[0]["cell"][1])
		_check(not g.find_path(start, goal, {}).is_empty(), "%s: players can reach the enemy" % m["id"])


# --- Scripted input test -----------------------------------------------------

func _start_interaction_test() -> void:
	print("Interaction tests")
	battle = BattleScene.instantiate()
	battle.anim_speed = 0.0
	battle.rng_seed = 42
	root.add_child(battle)
	frames = 0


func _run_interaction_test() -> void:
	var u = battle.active
	var start: Vector2i = u.cell
	battle._on_move_pressed()
	_check(battle.state == battle.State.MOVE and not battle.highlight.is_empty(), "Move shows reachable tiles")
	var dest := start
	for c in battle.highlight:
		if c != start:
			dest = c
			break
	battle.handle_tap(dest)
	_check(u.cell == dest and battle.has_moved, "tapping a blue tile moves the unit")
	battle._on_move_pressed() # acts as Undo now
	_check(u.cell == start and not battle.has_moved, "Undo returns the unit to its start tile")

	_check(battle.pick_cell(u.position + Vector2(0, -40)) == u.cell, "tapping a unit's body selects its tile")

	var enemy = battle.alive_units("enemy")[0]
	var r: Vector2i = battle.damage_range(u, enemy, 1.0)
	var expected: int = battle.expected_damage(u, enemy, 1.0)
	_check(r.x <= expected and expected <= r.y, "forecast damage range contains expected damage")
	var text: String = battle.forecast_text(u, "attack", enemy.cell)
	_check(text.contains("Damage") and text.contains(enemy.display_name), "forecast text names target and damage")

	# Put an enemy in range of the active unit and run the two-tap attack flow.
	var spot := Vector2i(-1, -1)
	for c in battle.grid.cells_in_range(u.cell, u.range_min, u.range_max):
		if battle.grid.is_walkable(c) and battle.unit_at(c) == null:
			spot = c
			break
	if spot != Vector2i(-1, -1):
		enemy.cell = spot
		var hp_before: int = enemy.hp
		battle._on_attack_pressed()
		battle.handle_tap(spot)
		_check(battle.state == battle.State.TARGET and battle.hud.is_forecast_visible(), "first tap selects target and shows forecast")
		battle.handle_tap(spot)
		_check(enemy.hp < hp_before and battle.has_acted, "second tap on the same target confirms the attack")
	else:
		_check(false, "found a free tile in range of the active unit")
	battle.queue_free()
	battle = null


# --- Simulations -------------------------------------------------------------

func _start_sim() -> void:
	if sim_index >= sims_total:
		_report()
		return
	sim_map = sim_index % GameData.MAPS.size()
	battle = BattleScene.instantiate()
	battle.auto_play_players = true
	battle.anim_speed = 0.0
	battle.rng_seed = 1000 + sim_index
	battle.map_index = sim_map
	root.add_child(battle)
	frames = 0


func _process(_delta: float) -> bool:
	if battle == null:
		return false
	frames += 1
	if phase == "interaction":
		if battle.state == battle.State.MENU:
			_run_interaction_test()
			phase = "sims"
			_start_sim()
		elif frames > 5000:
			_check(false, "player turn reached")
			battle.queue_free()
			battle = null
			phase = "sims"
			_start_sim()
		return false
	if battle.finished:
		var stats: Dictionary = per_map[sim_map]
		stats[battle.result] += 1
		stats["turns"] += battle.turn_count
		stats["count"] += 1
		battle.queue_free()
		battle = null
		sim_index += 1
		_start_sim()
	elif frames > 20000:
		failures += 1
		print("  FAIL  simulation %d stalled" % sim_index)
		battle.queue_free()
		battle = null
		sim_index += 1
		_start_sim()
	return false


func _report() -> void:
	print("Simulations (AI vs AI, %d battles)" % sims_total)
	var draws := 0
	for i in per_map.size():
		var s: Dictionary = per_map[i]
		var n: int = maxi(1, s["count"])
		print("  %-14s victory %d / defeat %d / draw %d  (win %d%%, avg %.1f turns)" % [
			GameData.MAPS[i]["id"], s["victory"], s["defeat"], s["draw"],
			roundi(100.0 * s["victory"] / n), float(s["turns"]) / n])
		draws += s["draw"]
	_check(draws == 0, "no battle hits the turn limit")
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

extends SceneTree
## Headless test runner.
## Usage: godot --headless --path . --script res://tests/run_tests.gd [-- sims=40]
## 1. Unit tests for the grid (coordinates, reach, paths).
## 2. Simulates many AI-vs-AI battles to catch crashes/stalls and check balance.

const Grid = preload("res://scripts/battle/battle_grid.gd")
const BattleScene = preload("res://scenes/battle/battle.tscn")

var failures := 0
var sims_total := 40
var sim_index := 0
var battle = null
var results := {"victory": 0, "defeat": 0, "draw": 0}
var turns_sum := 0
var frames := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("sims="):
			sims_total = int(arg.substr(5))
	_test_grid()
	_start_sim()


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


func _start_sim() -> void:
	if sim_index >= sims_total:
		_report()
		return
	battle = BattleScene.instantiate()
	battle.auto_play_players = true
	battle.anim_speed = 0.0
	battle.rng_seed = 1000 + sim_index
	root.add_child(battle)
	frames = 0


func _process(_delta: float) -> bool:
	if battle == null:
		return false
	frames += 1
	if battle.finished:
		results[battle.result] += 1
		turns_sum += battle.turn_count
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
	print("  victory %d / defeat %d / draw %d, avg %.1f turns" % [
		results["victory"], results["defeat"], results["draw"], float(turns_sum) / maxf(1.0, sims_total)])
	_check(results["draw"] == 0, "no battle hits the turn limit")
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

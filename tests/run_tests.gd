extends SceneTree
## Headless test runner.
## Usage: godot --headless --path . --script res://tests/run_tests.gd [-- sims=60]
## 1. Unit tests: grid, maps, data, parry timing, save/load, dialog.
## 2. Scripted player input: move, undo, two-tap attack, multi-skill.
## 3. Story flow: main scene plays the prologue end to end (fast mode).
## 4. Special battles: perfect parries, Tama with every crew skill.
## 5. AI-vs-AI simulations on every map: crashes, stalls, balance.

const Grid = preload("res://scripts/battle/battle_grid.gd")
const GameData = preload("res://scripts/data/game_data.gd")
const StoryData = preload("res://scripts/data/story_data.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const ParryPrompt = preload("res://scripts/battle/parry_prompt.gd")
const DialogPlayer = preload("res://scripts/story/dialog_player.gd")
const BattleScene = preload("res://scenes/battle/battle.tscn")
const MainScene = preload("res://scenes/main.tscn")
const SeaMapScript = preload("res://scripts/story/sea_map.gd")

const TEST_SAVE := "user://test_save.json"

var failures := 0
var sims_total := 60
var phase := "boot"
var node = null # the scene under test in the current phase
var frames := 0
var sim_index := 0
var sim_map := 0
var per_map: Array = []
var special_left: Array = ["parry", "skills"]
var gs = null
var story_finished := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("sims="):
			sims_total = int(arg.substr(5))
	for i in GameData.MAPS.size():
		per_map.append({"victory": 0, "defeat": 0, "draw": 0, "turns": 0, "count": 0})


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _process(_delta: float) -> bool:
	frames += 1
	match phase:
		"boot":
			# Autoloads appear after the first frames of a --script run.
			gs = root.get_node_or_null("/root/GameState")
			if gs != null or frames > 30:
				_check(gs != null, "GameState autoload is available")
				if gs != null:
					gs.save_path = TEST_SAVE
					gs.reset()
				_unit_tests()
				_start_interaction()
		"interaction":
			if node.state == node.State.MENU:
				_run_interaction()
				_start_story()
			elif frames > 5000:
				_fail_phase("player turn reached")
				_start_story()
		"story":
			if story_finished:
				_check(gs.is_done("prologue") and gs.is_done("ch3") and gs.is_done("ch2"), "prologue, then Kei, then Morotai: islands in any order")
				_check(node.current.get_script() == SeaMapScript, "each chapter ends back on the sea map")
				_check(gs.tama_extra_skills() == ["steadfast", "tide_pin"], "Tama learns from the crew whose islands were cleared")
				_check(gs.has_flag("twist_seen"), "the midpoint twist plays after the second crew island")
				_check(gs.location == "ch2", "the ship stays anchored at the last island")
				_check(gs.is_open("ch1") and not gs.is_reachable("ch4"), "Banda is still open; Weh waits for all three")
				node.queue_free()
				node = null
				_start_special()
			elif frames > 60000:
				_fail_phase("story chapters play from start to finish")
				_start_special()
		"special":
			if node.finished:
				_finish_special()
			elif frames > 20000:
				_fail_phase("special battle finishes")
				_start_special()
		"sims":
			if node.finished:
				var stats: Dictionary = per_map[sim_map]
				stats[node.result] += 1
				stats["turns"] += node.turn_count
				stats["count"] += 1
				_next_sim()
			elif frames > 20000:
				_fail_phase("simulation %d finishes" % sim_index)
				_next_sim()
	return false


func _fail_phase(label: String) -> void:
	_check(false, label)
	if node != null:
		node.queue_free()
		node = null


# --- 1. Unit tests -----------------------------------------------------------

func _unit_tests() -> void:
	_test_grid()
	_test_data()
	_test_parry_timing()
	_test_save_load()
	_test_dialog()


func _test_grid() -> void:
	print("Grid tests")
	var g = Grid.new(9, 9)
	g.origin = Vector2(640, 150)
	var ok := true
	for y in 9:
		for x in 9:
			var c := Vector2i(x, y)
			if g.world_to_grid(g.grid_to_world(c)) != c or g.world_to_grid(g.grid_to_world(c) + Vector2(20, 5)) != c:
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


func _test_data() -> void:
	print("Data tests")
	_check(GameData.ENEMY_UNITS.size() == 6, "six kinds of Drowned")
	var skills_ok := true
	for table in [GameData.PLAYER_UNITS, GameData.ENEMY_UNITS]:
		for id in table:
			for sk in table[id]["skills"]:
				skills_ok = skills_ok and GameData.SKILLS.has(sk)
	for ch in GameData.CHAPTERS:
		if ch.has("teaches_tama"):
			skills_ok = skills_ok and GameData.SKILLS.has(ch["teaches_tama"])
	_check(skills_ok, "every skill id used by units and chapters exists")
	var map_ids := {}
	for m in GameData.MAPS:
		map_ids[m["id"]] = true
		var g = Grid.new()
		g.load_layout(m["layout"])
		var ok := true
		for r in m["layout"]:
			ok = ok and String(r).length() == g.width
		var seen := {}
		for s in m["players"] + m["enemies"]:
			var c := Vector2i(s["cell"][0], s["cell"][1])
			var known: bool = GameData.PLAYER_UNITS.has(s["id"]) or GameData.ENEMY_UNITS.has(s["id"])
			ok = ok and g.is_walkable(c) and not seen.has(c) and known
			seen[c] = true
		var p0 := Vector2i(m["players"][0]["cell"][0], m["players"][0]["cell"][1])
		var e0 := Vector2i(m["enemies"][0]["cell"][0], m["enemies"][0]["cell"][1])
		ok = ok and not g.find_path(p0, e0, {}).is_empty()
		_check(ok, "%s: layout, spawns and a path to the enemy are valid" % m["id"])
	var story_ok := true
	for ch in GameData.CHAPTERS:
		if ch.get("playable", false):
			story_ok = story_ok and not ch["steps"].is_empty()
		for step in ch["steps"]:
			if step.has("dialog"):
				story_ok = story_ok and StoryData.DIALOGS.has(step["dialog"])
			if step.has("battle"):
				story_ok = story_ok and map_ids.has(step["battle"])
	_check(story_ok, "playable chapters point at existing dialogs and maps")
	var lines_ok := true
	for id in StoryData.DIALOGS:
		for line in StoryData.DIALOGS[id]:
			if line[0] == "@bg":
				lines_ok = lines_ok and StoryData.BACKGROUNDS.has(line[1])
			elif line[0] != "@fade":
				lines_ok = lines_ok and line.size() == 3 and (line[0] == "" or StoryData.CHARACTERS.has(line[0]))
	_check(lines_ok, "dialog lines use known speakers and backgrounds")


func _test_parry_timing() -> void:
	print("Parry tests")
	_check(ParryPrompt.judge(0.0) == "perfect", "tap on the beat is perfect")
	_check(ParryPrompt.judge(0.1) == "good", "slightly off is good")
	_check(ParryPrompt.judge(-0.3) == "miss", "far off is a miss")
	_check(ParryPrompt.judge(0.09, 1.7) == "perfect", "Easy timing widens the perfect window")


func _test_save_load() -> void:
	print("Save tests")
	var a = GameStateScript.new()
	a.save_path = TEST_SAVE
	a.reset()
	_check(a.is_open("prologue") and not a.is_open("ch1"), "only the prologue is open on a new game")
	a.complete_chapter("prologue")
	_check(a.is_open("ch1") and a.is_open("ch2") and a.is_open("ch3"), "after the prologue, all three crew islands open at once")
	a.complete_chapter("ch1")
	a.settings["text_speed"] = "fast"
	a.save_game()
	var b = GameStateScript.new()
	b.save_path = TEST_SAVE
	_check(b.load_game(), "save file loads")
	_check(b.chapters_done == ["prologue", "ch1"] and b.settings["text_speed"] == "fast", "progress and settings survive a reload")
	_check(b.tama_extra_skills() == ["kindled_mend"], "finishing Banda teaches Tama Kindled Mend")
	_check(not b.is_reachable("ch4"), "Weh stays locked until Banda, Morotai and Kei are cleared")
	b.complete_chapter("ch2")
	b.complete_chapter("ch3")
	_check(b.is_reachable("ch4") and not b.is_open("ch4"), "Weh becomes reachable but is still in development")
	a.free()
	b.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


func _test_dialog() -> void:
	print("Dialog tests")
	var d = DialogPlayer.new()
	d.instant = true
	root.add_child(d)
	var finished := [false]
	d.finished.connect(func(): finished[0] = true)
	d.play(StoryData.DIALOGS["ch1_intro"])
	_check(d.name_label.text == "" and d.text_label.text.begins_with("Banda"), "@bg runs, then the first narrator line shows")
	var taps := 0
	while not finished[0] and taps < 100:
		d.advance()
		taps += 1
	_check(finished[0] and taps == StoryData.DIALOGS["ch1_intro"].size() - 1, "one tap per line reaches the end")
	d.queue_free()


# --- 2. Scripted input ---------------------------------------------------------

func _start_interaction() -> void:
	print("Interaction tests")
	phase = "interaction"
	frames = 0
	node = BattleScene.instantiate()
	node.anim_speed = 0.0
	node.rng_seed = 42
	node.map_id = "banda_shore"
	node.extra_tama_skills = ["kindled_mend", "steadfast", "tide_pin"]
	root.add_child(node)


func _run_interaction() -> void:
	var b = node
	var u = b.active
	var start: Vector2i = u.cell
	b._on_move_pressed()
	_check(b.state == b.State.MOVE and not b.highlight.is_empty(), "Move shows reachable tiles")
	var dest := start
	for c in b.highlight:
		if c != start:
			dest = c
			break
	b.handle_tap(dest)
	_check(u.cell == dest and b.has_moved, "tapping a blue tile moves the unit")
	b._on_move_pressed()
	_check(u.cell == start and not b.has_moved, "Undo returns the unit to its start tile")
	_check(b.pick_cell(u.position + Vector2(0, -40)) == u.cell, "tapping a unit's body selects its tile")

	var enemy = b.alive_units("enemy")[0]
	var r: Vector2i = b.damage_range(u, enemy, 1.0)
	var expected: int = b.expected_damage(u, enemy, 1.0)
	_check(r.x <= expected and expected <= r.y, "forecast damage range contains expected damage")
	var text: String = b.forecast_text(u, "attack", enemy.cell)
	_check(text.contains("Damage") and text.contains(enemy.display_name), "forecast text names target and damage")

	var tama = b.units.filter(func(x): return x.unit_id == "tama")[0]
	_check(tama.skills.size() == 4, "Tama carries his own skill plus three learned from the crew")

	var spot := Vector2i(-1, -1)
	for c in b.grid.cells_in_range(u.cell, u.range_min, u.range_max):
		if b.grid.is_walkable(c) and b.unit_at(c) == null:
			spot = c
			break
	if spot != Vector2i(-1, -1):
		enemy.cell = spot
		var hp_before: int = enemy.hp
		b._on_attack_pressed()
		b.handle_tap(spot)
		_check(b.state == b.State.TARGET and b.hud.is_forecast_visible(), "first tap selects target and shows forecast")
		b.handle_tap(spot)
		_check(enemy.hp < hp_before and b.has_acted, "second tap on the same target confirms the attack")
	else:
		_check(false, "found a free tile in range of the active unit")
	node.queue_free()
	node = null


# --- 3. Story flow -------------------------------------------------------------

func _start_story() -> void:
	print("Story flow tests")
	phase = "story"
	frames = 0
	if gs != null:
		gs.reset()
	node = MainScene.instantiate()
	node.fast_mode = true
	root.add_child(node)
	_story_chain.call_deferred()


func _story_chain() -> void:
	for id in ["prologue", "ch3", "ch2"]:
		await node.play_chapter(id)
	story_finished = true


# --- 4. Special battles ----------------------------------------------------------

func _start_special() -> void:
	phase = "special"
	frames = 0
	if special_left.is_empty():
		_start_sims()
		return
	var kind: String = special_left.pop_front()
	node = BattleScene.instantiate()
	node.auto_play_players = true
	node.anim_speed = 0.0
	node.rng_seed = 99
	node.map_id = "kei_shallows"
	if kind == "parry":
		node.parry_override = "perfect"
	else:
		node.extra_tama_skills = ["kindled_mend", "steadfast", "tide_pin"]
	node.set_meta("kind", kind)
	root.add_child(node)


func _finish_special() -> void:
	var kind: String = node.get_meta("kind")
	if kind == "parry":
		_check(node.result == "victory", "perfect parries win the hardest map (counters land)")
	else:
		_check(node.result in ["victory", "defeat"], "Tama with all four skills fights a full battle")
	node.queue_free()
	node = null
	_start_special()


# --- 5. Simulations ---------------------------------------------------------------

func _start_sims() -> void:
	phase = "sims"
	if gs != null:
		gs.reset()
	sim_index = 0
	_spawn_sim()


func _spawn_sim() -> void:
	if sim_index >= sims_total:
		_report()
		return
	frames = 0
	sim_map = sim_index % GameData.MAPS.size()
	node = BattleScene.instantiate()
	node.auto_play_players = true
	node.anim_speed = 0.0
	node.rng_seed = 1000 + sim_index
	node.map_index = sim_map
	root.add_child(node)


func _next_sim() -> void:
	if node != null:
		node.queue_free()
		node = null
	sim_index += 1
	_spawn_sim()


func _report() -> void:
	phase = "done"
	print("Simulations (AI vs AI, no parries, %d battles)" % sims_total)
	var draws := 0
	for i in per_map.size():
		var s: Dictionary = per_map[i]
		var n: int = maxi(1, s["count"])
		print("  %-14s victory %d / defeat %d / draw %d  (win %d%%, avg %.1f turns)" % [
			GameData.MAPS[i]["id"], s["victory"], s["defeat"], s["draw"],
			roundi(100.0 * s["victory"] / n), float(s["turns"]) / n])
		draws += s["draw"]
	_check(draws == 0, "no battle hits the turn limit")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

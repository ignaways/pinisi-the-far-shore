extends SceneTree
## Saves a screenshot (needs a display, e.g. xvfb-run).
## Usage:
##   xvfb-run -a godot --path . --resolution 1600x720 --script res://tests/screenshot.gd -- \
##       out=/tmp/shot.png frames=90 map=1 scenario=forecast
## Battle scenarios: none | auto | forecast | result | parry | skills
## Story scenarios : title | seamap | dialog

const GameData = preload("res://scripts/data/game_data.gd")
const StoryData = preload("res://scripts/data/story_data.gd")
const ParryPrompt = preload("res://scripts/battle/parry_prompt.gd")

var out_path := "user://shot.png"
var wait_frames := 90
var scenario := "none"
var map := 0
var frames := 0
var staged := false
var node = null


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_path = arg.substr(4)
		elif arg.begins_with("frames="):
			wait_frames = int(arg.substr(7))
		elif arg.begins_with("map="):
			map = int(arg.substr(4))
		elif arg.begins_with("scenario="):
			scenario = arg.substr(9)


func _start() -> void:
	if scenario in ["title", "seamap", "dialog"]:
		var gs = root.get_node_or_null("/root/GameState")
		if gs != null:
			gs.save_path = "user://shot_save.json"
			gs.reset()
			if scenario == "seamap":
				gs.chapters_done = ["prologue", "ch1"]
				gs.location = "ch1"
		node = load("res://scenes/main.tscn").instantiate()
		root.add_child(node)
		return
	node = load("res://scenes/battle/battle.tscn").instantiate()
	node.rng_seed = 7
	node.map_index = map
	node.auto_play_players = scenario == "auto"
	if scenario == "skills":
		node.extra_tama_skills = ["kindled_mend", "steadfast", "tide_pin"]
	root.add_child(node)


func _stage() -> bool:
	match scenario:
		"seamap":
			node.show_sea_map("Banda cleared. Progress saved. Tama learned Kindled Mend.")
			node.current.select("ch2")
			return true
		"dialog":
			var d = load("res://scripts/story/dialog_player.gd").new()
			node._swap(d)
			d.play(StoryData.DIALOGS["ch1_intro"])
			for i in 3:
				d.advance()
				d.advance()
			return true
		"title", "auto":
			return true
	if not ("state" in node) or node.state != node.State.MENU:
		return false
	match scenario:
		"forecast":
			var u = node.active
			var enemy = node.alive_units("enemy")[0]
			for c in node.grid.cells_in_range(u.cell, u.range_min, u.range_max):
				if node.grid.is_walkable(c) and node.unit_at(c) == null:
					enemy.cell = c
					enemy.position = node.grid.grid_to_world(c)
					enemy.update_depth()
					break
			node._on_attack_pressed()
			node.handle_tap(enemy.cell)
		"result":
			node._finish("victory")
		"skills":
			if node.active.unit_id != "tama":
				node._on_wait_pressed()
				return false
			node.hud._on_skill_button()
		"parry":
			# Keep standing by until an enemy attacks; the prompt then appears.
			var adjacent := false
			for p in node.alive_units("player"):
				for e in node.alive_units("enemy"):
					if (p.cell - e.cell).length() <= 1.5:
						adjacent = true
			if not adjacent:
				var e = node.alive_units("enemy")[0]
				var p = node.active
				for c in node.grid.cells_in_range(p.cell, 1, 1):
					if node.grid.is_walkable(c) and node.unit_at(c) == null:
						e.cell = c
						e.position = node.grid.grid_to_world(c)
						e.update_depth()
						break
			node._on_wait_pressed()
			return false
	return true


func _process(_delta: float) -> bool:
	frames += 1
	if node == null:
		if frames >= 3:
			_start()
		return false
	if not staged:
		if scenario == "parry":
			for c in node.get_children():
				if c.get_script() == ParryPrompt:
					if c.t > ParryPrompt.hit_time() * 0.55:
						staged = true
						_save()
						return false
			if frames % 5 == 0:
				_stage()
			if frames > 3000:
				_save()
			return false
		if frames >= 10 and _stage():
			staged = true
			frames = wait_frames - (150 if scenario == "dialog" else 30)
		return false
	if frames == wait_frames:
		_save()
	return false


func _save() -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_path)
	print("Saved ", out_path)
	quit(0)

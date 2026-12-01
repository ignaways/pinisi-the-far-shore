extends SceneTree
## Saves a screenshot of the battle scene (needs a display, e.g. xvfb-run).
## Usage:
##   xvfb-run -a godot --path . --resolution 1600x720 --script res://tests/screenshot.gd -- \
##       out=/tmp/shot.png frames=90 map=1 scenario=forecast
## scenario: none (default) | auto | forecast | result

var out_path := "user://battle.png"
var wait_frames := 90
var scenario := "none"
var frames := 0
var staged := false
var battle = null


func _initialize() -> void:
	var map := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_path = arg.substr(4)
		elif arg.begins_with("frames="):
			wait_frames = int(arg.substr(7))
		elif arg.begins_with("map="):
			map = int(arg.substr(4))
		elif arg.begins_with("scenario="):
			scenario = arg.substr(9)
	battle = load("res://scenes/battle/battle.tscn").instantiate()
	battle.rng_seed = 7
	battle.map_index = map
	battle.auto_play_players = scenario == "auto"
	root.add_child(battle)


func _stage() -> void:
	match scenario:
		"forecast":
			var u = battle.active
			var enemy = battle.alive_units("enemy")[0]
			for c in battle.grid.cells_in_range(u.cell, u.range_min, u.range_max):
				if battle.grid.is_walkable(c) and battle.unit_at(c) == null:
					enemy.cell = c
					enemy.position = battle.grid.grid_to_world(c)
					enemy.update_depth()
					break
			battle._on_attack_pressed()
			battle.handle_tap(enemy.cell)
		"result":
			battle._finish("victory")


func _process(_delta: float) -> bool:
	frames += 1
	if not staged and scenario in ["forecast", "result"] and battle.state == battle.State.MENU:
		staged = true
		_stage()
		frames = wait_frames - 20
	if frames == wait_frames:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out_path)
		print("Saved ", out_path)
		quit(0)
	return false

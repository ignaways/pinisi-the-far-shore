extends SceneTree
## Saves a screenshot of the battle scene (needs a display, e.g. xvfb-run).
## Usage: xvfb-run godot --path . --script res://tests/screenshot.gd -- out=/tmp/shot.png frames=90 auto=1

var out_path := "user://battle.png"
var wait_frames := 90
var frames := 0
var battle = null


func _initialize() -> void:
	var auto := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_path = arg.substr(4)
		elif arg.begins_with("frames="):
			wait_frames = int(arg.substr(7))
		elif arg == "auto=1":
			auto = true
	battle = load("res://scenes/battle/battle.tscn").instantiate()
	battle.rng_seed = 7
	battle.auto_play_players = auto
	root.add_child(battle)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == wait_frames:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out_path)
		print("Saved ", out_path)
		quit(0)
	return false

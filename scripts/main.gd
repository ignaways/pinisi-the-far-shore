extends Node
## Game flow: title screen -> sea map -> chapter (dialog / battle steps) -> sea map.

const GameData = preload("res://scripts/data/game_data.gd")
const StoryData = preload("res://scripts/data/story_data.gd")
const TitleScreen = preload("res://scripts/story/title_screen.gd")
const SeaMap = preload("res://scripts/story/sea_map.gd")
const DialogPlayer = preload("res://scripts/story/dialog_player.gd")
const SettingsPanel = preload("res://scripts/story/settings_panel.gd")
const BattleScene = preload("res://scenes/battle/battle.tscn")

var gs
var current: Node = null
## Tests: dialogs are skipped and battles play themselves instantly.
var fast_mode := false


func _ready() -> void:
	gs = get_node("/root/GameState")
	show_title()


func _swap(n: Node) -> void:
	if current != null:
		current.queue_free()
	current = n
	add_child(n)


func show_title() -> void:
	var t = TitleScreen.new()
	t.has_save = gs.has_save()
	t.continue_pressed.connect(func(): show_sea_map())
	t.new_game_pressed.connect(func(): gs.new_game(); play_chapter(GameData.CHAPTERS[0]["id"]))
	t.settings_pressed.connect(open_settings)
	_swap(t)


func show_sea_map(message: String = "") -> void:
	var m = SeaMap.new()
	m.chapter_selected.connect(play_chapter)
	m.settings_pressed.connect(open_settings)
	m.title_pressed.connect(show_title)
	_swap(m)
	if message != "":
		m.show_message(message)


func open_settings() -> void:
	add_child(SettingsPanel.new())


func _chapter(id: String) -> Dictionary:
	for ch in GameData.CHAPTERS:
		if ch["id"] == id:
			return ch
	return {}


func play_chapter(id: String) -> void:
	var ch := _chapter(id)
	if ch.is_empty() or not gs.is_open(id):
		return
	for step in ch["steps"]:
		if step.has("dialog"):
			var d = DialogPlayer.new()
			d.instant = fast_mode
			_swap(d)
			d.play(StoryData.DIALOGS[step["dialog"]])
			if fast_mode:
				d.call_deferred("skip_all")
			await d.finished
		elif step.has("battle"):
			var b = BattleScene.instantiate()
			b.story_mode = true
			b.map_id = step["battle"]
			if fast_mode:
				b.auto_play_players = true
				b.anim_speed = 0.0
				b.rng_seed = 7
				b.auto_continue = true
				b.parry_override = "perfect" # tests check the flow, not the balance
			_swap(b)
			var result: String = await b.story_done
			if result != "victory":
				show_sea_map("The Lantern Ship turns back. Try again when the crew is ready.")
				return
	var first_time: bool = not gs.is_done(id)
	gs.complete_chapter(id)
	gs.set_location(id)
	var msg := "%s cleared. Progress saved." % ch["title"]
	if first_time and ch.has("teaches_tama"):
		msg += " Tama learned %s." % GameData.SKILLS[ch["teaches_tama"]]["name"]
	# Midpoint twist: after the second crew island, whichever two they were.
	var mid: Dictionary = GameData.MIDPOINT
	if ch.get("crew", false) and gs.crew_cleared() >= mid["after_crew_cleared"] and not gs.has_flag(mid["flag"]):
		var d = DialogPlayer.new()
		d.instant = fast_mode
		_swap(d)
		d.play(StoryData.DIALOGS[mid["dialog"]])
		if fast_mode:
			d.call_deferred("skip_all")
		await d.finished
		gs.set_flag(mid["flag"])
	show_sea_map(msg)

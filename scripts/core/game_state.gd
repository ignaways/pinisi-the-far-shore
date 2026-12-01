extends Node
## Autoload "GameState": story progress, Tama's unlocked skills and settings.
## Saved as JSON at `save_path` after every chapter and when settings change.

const GameData = preload("res://scripts/data/game_data.gd")
const SAVE_VERSION := 1

signal settings_changed

var save_path := "user://save.json"
var chapters_done: Array = [] # chapter ids
var flags: Array = [] # one-off story events already seen
var location := "prologue" # chapter where the Lantern Ship is anchored on the sea map
var settings := {}


func _init() -> void:
	reset()


func _ready() -> void:
	load_game()
	apply_settings()


func default_settings() -> Dictionary:
	return {
		"text_speed": "normal", # slow | normal | fast
		"parry_timing": "normal", # easy | normal
		"music_volume": 0.8,
		"sfx_volume": 0.8,
	}


func reset() -> void:
	chapters_done = []
	flags = []
	location = "prologue"
	settings = default_settings()


func new_game() -> void:
	var keep := settings.duplicate()
	reset()
	settings = keep
	save_game()


func has_save() -> bool:
	return FileAccess.file_exists(save_path) and not chapters_done.is_empty()


func save_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save file: %s" % save_path)
		return false
	f.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"chapters_done": chapters_done,
		"flags": flags,
		"location": location,
		"settings": settings,
	}, "\t"))
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file is unreadable, starting fresh.")
		return false
	chapters_done = []
	for id in data.get("chapters_done", []):
		chapters_done.append(String(id))
	flags = []
	for f in data.get("flags", []):
		flags.append(String(f))
	location = String(data.get("location", "prologue"))
	var s := default_settings()
	var stored: Dictionary = data.get("settings", {})
	for k in s:
		if stored.has(k):
			s[k] = stored[k]
	settings = s
	return true


# --- Progress ---------------------------------------------------------------

func is_done(chapter_id: String) -> bool:
	return chapters_done.has(chapter_id)


func chapter(chapter_id: String) -> Dictionary:
	for ch in GameData.CHAPTERS:
		if ch["id"] == chapter_id:
			return ch
	return {}


## Every chapter this one needs has been cleared (it may still be in development).
func is_reachable(chapter_id: String) -> bool:
	var ch := chapter(chapter_id)
	if ch.is_empty():
		return false
	for req in ch.get("requires", []):
		if not is_done(req):
			return false
	return true


## A chapter can be played when it is reachable and its content exists.
func is_open(chapter_id: String) -> bool:
	return is_reachable(chapter_id) and chapter(chapter_id).get("playable", false)


func crew_cleared() -> int:
	var n := 0
	for ch in GameData.CHAPTERS:
		if ch.get("crew", false) and is_done(ch["id"]):
			n += 1
	return n


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func set_flag(flag: String) -> void:
	if not flags.has(flag):
		flags.append(flag)
	save_game()


func set_location(chapter_id: String) -> void:
	location = chapter_id
	save_game()


func complete_chapter(chapter_id: String) -> void:
	if not chapters_done.has(chapter_id):
		chapters_done.append(chapter_id)
	save_game()


## Skill ids Tama has learned from crew members who found peace.
func tama_extra_skills() -> Array:
	var out: Array = []
	for ch in GameData.CHAPTERS:
		if is_done(ch["id"]) and ch.has("teaches_tama"):
			out.append(ch["teaches_tama"])
	return out


# --- Settings ---------------------------------------------------------------

func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_game()
	settings_changed.emit()


func text_chars_per_second() -> float:
	return {"slow": 28.0, "normal": 55.0, "fast": 120.0}.get(settings["text_speed"], 55.0)


## Multiplier for the parry timing windows.
func parry_window_scale() -> float:
	return 1.7 if settings["parry_timing"] == "easy" else 1.0


func apply_settings() -> void:
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_volume_db(master, linear_to_db(maxf(0.001, float(settings["music_volume"]))))

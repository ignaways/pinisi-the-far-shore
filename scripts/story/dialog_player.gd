extends CanvasLayer
## Plays a dialog script from StoryData: portrait, name, typewriter text,
## background changes and fades. Tap to finish the line / go to the next one.

signal finished

const StoryData = preload("res://scripts/data/story_data.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")

## Tests: no typing, no fades.
var instant := false
var chars_per_second := 55.0

var lines: Array = []
var index := -1
var typing := false
var shown := 0.0
var busy := false
var done := false

var bg_holder: Control
var bg: TextureRect
var fade: ColorRect
var panel: PanelContainer
var portrait: Control
var name_label: Label
var text_label: Label
var hint: Label


func _ready() -> void:
	layer = 5
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_gui_input)

	bg_holder = Control.new()
	bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg_holder)
	bg_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_background("deck_dusk")

	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.card_style(0.86, 22))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_bottom = -28
	panel.offset_top = -210
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)
	portrait = Portrait.new()
	portrait.custom_minimum_size = Vector2(120, 120)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(portrait)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	name_label = UiKit.label("", 22, UiKit.ACCENT)
	vb.add_child(name_label)
	text_label = UiKit.label("", 22)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(text_label)
	hint = UiKit.label("Tap to continue", 13, UiKit.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(hint)

	var skip = UiKit.pill("Skip", Vector2(96, 42), 16)
	skip.pressed.connect(skip_all)
	root.add_child(skip)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -114
	skip.offset_right = -18
	skip.offset_top = 18
	skip.offset_bottom = 60

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gs = get_node_or_null("/root/GameState")
	if gs != null:
		chars_per_second = gs.text_chars_per_second()


func play(script_lines: Array) -> void:
	if not is_node_ready():
		await ready
	lines = script_lines
	index = -1
	done = false
	_next()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()


## Finishes the current line, or moves on to the next one.
func advance() -> void:
	if done or busy:
		return
	if typing:
		typing = false
		text_label.visible_ratio = 1.0
		hint.visible = true
		return
	_next()


func skip_all() -> void:
	if done:
		return
	_finish()


func _process(delta: float) -> void:
	if not typing:
		return
	shown += delta * chars_per_second
	text_label.visible_characters = int(shown)
	if shown >= text_label.text.length():
		typing = false
		text_label.visible_ratio = 1.0
		hint.visible = true


func _next() -> void:
	index += 1
	if index >= lines.size():
		_finish()
		return
	var line: Array = lines[index]
	var head: String = line[0]
	if head == "@bg":
		await _transition(func(): _set_background(line[1]))
		_next()
		return
	if head == "@fade":
		await _transition(Callable())
		_next()
		return
	_show_line(head, line[2])


func _show_line(speaker: String, text: String) -> void:
	if speaker == "":
		name_label.text = ""
		portrait.set_unit("", Color.WHITE)
		portrait.visible = false
		text_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.88, 0.82))
	else:
		var ch: Dictionary = StoryData.CHARACTERS.get(speaker, {"name": speaker.capitalize(), "color": "aaaaaa"})
		name_label.text = ch["name"]
		portrait.visible = true
		portrait.set_unit(ch["name"].trim_prefix("The ").substr(0, 1), Color(ch["color"]))
		text_label.add_theme_color_override("font_color", UiKit.TEXT)
	text_label.text = text
	if instant:
		text_label.visible_ratio = 1.0
		typing = false
		hint.visible = true
	else:
		shown = 0.0
		text_label.visible_characters = 0
		typing = true
		hint.visible = false


func _set_background(id: String) -> void:
	var colors: Array = StoryData.BACKGROUNDS.get(id, StoryData.BACKGROUNDS["deck_dusk"])
	if bg != null:
		bg.queue_free()
	bg = UiKit.gradient_rect(colors)
	bg_holder.add_child(bg)


## Fades to black, runs `middle` (if any), fades back.
func _transition(middle: Callable) -> void:
	if instant:
		if middle.is_valid():
			middle.call()
		return
	busy = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	await tw.finished
	if middle.is_valid():
		middle.call()
	tw = create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.35)
	await tw.finished
	busy = false


func _finish() -> void:
	done = true
	typing = false
	finished.emit()

extends CanvasLayer
## Settings overlay: text speed, parry timing, volumes. Saved through GameState.

signal closed

const UiKit = preload("res://scripts/ui/ui_kit.gd")

var gs
var groups := {} # setting key -> {value: button}


func _ready() -> void:
	layer = 50
	gs = get_node_or_null("/root/GameState")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.65)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style(0.94, 22))
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.custom_minimum_size = Vector2(560, 0)
	card.add_child(vb)
	vb.add_child(UiKit.label("Settings", 28, UiKit.ACCENT))
	_choice_row(vb, "Text speed", "text_speed", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"]])
	_choice_row(vb, "Parry timing", "parry_timing", [["easy", "Easy"], ["normal", "Normal"]])
	_slider_row(vb, "Music volume", "music_volume")
	_slider_row(vb, "Sound volume", "sfx_volume")
	var close = UiKit.pill("Close", Vector2(180, 52), 19)
	close.highlight = true
	close.pressed.connect(_close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(close)
	vb.add_child(row)


func _current(key: String):
	return gs.settings[key] if gs != null else ""


func _choice_row(parent: Control, title: String, key: String, options: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := UiKit.label(title, 18)
	l.custom_minimum_size = Vector2(180, 0)
	row.add_child(l)
	groups[key] = {}
	for opt in options:
		var value: String = opt[0]
		var b = UiKit.pill(opt[1], Vector2(112, 44), 16)
		b.highlight = _current(key) == value
		b.pressed.connect(func(): _pick(key, value))
		groups[key][value] = b
		row.add_child(b)
	parent.add_child(row)


func _slider_row(parent: Control, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	var l := UiKit.label(title, 18)
	l.custom_minimum_size = Vector2(180, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(340, 40)
	s.value = float(_current(key)) if gs != null else 0.8
	s.value_changed.connect(func(v): if gs != null: gs.set_setting(key, v))
	row.add_child(s)
	parent.add_child(row)


func _pick(key: String, value: String) -> void:
	if gs != null:
		gs.set_setting(key, value)
	for v in groups[key]:
		groups[key][v].highlight = v == value
		groups[key][v].queue_redraw()


func _close() -> void:
	closed.emit()
	queue_free()

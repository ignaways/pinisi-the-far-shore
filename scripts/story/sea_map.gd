extends Control
## The Dusk Sea: chapter select. Islands are low-poly shapes on a route;
## cleared chapters are gold, the next one is open, later ones are locked.

signal chapter_selected(id: String)
signal settings_pressed
signal title_pressed

const GameData = preload("res://scripts/data/game_data.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const HudButton = preload("res://scripts/ui/hud_button.gd")

var toast: Label
var buttons := {} # chapter id -> button
var captions := {} # chapter id -> Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UiKit.gradient_rect(["101a33", "1f2f55", "4a4a6e", "a4685a"]))
	var layer := _MapLayer.new()
	layer.map = self
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := UiKit.label("The Dusk Sea", 30, UiKit.TEXT)
	title.position = Vector2(28, 22)
	add_child(title)
	var sub := UiKit.label("Choose where the Lantern Ship sails next.", 15, UiKit.TEXT_DIM)
	sub.position = Vector2(30, 64)
	add_child(sub)

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	add_child(pills)
	var b_settings = UiKit.pill("Settings", Vector2(116, 42), 16)
	b_settings.pressed.connect(func(): settings_pressed.emit())
	var b_title = UiKit.pill("Title", Vector2(90, 42), 16)
	b_title.pressed.connect(func(): title_pressed.emit())
	pills.add_child(b_settings)
	pills.add_child(b_title)
	pills.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)

	var gs = get_node_or_null("/root/GameState")
	for ch in GameData.CHAPTERS:
		var id: String = ch["id"]
		var done: bool = gs != null and gs.is_done(id)
		var open: bool = gs == null or gs.is_open(id)
		var b = HudButton.new()
		b.setup("circle", "", "confirm" if done else ("move" if open else "wait"), Vector2(74, 74))
		b.highlight = open and not done
		b.disabled = not open
		b.pressed.connect(func(): chapter_selected.emit(id))
		add_child(b)
		buttons[id] = b
		var status := "Cleared" if done else ("Set sail" if open else ("Coming soon" if not ch.get("playable", false) else "Locked"))
		var cap := UiKit.label("%s\n%s\n%s" % [ch["title"], ch["name"], status], 15, UiKit.TEXT if open else UiKit.TEXT_DIM)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.custom_minimum_size = Vector2(160, 0)
		add_child(cap)
		captions[id] = cap

	toast = UiKit.label("", 18, UiKit.ACCENT)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(toast)
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.anchor_top = 1.0
	toast.anchor_bottom = 1.0
	toast.offset_left = -360
	toast.offset_right = 360
	toast.offset_top = -70
	toast.offset_bottom = -30
	resized.connect(_place)
	_place()


func island_center(ch: Dictionary) -> Vector2:
	return Vector2(ch["pos"][0], ch["pos"][1]) * size


func _place() -> void:
	for ch in GameData.CHAPTERS:
		var c := island_center(ch)
		var b = buttons[ch["id"]]
		b.position = c - b.custom_minimum_size * 0.5
		var cap: Label = captions[ch["id"]]
		cap.position = c + Vector2(-80, 46)
	queue_redraw()


func show_message(text: String) -> void:
	toast.text = text


## Draws the route and the islands under the buttons.
class _MapLayer extends Control:
	var map

	func _hash(i: int, k: int) -> float:
		return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)

	func _draw() -> void:
		var chapters: Array = GameData.CHAPTERS
		var gs = get_node_or_null("/root/GameState")
		# Route: dashed line, gold where the ship has already sailed.
		for i in range(chapters.size() - 1):
			var a: Vector2 = map.island_center(chapters[i])
			var b: Vector2 = map.island_center(chapters[i + 1])
			var sailed: bool = gs != null and gs.is_done(chapters[i]["id"])
			var col := Color("ffd27a", 0.8) if sailed else Color(1, 1, 1, 0.22)
			var n := int(a.distance_to(b) / 18.0)
			for k in n:
				if k % 2 == 0:
					draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), col, 3.0, true)
		# Islands: faceted low-poly blobs.
		for i in chapters.size():
			var c: Vector2 = map.island_center(chapters[i])
			var pts: Array = []
			for k in 7:
				var ang := k * TAU / 7.0 + _hash(i, k) * 0.4
				pts.append(c + Vector2(cos(ang) * (70.0 + 22.0 * _hash(i, k + 9)), sin(ang) * (36.0 + 12.0 * _hash(i, k + 3))) + Vector2(0, 14))
			var base := Color("6d6a5a").lerp(Color("4f6a52"), _hash(i, 21))
			draw_colored_polygon(PackedVector2Array(pts.map(func(p): return p + Vector2(0, 8))), Color(0, 0, 0, 0.25))
			for k in 7:
				var shade := (_hash(i, 30 + k) - 0.5) * 0.24 + (0.1 if k < 4 else -0.08)
				var col := base.lightened(shade) if shade >= 0.0 else base.darkened(-shade)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 6), pts[k], pts[(k + 1) % 7]]), col)

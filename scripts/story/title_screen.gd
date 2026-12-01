extends Control
## Title screen: dusk sea, a low-poly pinisi, and Continue / New Game / Settings.

signal continue_pressed
signal new_game_pressed
signal settings_pressed

const UiKit = preload("res://scripts/ui/ui_kit.gd")

var has_save := false
var btn_new


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UiKit.gradient_rect(["130f24", "2d2147", "6b3f58", "c47a58"]))
	var art := _Art.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var t1 := UiKit.label("PINISI", 84, UiKit.ACCENT)
	t1.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	t1.add_theme_constant_override("outline_size", 6)
	box.add_child(t1)
	box.add_child(UiKit.label("The Far Shore", 30, UiKit.TEXT))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	box.add_child(gap)
	if has_save:
		var b_cont = UiKit.pill("Continue", Vector2(260, 56), 20)
		b_cont.highlight = true
		b_cont.pressed.connect(func(): continue_pressed.emit())
		box.add_child(b_cont)
	btn_new = UiKit.pill("New Game", Vector2(260, 56), 20)
	btn_new.highlight = not has_save
	btn_new.pressed.connect(_on_new_game)
	box.add_child(btn_new)
	var b_set = UiKit.pill("Settings", Vector2(260, 56), 20)
	b_set.pressed.connect(func(): settings_pressed.emit())
	box.add_child(b_set)
	box.position = Vector2(80, 150)


func _on_new_game() -> void:
	# With a save present, the first tap asks for confirmation.
	if has_save and btn_new.label == "New Game":
		btn_new.label = "Tap again to start over"
		btn_new.queue_redraw()
		return
	new_game_pressed.emit()


## Sun, sea bands and a low-poly pinisi on the right side.
class _Art extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_circle(Vector2(w * 0.72, h * 0.52), h * 0.13, Color("f2b36b", 0.85))
		var horizon := h * 0.62
		var bands := [Color("3a3a63"), Color("2c3256"), Color("222849"), Color("1a1f3b")]
		for i in bands.size():
			var y0 := horizon + i * (h - horizon) / bands.size()
			draw_rect(Rect2(0, y0, w, (h - horizon) / bands.size() + 1), bands[i])
		for i in 9:
			var y := horizon + 12 + i * 18.0
			draw_line(Vector2(w * 0.55 + i * 9, y), Vector2(w * 0.89 - i * 9, y), Color("f2b36b", 0.18 - i * 0.018), 2.0)
		# Pinisi: hull, two masts, faceted sails.
		var base := Vector2(w * 0.72, horizon + 6)
		var hull := PackedVector2Array([base + Vector2(-150, -18), base + Vector2(140, -24), base + Vector2(110, 14), base + Vector2(-120, 14)])
		draw_colored_polygon(hull, Color("2a1a1f"))
		draw_colored_polygon(PackedVector2Array([hull[0], hull[1], base + Vector2(0, -8)]), Color("4a2e2c"))
		var m1 := base + Vector2(-40, -20)
		var m2 := base + Vector2(50, -22)
		draw_line(m1, m1 + Vector2(0, -190), Color("2a1a1f"), 4.0)
		draw_line(m2, m2 + Vector2(0, -160), Color("2a1a1f"), 4.0)
		var sail_lit := Color("efe2c8")
		var sail_shade := Color("c9b79a")
		draw_colored_polygon(PackedVector2Array([m1 + Vector2(-4, -180), m1 + Vector2(-4, -30), m1 + Vector2(-110, -30)]), sail_lit)
		draw_colored_polygon(PackedVector2Array([m1 + Vector2(-4, -180), m1 + Vector2(-110, -30), m1 + Vector2(-80, -100)]), sail_shade)
		draw_colored_polygon(PackedVector2Array([m2 + Vector2(4, -150), m2 + Vector2(4, -28), m2 + Vector2(96, -28)]), sail_shade)
		draw_colored_polygon(PackedVector2Array([m2 + Vector2(4, -150), m2 + Vector2(96, -28), m2 + Vector2(70, -90)]), sail_lit.darkened(0.05))
		draw_colored_polygon(PackedVector2Array([m2 + Vector2(4, -150), base + Vector2(170, -30), m2 + Vector2(10, -60)]), sail_lit.darkened(0.12))
		# Lantern at the bow.
		draw_circle(base + Vector2(132, -40), 6, Color("ffd27a"))
		draw_circle(base + Vector2(132, -40), 16, Color("ffd27a", 0.2))

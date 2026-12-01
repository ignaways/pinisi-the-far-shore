extends BaseButton
## Flat, rounded HUD button drawn in code: circle, diamond or pill, with a vector icon.
## Icons: sword, burst, shield, heal, harpoon, move, undo, wait, confirm.

var shape := "circle" # circle | diamond | pill
var label := ""
var icon := ""
var accent := Color("ffd27a")
var label_size := 14
var cooldown := 0 # shown as a big number over the icon when > 0
var highlight := false # gold fill, used for Confirm


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	toggled.connect(func(_on): queue_redraw())


func setup(p_shape: String, p_label: String, p_icon: String, p_size: Vector2) -> void:
	shape = p_shape
	label = p_label
	icon = p_icon
	custom_minimum_size = p_size
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var c := size * 0.5
	var down := is_pressed()
	var bg := Color(0.09, 0.08, 0.14, 0.82)
	var border := Color(1, 1, 1, 0.16)
	var fg := Color(0.96, 0.93, 0.88)
	if highlight or down:
		bg = accent if highlight else accent.darkened(0.15)
		fg = Color(0.12, 0.09, 0.14)
		border = accent.lightened(0.3)
	elif is_hovered() and not disabled:
		border = accent
	if disabled:
		bg.a *= 0.5
		fg.a = 0.3
		border.a = 0.06

	match shape:
		"circle":
			var rad := minf(size.x, size.y) * 0.5 - 2.0
			draw_circle(c, rad, bg)
			draw_arc(c, rad, 0.0, TAU, 56, border, 2.0, true)
		"diamond":
			var h := minf(size.x, size.y) * 0.5 - 2.0
			var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
			draw_colored_polygon(pts, bg)
			pts.append(pts[0])
			draw_polyline(pts, border, 2.0, true)
		_:
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.set_corner_radius_all(int(size.y * 0.5))
			sb.border_color = border
			sb.set_border_width_all(1)
			sb.anti_aliasing = true
			draw_style_box(sb, Rect2(Vector2.ZERO, size))

	var s := minf(size.x, size.y) * (0.2 if shape == "diamond" else 0.24)
	if shape == "pill":
		var base := (size.y + font.get_ascent(label_size) - font.get_descent(label_size)) * 0.5
		draw_string(font, Vector2(0, base), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, label_size, fg)
		return
	var icon_c := c + Vector2(0, -label_size * 0.45 if label != "" else 0.0)
	if cooldown > 0:
		draw_string(font, Vector2(0, icon_c.y + 12), str(cooldown), HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color(fg, 0.9))
	elif icon != "":
		_draw_icon(icon, icon_c, s, fg)
	if label != "":
		var y := icon_c.y + s + label_size * 0.95
		draw_string(font, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, label_size, fg)


func _draw_icon(kind: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.14)
	match kind:
		"sword":
			var tip := c + Vector2(s, -s) * 0.75
			var hilt := c + Vector2(-s, s) * 0.45
			draw_line(hilt, tip, col, w, true)
			var g := Vector2(1, 1).normalized() * s * 0.32
			draw_line(hilt - g, hilt + g, col, w, true)
			draw_line(hilt, c + Vector2(-s, s) * 0.75, col, w * 1.2, true)
		"burst":
			for i in 8:
				var a := i * TAU / 8.0 - PI / 2.0
				var outer := s * (0.85 if i % 2 == 0 else 0.55)
				draw_line(c + Vector2.from_angle(a) * s * 0.22, c + Vector2.from_angle(a) * outer, col, w, true)
		"shield":
			var pts := PackedVector2Array([
				c + Vector2(-0.6, -0.65) * s, c + Vector2(0.6, -0.65) * s, c + Vector2(0.55, 0.1) * s,
				c + Vector2(0, 0.75) * s, c + Vector2(-0.55, 0.1) * s])
			draw_colored_polygon(pts, Color(col, col.a * 0.25))
			pts.append(pts[0])
			draw_polyline(pts, col, w, true)
		"heal":
			draw_rect(Rect2(c.x - s * 0.17, c.y - s * 0.65, s * 0.34, s * 1.3), col)
			draw_rect(Rect2(c.x - s * 0.65, c.y - s * 0.17, s * 1.3, s * 0.34), col)
		"harpoon":
			var tip := c + Vector2(s, -s) * 0.7
			draw_line(c + Vector2(-s, s) * 0.7, tip, col, w, true)
			var back := Vector2(-1, 1).normalized()
			var side := Vector2(1, 1).normalized()
			draw_colored_polygon(PackedVector2Array([
				tip + Vector2(1, -1).normalized() * s * 0.15, tip + back * s * 0.45 + side * s * 0.25,
				tip + back * s * 0.45 - side * s * 0.25]), col)
		"move":
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var tip: Vector2 = c + d * s * 0.8
				draw_line(c + d * s * 0.15, tip, col, w, true)
				var perp := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([
					tip + d * s * 0.12, tip - d * s * 0.22 + perp * s * 0.2, tip - d * s * 0.22 - perp * s * 0.2]), col)
		"undo":
			draw_arc(c, s * 0.6, PI * 1.1, PI * 2.6, 24, col, w, true)
			var start := c + Vector2.from_angle(PI * 1.1) * s * 0.6
			draw_colored_polygon(PackedVector2Array([
				start + Vector2(-0.3, -0.05) * s, start + Vector2(0.3, -0.05) * s, start + Vector2(0, 0.35) * s]), col)
		"wait":
			var top := PackedVector2Array([c + Vector2(-0.5, -0.7) * s, c + Vector2(0.5, -0.7) * s, c])
			var bottom := PackedVector2Array([c, c + Vector2(0.5, 0.7) * s, c + Vector2(-0.5, 0.7) * s])
			draw_colored_polygon(bottom, Color(col, col.a * 0.6))
			top.append(top[0])
			bottom.append(bottom[0])
			draw_polyline(top, col, w, true)
			draw_polyline(bottom, col, w, true)
		"confirm":
			draw_polyline(PackedVector2Array([
				c + Vector2(-0.6, 0.0) * s, c + Vector2(-0.15, 0.45) * s, c + Vector2(0.65, -0.5) * s]), col, w * 1.4, true)

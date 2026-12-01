extends RefCounted
## Shared look for menus and story screens (cards, labels, pills, gradients).

const HudButton = preload("res://scripts/ui/hud_button.gd")

const ACCENT := Color("ffd27a")
const TEXT := Color(0.96, 0.93, 0.88)
const TEXT_DIM := Color(0.96, 0.93, 0.88, 0.6)


static func card_style(alpha: float = 0.82, radius: int = 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.12, alpha)
	s.border_color = Color(1, 1, 1, 0.08)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(18)
	s.anti_aliasing = true
	return s


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func pill(text: String, size: Vector2, font_size: int = 18):
	var b = HudButton.new()
	b.setup("pill", text, "", size)
	b.label_size = font_size
	return b


## Full-screen vertical gradient (hex colour strings, top to bottom).
static func gradient_rect(colors: Array) -> TextureRect:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offs.append(float(i) / float(maxi(1, colors.size() - 1)))
		cols.append(Color(colors[i]))
	g.offsets = offs
	g.colors = cols
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 256
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect

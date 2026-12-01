extends Control
## Round portrait placeholder (faceted disc + initial) until the final art.

var letter := ""
var color := Color.WHITE
var team := "player"


func set_unit(p_letter: String, p_color: Color, p_team: String = "player") -> void:
	letter = p_letter
	color = p_color
	team = p_team
	queue_redraw()


func _draw() -> void:
	if letter == "":
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	# Low-poly disc: eight wedges, lit from the upper left.
	for k in 8:
		var a0 := k * TAU / 8.0
		var a1 := (k + 1) * TAU / 8.0
		var light := cos((a0 + a1) * 0.5 + PI * 0.75) * 0.12
		var col := color.lightened(light) if light >= 0.0 else color.darkened(-light)
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r]), col)
	draw_arc(c, r - 1.0, 0.0, TAU, 48, Color("ffd27a") if team == "player" else Color("e06a6a"), 2.5, true)
	var fs := int(r * 0.9)
	draw_string(ThemeDB.fallback_font, Vector2(0, c.y + fs * 0.36), letter, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0.1, 0.08, 0.12))

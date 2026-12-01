extends Control
## Horizontal row of round tokens showing who acts next (first = active unit).

var entries: Array = [] # [{letter, color, team}]


func set_entries(list: Array) -> void:
	entries = list
	var w := 0.0
	for i in entries.size():
		w += (22.0 if i == 0 else 16.0) * 2.0 + 6.0
	custom_minimum_size = Vector2(w, 48)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var x := 0.0
	for i in entries.size():
		var e: Dictionary = entries[i]
		var r := 22.0 if i == 0 else 16.0
		var c := Vector2(x + r, 24)
		var ring := Color("ffd27a") if e["team"] == "player" else Color("e06a6a")
		draw_circle(c, r, Color(0.08, 0.07, 0.12, 0.85))
		draw_circle(c, r - 4.0, Color(e["color"]).darkened(0.1))
		draw_arc(c, r - 1.0, 0.0, TAU, 40, ring, 2.5 if i == 0 else 1.5, true)
		var fs := 18 if i == 0 else 13
		draw_string(font, Vector2(c.x - r, c.y + fs * 0.36), e["letter"], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0.1, 0.08, 0.12))
		x += r * 2.0 + 6.0

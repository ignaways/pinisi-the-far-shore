extends Control
## Slim HP bar with an optional preview of HP after an action.
## Damage preview blinks the part that may be lost; heal preview shows the gain.

var max_value := 1
var value := 1
var preview_lo := -1 # HP after the action, worst case (-1 = no preview)
var preview_hi := -1 # HP after the action, best case
var fill := Color("7fe08a")
var _t := 0.0


func set_values(p_value: int, p_max: int, p_fill: Color) -> void:
	value = p_value
	max_value = maxi(1, p_max)
	fill = p_fill
	queue_redraw()


func set_preview(lo: int, hi: int) -> void:
	preview_lo = lo
	preview_hi = hi
	set_process(lo >= 0)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _w(v: int) -> float:
	return size.x * clampf(float(v) / float(max_value), 0.0, 1.0)


func _draw() -> void:
	var h := size.y
	draw_rect(Rect2(0, 0, size.x, h), Color(0, 0, 0, 0.45))
	if preview_lo < 0:
		draw_rect(Rect2(0, 0, _w(value), h), fill)
		return
	var pulse := 0.45 + 0.35 * sin(_t * 6.0)
	if preview_hi > value:
		# Heal: current HP, then the gain in a lighter tint.
		draw_rect(Rect2(0, 0, _w(value), h), fill)
		draw_rect(Rect2(_w(value), 0, _w(preview_hi) - _w(value), h), Color(fill.lightened(0.4), pulse + 0.2))
	else:
		# Damage: what surely remains, what may remain, and what is lost.
		draw_rect(Rect2(0, 0, _w(preview_lo), h), fill)
		draw_rect(Rect2(_w(preview_lo), 0, _w(preview_hi) - _w(preview_lo), h), Color(fill, 0.55))
		draw_rect(Rect2(_w(preview_hi), 0, _w(value) - _w(preview_hi), h), Color(1, 1, 1, pulse))

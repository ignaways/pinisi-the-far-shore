extends Node2D
## Timed parry prompt: a ring shrinks toward a gold circle around the target.
## Tap when they meet. Emits `resolved` once with "perfect", "good" or "miss".

signal resolved(result: String)

const DURATION := 0.95 # seconds for the ring to shrink from START_R to 0
const START_R := 84.0
const TARGET_R := 24.0
const PERFECT_WINDOW := 0.06 # seconds either side of the hit moment
const GOOD_WINDOW := 0.15

var window_scale := 1.0
var t := 0.0
var done := false


## Seconds after the start when the ring touches the target circle.
static func hit_time() -> float:
	return DURATION * (1.0 - TARGET_R / START_R)


## Judges how far (in seconds) a tap was from the hit moment.
static func judge(offset: float, scale: float = 1.0) -> String:
	var o := absf(offset)
	if o <= PERFECT_WINDOW * scale:
		return "perfect"
	if o <= GOOD_WINDOW * scale:
		return "good"
	return "miss"


func _process(delta: float) -> void:
	if done:
		return
	t += delta
	queue_redraw()
	if t > hit_time() + GOOD_WINDOW * window_scale:
		_resolve("miss")


func _input(event: InputEvent) -> void:
	if done:
		return
	var tapped: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not tapped:
		return
	get_viewport().set_input_as_handled()
	_resolve(judge(t - hit_time(), window_scale))


func _resolve(result: String) -> void:
	done = true
	resolved.emit(result)
	queue_free()


func _draw() -> void:
	var r := maxf(0.0, START_R * (1.0 - t / DURATION))
	var gold := Color("ffd27a")
	# Target circle, a little wider on Easy.
	var band := 4.0 + 6.0 * (window_scale - 1.0)
	draw_circle(Vector2.ZERO, TARGET_R, Color(gold, 0.16))
	draw_arc(Vector2.ZERO, TARGET_R, 0.0, TAU, 40, gold, band, true)
	# Shrinking ring.
	var near := absf(t - hit_time()) <= GOOD_WINDOW * window_scale
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color.WHITE if not near else gold.lightened(0.4), 3.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(-40, -START_R * 0.55 - 6), "PARRY!", HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(1, 1, 1, 0.9))

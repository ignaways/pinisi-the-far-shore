extends Node2D
## A unit on the battle grid. Drawn with placeholder shapes until final art.

signal died(unit)

var unit_id := ""
var display_name := ""
var job_name := ""
var team := "player"
var max_hp := 1
var hp := 1
var atk := 1
var defense := 0
var mag := 0
var spd := 1
var move := 1
var range_min := 1
var range_max := 1
var skill: Dictionary = {}
var skill_cd := 0
var body_color := Color.WHITE
var cell := Vector2i.ZERO
var ct := 0
var guarding := false
var pinned_turns := 0
var is_active := false
var alive := true


func setup(data: Dictionary, unit_team: String, start_cell: Vector2i) -> void:
	unit_id = data["id"]
	display_name = data["name"]
	job_name = data["job"]
	team = unit_team
	max_hp = data["hp"]
	hp = max_hp
	atk = data["atk"]
	defense = data["defense"]
	mag = data.get("mag", 0)
	spd = data["spd"]
	move = data["move"]
	range_min = data["range"][0]
	range_max = data["range"][1]
	skill = data.get("skill", {})
	body_color = Color(data["color"])
	cell = start_cell


func get_move() -> int:
	return maxi(1, move - (2 if pinned_turns > 0 else 0))


func effective_defense() -> float:
	return defense * (2.0 if guarding else 1.0)


func has_skill() -> bool:
	return not skill.is_empty()


func start_turn() -> void:
	guarding = false
	if skill_cd > 0:
		skill_cd -= 1
	queue_redraw()


func end_turn() -> void:
	if pinned_turns > 0:
		pinned_turns -= 1
	queue_redraw()


func set_active(value: bool) -> void:
	is_active = value
	queue_redraw()


func update_depth() -> void:
	z_index = 10 + cell.x + cell.y


func apply_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	queue_redraw()
	if hp == 0 and alive:
		alive = false
		died.emit(self)


func apply_heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	queue_redraw()
	return hp - before


## Walks along `path` (Array of Vector2i). Instant when speed <= 0 (headless tests).
func move_along(path: Array, grid, speed: float) -> void:
	for c in path:
		cell = c
		update_depth()
		var target: Vector2 = grid.grid_to_world(c)
		if speed <= 0.0:
			position = target
		else:
			var tw := create_tween()
			tw.tween_property(self, "position", target, 0.12 * speed)
			await tw.finished


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Shadow / selection ring (ellipse on the tile).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 24.0, Color(0, 0, 0, 0.35))
	if is_active:
		draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 40, Color("ffd27a"), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var c := body_color
	if team == "enemy":
		c = c.darkened(0.1)
	draw_rect(Rect2(-15, -46, 30, 40), c)
	draw_circle(Vector2(0, -56), 12.0, c.lightened(0.15))
	if team == "enemy":
		draw_circle(Vector2(-4, -58), 2.5, Color(1.0, 0.35, 0.3))
		draw_circle(Vector2(4, -58), 2.5, Color(1.0, 0.35, 0.3))
	draw_string(font, Vector2(-15, -20), display_name.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 30, 20, Color(0.1, 0.08, 0.12))

	if guarding:
		draw_rect(Rect2(-19, -50, 38, 48), Color("9fd3ff"), false, 2.0)
	if pinned_turns > 0:
		draw_string(font, Vector2(-22, -88), "PINNED", HORIZONTAL_ALIGNMENT_CENTER, 44, 11, Color("ffb36b"))

	# HP bar.
	draw_rect(Rect2(-22, -80, 44, 6), Color(0, 0, 0, 0.6))
	var ratio := float(hp) / float(max_hp)
	var bar_col := Color("7fe08a") if team == "player" else Color("e06a6a")
	draw_rect(Rect2(-22, -80, 44.0 * ratio, 6), bar_col)

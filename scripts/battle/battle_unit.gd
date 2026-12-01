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
var skills: Array = [] # skill dictionaries (see GameData.SKILLS)
var skill_cds: Array = [] # turns left before each skill can be used again
var body_color := Color.WHITE
var cell := Vector2i.ZERO
var ct := 0
var guarding := false
var pinned_turns := 0
var is_active := false
var alive := true


func setup(data: Dictionary, unit_team: String, start_cell: Vector2i, skill_list: Array = []) -> void:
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
	skills = skill_list.duplicate(true)
	skill_cds = []
	for _s in skills:
		skill_cds.append(0)
	body_color = Color(data["color"])
	cell = start_cell


func get_move() -> int:
	return maxi(1, move - (2 if pinned_turns > 0 else 0))


func effective_defense() -> float:
	return defense * (2.0 if guarding else 1.0)


func has_skill() -> bool:
	return not skills.is_empty()


func skill_ready(i: int) -> bool:
	return i >= 0 and i < skills.size() and skill_cds[i] == 0


func any_skill_ready() -> bool:
	for i in skills.size():
		if skill_cds[i] == 0:
			return true
	return false


func start_turn() -> void:
	guarding = false
	for i in skill_cds.size():
		if skill_cds[i] > 0:
			skill_cds[i] -= 1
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


## Tap area of the drawn body, relative to the unit's position (tile centre).
func body_rect() -> Rect2:
	return Rect2(-18, -54, 36, 58)


func _poly(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Shadow / selection ring (ellipse on the tile).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.32))
	if is_active:
		draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color("ffd27a"), 4.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Low-poly chibi body: each shape split into a lit (left) and shaded (right) facet.
	var base := body_color
	var lit := base.lightened(0.12)
	var shade := base.darkened(0.22)
	var enemy := team == "enemy"
	var torso_top := -30.0 if enemy else -32.0
	draw_colored_polygon(_poly([Vector2(-13, -4), Vector2(0, -2), Vector2(0, torso_top - 4), Vector2(-11, torso_top)]), lit)
	draw_colored_polygon(_poly([Vector2(0, -2), Vector2(13, -4), Vector2(11, torso_top), Vector2(0, torso_top - 4)]), shade)
	# Head (faceted octagon).
	var hc := Vector2(3, torso_top - 10) if enemy else Vector2(0, torso_top - 11)
	var r := 10.0
	var pts: Array = []
	for k in 8:
		pts.append(hc + Vector2.from_angle(k * TAU / 8.0 + PI / 8.0) * r)
	draw_colored_polygon(_poly([hc, pts[1], pts[2], pts[3], pts[4], pts[5]]), base.lightened(0.2))
	draw_colored_polygon(_poly([hc, pts[5], pts[6], pts[7], pts[0], pts[1]]), base.darkened(0.08))
	if enemy:
		# Barnacle spikes on the shoulders and glowing eyes.
		draw_colored_polygon(_poly([Vector2(-13, torso_top + 2), Vector2(-19, torso_top - 6), Vector2(-8, torso_top - 1)]), shade)
		draw_colored_polygon(_poly([Vector2(13, torso_top + 2), Vector2(19, torso_top - 4), Vector2(8, torso_top - 1)]), shade.darkened(0.15))
		draw_circle(hc + Vector2(-3.5, -1), 2.2, Color(1.0, 0.45, 0.35))
		draw_circle(hc + Vector2(3.5, -1), 2.2, Color(1.0, 0.45, 0.35))
	draw_string(font, Vector2(-13, -12), display_name.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 26, 12, Color(0.08, 0.06, 0.1, 0.8))

	if guarding:
		draw_arc(Vector2(0, -24), 24.0, -PI * 0.95, -PI * 0.05, 24, Color("9fd3ff"), 3.0, true)
	if pinned_turns > 0:
		draw_string(font, Vector2(-22, -74), "PINNED", HORIZONTAL_ALIGNMENT_CENTER, 44, 11, Color("ffb36b"))

	# Slim HP bar.
	var bar_y := torso_top - 30.0
	draw_rect(Rect2(-17, bar_y, 34, 4), Color(0, 0, 0, 0.55))
	var ratio := float(hp) / float(max_hp)
	draw_rect(Rect2(-17, bar_y, 34.0 * ratio, 4), Color("7fe08a") if team == "player" else Color("e06a6a"))

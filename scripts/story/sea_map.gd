extends Control
## The Dusk Sea: a living chapter map.
## Tap an island to see its card; "Set Sail" moves the Lantern Ship there and starts
## the chapter. After the prologue, Banda, Morotai and Kei can be played in any order.

signal chapter_selected(id: String)
signal settings_pressed
signal title_pressed

const GameData = preload("res://scripts/data/game_data.gd")
const StoryData = preload("res://scripts/data/story_data.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")

const SAIL_TIME := 1.3

var gs
var time := 0.0
var selected := ""
var ship_from := Vector2.ZERO
var ship_to := Vector2.ZERO
var sail_t := 1.0 # 0..1 while sailing, 1 when anchored
var sailing_to := ""

var sea: Control
var isles: Control
var fog: Control
var toast: Label
var progress_label: Label
var plates := {} # chapter id -> PanelContainer
var card: PanelContainer
var card_portrait: Control
var card_title: Label
var card_name: Label
var card_blurb: Label
var card_reward: Label
var card_status: Label
var card_button


func _ready() -> void:
	gs = get_node_or_null("/root/GameState")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UiKit.gradient_rect(["0b1024", "1a2448", "2c3a63", "3d4a70", "6b5a72"]))
	sea = _Sea.new()
	isles = _Isles.new()
	fog = _Fog.new()
	for layer in [sea, isles, fog]:
		layer.map = self
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	resized.connect(_on_resized)
	_on_resized()
	select(_location())


func _location() -> String:
	return gs.location if gs != null else "prologue"


func _process(delta: float) -> void:
	time += delta
	if sail_t < 1.0:
		sail_t = minf(1.0, sail_t + delta / SAIL_TIME)
		if sail_t >= 1.0 and sailing_to != "":
			var id := sailing_to
			sailing_to = ""
			chapter_selected.emit(id)
	sea.queue_redraw()
	isles.queue_redraw()
	fog.queue_redraw()


# --- Geometry -------------------------------------------------------------------

func ui_scale() -> float:
	return clampf(size.y / 720.0, 0.6, 2.0)


func center_of(id: String) -> Vector2:
	for ch in GameData.CHAPTERS:
		if ch["id"] == id:
			return Vector2(ch["pos"][0], ch["pos"][1]) * size
	return size * 0.5


## Where the ship drops anchor next to an island.
func anchor_of(id: String) -> Vector2:
	return center_of(id) + Vector2(-122, 26) * ui_scale()


func ship_position() -> Vector2:
	if sail_t >= 1.0:
		return ship_to
	var t := sail_t * sail_t * (3.0 - 2.0 * sail_t)
	var mid := (ship_from + ship_to) * 0.5 + Vector2(0, -60) * ui_scale()
	return ship_from.lerp(mid, t).lerp(mid.lerp(ship_to, t), t)


func _on_resized() -> void:
	ship_to = anchor_of(_location() if sailing_to == "" else sailing_to)
	ship_from = ship_to
	for ch in GameData.CHAPTERS:
		var plate: PanelContainer = plates[ch["id"]]
		plate.reset_size()
		plate.position = center_of(ch["id"]) + Vector2(-plate.size.x * 0.5, 50 * ui_scale())


# --- State helpers ------------------------------------------------------------------

func is_done(id: String) -> bool:
	return gs != null and gs.is_done(id)


func is_reachable(id: String) -> bool:
	return gs == null or gs.is_reachable(id)


func is_open(id: String) -> bool:
	return gs == null or gs.is_open(id)


func _chapter(id: String) -> Dictionary:
	for ch in GameData.CHAPTERS:
		if ch["id"] == id:
			return ch
	return {}


# --- UI ---------------------------------------------------------------------------

func _build_ui() -> void:
	var head := VBoxContainer.new()
	head.position = Vector2(28, 20)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	head.add_child(UiKit.label("The Dusk Sea", 32))
	progress_label = UiKit.label("", 15, UiKit.TEXT_DIM)
	head.add_child(progress_label)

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

	# Name plates under the islands.
	for ch in GameData.CHAPTERS:
		var plate := PanelContainer.new()
		var st := UiKit.card_style(0.7, 12)
		st.set_content_margin_all(8)
		st.content_margin_left = 14
		st.content_margin_right = 14
		plate.add_theme_stylebox_override("panel", st)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(vb)
		var t := UiKit.label(ch["title"], 17, UiKit.TEXT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(t)
		var n := UiKit.label(ch["name"], 12, UiKit.TEXT_DIM)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(n)
		add_child(plate)
		plates[ch["id"]] = plate

	_build_crew()
	_build_card()

	toast = UiKit.label("", 17, UiKit.ACCENT)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	toast.add_theme_constant_override("outline_size", 5)
	add_child(toast)
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.offset_left = -380
	toast.offset_right = 380
	toast.offset_top = 22
	_refresh_texts()


func _build_crew() -> void:
	var crew := PanelContainer.new()
	crew.add_theme_stylebox_override("panel", UiKit.card_style(0.78, 16))
	crew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crew)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	crew.add_child(vb)
	vb.add_child(UiKit.label("Crew", 15, UiKit.TEXT_DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	for ch in GameData.CHAPTERS:
		if not ch.get("crew", false):
			continue
		var who: Dictionary = StoryData.CHARACTERS[ch["owner"]]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		var p = Portrait.new()
		p.custom_minimum_size = Vector2(46, 46)
		var at_peace := is_done(ch["id"])
		p.set_unit(who["name"].substr(0, 1), Color(who["color"]) if at_peace else Color(who["color"]).darkened(0.45))
		col.add_child(p)
		var l := UiKit.label(who["name"], 13, UiKit.TEXT if at_peace else UiKit.TEXT_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		var s := UiKit.label("At peace" if at_peace else "Troubled", 11, UiKit.ACCENT if at_peace else UiKit.TEXT_DIM)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(s)
		row.add_child(col)
	crew.anchor_top = 1.0
	crew.anchor_bottom = 1.0
	crew.offset_left = 20
	crew.offset_bottom = -20
	crew.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _build_card() -> void:
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.card_style(0.88, 20))
	add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	card.add_child(hb)
	card_portrait = Portrait.new()
	card_portrait.custom_minimum_size = Vector2(72, 72)
	card_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(card_portrait)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.custom_minimum_size = Vector2(300, 0)
	hb.add_child(vb)
	card_title = UiKit.label("", 24, UiKit.ACCENT)
	vb.add_child(card_title)
	card_name = UiKit.label("", 14, UiKit.TEXT_DIM)
	vb.add_child(card_name)
	card_blurb = UiKit.label("", 15)
	card_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_blurb.custom_minimum_size = Vector2(300, 0)
	vb.add_child(card_blurb)
	card_reward = UiKit.label("", 14, Color("9fd3ff"))
	vb.add_child(card_reward)
	card_status = UiKit.label("", 13, UiKit.TEXT_DIM)
	card_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_status.custom_minimum_size = Vector2(300, 0)
	vb.add_child(card_status)
	card_button = UiKit.pill("Set Sail", Vector2(300, 52), 19)
	card_button.pressed.connect(_on_set_sail)
	vb.add_child(card_button)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_right = -20
	card.offset_bottom = -20
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.visible = false


func _refresh_texts() -> void:
	var cleared := 0
	var total := 0
	for ch in GameData.CHAPTERS:
		if ch.get("crew", false):
			total += 1
			if is_done(ch["id"]):
				cleared += 1
	progress_label.text = "Souls at peace: %d / %d   ·   Tap an island to plot a course." % [cleared, total]


func select(id: String) -> void:
	selected = id
	var ch := _chapter(id)
	if ch.is_empty():
		card.visible = false
		return
	card_title.text = ch["title"]
	card_name.text = ch["name"]
	card_blurb.text = ch["blurb"]
	if ch.has("owner"):
		var who: Dictionary = StoryData.CHARACTERS[ch["owner"]]
		card_portrait.set_unit(who["name"].trim_prefix("The ").substr(0, 1), Color(who["color"]))
	else:
		card_portrait.set_unit("T", Color("e8b04a"))
	card_reward.visible = ch.has("teaches_tama")
	if ch.has("teaches_tama"):
		card_reward.text = "Tama learns: %s" % GameData.SKILLS[ch["teaches_tama"]]["name"]
	var done := is_done(id)
	if done:
		card_status.text = "Cleared. You can sail here again."
		card_button.label = "Replay"
	elif is_open(id):
		card_status.text = "The way is open."
		card_button.label = "Set Sail"
	elif is_reachable(id):
		card_status.text = "This part of the voyage is still being written."
		card_button.label = "Coming soon"
	else:
		var need: Array = []
		for req in ch.get("requires", []):
			if not is_done(req):
				need.append(_chapter(req)["title"])
		card_status.text = "Fog blocks the way. Clear %s first." % ", ".join(need)
		card_button.label = "Locked"
	card_button.disabled = not is_open(id)
	card_button.highlight = is_open(id) and not done
	card_button.queue_redraw()
	card.visible = true


func _on_set_sail() -> void:
	if selected == "" or not is_open(selected) or sailing_to != "":
		return
	sail_to(selected)


func sail_to(id: String) -> void:
	sailing_to = id
	ship_from = ship_position()
	ship_to = anchor_of(id)
	sail_t = 0.0 if ship_from.distance_to(ship_to) > 4.0 else 0.999
	if gs != null:
		gs.set_location(id)


func show_message(text: String) -> void:
	toast.text = text


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if sailing_to != "":
		return
	var s := ui_scale()
	for ch in GameData.CHAPTERS:
		var d: Vector2 = (event.position - center_of(ch["id"])) / (Vector2(110, 70) * s)
		if d.length() <= 1.0:
			select(ch["id"])
			return


# --- Drawing layers -------------------------------------------------------------------

static func _h(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## Sky glow, stars and drifting wave strokes.
class _Sea extends Control:
	var map

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var t: float = map.time
		# Moon glow, upper right.
		var moon := Vector2(w * 0.47, h * 0.13)
		for k in 4:
			draw_circle(moon, 56.0 - k * 12.0, Color("f2c98a", 0.04 + k * 0.04))
		draw_circle(moon, 15, Color("f6dcae", 0.8))
		# Stars.
		for i in 40:
			var p: Vector2 = Vector2(map._h(i, 1) * w, map._h(i, 2) * h * 0.22)
			var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(t * (1.0 + map._h(i, 3) * 2.0) + i))
			draw_circle(p, 1.2 + map._h(i, 4), Color(1, 1, 1, a))
		# Waves: short strokes drifting sideways, denser and brighter toward the bottom.
		var rows := 22
		for r in rows:
			var y := h * 0.2 + r * (h * 0.8 / rows)
			var depth := float(r) / rows
			var spacing := 120.0 - depth * 40.0
			var speed := (8.0 + depth * 14.0) * (1.0 if r % 2 == 0 else -1.0)
			var off := fposmod(t * speed + r * 37.0, spacing)
			var x := -spacing + off
			var col := Color(0.75, 0.85, 1.0, 0.04 + depth * 0.08)
			while x < w + spacing:
				var stroke := 18.0 + depth * 22.0
				var bob := sin(t * 1.5 + x * 0.02 + r) * 2.0
				draw_line(Vector2(x, y + bob), Vector2(x + stroke, y + bob - 2.0), col, 1.5 + depth, true)
				x += spacing


## Routes, islands, markers and the ship.
class _Isles extends Control:
	var map

	func _draw() -> void:
		var s: float = map.ui_scale()
		var t: float = map.time
		# Routes from every required chapter to the chapter that needs it.
		for ch in GameData.CHAPTERS:
			for req in ch.get("requires", []):
				var a: Vector2 = map.center_of(req)
				var b: Vector2 = map.center_of(ch["id"])
				var col := Color(1, 1, 1, 0.16)
				if map.is_done(ch["id"]):
					col = Color("ffd27a", 0.8)
				elif map.is_reachable(ch["id"]):
					col = Color("ffd27a", 0.45)
				_dashed_curve(a, b, col, 3.0 * s, t)
		var i := 0
		for ch in GameData.CHAPTERS:
			_island(i, ch, s, t)
			i += 1
		_ship(map.ship_position(), s, t)

	func _dashed_curve(a: Vector2, b: Vector2, col: Color, width: float, t: float) -> void:
		var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * 30.0
		var n := 40
		var flow := int(fposmod(t * 2.0, 2.0))
		for k in n:
			if (k + flow) % 2 == 1:
				continue
			var u0 := float(k) / n
			var u1 := float(k + 1) / n
			draw_line(_bez(a, mid, b, u0), _bez(a, mid, b, u1), col, width, true)

	func _bez(a: Vector2, m: Vector2, b: Vector2, u: float) -> Vector2:
		return a.lerp(m, u).lerp(m.lerp(b, u), u)

	func _island(i: int, ch: Dictionary, s: float, t: float) -> void:
		var id: String = ch["id"]
		var c: Vector2 = map.center_of(id)
		var theme: String = ch["theme"]
		var lit: bool = map.is_reachable(id) or map.is_done(id)
		var dim := 1.0 if lit else 0.55
		if map.selected == id:
			var pulse := 0.5 + 0.5 * sin(t * 3.0)
			draw_set_transform(c + Vector2(0, 10 * s), 0.0, Vector2(1.0, 0.42))
			draw_arc(Vector2.ZERO, 118.0 * s, 0.0, TAU, 64, Color("ffd27a", 0.35 + 0.35 * pulse), 4.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if theme == "ship":
			# Open water: a lantern buoy marks where the voyage began.
			var bob := sin(t * 2.0) * 3.0
			draw_line(c + Vector2(0, 10 + bob), c + Vector2(0, -22 * s + bob), Color("3a2a2a"), 4.0)
			draw_circle(c + Vector2(0, -26 * s + bob), 7 * s, Color("ffd27a"))
			draw_circle(c + Vector2(0, -26 * s + bob), 20 * s, Color("ffd27a", 0.18))
			var ring := fposmod(t * 20.0, 30.0)
			draw_set_transform(c + Vector2(0, 12), 0.0, Vector2(1.0, 0.35))
			draw_arc(Vector2.ZERO, 30.0 * s + ring, 0.0, TAU, 32, Color(1, 1, 1, 0.25 - ring / 150.0), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var palette := {
			"spice": [Color("5f7a45"), Color("c9a86a")],
			"fort": [Color("6a6e78"), Color("9a9a90")],
			"shallows": [Color("c9b48a"), Color("e6d6a8")],
			"harbor": [Color("7a6a5a"), Color("b8a58a")],
			"dark": [Color("3a3340"), Color("5a4a55")],
		}
		var base: Color = palette[theme][0]
		var sand: Color = palette[theme][1]
		var rx := 92.0 * s
		var ry := 40.0 * s
		var pts := PackedVector2Array()
		for k in 9:
			var ang: float = k * TAU / 9.0 + map._h(i, k) * 0.35
			var r: float = 0.8 + 0.3 * map._h(i, k + 10)
			pts.append(c + Vector2(cos(ang) * rx * r, sin(ang) * ry * r + 8 * s))
		# Shallow-water halo, then the beach, then a faceted hill rising to a peak.
		var halo := PackedVector2Array()
		for p in pts:
			halo.append(c + (p - c) * 1.28 + Vector2(0, 6 * s))
		var halo_col := Color("4fb3b8", 0.35) if theme == "shallows" else Color("7fb0c8", 0.14)
		draw_colored_polygon(halo, Color(halo_col, halo_col.a * dim))
		draw_colored_polygon(pts, Color(sand.darkened(0.1), dim))
		var peak: Vector2 = c + Vector2((map._h(i, 40) - 0.5) * 30.0 * s, -26.0 * s)
		for k in 9:
			var p0 := c + (pts[k] - c) * 0.78
			var p1 := c + (pts[(k + 1) % 9] - c) * 0.78
			var m := (p0 + p1) * 0.5 - c
			var face := cos(atan2(m.y, m.x) + PI * 0.75)
			var col := base.lightened(face * 0.16) if face >= 0.0 else base.darkened(-face * 0.22)
			draw_colored_polygon(PackedVector2Array([peak, p0, p1]), Color(col, dim))
		_details(theme, c, s, t, dim, i)
		if map.is_done(id):
			# A lit lantern on cleared islands.
			var lp := peak + Vector2(0, -8 * s)
			draw_circle(lp, 14 * s, Color("ffd27a", 0.22))
			draw_circle(lp, 5 * s, Color("ffd27a"))

	func _details(theme: String, c: Vector2, s: float, t: float, dim: float, i: int) -> void:
		match theme:
			"spice":
				for k in 4:
					var p: Vector2 = c + Vector2(-50 + k * 30 + map._h(i, 50 + k) * 10, -4 + (k % 2) * 10) * s
					draw_colored_polygon(PackedVector2Array([p + Vector2(0, -26) * s, p + Vector2(10, 0) * s, p + Vector2(-10, 0) * s]), Color("2f4a2a", dim))
					draw_circle(p + Vector2(4, -10) * s, 2.5 * s, Color("e0893a", dim))
			"fort":
				var b := c + Vector2(-26, -8) * s
				for k in 3:
					var x := b.x + k * 20 * s
					var hgt := (34.0 if k == 1 else 24.0) * s
					draw_colored_polygon(PackedVector2Array([Vector2(x, b.y), Vector2(x + 14 * s, b.y), Vector2(x + 14 * s, b.y - hgt), Vector2(x, b.y - hgt)]), Color("4a4e58", dim))
					draw_colored_polygon(PackedVector2Array([Vector2(x + 14 * s, b.y), Vector2(x + 18 * s, b.y - 3 * s), Vector2(x + 18 * s, b.y - hgt - 3 * s), Vector2(x + 14 * s, b.y - hgt)]), Color("33363e", dim))
				# Endless rain.
				for k in 14:
					var rx: float = c.x - 70 * s + map._h(i, 60 + k) * 140 * s
					var ry := c.y - 70 * s + fposmod(t * 160.0 + k * 23.0, 90.0) * s
					draw_line(Vector2(rx, ry), Vector2(rx - 4 * s, ry + 12 * s), Color(0.8, 0.85, 1.0, 0.35 * dim), 1.2)
			"shallows":
				for k in 3:
					var p := c + Vector2(-36 + k * 30, 4) * s
					draw_rect(Rect2(p - Vector2(8, 6) * s, Vector2(16, 10) * s), Color("8a6a4a", dim * 0.7))
					draw_colored_polygon(PackedVector2Array([p + Vector2(-11, -6) * s, p + Vector2(11, -6) * s, p + Vector2(0, -16) * s]), Color("6a4a3a", dim * 0.7))
				var sh := 0.5 + 0.5 * sin(t * 2.0)
				draw_line(c + Vector2(-80, 30) * s, c + Vector2(-50, 28) * s, Color(1, 1, 1, 0.3 * sh * dim), 2.0)
			"harbor":
				draw_line(c + Vector2(40, 10) * s, c + Vector2(110, 34) * s, Color("5a4636", dim), 5.0 * s)
				var lh := c + Vector2(-30, -6) * s
				draw_colored_polygon(PackedVector2Array([lh + Vector2(-7, 0) * s, lh + Vector2(7, 0) * s, lh + Vector2(4, -40) * s, lh + Vector2(-4, -40) * s]), Color("d8d0c0", dim))
				draw_circle(lh + Vector2(0, -44) * s, 6 * s, Color("ffd27a", dim))
				draw_circle(lh + Vector2(0, -44) * s, 18 * s, Color("ffd27a", 0.15 * dim))
			"dark":
				for k in 3:
					var p := c + Vector2(-34 + k * 30, -2) * s
					var hgt: float = (46.0 + map._h(i, 70 + k) * 20.0) * s
					draw_colored_polygon(PackedVector2Array([p + Vector2(-16, 0) * s, p + Vector2(16, 0) * s, p + Vector2(2 * s, -hgt)]), Color("231e28", dim))
				var g := 0.5 + 0.5 * sin(t * 1.3)
				draw_circle(c + Vector2(0, -18) * s, 26 * s, Color("c0392b", 0.12 + 0.1 * g))

	func _ship(p: Vector2, s: float, t: float) -> void:
		var bob := sin(t * 2.2) * 2.5 * s
		var tilt := sin(t * 1.7) * 0.04
		# Wake.
		draw_set_transform(p + Vector2(0, bob + 14 * s), 0.0, Vector2(s, s * 0.35))
		draw_arc(Vector2.ZERO, 34, 0.0, TAU, 32, Color(1, 1, 1, 0.18), 2.0, true)
		draw_set_transform(p + Vector2(0, bob), tilt, Vector2(s, s))
		draw_colored_polygon(PackedVector2Array([Vector2(-34, -4), Vector2(32, -6), Vector2(24, 8), Vector2(-26, 8)]), Color("2a1a1f"))
		draw_colored_polygon(PackedVector2Array([Vector2(-34, -4), Vector2(32, -6), Vector2(0, -1)]), Color("4a2e2c"))
		draw_line(Vector2(-8, -4), Vector2(-8, -48), Color("2a1a1f"), 2.0)
		draw_line(Vector2(12, -5), Vector2(12, -40), Color("2a1a1f"), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -46), Vector2(-9, -8), Vector2(-32, -8)]), Color("efe2c8"))
		draw_colored_polygon(PackedVector2Array([Vector2(13, -38), Vector2(13, -8), Vector2(32, -8)]), Color("c9b79a"))
		draw_circle(Vector2(30, -12), 3.0, Color("ffd27a"))
		draw_circle(Vector2(30, -12), 9.0, Color("ffd27a", 0.25))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Soft fog drifting over the sea, thickest around islands that are still locked.
class _Fog extends Control:
	var map

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var t: float = map.time
		var s: float = map.ui_scale()
		for i in 6:
			var y: float = h * (0.25 + map._h(i, 80) * 0.6)
			var x: float = fposmod(map._h(i, 81) * w + t * (6.0 + i * 2.0), w + 400.0) - 200.0
			draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0, 0.25))
			draw_circle(Vector2.ZERO, 160.0 * s, Color(0.8, 0.82, 0.95, 0.035))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for ch in GameData.CHAPTERS:
			if map.is_reachable(ch["id"]) or map.is_done(ch["id"]):
				continue
			var c: Vector2 = map.center_of(ch["id"])
			for k in 4:
				var drift := sin(t * 0.5 + k) * 12.0 * s
				draw_set_transform(c + Vector2(-60 + k * 40 + drift, -6 + (k % 2) * 14) * s, 0.0, Vector2(1.0, 0.45))
				draw_circle(Vector2.ZERO, 64.0 * s, Color(0.75, 0.78, 0.9, 0.16))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

extends CanvasLayer
## Battle HUD (modern, minimal): unit cards, turn strip, round action buttons,
## forecast and result screen. Emits signals only; game logic stays in battle.gd.
##
## Layout (landscape):
##   top-left   : Speed / Auto / Retry pills, turn order strip, battle log
##   bottom-left: target card (HP bar with damage/heal preview + forecast)
##   top-right  : active unit card
##   right      : Standby and Move/Undo diamonds
##   bottom-right: Skill and Attack circles; skill list / Confirm above them

signal move_pressed
signal attack_pressed
signal skill_chosen(index: int)
signal wait_pressed
signal confirm_pressed
signal auto_toggled(on: bool)
signal speed_toggled(on: bool)
signal restart_pressed
signal retry_pressed
signal continue_pressed

const HudButton = preload("res://scripts/ui/hud_button.gd")
const HpBar = preload("res://scripts/ui/hp_bar.gd")
const TurnStrip = preload("res://scripts/ui/turn_strip.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")

const ACCENT := Color("ffd27a")
const TEXT := Color(0.96, 0.93, 0.88)
const TEXT_DIM := Color(0.96, 0.93, 0.88, 0.6)
const PLAYER_HP := Color("7fe08a")
const ENEMY_HP := Color("e06a6a")
## Screen space the board should keep free (used by battle.gd to centre the board).
const BOARD_TOP_RESERVE := 70.0
const BOARD_BOTTOM_RESERVE := 40.0

var root: Control
var turn_strip
var log_label: Label
var active_card: PanelContainer
var active_portrait
var active_name: Label
var active_job: Label
var active_hp
var active_hp_text: Label
var active_stats: Label
var target_card: PanelContainer
var target_name: Label
var target_tag: Label
var target_hp
var target_hp_text: Label
var target_stats: Label
var forecast_label: Label
var btn_move
var btn_attack
var btn_skill
var btn_wait
var btn_confirm
var btn_auto
var btn_speed
var btn_restart
var result_overlay: ColorRect
var result_title: Label
var result_subtitle: Label
var btn_retry
var btn_continue
var _forecast_visible := false
var skill_picker: VBoxContainer
var _skills: Array = []


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


# --- Building blocks ----------------------------------------------------------

func _card_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.12, 0.78)
	s.border_color = Color(1, 1, 1, 0.08)
	s.set_border_width_all(1)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(14)
	s.anti_aliasing = true
	return s


func _label(size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(shape: String, text: String, icon: String, size: Vector2):
	var b = HudButton.new()
	b.setup(shape, text, icon, size)
	return b


func _hp_bar(width: float):
	var bar = HpBar.new()
	bar.custom_minimum_size = Vector2(width, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


func _build() -> void:
	# Top-left: pills, turn strip, log.
	var tl := VBoxContainer.new()
	tl.add_theme_constant_override("separation", 10)
	tl.position = Vector2(16, 14)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tl)
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(pills)
	btn_speed = _button("pill", "Speed x1", "", Vector2(104, 40))
	btn_speed.toggle_mode = true
	btn_speed.toggled.connect(_on_speed_toggled)
	btn_auto = _button("pill", "Auto", "", Vector2(80, 40))
	btn_auto.toggle_mode = true
	btn_auto.toggled.connect(func(on): auto_toggled.emit(on))
	btn_restart = _button("pill", "Retry", "", Vector2(80, 40))
	btn_restart.pressed.connect(func(): restart_pressed.emit())
	for b in [btn_speed, btn_auto, btn_restart]:
		b.label_size = 16
		pills.add_child(b)
	turn_strip = TurnStrip.new()
	turn_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(turn_strip)
	log_label = _label(14, TEXT_DIM)
	log_label.custom_minimum_size = Vector2(360, 0)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_child(log_label)

	# Top-right: active unit card.
	active_card = PanelContainer.new()
	active_card.add_theme_stylebox_override("panel", _card_style())
	active_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(active_card)
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 12)
	active_card.add_child(ah)
	active_portrait = Portrait.new()
	active_portrait.custom_minimum_size = Vector2(56, 56)
	ah.add_child(active_portrait)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 3)
	ah.add_child(av)
	var name_row := HBoxContainer.new()
	av.add_child(name_row)
	active_name = _label(20)
	name_row.add_child(active_name)
	active_job = _label(13, TEXT_DIM)
	active_job.size_flags_vertical = Control.SIZE_SHRINK_END
	name_row.add_child(active_job)
	active_hp = _hp_bar(190)
	av.add_child(active_hp)
	active_hp_text = _label(13, TEXT_DIM)
	av.add_child(active_hp_text)
	active_stats = _label(12, TEXT_DIM)
	av.add_child(active_stats)
	active_card.anchor_left = 1.0
	active_card.anchor_right = 1.0
	active_card.offset_top = 14
	active_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	# Top-centre: target card.
	target_card = PanelContainer.new()
	target_card.add_theme_stylebox_override("panel", _card_style())
	target_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(target_card)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 5)
	target_card.add_child(tv)
	var trow := HBoxContainer.new()
	tv.add_child(trow)
	target_name = _label(18)
	target_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(target_name)
	target_tag = _label(12, TEXT_DIM)
	trow.add_child(target_tag)
	target_hp = _hp_bar(320)
	tv.add_child(target_hp)
	target_hp_text = _label(13, TEXT_DIM)
	tv.add_child(target_hp_text)
	target_stats = _label(12, TEXT_DIM)
	tv.add_child(target_stats)
	forecast_label = _label(15, ACCENT)
	tv.add_child(forecast_label)
	target_card.anchor_top = 1.0
	target_card.anchor_bottom = 1.0
	target_card.offset_left = 16
	target_card.offset_bottom = -16
	target_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	target_card.visible = false

	# Right: Wait + Move diamonds.
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rv)
	btn_wait = _button("diamond", "Standby", "wait", Vector2(96, 96))
	btn_move = _button("diamond", "Move", "move", Vector2(96, 96))
	btn_wait.pressed.connect(func(): wait_pressed.emit())
	btn_move.pressed.connect(func(): move_pressed.emit())
	rv.add_child(btn_wait)
	rv.add_child(btn_move)
	rv.anchor_left = 1.0
	rv.anchor_right = 1.0
	rv.anchor_top = 0.5
	rv.anchor_bottom = 0.5
	rv.offset_left = -112
	rv.offset_top = -232

	# Bottom-right: Skill + Attack circles, Confirm above.
	var br := VBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_END
	br.add_theme_constant_override("separation", 10)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(br)
	btn_confirm = _button("pill", "Confirm", "", Vector2(232, 52))
	btn_confirm.highlight = true
	btn_confirm.label_size = 20
	btn_confirm.pressed.connect(func(): confirm_pressed.emit())
	btn_confirm.visible = false
	br.add_child(btn_confirm)
	skill_picker = VBoxContainer.new()
	skill_picker.add_theme_constant_override("separation", 8)
	skill_picker.alignment = BoxContainer.ALIGNMENT_END
	skill_picker.visible = false
	br.add_child(skill_picker)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 12)
	acts.alignment = BoxContainer.ALIGNMENT_END
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br.add_child(acts)
	btn_skill = _button("circle", "Skill", "burst", Vector2(100, 100))
	btn_attack = _button("circle", "Attack", "sword", Vector2(120, 120))
	btn_skill.pressed.connect(_on_skill_button)
	btn_attack.pressed.connect(func(): attack_pressed.emit())
	acts.add_child(btn_skill)
	acts.add_child(btn_attack)
	br.anchor_left = 1.0
	br.anchor_right = 1.0
	br.anchor_top = 1.0
	br.anchor_bottom = 1.0
	br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br.offset_right = -16
	br.offset_bottom = -16

	_build_result()


func _build_result() -> void:
	result_overlay = ColorRect.new()
	result_overlay.color = Color(0.03, 0.02, 0.06, 0.7)
	root.add_child(result_overlay)
	result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	result_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 18)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(rv)
	result_title = _label(72, ACCENT)
	result_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	result_title.add_theme_constant_override("outline_size", 8)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(result_title)
	result_subtitle = _label(19, TEXT_DIM)
	result_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(result_subtitle)
	var rb := HBoxContainer.new()
	rb.alignment = BoxContainer.ALIGNMENT_CENTER
	rb.add_theme_constant_override("separation", 14)
	rv.add_child(rb)
	btn_retry = _button("pill", "Retry", "", Vector2(180, 56))
	btn_retry.label_size = 20
	btn_retry.pressed.connect(func(): retry_pressed.emit())
	btn_continue = _button("pill", "Continue", "", Vector2(240, 56))
	btn_continue.label_size = 20
	btn_continue.highlight = true
	btn_continue.pressed.connect(func(): continue_pressed.emit())
	rb.add_child(btn_retry)
	rb.add_child(btn_continue)
	result_overlay.visible = false


## One skill: use it. Several: open the list above the button.
func _on_skill_button() -> void:
	if _skills.size() == 1:
		skill_chosen.emit(0)
		return
	if skill_picker.visible:
		skill_picker.visible = false
		return
	for c in skill_picker.get_children():
		c.queue_free()
	for i in _skills.size():
		var sk: Dictionary = _skills[i]
		var text: String = sk["name"] if sk["cd"] == 0 else "%s  (%d)" % [sk["name"], sk["cd"]]
		var b = _button("pill", text, "", Vector2(232, 46))
		b.label_size = 17
		b.disabled = not sk["enabled"]
		var idx := i
		b.pressed.connect(func(): skill_picker.visible = false; skill_chosen.emit(idx))
		skill_picker.add_child(b)
	skill_picker.visible = true
	btn_confirm.visible = false


func is_skill_picker_open() -> bool:
	return skill_picker.visible


func _on_speed_toggled(on: bool) -> void:
	btn_speed.label = "Speed x2" if on else "Speed x1"
	btn_speed.queue_redraw()
	speed_toggled.emit(on)


## Keeps UI clear of notches / rounded corners on phones.
func _apply_safe_area() -> void:
	if root == null:
		return
	var left := 0.0
	var right := 0.0
	var top := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		var vp := root.get_viewport_rect().size
		if win.x > 0 and win.y > 0:
			var sx := vp.x / win.x
			var sy := vp.y / win.y
			left = safe.position.x * sx
			right = (win.x - safe.end.x) * sx
			top = safe.position.y * sy
	root.offset_left = left
	root.offset_right = -right
	root.offset_top = top
	active_card.offset_right = -16


# --- Updates from battle.gd -------------------------------------------------

## d keys: name, job, hp, max_hp, team, color, letter, stats, status
func set_active_card(d: Dictionary) -> void:
	active_name.text = d["name"] + "  "
	active_job.text = d["job"]
	active_hp.set_values(d["hp"], d["max_hp"], PLAYER_HP if d["team"] == "player" else ENEMY_HP)
	active_hp_text.text = "HP %d / %d%s" % [d["hp"], d["max_hp"], ("   " + d["status"]) if d["status"] != "" else ""]
	active_stats.text = d["stats"]
	active_portrait.set_unit(d["letter"], Color(d["color"]), d["team"])


## Shows another unit (inspected or targeted). Empty dictionary hides the card.
func set_target_card(d: Dictionary) -> void:
	if d.is_empty():
		target_card.visible = false
		return
	target_name.text = d["name"]
	target_tag.text = d["job"]
	target_hp.set_values(d["hp"], d["max_hp"], PLAYER_HP if d["team"] == "player" else ENEMY_HP)
	target_hp.set_preview(-1, -1)
	target_hp_text.text = "HP %d / %d%s" % [d["hp"], d["max_hp"], ("   " + d["status"]) if d["status"] != "" else ""]
	target_stats.text = d["stats"]
	target_stats.visible = true
	forecast_label.visible = false
	target_card.visible = true


## lines: forecast text lines; hp_after: x = worst case, y = best case HP after.
func show_forecast(lines: Array, hp_after: Vector2i) -> void:
	forecast_label.text = "\n".join(lines)
	forecast_label.visible = true
	target_stats.visible = false
	target_hp.set_preview(hp_after.x, hp_after.y)
	target_card.visible = true
	btn_confirm.visible = true
	_forecast_visible = true


func hide_forecast() -> void:
	forecast_label.visible = false
	target_stats.visible = true
	target_hp.set_preview(-1, -1)
	btn_confirm.visible = false
	_forecast_visible = false


func is_forecast_visible() -> bool:
	return _forecast_visible


## entries: [{letter, color, team}], first = active unit.
func set_order(entries: Array) -> void:
	turn_strip.set_entries(entries)


func set_log(lines: Array) -> void:
	log_label.text = "\n".join(lines)


func show_result(title: String, subtitle: String, can_continue: bool, continue_text: String) -> void:
	result_title.text = title
	result_subtitle.text = subtitle
	btn_continue.visible = can_continue
	btn_continue.label = continue_text
	btn_continue.queue_redraw()
	result_overlay.visible = true


func hide_result() -> void:
	result_overlay.visible = false


## cfg keys: player_turn, can_move, move_is_undo, can_act, can_restart,
##           skills: [{label, name, icon, cd, enabled}]
func update_buttons(cfg: Dictionary) -> void:
	var player_turn: bool = cfg.get("player_turn", false)
	var undo: bool = cfg.get("move_is_undo", false)
	btn_move.label = "Undo" if undo else "Move"
	btn_move.icon = "undo" if undo else "move"
	btn_move.disabled = not player_turn or not cfg.get("can_move", false)
	btn_attack.disabled = not player_turn or not cfg.get("can_act", false)
	_skills = cfg.get("skills", [])
	var any_enabled := false
	for sk in _skills:
		any_enabled = any_enabled or sk["enabled"]
	if _skills.size() == 1:
		btn_skill.label = _skills[0]["label"]
		btn_skill.icon = _skills[0]["icon"]
		btn_skill.cooldown = _skills[0]["cd"]
	else:
		btn_skill.label = "Skills"
		btn_skill.icon = "burst"
		btn_skill.cooldown = 0
	btn_skill.disabled = not player_turn or not any_enabled
	if not player_turn or not any_enabled:
		skill_picker.visible = false
	btn_wait.disabled = not player_turn
	btn_restart.disabled = not cfg.get("can_restart", true)
	for b in [btn_move, btn_attack, btn_skill, btn_wait, btn_restart]:
		b.queue_redraw()

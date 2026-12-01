extends CanvasLayer
## Battle HUD: action buttons, unit info, turn order, log, forecast and result screen.
## Emits signals only; all game logic stays in battle.gd.

signal move_pressed
signal attack_pressed
signal skill_pressed
signal wait_pressed
signal confirm_pressed
signal auto_toggled(on: bool)
signal speed_toggled(on: bool)
signal restart_pressed
signal retry_pressed
signal continue_pressed

const BOTTOM_BAR_H := 118.0
const ACCENT := Color("ffd27a")

var root: Control
var info_label: Label
var order_label: Label
var log_label: Label
var forecast_panel: PanelContainer
var forecast_label: Label
var result_overlay: ColorRect
var result_title: Label
var result_subtitle: Label
var btn_move: Button
var btn_attack: Button
var btn_skill: Button
var btn_wait: Button
var btn_confirm: Button
var btn_auto: Button
var btn_speed: Button
var btn_restart: Button
var btn_retry: Button
var btn_continue: Button


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _panel_style(alpha: float = 0.85) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.07, 0.05, 0.11, alpha)
	s.set_content_margin_all(12)
	s.set_corner_radius_all(6)
	return s


func _make_button(text: String, size: Vector2, font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	return b


func _build() -> void:
	# Bottom bar: unit info + action buttons.
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -BOTTOM_BAR_H
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	bottom.add_child(hb)
	info_label = Label.new()
	info_label.custom_minimum_size = Vector2(440, 0)
	info_label.add_theme_font_size_override("font_size", 17)
	hb.add_child(info_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(spacer)
	btn_move = _make_button("Move", Vector2(150, 84))
	btn_attack = _make_button("Attack", Vector2(150, 84))
	btn_skill = _make_button("Skill", Vector2(150, 84))
	btn_wait = _make_button("Wait", Vector2(150, 84))
	btn_move.pressed.connect(func(): move_pressed.emit())
	btn_attack.pressed.connect(func(): attack_pressed.emit())
	btn_skill.pressed.connect(func(): skill_pressed.emit())
	btn_wait.pressed.connect(func(): wait_pressed.emit())
	for b in [btn_move, btn_attack, btn_skill, btn_wait]:
		hb.add_child(b)

	# Forecast (above the bottom bar, right side).
	forecast_panel = PanelContainer.new()
	forecast_panel.add_theme_stylebox_override("panel", _panel_style(0.92))
	root.add_child(forecast_panel)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	forecast_panel.add_child(fv)
	forecast_label = Label.new()
	forecast_label.add_theme_font_size_override("font_size", 18)
	fv.add_child(forecast_label)
	btn_confirm = _make_button("Confirm", Vector2(260, 64))
	btn_confirm.add_theme_color_override("font_color", ACCENT)
	btn_confirm.pressed.connect(func(): confirm_pressed.emit())
	fv.add_child(btn_confirm)
	forecast_panel.visible = false

	# Turn order (top left).
	var order_panel := PanelContainer.new()
	order_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(order_panel)
	order_panel.position = Vector2(12, 12)
	order_label = Label.new()
	order_label.add_theme_font_size_override("font_size", 16)
	order_panel.add_child(order_label)

	# Speed + Auto + Restart (top right).
	var top_right := HBoxContainer.new()
	top_right.add_theme_constant_override("separation", 8)
	root.add_child(top_right)
	btn_speed = _make_button("Speed x1", Vector2(130, 56), 20)
	btn_speed.toggle_mode = true
	btn_speed.toggled.connect(_on_speed_toggled)
	btn_auto = _make_button("Auto", Vector2(100, 56), 20)
	btn_auto.toggle_mode = true
	btn_auto.toggled.connect(func(on): auto_toggled.emit(on))
	btn_restart = _make_button("Restart", Vector2(120, 56), 20)
	btn_restart.pressed.connect(func(): restart_pressed.emit())
	for b in [btn_speed, btn_auto, btn_restart]:
		top_right.add_child(b)
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)

	# Battle log (top centre).
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 15)
	log_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(log_label)
	log_label.anchor_left = 0.5
	log_label.anchor_right = 0.5
	log_label.offset_left = -300
	log_label.offset_right = 300
	log_label.offset_top = 10

	# Result screen.
	result_overlay = ColorRect.new()
	result_overlay.color = Color(0.03, 0.02, 0.06, 0.72)
	root.add_child(result_overlay)
	result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	result_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 18)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(rv)
	result_title = Label.new()
	result_title.add_theme_font_size_override("font_size", 72)
	result_title.add_theme_color_override("font_color", ACCENT)
	result_title.add_theme_color_override("font_outline_color", Color.BLACK)
	result_title.add_theme_constant_override("outline_size", 10)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(result_title)
	result_subtitle = Label.new()
	result_subtitle.add_theme_font_size_override("font_size", 20)
	result_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(result_subtitle)
	var rb := HBoxContainer.new()
	rb.alignment = BoxContainer.ALIGNMENT_CENTER
	rb.add_theme_constant_override("separation", 16)
	rv.add_child(rb)
	btn_retry = _make_button("Retry", Vector2(200, 72))
	btn_retry.pressed.connect(func(): retry_pressed.emit())
	btn_continue = _make_button("Continue", Vector2(260, 72))
	btn_continue.pressed.connect(func(): continue_pressed.emit())
	rb.add_child(btn_retry)
	rb.add_child(btn_continue)
	result_overlay.visible = false


func _on_speed_toggled(on: bool) -> void:
	btn_speed.text = "Speed x2" if on else "Speed x1"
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
	# Forecast sits just above the bottom bar on the right.
	forecast_panel.anchor_left = 1.0
	forecast_panel.anchor_right = 1.0
	forecast_panel.anchor_top = 1.0
	forecast_panel.anchor_bottom = 1.0
	forecast_panel.offset_right = -12
	forecast_panel.offset_bottom = -BOTTOM_BAR_H - 10
	forecast_panel.offset_left = -300
	forecast_panel.offset_top = -BOTTOM_BAR_H - 170
	forecast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	forecast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN


# --- Updates from battle.gd -------------------------------------------------

func set_info(text: String) -> void:
	info_label.text = text


func set_order(lines: Array) -> void:
	order_label.text = "\n".join(lines)


func set_log(lines: Array) -> void:
	log_label.text = "\n".join(lines)


func show_forecast(text: String) -> void:
	forecast_label.text = text
	forecast_panel.visible = true


func hide_forecast() -> void:
	forecast_panel.visible = false


func show_result(title: String, subtitle: String, can_continue: bool, continue_text: String) -> void:
	result_title.text = title
	result_subtitle.text = subtitle
	btn_continue.visible = can_continue
	btn_continue.text = continue_text
	result_overlay.visible = true


func hide_result() -> void:
	result_overlay.visible = false


## cfg keys: player_turn, can_move, move_is_undo, can_act, skill_text, skill_enabled, can_restart
func update_buttons(cfg: Dictionary) -> void:
	var player_turn: bool = cfg.get("player_turn", false)
	btn_move.text = "Undo" if cfg.get("move_is_undo", false) else "Move"
	btn_move.disabled = not player_turn or not cfg.get("can_move", false)
	btn_attack.disabled = not player_turn or not cfg.get("can_act", false)
	btn_skill.text = cfg.get("skill_text", "Skill")
	btn_skill.disabled = not player_turn or not cfg.get("skill_enabled", false)
	btn_wait.disabled = not player_turn
	btn_restart.disabled = not cfg.get("can_restart", true)

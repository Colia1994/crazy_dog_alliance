extends Control

const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# LevelUpUI - 升级选择界面
# 暗色遮罩 + 黄色"升级!"标题 + 4个卡片横排 + 稀有度边框 + 动画

signal upgrade_chosen(index: int)

# 调色板
const COLOR_BG_OVERLAY := Color(0.0, 0.0, 0.0, 0.75)
const COLOR_PANEL := Color(0.11, 0.11, 0.18, 1.0)
const COLOR_PANEL_HOVER := Color(0.15, 0.15, 0.24, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_TITLE := Color(0.95, 0.85, 0.15, 1.0)
const COLOR_BTN := Color(0.12, 0.12, 0.19, 1.0)
const COLOR_GREEN_STAT := Color(0.4, 0.95, 0.5, 1.0)
const COLOR_TEXT_DIM := Color(0.6, 0.58, 0.65, 1.0)

const TIER_COLORS: Dictionary = {
	0: Color(0.67, 0.67, 0.67, 1.0),
	1: Color(0.20, 0.60, 0.86, 1.0),
	2: Color(0.61, 0.35, 0.71, 1.0),
	3: Color(0.91, 0.30, 0.24, 1.0),
}

var _option_panels: Array[Panel] = []
var _option_buttons: Array[Button] = []
var _level_label: Label = null
var _bg: ColorRect = null


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


# ---------- 数据接口 ----------

func show_options(level: int, options: Array) -> void:
	if _level_label != null:
		_level_label.text = "升级!  Lv. %d" % level
	for i in range(_option_buttons.size()):
		var btn: Button = _option_buttons[i]
		var panel: Panel = _option_panels[i]
		if i < options.size() and options[i] != null:
			var u: UpgradeData = options[i]
			var color: Color = TIER_COLORS.get(int(u.tier), TIER_COLORS[0])
			btn.text = "%s\n\n[T%d]" % [u.display_name, int(u.tier) + 1]
			btn.disabled = false
			_paint_card(panel, color)
			_paint_button(btn, color)
		else:
			btn.text = "—"
			btn.disabled = true
			_paint_card(panel, TIER_COLORS[0])
			_paint_button(btn, TIER_COLORS[0])
	visible = true
	await get_tree().process_frame
	_play_entrance()


func _play_entrance() -> void:
	if _bg != null:
		UIEffects.fade_in(_bg, 0.2)
	# 标题缩放弹跳 + 金色脉冲
	if _level_label != null:
		UIEffects.scale_bounce(_level_label, 0.5, 0.05)
		UIEffects.pulse_color(_level_label, COLOR_TITLE, 0.5)
	# 卡片从底部弹簧式飞入
	for i in _option_panels.size():
		var panel: Panel = _option_panels[i]
		panel.scale = Vector2.ONE
		UIEffects.slide_in(panel, Vector2(0, 80), 0.45, 0.08 * i + 0.15)


func _paint_card(panel: Panel, tint: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_PANEL
	sb.border_color = tint
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)


func _paint_button(btn: Button, tint: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	normal.set_border_width_all(0)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(12)

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(tint.r, tint.g, tint.b, 0.1)
	hover.set_border_width_all(0)
	hover.set_corner_radius_all(6)
	hover.set_content_margin_all(12)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(tint.r, tint.g, tint.b, 0.2)
	pressed.set_border_width_all(0)
	pressed.set_corner_radius_all(6)
	pressed.set_content_margin_all(12)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


# ---------- UI 构建 ----------

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = COLOR_BG_OVERLAY
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 28)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	# 标题 - 黄色大字
	_level_label = Label.new()
	_level_label.text = "升级!"
	_level_label.add_theme_font_size_override("font_size", 42)
	_level_label.add_theme_color_override("font_color", COLOR_TITLE)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_level_label)

	# 提示文字
	var hint := Label.new()
	hint.text = "选择一项属性提升"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	# 卡片行
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	for i in 4:
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(200, 220)
		_paint_card(panel, TIER_COLORS[0])
		_option_panels.append(panel)
		row.add_child(panel)

		var btn := Button.new()
		btn.anchor_right = 1.0
		btn.anchor_bottom = 1.0
		btn.custom_minimum_size = Vector2(200, 220)
		btn.text = "—"
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_on_pick.bind(i))
		_paint_button(btn, TIER_COLORS[0])
		_option_buttons.append(btn)
		panel.add_child(btn)

		# 悬停放大
		panel.mouse_entered.connect(func(): UIEffects.scale_pop(panel, 1.06, 0.12))
		panel.mouse_exited.connect(func(): UIEffects.scale_reset(panel, 0.12))


func _on_pick(index: int) -> void:
	# 选中卡片闪白，其他缩小淡出
	for i in _option_panels.size():
		var panel: Panel = _option_panels[i]
		if i == index:
			UIEffects.flash_white(panel, 0.2)
		else:
			UIEffects.shrink_out(panel, 0.2)

	# 延迟后关闭
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.25)
	tw.tween_callback(func():
		visible = false
		for p in _option_panels:
			p.modulate = Color.WHITE
			p.scale = Vector2.ONE
		upgrade_chosen.emit(index)
	)

extends Control

const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# GameOverUI - 暴走汪星人结算界面
# 暗色遮罩 + 胜利金色/失败红色 + 统计居中 + 数字递增动画

signal return_to_menu()

# 调色板
const COLOR_BG_OVERLAY := Color(0.02, 0.02, 0.05, 0.92)
const COLOR_PANEL := Color(0.11, 0.11, 0.18, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_BTN := Color(0.14, 0.13, 0.22, 1.0)
const COLOR_BTN_BORDER := Color(0.35, 0.33, 0.5, 1.0)
const COLOR_VICTORY := Color(0.95, 0.82, 0.25, 1.0)
const COLOR_DEFEAT := Color(0.91, 0.30, 0.24, 1.0)
const COLOR_STATS := Color(0.88, 0.86, 0.92, 1.0)
const COLOR_TEXT_DIM := Color(0.6, 0.58, 0.65, 1.0)

var _title_label: Label = null
var _waves_label: Label = null
var _kills_label: Label = null
var _level_label: Label = null
var _boss_tip: Label
var _menu_btn: Button = null
var _bg: ColorRect = null
var _card: Panel = null


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func show_result(victory: bool, waves_survived: int, kills: int, level: int, timed_out: bool = false) -> void:
	var title_color: Color = COLOR_VICTORY if victory else COLOR_DEFEAT
	if _title_label != null:
		_title_label.text = "胜利！" if victory else ("挑战超时" if timed_out else "失败")
		_title_label.add_theme_color_override("font_color", title_color)
	# 先清空统计文字，后面用count_up动画填充
	if _waves_label != null:
		_waves_label.text = "存活波次: 0"
	if _kills_label != null:
		_kills_label.text = "击杀数: 0"
	if _level_label != null:
		_level_label.text = "达到等级: 0"
	_boss_tip.visible = not victory and GameManager.current_wave == GameManager.max_waves
	if _boss_tip.visible:
		_boss_tip.text = "抓住首领硬直的空隙，靠近反击" if timed_out else "熔印越烧越痛，走出火圈即可清除灼烧"
	visible = true
	_play_entrance(victory, waves_survived, kills, level)


func _play_entrance(victory: bool, waves_survived: int, kills: int, level: int) -> void:
	# 遮罩淡入
	if _bg != null:
		UIEffects.fade_in(_bg, 0.3)

	# 标题动画
	if _title_label != null:
		if victory:
			UIEffects.scale_bounce(_title_label, 0.6, 0.2)
			UIEffects.pulse_color(_title_label, COLOR_VICTORY, 0.5)
		else:
			UIEffects.fade_in(_title_label, 0.3, 0.15)
			UIEffects.shake(_title_label, 10.0, 0.35)

	# 统计数字递增，依次错开
	if _waves_label != null:
		UIEffects.fade_in(_waves_label, 0.2, 0.5)
		UIEffects.count_up(_waves_label, 0, waves_survived, 0.8, "存活波次: ")
	if _kills_label != null:
		UIEffects.fade_in(_kills_label, 0.2, 0.8)
		UIEffects.count_up(_kills_label, 0, kills, 0.8, "击杀数: ")
	if _level_label != null:
		UIEffects.fade_in(_level_label, 0.2, 1.1)
		UIEffects.count_up(_level_label, 0, level, 0.6, "达到等级: ")

	# 按钮延迟淡入
	if _menu_btn != null:
		UIEffects.fade_in(_menu_btn, 0.25, 0.4)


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

	_card = Panel.new()
	_card.custom_minimum_size = Vector2(454, 454)
	var card_style := _create_panel_style(COLOR_PANEL, COLOR_BORDER, 8)
	card_style.set_content_margin_all(32)
	_card.add_theme_stylebox_override("panel", card_style)
	center.add_child(_card)

	var v := VBoxContainer.new()
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 32
	v.offset_top = 32
	v.offset_right = -32
	v.offset_bottom = -32
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	_card.add_child(v)

	# 标题
	_title_label = Label.new()
	_title_label.text = "失败"
	_title_label.add_theme_font_size_override("font_size", 56)
	_title_label.add_theme_color_override("font_color", COLOR_DEFEAT)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title_label)

	# 分隔线
	var sep := HSeparator.new()
	var sep_style := StyleBoxFlat.new()
	sep_style.bg_color = COLOR_BORDER
	sep_style.set_content_margin_all(0)
	sep_style.content_margin_top = 1
	sep_style.content_margin_bottom = 1
	sep.add_theme_stylebox_override("separator", sep_style)
	v.add_child(sep)

	# 统计数据 — 每行一个Label以支持单独动画
	_waves_label = Label.new()
	_waves_label.text = "存活波次: 0"
	_waves_label.add_theme_font_size_override("font_size", 20)
	_waves_label.add_theme_color_override("font_color", COLOR_STATS)
	_waves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_waves_label)

	_kills_label = Label.new()
	_kills_label.text = "击杀数: 0"
	_kills_label.add_theme_font_size_override("font_size", 20)
	_kills_label.add_theme_color_override("font_color", COLOR_STATS)
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_kills_label)

	_level_label = Label.new()
	_level_label.text = "达到等级: 0"
	_level_label.add_theme_font_size_override("font_size", 20)
	_level_label.add_theme_color_override("font_color", COLOR_STATS)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_level_label)

	_boss_tip = Label.new()
	_boss_tip.add_theme_font_size_override("font_size", 17)
	_boss_tip.add_theme_color_override("font_color", Color("#ffd675"))
	_boss_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_tip.hide()
	v.add_child(_boss_tip)

	var run_label := Label.new()
	run_label.text = "本局种子   %d" % GameManager.run_seed
	run_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	run_label.add_theme_color_override("font_color", COLOR_STATS)
	v.add_child(run_label)

	# 返回按钮
	_menu_btn = Button.new()
	_menu_btn.text = "返回主菜单"
	_menu_btn.custom_minimum_size = Vector2(240, 50)
	_menu_btn.pressed.connect(_on_menu_pressed)
	_style_button(_menu_btn, COLOR_BTN, COLOR_BTN_BORDER)
	_menu_btn.add_theme_font_size_override("font_size", 16)
	v.add_child(_menu_btn)


# ---------- 样式工具函数 ----------

func _create_panel_style(bg_color: Color = COLOR_PANEL, border_color: Color = COLOR_BORDER, corner_radius: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(8)
	return style


func _style_button(btn: Button, bg_color: Color = COLOR_BTN, border_color: Color = COLOR_BTN_BORDER) -> void:
	var normal := _create_panel_style(bg_color, border_color, 6)
	var hover := _create_panel_style(bg_color.lightened(0.08), border_color.lightened(0.3), 6)
	var pressed := _create_panel_style(bg_color.darkened(0.1), border_color, 6)
	var disabled := _create_panel_style(bg_color.darkened(0.3), border_color.darkened(0.3), 6)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.85, 0.85, 0.85))
	btn.add_theme_color_override("font_disabled_color", Color(0.4, 0.4, 0.45))


func _on_menu_pressed() -> void:
	return_to_menu.emit()
	if _has_gm():
		GameManager.go_to_main_menu()


func _has_gm() -> bool:
	var tree := get_tree()
	return tree != null and tree.root.has_node("GameManager")

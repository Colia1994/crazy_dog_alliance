extends CanvasLayer

# HUD - 游戏内HUD
# 单行横条贴在屏幕顶部，不遮挡游戏区域
# 左: HP条 | 中: 波次+倒计时 | 右: 等级+XP条+材料

const COLOR_HP_FILL := Color(0.91, 0.30, 0.24, 1.0)
const COLOR_HP_BG := Color(0.17, 0.17, 0.17, 1.0)
const COLOR_XP_FILL := Color(0.61, 0.35, 0.71, 1.0)
const COLOR_XP_BG := Color(0.14, 0.12, 0.18, 1.0)
const COLOR_GOLD := Color(0.95, 0.77, 0.06, 1.0)
const COLOR_WAVE := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_TIMER := Color(0.95, 0.85, 0.2, 1.0)
const COLOR_PANEL := Color(0.06, 0.06, 0.10, 0.92)
const COLOR_BORDER := Color(0.2, 0.19, 0.28, 1.0)

var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _wave_label: Label = null
var _timer_label: Label = null
var _materials_label: Label = null
var _level_label: Label = null
var _xp_bar: ProgressBar = null
var _wave_banner: Label = null
var _banner_container: Control = null

var _hp_tween: Tween = null
var _xp_tween: Tween = null
var _prev_materials: int = -1


func _ready() -> void:
	_build_ui()


# ---------- 数据接口 ----------

func set_hp(current: float, maximum: float) -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = max(1.0, maximum)
	var target_val: float = clamp(current, 0.0, _hp_bar.max_value)
	if absf(_hp_bar.value - target_val) > 0.01:
		if _hp_tween != null and _hp_tween.is_valid():
			_hp_tween.kill()
		_hp_tween = _hp_bar.create_tween()
		_hp_tween.tween_property(_hp_bar, "value", target_val, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _hp_label != null:
		_hp_label.text = "%d/%d" % [int(round(current)), int(round(maximum))]


func set_wave(current_wave: int, total_waves: int) -> void:
	if _wave_label != null:
		_wave_label.text = "第 %d/%d 波" % [current_wave, total_waves]


func set_wave_timer(seconds_remaining: float) -> void:
	if _timer_label == null:
		return
	if seconds_remaining < 0.0:
		seconds_remaining = 0.0
	_timer_label.text = "%0.1fs" % seconds_remaining


func set_materials(amount: int) -> void:
	if _materials_label == null:
		return
	var old: int = _prev_materials
	_prev_materials = amount
	_materials_label.text = "%d" % amount
	if old >= 0 and amount > old:
		_flash_materials()


func set_level(level: int, current_xp: int, xp_needed: int) -> void:
	if _level_label != null:
		_level_label.text = "Lv.%d" % level
	if _xp_bar == null:
		return
	_xp_bar.max_value = max(1, xp_needed)
	var target_val: float = clamp(float(current_xp), 0.0, float(xp_needed))
	if absf(_xp_bar.value - target_val) > 0.01:
		if _xp_tween != null and _xp_tween.is_valid():
			_xp_tween.kill()
		_xp_tween = _xp_bar.create_tween()
		_xp_tween.tween_property(_xp_bar, "value", target_val, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func show_wave_banner(wave_number: int) -> void:
	if _wave_banner == null or _banner_container == null:
		return
	_wave_banner.text = "第 %d 波" % wave_number
	_banner_container.modulate.a = 0.0
	_banner_container.visible = true
	_banner_container.position.x = -400.0
	var center_x: float = (1280.0 - _banner_container.size.x) * 0.5
	var tw: Tween = _banner_container.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_banner_container, "position:x", center_x, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_banner_container, "modulate:a", 1.0, 0.2).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.8)
	tw.set_parallel(true)
	tw.tween_property(_banner_container, "position:x", 1400.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_banner_container, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func(): _banner_container.visible = false)


# ---------- 内部动效 ----------

func _flash_materials() -> void:
	if _materials_label == null:
		return
	_materials_label.pivot_offset = _materials_label.size / 2.0
	var tw: Tween = _materials_label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_materials_label, "scale", Vector2(1.3, 1.3), 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(_materials_label, "modulate", Color(1.4, 1.2, 0.5, 1.0), 0.1).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(_materials_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_materials_label, "modulate", Color.WHITE, 0.25).set_ease(Tween.EASE_IN)


# ---------- UI 构建 ----------

func _build_ui() -> void:
	# 顶部横条面板，高50px，贴屏幕顶部
	var bar_panel := Panel.new()
	bar_panel.anchor_left = 0.0
	bar_panel.anchor_top = 0.0
	bar_panel.anchor_right = 1.0
	bar_panel.anchor_bottom = 0.0
	bar_panel.offset_bottom = 56
	bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = COLOR_PANEL
	panel_style.border_color = COLOR_BORDER
	panel_style.border_width_bottom = 2
	panel_style.set_content_margin_all(0)
	bar_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(bar_panel)

	# 主横排容器
	var hbox := HBoxContainer.new()
	hbox.anchor_right = 1.0
	hbox.anchor_bottom = 1.0
	hbox.offset_left = 12
	hbox.offset_top = 6
	hbox.offset_right = -12
	hbox.offset_bottom = -6
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_panel.add_child(hbox)

	# === 左区: HP条 + HP数值 (~35%) ===
	var hp_section := HBoxContainer.new()
	hp_section.add_theme_constant_override("separation", 6)
	hp_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_section.size_flags_stretch_ratio = 3.5
	hp_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(hp_section)

	var hp_icon := Label.new()
	hp_icon.text = "HP"
	hp_icon.add_theme_font_size_override("font_size", 15)
	hp_icon.add_theme_color_override("font_color", COLOR_HP_FILL)
	hp_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_section.add_child(hp_icon)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(140, 16)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.max_value = 10.0
	_hp_bar.value = 10.0
	_style_progress_bar(_hp_bar, COLOR_HP_FILL, COLOR_HP_BG)
	hp_section.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "10/10"
	_hp_label.add_theme_font_size_override("font_size", 15)
	_hp_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9, 1.0))
	_hp_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_section.add_child(_hp_label)

	# === 分隔线 ===
	hbox.add_child(_make_separator())

	# === 中区: 波次 + 倒计时 (~20%) ===
	var center_section := HBoxContainer.new()
	center_section.add_theme_constant_override("separation", 14)
	center_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_section.size_flags_stretch_ratio = 2.0
	center_section.alignment = BoxContainer.ALIGNMENT_CENTER
	center_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(center_section)

	_wave_label = Label.new()
	_wave_label.text = "第 0/20 波"
	_wave_label.add_theme_font_size_override("font_size", 18)
	_wave_label.add_theme_color_override("font_color", COLOR_WAVE)
	_wave_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_section.add_child(_wave_label)

	_timer_label = Label.new()
	_timer_label.text = "0.0s"
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", COLOR_TIMER)
	_timer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_section.add_child(_timer_label)

	# === 分隔线 ===
	hbox.add_child(_make_separator())

	# === 右区: 等级 + XP条 + 材料 (~35%) ===
	var right_section := HBoxContainer.new()
	right_section.add_theme_constant_override("separation", 8)
	right_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_section.size_flags_stretch_ratio = 3.5
	right_section.alignment = BoxContainer.ALIGNMENT_END
	right_section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_section)

	_level_label = Label.new()
	_level_label.text = "Lv.1"
	_level_label.add_theme_font_size_override("font_size", 15)
	_level_label.add_theme_color_override("font_color", Color(0.78, 0.68, 0.92, 1.0))
	_level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_section.add_child(_level_label)

	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(100, 10)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.max_value = 8
	_xp_bar.value = 0
	_style_progress_bar(_xp_bar, COLOR_XP_FILL, COLOR_XP_BG)
	right_section.add_child(_xp_bar)

	# 小分隔
	var sep2 := VSeparator.new()
	sep2.add_theme_constant_override("separation", 4)
	sep2.modulate = Color(0.3, 0.28, 0.4, 0.6)
	right_section.add_child(sep2)

	# 材料图标+数字
	var mat_hbox := HBoxContainer.new()
	mat_hbox.add_theme_constant_override("separation", 3)
	mat_hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mat_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_section.add_child(mat_hbox)

	var mat_icon := Label.new()
	mat_icon.text = "$"
	mat_icon.add_theme_font_size_override("font_size", 17)
	mat_icon.add_theme_color_override("font_color", COLOR_GOLD)
	mat_hbox.add_child(mat_icon)

	_materials_label = Label.new()
	_materials_label.text = "0"
	_materials_label.add_theme_font_size_override("font_size", 17)
	_materials_label.add_theme_color_override("font_color", COLOR_GOLD)
	mat_hbox.add_child(_materials_label)

	# === 波次公告横幅 ===
	_build_wave_banner()


func _make_separator() -> VSeparator:
	var sep := VSeparator.new()
	sep.add_theme_constant_override("separation", 2)
	sep.modulate = Color(0.3, 0.28, 0.4, 0.5)
	return sep


func _build_wave_banner() -> void:
	_banner_container = Control.new()
	_banner_container.custom_minimum_size = Vector2(400, 80)
	_banner_container.size = Vector2(400, 80)
	_banner_container.position = Vector2(440, 270)
	_banner_container.visible = false
	_banner_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_container)

	var bg := Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.06, 0.05, 0.12, 0.88)
	bg_style.border_color = COLOR_GOLD
	bg_style.set_border_width_all(2)
	bg_style.set_corner_radius_all(6)
	bg_style.set_content_margin_all(0)
	bg.add_theme_stylebox_override("panel", bg_style)
	_banner_container.add_child(bg)

	_wave_banner = Label.new()
	_wave_banner.text = "第 1 波"
	_wave_banner.add_theme_font_size_override("font_size", 40)
	_wave_banner.add_theme_color_override("font_color", COLOR_GOLD)
	_wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_banner.anchor_right = 1.0
	_wave_banner.anchor_bottom = 1.0
	_wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_container.add_child(_wave_banner)


# ---------- 样式工具函数 ----------

func _create_panel_style(bg_color: Color, border_color: Color, corner_radius: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(4)
	return style


func _style_progress_bar(bar: ProgressBar, fill_color: Color, bg_color: Color) -> void:
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = bg_color
	bg_style.set_corner_radius_all(3)
	bg_style.set_border_width_all(1)
	bg_style.border_color = Color(0.0, 0.0, 0.0, 0.8)
	bar.add_theme_stylebox_override("background", bg_style)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_style)

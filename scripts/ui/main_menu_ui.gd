extends Control

const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# MainMenuUI - 暴走汪星人暗色主菜单
# 深色背景 + 金色标题 + 暗色卡片按钮 + 入场动画 + 背景粒子

signal start_pressed()
signal quit_pressed()

const TITLE_TEXT: String = "暴走汪星人"

# 调色板
const COLOR_BG := Color(0.06, 0.05, 0.12, 1.0)
const COLOR_PANEL := Color(0.11, 0.11, 0.18, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_TITLE := Color(0.95, 0.82, 0.25, 1.0)
const COLOR_SUBTITLE := Color(0.7, 0.68, 0.75, 1.0)
const COLOR_BTN := Color(0.14, 0.13, 0.22, 1.0)
const COLOR_BTN_HOVER := Color(0.18, 0.17, 0.28, 1.0)
const COLOR_BTN_BORDER := Color(0.35, 0.33, 0.5, 1.0)
const COLOR_GREEN := Color(0.3, 0.85, 0.45, 1.0)

var _title: Label = null
var _subtitle: Label = null
var _start_btn: Button = null
var _quit_btn: Button = null
var _particles: Control = null


func _ready() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	await get_tree().process_frame
	_play_entrance()


func _build_ui() -> void:
	# 深紫背景
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 微弱的装饰暗纹
	var vignette := ColorRect.new()
	vignette.color = Color(0.03, 0.02, 0.08, 0.4)
	vignette.anchor_left = 0.0
	vignette.anchor_top = 0.0
	vignette.anchor_right = 1.0
	vignette.anchor_bottom = 0.4
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)

	# 背景浮动粒子
	_particles = _MenuParticles.new()
	_particles.anchor_right = 1.0
	_particles.anchor_bottom = 1.0
	_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_particles)

	var center := CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	# 标题 - 金色大字
	_title = Label.new()
	_title.text = TITLE_TEXT
	_title.add_theme_font_size_override("font_size", 72)
	_title.add_theme_color_override("font_color", COLOR_TITLE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)

	# 副标题
	_subtitle = Label.new()
	_subtitle.text = "狗狗肉鸽大乱斗"
	_subtitle.add_theme_font_size_override("font_size", 18)
	_subtitle.add_theme_color_override("font_color", COLOR_SUBTITLE)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_subtitle)

	v.add_child(_make_spacer(48))

	# 开始按钮
	_start_btn = Button.new()
	_start_btn.text = "开始游戏"
	_start_btn.custom_minimum_size = Vector2(300, 60)
	_start_btn.pressed.connect(_on_start_pressed)
	_style_button(_start_btn, COLOR_BTN, COLOR_GREEN)
	_start_btn.add_theme_font_size_override("font_size", 22)
	v.add_child(_start_btn)

	v.add_child(_make_spacer(8))

	# 退出按钮
	_quit_btn = Button.new()
	_quit_btn.text = "退出游戏"
	_quit_btn.custom_minimum_size = Vector2(220, 48)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_style_button(_quit_btn, COLOR_BTN, COLOR_BTN_BORDER)
	_quit_btn.add_theme_font_size_override("font_size", 16)
	v.add_child(_quit_btn)


func _play_entrance() -> void:
	# 标题从上方弹入
	UIEffects.scale_bounce(_title, 0.6, 0.1)
	# 副标题淡入
	UIEffects.fade_in(_subtitle, 0.5, 0.3)
	# 按钮依次从下方滑入
	UIEffects.slide_in(_start_btn, Vector2(0, 60), 0.45, 0.5)
	UIEffects.slide_in(_quit_btn, Vector2(0, 60), 0.45, 0.65)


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


func _make_spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s


func _on_start_pressed() -> void:
	start_pressed.emit()
	if Engine.has_singleton("GameManager") or _has_gm():
		GameManager.go_to_character_select()


func _on_quit_pressed() -> void:
	quit_pressed.emit()
	get_tree().quit()


func _has_gm() -> bool:
	var tree := get_tree()
	return tree != null and tree.root.has_node("GameManager")


# ---------- 背景浮动粒子内部类 ----------

class _MenuParticles extends Control:
	var _dots: Array[Dictionary] = []
	const DOT_COUNT := 35
	const COLORS := [
		Color(0.95, 0.82, 0.25, 0.12),
		Color(0.6, 0.55, 0.85, 0.10),
		Color(0.4, 0.75, 0.95, 0.08),
		Color(0.85, 0.65, 0.3, 0.10),
	]

	func _ready() -> void:
		for i in DOT_COUNT:
			_dots.append({
				"pos": Vector2(randf() * 1280.0, randf() * 720.0),
				"vel": Vector2(randf_range(-8.0, 8.0), randf_range(-12.0, -3.0)),
				"radius": randf_range(1.5, 4.0),
				"color": COLORS[randi() % COLORS.size()],
				"phase": randf() * TAU,
			})

	func _process(delta: float) -> void:
		for d in _dots:
			d["pos"] += d["vel"] * delta
			d["pos"].x += sin(d["phase"] + Time.get_ticks_msec() * 0.001) * 0.3
			if d["pos"].y < -10.0:
				d["pos"].y = 730.0
				d["pos"].x = randf() * 1280.0
			if d["pos"].x < -10.0:
				d["pos"].x = 1290.0
			elif d["pos"].x > 1290.0:
				d["pos"].x = -10.0
		queue_redraw()

	func _draw() -> void:
		for d in _dots:
			draw_circle(d["pos"], d["radius"], d["color"])

extends Control

const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# CharacterSelectUI - 暴走汪星人暗色角色选择界面
# 深色背景 + 角色卡片网格 + 选中金色边框 + 入场动画

signal character_selected(character: CharacterData)

@export var columns: int = 4

# 调色板
const COLOR_BG := Color(0.05, 0.04, 0.10, 1.0)
const COLOR_PANEL := Color(0.11, 0.11, 0.18, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_BORDER_SELECTED := Color(0.95, 0.82, 0.25, 1.0)
const COLOR_BTN := Color(0.14, 0.13, 0.22, 1.0)
const COLOR_BTN_BORDER := Color(0.35, 0.33, 0.5, 1.0)
const COLOR_GREEN := Color(0.3, 0.85, 0.45, 1.0)
const COLOR_TEXT_DIM := Color(0.6, 0.58, 0.65, 1.0)
const COLOR_TEXT_BRIGHT := Color(0.95, 0.93, 0.98, 1.0)

var _character_system: CharacterSystem = null
var _grid: GridContainer = null
var _detail_panel: Panel = null
var _detail_label: Label = null
var _confirm_button: Button = null
var _selected_character: CharacterData = null
var _buttons_by_id: Dictionary = {}
var _panels_by_id: Dictionary = {}
var _card_order: Array[Panel] = []
var _prev_selected_id: String = ""


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _character_system == null:
		_character_system = CharacterSystem.new()
		add_child(_character_system)
	_build_ui()
	_populate_characters()
	await get_tree().process_frame
	_play_entrance()


func set_character_system(cs: CharacterSystem) -> void:
	_character_system = cs


# ---------- UI 构建 ----------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root := VBoxContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = 40
	root.offset_top = 32
	root.offset_right = -40
	root.offset_bottom = -32
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	# 标题
	var title := Label.new()
	title.text = "选择角色"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	# 角色网格 - 滚动容器
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)

	# 详情面板
	_detail_panel = Panel.new()
	_detail_panel.custom_minimum_size = Vector2(0, 90)
	var detail_style := _create_panel_style(Color(0.09, 0.09, 0.15, 1.0), COLOR_BORDER, 6)
	detail_style.set_content_margin_all(12)
	_detail_panel.add_theme_stylebox_override("panel", detail_style)
	root.add_child(_detail_panel)

	_detail_label = Label.new()
	_detail_label.text = "请选择一个角色…"
	_detail_label.add_theme_font_size_override("font_size", 16)
	_detail_label.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_detail_label.anchor_right = 1.0
	_detail_label.anchor_bottom = 1.0
	_detail_label.offset_left = 12
	_detail_label.offset_top = 12
	_detail_label.offset_right = -12
	_detail_label.offset_bottom = -12
	_detail_panel.add_child(_detail_label)

	# 底部按钮
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(bottom)

	var back_btn := Button.new()
	back_btn.text = "返回"
	back_btn.custom_minimum_size = Vector2(160, 48)
	back_btn.pressed.connect(_on_back_pressed)
	_style_button(back_btn, COLOR_BTN, COLOR_BTN_BORDER)
	bottom.add_child(back_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)

	_confirm_button = Button.new()
	_confirm_button.text = "开始战斗"
	_confirm_button.custom_minimum_size = Vector2(200, 48)
	_confirm_button.disabled = true
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_style_button(_confirm_button, COLOR_BTN, COLOR_GREEN)
	_confirm_button.add_theme_font_size_override("font_size", 18)
	bottom.add_child(_confirm_button)


func _populate_characters() -> void:
	if _character_system == null or _grid == null:
		return
	var list := _character_system.get_unlocked_characters()
	for c in list:
		var card := _make_character_card(c)
		_grid.add_child(card)
		_card_order.append(card)


func _play_entrance() -> void:
	for i in _card_order.size():
		var card: Panel = _card_order[i]
		var delay: float = 0.05 * i
		UIEffects.fade_in(card, 0.35, delay)


func _make_character_card(c: CharacterData) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(200, 120)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paint_card_panel(panel, COLOR_BORDER, false)
	_panels_by_id[c.id] = panel

	var btn := Button.new()
	btn.toggle_mode = true
	btn.anchor_right = 1.0
	btn.anchor_bottom = 1.0
	btn.text = "%s\n\n%s" % [c.display_name, _short_summary(c)]
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", COLOR_TEXT_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.pressed.connect(_on_character_clicked.bind(c))
	var btn_normal := _create_panel_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 6)
	var btn_hover := _create_panel_style(Color(1.0, 1.0, 1.0, 0.05), Color(0.0, 0.0, 0.0, 0.0), 6)
	var btn_pressed := _create_panel_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 6)
	btn.add_theme_stylebox_override("normal", btn_normal)
	btn.add_theme_stylebox_override("hover", btn_hover)
	btn.add_theme_stylebox_override("pressed", btn_pressed)
	btn.add_theme_stylebox_override("focus", btn_normal)
	panel.add_child(btn)

	_buttons_by_id[c.id] = btn
	return panel


func _paint_card_panel(panel: Panel, border_color: Color, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_PANEL
	sb.border_color = border_color if not selected else COLOR_BORDER_SELECTED
	sb.set_border_width_all(2 if not selected else 3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)


func _short_summary(c: CharacterData) -> String:
	if c.passive_description != "":
		return c.passive_description
	var parts: Array[String] = []
	if c.max_hp_bonus != 0:
		parts.append("%+d 最大生命" % c.max_hp_bonus)
	if c.speed_bonus != 0.0:
		parts.append("%+d%% 移动速度" % int(c.speed_bonus))
	if c.damage_bonus != 0.0:
		parts.append("%+d%% 伤害" % int(c.damage_bonus))
	if c.attack_speed_bonus != 0.0:
		parts.append("%+d%% 攻击速度" % int(c.attack_speed_bonus))
	if parts.is_empty():
		return c.description
	return ", ".join(parts)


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


# ---------- 事件 ----------

func _on_character_clicked(c: CharacterData) -> void:
	# 旧选中卡片回缩
	if _prev_selected_id != "" and _panels_by_id.has(_prev_selected_id):
		UIEffects.scale_reset(_panels_by_id[_prev_selected_id], 0.15)

	_selected_character = c
	_prev_selected_id = c.id

	for id in _panels_by_id.keys():
		var p: Panel = _panels_by_id[id]
		_paint_card_panel(p, COLOR_BORDER, id == c.id)
	for id in _buttons_by_id.keys():
		var b: Button = _buttons_by_id[id]
		b.button_pressed = (id == c.id)

	# 新选中卡片弹跳 + 金色脉冲
	var selected_panel: Panel = _panels_by_id[c.id]
	UIEffects.scale_pop(selected_panel, 1.06, 0.15)
	UIEffects.pulse_color(selected_panel, COLOR_BORDER_SELECTED, 0.4)

	# 详情面板内容淡入
	if _detail_label != null:
		_detail_label.add_theme_color_override("font_color", COLOR_TEXT_BRIGHT)
		_detail_label.text = "%s\n%s\n\n被动: %s" % [
			c.display_name, c.description, c.passive_description
		]
		UIEffects.fade_in(_detail_label, 0.25)

	if _confirm_button != null:
		_confirm_button.disabled = false


func _on_confirm_pressed() -> void:
	if _selected_character == null:
		return
	character_selected.emit(_selected_character)
	if _has_gm():
		GameManager.start_new_game(_selected_character, GameEnums.DangerLevel.D0)
		GameManager.go_to_game()


func _on_back_pressed() -> void:
	if _has_gm():
		GameManager.go_to_main_menu()


func _has_gm() -> bool:
	var tree := get_tree()
	return tree != null and tree.root.has_node("GameManager")

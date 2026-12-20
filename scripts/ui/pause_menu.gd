extends CanvasLayer

signal resume_pressed()

const A = preload("res://scripts/ui/arcade.gd")
const AttributePanel = preload("res://scripts/ui/attribute_panel.gd")
const LinkPanel = preload("res://scripts/ui/item_link_panel.gd")
const Guide = preload("res://scripts/ui/item_guide.gd")
const ITEM_HEIGHT := 108
const ITEM_GAP := 8

const COLOR_BG_OVERLAY := Color(0.0, 0.0, 0.0, 0.7)
const COLOR_PANEL := Color(0.1, 0.063, 0.145, 1.0)
const COLOR_PANEL_DARK := Color(0.08, 0.05, 0.11, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_GOLD := Color(0.95, 0.77, 0.06, 1.0)
const COLOR_TEXT_DIM := Color(0.55, 0.53, 0.6, 1.0)
const COLOR_BTN := Color(0.14, 0.13, 0.22, 1.0)

var _bg: ColorRect = null
var _center_panel: PanelContainer = null
var _stats_label: Label = null
var _weapons_container: HBoxContainer = null
var _items_scroll: ScrollContainer
var _items_container: GridContainer
var _items_hint: Label
var _weapons_title: Label = null
var _items_title: Label = null
var _resume_button: Button = null
var _attribute_button: Button
var _attribute_panel := AttributePanel.new()
var _link_panel := LinkPanel.new()
var _attributes: AttributeSystem
var _weapon_slots: Array
var _owned_items: Array
var _base_discount := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	visible = false
	_build_ui()
	add_child(_attribute_panel)
	add_child(_link_panel)


func _input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible:
		return
	# 底部操作栏保留上下键翻阅背包，Tab 可逐件聚焦。
	if _items_scroll.get_v_scroll_bar().visible and (_resume_button.has_focus() or _attribute_button.has_focus()):
		var down := event.is_action_pressed("ui_down", true)
		if down or event.is_action_pressed("ui_up", true):
			_items_scroll.scroll_vertical += (1 if down else -1) * (ITEM_HEIGHT + ITEM_GAP)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()


func show_pause(data: Dictionary) -> void:
	_populate(data)
	visible = true
	_resume_button.grab_focus()


func _populate(data: Dictionary) -> void:
	_attributes = data.get("attributes")
	_weapon_slots = data.get("weapon_slots", [])
	_base_discount = data.get("base_discount", 0)
	_owned_items = data.get("owned_items", [])
	_attribute_button.disabled = _attributes == null
	var wave: int = int(data.get("wave", 0))
	var hp: float = float(data.get("hp", 0))
	var max_hp: float = float(data.get("max_hp", 0))
	var materials: int = int(data.get("materials", 0))
	_stats_label.text = "第 %d 波      生命 %d / %d      材料 %d      种子 %d" % [wave, ceili(hp), int(max_hp), materials,GameManager.run_seed]

	# Weapons
	_clear_container(_weapons_container)
	var weapons: Array = data.get("weapons", [])
	_weapons_title.text = "已装备武器 (%d)" % weapons.size()
	if weapons.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "无武器"
		empty_lbl.add_theme_color_override("font_color", COLOR_TEXT_DIM)
		empty_lbl.add_theme_font_size_override("font_size", 14)
		_weapons_container.add_child(empty_lbl)
	else:
		for w in weapons:
			_weapons_container.add_child(_make_weapon_card(w))

	# Items
	_clear_container(_items_container)
	var items: Array = data.get("items", [])
	_items_scroll.scroll_vertical = 0
	_items_title.text = "持有道具    %d 种" % items.size()
	_items_hint.text = "单件效果"
	_items_hint.visible = not items.is_empty()
	if items.size() > _items_container.columns * 2:
		_items_hint.text += "    ·    ↑ ↓ 或滚轮查看更多"
	if items.is_empty():
		_items_scroll.custom_minimum_size.y = 34
		A.label(_items_container, "尚未购买道具", Rect2(), 16, A.DIM)
	else:
		_items_scroll.custom_minimum_size.y = ITEM_HEIGHT
		if items.size() > _items_container.columns:
			_items_scroll.custom_minimum_size.y += ITEM_HEIGHT + ITEM_GAP
		for it in items:
			_items_container.add_child(_make_item_card(it))


func _make_weapon_card(info: Dictionary) -> Control:
	var tint := Guide.color(info.category)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 154
	var sb := A.box(COLOR_PANEL_DARK, tint)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	vbox.add_child(row)
	var icon := A.icon(row, SpriteGenerator.get_sprite("icon_" + info.id), Rect2())
	icon.custom_minimum_size = Vector2(32, 32)
	A.label(row, info.name, Rect2(), 16)
	A.label(row, "T%d" % (info.tier + 1), Rect2(), 14, A.TIERS[info.tier])
	A.label(vbox, info.category + "武器", Rect2(), 14, tint, HORIZONTAL_ALIGNMENT_CENTER)
	var description := A.label(vbox, info.description, Rect2(), 13, A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return panel


func _make_item_card(info: Dictionary) -> Control:
	var tint := Guide.color(info.category)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.y = ITEM_HEIGHT
	var sb := A.box(COLOR_PANEL_DARK, COLOR_BORDER, 1)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)
	var icon := A.icon(row, SpriteGenerator.get_sprite("item_" + info.id), Rect2())
	icon.custom_minimum_size = Vector2(34, 34)
	var category := A.label(row, info.category, Rect2(), 15, tint, HORIZONTAL_ALIGNMENT_CENTER)
	category.custom_minimum_size = Vector2(49, 25)
	category.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	category.add_theme_stylebox_override("normal", A.box(tint.darkened(0.77), tint.darkened(0.45), 1))
	var title := A.label(row, info.name, Rect2(), 17, A.PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	A.label(row, "T%d" % (info.tier + 1), Rect2(), 14, A.TIERS[info.tier])
	var cap := "/%d" % info.max_stack if info.max_stack > 0 else ""
	A.label(row, "×%d%s" % [info.count, cap], Rect2(), 15, A.PAPER)
	var links := A.button(row, "搭配 ›", Rect2(), A.LINE, false, 14)
	links.custom_minimum_size.x = 54
	links.pressed.connect(func():
		var report := LinkPanel.Links.describe(info.data, _attributes, _weapon_slots, _owned_items, true, _base_discount)
		_link_panel.open(info.data, report, "", true))
	var effect := A.label(vbox, info.base_description, Rect2(), 15, A.PAPER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not info.pair_hint.is_empty():
		var hint := A.label(vbox, info.pair_hint, Rect2(), 15, A.MINT if info.pair_active else A.GOLD)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return panel


func _clear_container(c: Container) -> void:
	for child in c.get_children():
		child.queue_free()


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = COLOR_BG_OVERLAY
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	var root := CenterContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	add_child(root)

	_center_panel = PanelContainer.new()
	_center_panel.custom_minimum_size = Vector2(1024, 0)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = COLOR_PANEL
	panel_sb.border_color = COLOR_BORDER
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(8)
	panel_sb.set_content_margin_all(24)
	_center_panel.add_theme_stylebox_override("panel", panel_sb)
	root.add_child(_center_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	_center_panel.add_child(main_vbox)

	# Title
	var title := Label.new()
	title.text = "游戏暂停"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(title)

	# Separator
	main_vbox.add_child(_make_separator())

	# Stats line
	_stats_label = Label.new()
	_stats_label.text = ""
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.add_theme_color_override("font_color", COLOR_GOLD)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(_stats_label)

	# Separator
	main_vbox.add_child(_make_separator())

	# Weapons section
	_weapons_title = Label.new()
	_weapons_title.text = "已装备武器 (0)"
	_weapons_title.add_theme_font_size_override("font_size", 18)
	_weapons_title.add_theme_color_override("font_color", Color(0.8, 0.78, 0.85))
	main_vbox.add_child(_weapons_title)

	var weapons_scroll := ScrollContainer.new()
	weapons_scroll.custom_minimum_size = Vector2(0, 100)
	weapons_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	weapons_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(weapons_scroll)

	_weapons_container = HBoxContainer.new()
	_weapons_container.add_theme_constant_override("separation", 10)
	weapons_scroll.add_child(_weapons_container)

	# Separator
	main_vbox.add_child(_make_separator())

	# Items section
	var header := HBoxContainer.new()
	main_vbox.add_child(header)
	_items_title = A.label(header, "", Rect2(), 18, A.PAPER)
	_items_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_hint = A.label(header, "", Rect2(), 15, A.DIM)
	_items_scroll = ScrollContainer.new()
	_items_scroll.follow_focus = true
	_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(_items_scroll)

	_items_container = GridContainer.new()
	_items_container.columns = 3
	_items_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_container.add_theme_constant_override("h_separation", ITEM_GAP)
	_items_container.add_theme_constant_override("v_separation", ITEM_GAP)
	_items_scroll.add_child(_items_container)

	# Separator
	main_vbox.add_child(_make_separator())

	# Resume button
	var btn_center := HBoxContainer.new()
	btn_center.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_center.add_theme_constant_override("separation", 20)
	main_vbox.add_child(btn_center)

	_attribute_button = A.button(btn_center, "属性详情", Rect2(), A.GOLD, false, 18)
	_attribute_button.custom_minimum_size = Vector2(200, 48)
	_attribute_button.pressed.connect(func(): _attribute_panel.open(_attributes, _weapon_slots))
	_resume_button = Button.new()
	_resume_button.text = "继续游戏"
	_resume_button.custom_minimum_size = Vector2(200, 48)
	_resume_button.add_theme_font_size_override("font_size", 18)
	_resume_button.pressed.connect(func(): resume_pressed.emit())
	_style_button(_resume_button)
	btn_center.add_child(_resume_button)


func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_BORDER
	style.set_content_margin_all(0)
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	sep.add_theme_stylebox_override("separator", style)
	return sep


func _style_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_BTN
	normal.border_color = COLOR_GOLD
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate()
	hover.bg_color = COLOR_BTN.lightened(0.08)
	hover.border_color = COLOR_GOLD.lightened(0.3)
	var pressed := normal.duplicate()
	pressed.bg_color = COLOR_BTN.darkened(0.1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", COLOR_GOLD)
	btn.add_theme_color_override("font_hover_color", COLOR_GOLD)

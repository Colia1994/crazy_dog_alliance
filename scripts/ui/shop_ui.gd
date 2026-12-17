extends Control

const UIEffects = preload("res://scripts/ui/ui_effects.gd")

# ShopUI - 暗色卡片商店
# 暗色遮罩 + 4卡片横排 + 稀有度边框 + 已装备武器区域 + 交互动画

signal item_purchased(index: int)
signal rerolled()
signal next_wave_pressed()
signal slot_locked(index: int)
signal weapon_sold(index: int)

# 调色板
const COLOR_BG_OVERLAY := Color(0.0, 0.0, 0.0, 0.75)
const COLOR_PANEL := Color(0.11, 0.11, 0.18, 1.0)
const COLOR_PANEL_DARK := Color(0.08, 0.08, 0.13, 1.0)
const COLOR_BORDER := Color(0.24, 0.22, 0.35, 1.0)
const COLOR_BTN := Color(0.14, 0.13, 0.22, 1.0)
const COLOR_BTN_BORDER := Color(0.35, 0.33, 0.5, 1.0)
const COLOR_GOLD := Color(0.95, 0.77, 0.06, 1.0)
const COLOR_GREEN := Color(0.3, 0.85, 0.45, 1.0)
const COLOR_RED_HINT := Color(1.0, 0.45, 0.45, 1.0)
const COLOR_GREEN_HINT := Color(0.5, 1.0, 0.6, 1.0)
const COLOR_TEXT_DIM := Color(0.55, 0.53, 0.6, 1.0)

const TIER_COLORS: Dictionary = {
	0: Color(0.67, 0.67, 0.67, 1.0),
	1: Color(0.20, 0.60, 0.86, 1.0),
	2: Color(0.61, 0.35, 0.71, 1.0),
	3: Color(0.91, 0.30, 0.24, 1.0),
}

var _slot_panels: Array[Panel] = []
var _slot_name_labels: Array[Label] = []
var _slot_type_labels: Array[Label] = []
var _slot_desc_labels: Array[Label] = []
var _slot_price_labels: Array[Label] = []
var _slot_hint_labels: Array[Label] = []
var _slot_buy_buttons: Array[Button] = []
var _slot_lock_buttons: Array[Button] = []

var _weapon_panels: Array[Panel] = []
var _weapon_name_labels: Array[Label] = []
var _weapon_price_labels: Array[Label] = []
var _weapon_sell_buttons: Array[Button] = []
var _owned_section_title: Label = null

const OWNED_WEAPON_SLOT_COUNT: int = 6

var _materials_label: Label = null
var _reroll_button: Button = null
var _reroll_cost_label: Label = null
var _next_wave_button: Button = null
var _bg: ColorRect = null
var _is_first_show: bool = true


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


# ---------- 数据接口 ----------

func refresh(slots: Array, materials: int, reroll_cost: int, slot_hints: Array = [], owned_weapons: Array = [], max_weapons: int = OWNED_WEAPON_SLOT_COUNT) -> void:
	for i in range(_slot_panels.size()):
		var slot = slots[i] if i < slots.size() else null
		var hint: String = String(slot_hints[i]) if i < slot_hints.size() else ""
		_apply_slot_view(i, slot, materials, hint)
	if _materials_label != null:
		_materials_label.text = "材料: %d" % materials
	if _reroll_cost_label != null:
		_reroll_cost_label.text = "(费用: %d)" % reroll_cost
	if _reroll_button != null:
		_reroll_button.disabled = materials < reroll_cost
	_apply_owned_weapons_view(owned_weapons, max_weapons)

	if visible:
		_animate_cards_in()


func show_animated() -> void:
	visible = true
	_is_first_show = true
	await get_tree().process_frame
	if _bg != null:
		UIEffects.fade_in(_bg, 0.25)
	_animate_cards_in()


func _animate_cards_in() -> void:
	for i in _slot_panels.size():
		var panel: Panel = _slot_panels[i]
		panel.scale = Vector2.ONE
		UIEffects.slide_in(panel, Vector2(0, 50), 0.4, 0.06 * i)


func _apply_slot_view(i: int, slot, materials: int, hint: String) -> void:
	var panel: Panel = _slot_panels[i]
	var name_lbl: Label = _slot_name_labels[i]
	var type_lbl: Label = _slot_type_labels[i]
	var desc_lbl: Label = _slot_desc_labels[i]
	var price_lbl: Label = _slot_price_labels[i]
	var hint_lbl: Label = _slot_hint_labels[i]
	var buy_btn: Button = _slot_buy_buttons[i]
	var lock_btn: Button = _slot_lock_buttons[i]

	if slot == null or slot.item_data == null:
		name_lbl.text = "—"
		name_lbl.add_theme_color_override("font_color", COLOR_TEXT_DIM)
		type_lbl.text = ""
		type_lbl.visible = false
		desc_lbl.text = ""
		desc_lbl.visible = false
		price_lbl.text = ""
		hint_lbl.text = ""
		hint_lbl.visible = false
		buy_btn.disabled = true
		lock_btn.disabled = true
		lock_btn.text = "锁定"
		_paint_panel(panel, TIER_COLORS[0], false)
		return

	var data: Resource = slot.item_data
	var tier: int = int(slot.item_tier)
	var color: Color = TIER_COLORS.get(tier, TIER_COLORS[0])
	var label_text: String = ""
	var type_text: String = ""
	var type_color: Color = COLOR_TEXT_DIM
	var desc_text: String = ""
	if slot.is_weapon:
		var w: WeaponData = data
		label_text = "%s\n[T%d]" % [w.display_name, tier + 1]
		desc_text = w.description
		match w.weapon_type:
			WeaponData.WeaponType.MELEE:
				type_text = "[武器·近战]"
				type_color = Color("#FF6B6B")
			WeaponData.WeaponType.RANGED:
				type_text = "[武器·远程]"
				type_color = Color("#4ECDC4")
			WeaponData.WeaponType.SPECIAL:
				type_text = "[武器·特殊]"
				type_color = Color("#FFE66D")
			_:
				type_text = "[武器]"
				type_color = Color.WHITE
	else:
		var it: ItemData = data
		label_text = "%s\n[T%d]" % [it.display_name, tier + 1]
		desc_text = it.description
		type_text = "[宝物]"
		type_color = Color("#A78BFA")
	name_lbl.text = label_text
	name_lbl.add_theme_color_override("font_color", color)
	type_lbl.text = type_text
	type_lbl.add_theme_color_override("font_color", type_color)
	type_lbl.visible = true
	desc_lbl.text = desc_text
	desc_lbl.visible = desc_text != ""
	price_lbl.text = "价格: %d" % slot.price
	price_lbl.add_theme_color_override("font_color", COLOR_GOLD)

	var slot_full: bool = hint == "武器槽已满"
	hint_lbl.text = hint
	hint_lbl.visible = hint != ""
	if slot_full:
		hint_lbl.add_theme_color_override("font_color", COLOR_RED_HINT)
	else:
		hint_lbl.add_theme_color_override("font_color", COLOR_GREEN_HINT)

	buy_btn.disabled = slot_full or materials < slot.price
	lock_btn.disabled = false
	lock_btn.text = "已锁定" if slot.is_locked else "锁定"
	_paint_panel(panel, color, slot.is_locked)


func _paint_panel(panel: Panel, tint: Color, locked: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_PANEL
	sb.border_color = tint if not locked else COLOR_GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)


# ---------- UI 构建 ----------

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = COLOR_BG_OVERLAY
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	var root := VBoxContainer.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = 48
	root.offset_top = 36
	root.offset_right = -48
	root.offset_bottom = -36
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	# 标题栏
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root.add_child(header)

	var title := Label.new()
	title.text = "商店"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	_materials_label = Label.new()
	_materials_label.text = "材料: 0"
	_materials_label.add_theme_font_size_override("font_size", 24)
	_materials_label.add_theme_color_override("font_color", COLOR_GOLD)
	header.add_child(_materials_label)

	# 商品卡片行
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 14)
	slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(slots_row)

	for i in 4:
		slots_row.add_child(_make_slot(i))

	# 已装备武器区域
	_build_owned_weapons_section(root)

	# 底部操作行
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	root.add_child(bottom)

	_reroll_button = Button.new()
	_reroll_button.text = "重新抽取"
	_reroll_button.custom_minimum_size = Vector2(160, 50)
	_reroll_button.pressed.connect(func(): rerolled.emit())
	_style_button(_reroll_button, COLOR_BTN, COLOR_GOLD)
	_reroll_button.add_theme_color_override("font_color", COLOR_GOLD)
	bottom.add_child(_reroll_button)

	_reroll_cost_label = Label.new()
	_reroll_cost_label.text = "(费用: 0)"
	_reroll_cost_label.add_theme_font_size_override("font_size", 14)
	_reroll_cost_label.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	_reroll_cost_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_reroll_cost_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp)

	_next_wave_button = Button.new()
	_next_wave_button.text = "下一波 →"
	_next_wave_button.custom_minimum_size = Vector2(200, 50)
	_next_wave_button.pressed.connect(func(): next_wave_pressed.emit())
	_style_button(_next_wave_button, COLOR_BTN, COLOR_GREEN)
	_next_wave_button.add_theme_font_size_override("font_size", 18)
	bottom.add_child(_next_wave_button)


func _make_slot(index: int) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(180, 300)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slot_panels.append(panel)
	_paint_panel(panel, TIER_COLORS[0], false)

	var v := VBoxContainer.new()
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 10
	v.offset_top = 10
	v.offset_right = -10
	v.offset_bottom = -10
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var name_lbl := Label.new()
	name_lbl.text = "—"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	_slot_name_labels.append(name_lbl)
	v.add_child(name_lbl)

	var type_lbl := Label.new()
	type_lbl.text = ""
	type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_lbl.add_theme_font_size_override("font_size", 12)
	type_lbl.add_theme_color_override("font_color", COLOR_TEXT_DIM)
	type_lbl.visible = false
	_slot_type_labels.append(type_lbl)
	v.add_child(type_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = ""
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.7, 0.68, 0.75, 1.0))
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.visible = false
	_slot_desc_labels.append(desc_lbl)
	v.add_child(desc_lbl)

	var price_lbl := Label.new()
	price_lbl.text = ""
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_lbl.add_theme_font_size_override("font_size", 15)
	price_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_slot_price_labels.append(price_lbl)
	v.add_child(price_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = ""
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint_lbl.visible = false
	_slot_hint_labels.append(hint_lbl)
	v.add_child(hint_lbl)

	var buy_btn := Button.new()
	buy_btn.text = "购买"
	buy_btn.disabled = true
	buy_btn.custom_minimum_size = Vector2(0, 36)
	buy_btn.pressed.connect(_on_buy.bind(index))
	_style_button(buy_btn, COLOR_BTN, COLOR_GREEN)
	_slot_buy_buttons.append(buy_btn)
	v.add_child(buy_btn)

	var lock_btn := Button.new()
	lock_btn.text = "锁定"
	lock_btn.disabled = true
	lock_btn.custom_minimum_size = Vector2(0, 30)
	lock_btn.pressed.connect(_on_lock.bind(index))
	_style_button(lock_btn, COLOR_BTN, COLOR_BTN_BORDER)
	lock_btn.add_theme_font_size_override("font_size", 12)
	_slot_lock_buttons.append(lock_btn)
	v.add_child(lock_btn)

	# 悬停放大
	panel.mouse_entered.connect(func(): UIEffects.scale_pop(panel, 1.04, 0.12))
	panel.mouse_exited.connect(func(): UIEffects.scale_reset(panel, 0.12))

	return panel


func _on_buy(index: int) -> void:
	if index < _slot_panels.size():
		var panel: Panel = _slot_panels[index]
		var price_lbl: Label = _slot_price_labels[index]
		UIEffects.shrink_out(panel, 0.25)
		if price_lbl.text != "":
			UIEffects.float_text(self, "-" + price_lbl.text.replace("价格: ", ""), panel.global_position + Vector2(panel.size.x * 0.5 - 20.0, 0.0), COLOR_GOLD, 0.7, 16)
	item_purchased.emit(index)


func _on_lock(index: int) -> void:
	if index < _slot_panels.size():
		UIEffects.pulse_color(_slot_panels[index], COLOR_GOLD, 0.35)
	slot_locked.emit(index)


func _on_sell_weapon(index: int) -> void:
	if index < _weapon_panels.size():
		UIEffects.shake(_weapon_panels[index], 6.0, 0.2)
		UIEffects.fade_out(_weapon_panels[index], 0.25)
	weapon_sold.emit(index)


# ---------- 已装备武器区域 ----------

func _build_owned_weapons_section(parent: VBoxContainer) -> void:
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _create_separator_style())
	parent.add_child(sep)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	parent.add_child(header)

	_owned_section_title = Label.new()
	_owned_section_title.text = "我的武器 (0/%d)" % OWNED_WEAPON_SLOT_COUNT
	_owned_section_title.add_theme_font_size_override("font_size", 20)
	_owned_section_title.add_theme_color_override("font_color", Color(0.8, 0.78, 0.85, 1.0))
	header.add_child(_owned_section_title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	for i in OWNED_WEAPON_SLOT_COUNT:
		row.add_child(_make_owned_weapon_panel(i))


func _make_owned_weapon_panel(index: int) -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(130, 90)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_panels.append(panel)
	_paint_panel(panel, TIER_COLORS[0], false)

	var v := VBoxContainer.new()
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 6
	v.offset_top = 6
	v.offset_right = -6
	v.offset_bottom = -6
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)

	var name_lbl := Label.new()
	name_lbl.text = "—"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_weapon_name_labels.append(name_lbl)
	v.add_child(name_lbl)

	var price_lbl := Label.new()
	price_lbl.text = ""
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_lbl.add_theme_font_size_override("font_size", 11)
	price_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_weapon_price_labels.append(price_lbl)
	v.add_child(price_lbl)

	var sell_btn := Button.new()
	sell_btn.text = "卖出"
	sell_btn.disabled = true
	sell_btn.custom_minimum_size = Vector2(0, 26)
	sell_btn.pressed.connect(_on_sell_weapon.bind(index))
	_style_button(sell_btn, COLOR_BTN, COLOR_BTN_BORDER)
	sell_btn.add_theme_font_size_override("font_size", 11)
	_weapon_sell_buttons.append(sell_btn)
	v.add_child(sell_btn)

	return panel


func _apply_owned_weapons_view(owned: Array, max_weapons: int) -> void:
	var count: int = owned.size()
	var limit: int = clampi(max_weapons, 1, OWNED_WEAPON_SLOT_COUNT)
	if _owned_section_title != null:
		_owned_section_title.text = "我的武器 (%d/%d)" % [count, limit]

	for i in range(_weapon_panels.size()):
		var panel: Panel = _weapon_panels[i]
		var name_lbl: Label = _weapon_name_labels[i]
		var price_lbl: Label = _weapon_price_labels[i]
		var sell_btn: Button = _weapon_sell_buttons[i]

		if i >= limit:
			panel.visible = false
			continue
		panel.visible = true
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE

		if i >= count:
			name_lbl.text = "空枪位"
			name_lbl.add_theme_color_override("font_color", COLOR_TEXT_DIM)
			price_lbl.text = ""
			sell_btn.disabled = true
			sell_btn.text = "卖出"
			_paint_panel(panel, TIER_COLORS[0], false)
			continue

		var info: Dictionary = owned[i]
		var tier: int = int(info.get("tier", 0))
		var color: Color = TIER_COLORS.get(tier, TIER_COLORS[0])
		var wname: String = String(info.get("name", ""))
		name_lbl.text = "%s\n[T%d]" % [wname, tier + 1]
		name_lbl.add_theme_color_override("font_color", color)
		var sell_price: int = int(info.get("sell_price", 0))
		var can_sell: bool = bool(info.get("can_sell", true))
		if can_sell:
			price_lbl.text = "卖价: %d" % sell_price
			sell_btn.disabled = false
			sell_btn.text = "卖出"
		else:
			price_lbl.text = "仅剩 1 把"
			sell_btn.disabled = true
			sell_btn.text = "不可卖"
		_paint_panel(panel, color, false)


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
	var normal := _create_panel_style(bg_color, border_color, 5)
	var hover := _create_panel_style(bg_color.lightened(0.08), border_color.lightened(0.3), 5)
	var pressed := _create_panel_style(bg_color.darkened(0.1), border_color, 5)
	var disabled := _create_panel_style(bg_color.darkened(0.3), border_color.darkened(0.3), 5)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.85, 0.85, 0.85))
	btn.add_theme_color_override("font_disabled_color", Color(0.4, 0.4, 0.45))


func _create_separator_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_BORDER
	style.set_content_margin_all(0)
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

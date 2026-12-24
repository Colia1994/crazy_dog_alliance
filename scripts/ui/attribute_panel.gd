extends Control

signal closed()

const A = preload("res://scripts/ui/arcade.gd")
const Guide = preload("res://scripts/ui/item_guide.gd")
const ICONS = preload("res://scripts/ui/level_up_ui.gd").ICONS
const Stat = GameEnums.Attribute
const NAMES := ["最大生命", "生命回复", "生命窃取", "伤害加成", "近战伤害", "远程伤害", "元素伤害", "攻击速度",
	"暴击率", "工程学", "射程", "护甲", "闪避率", "移动速度", "幸运", "收获"]
const TIPS := [
	"每波满血开战。满血时可抵挡一次首领技能的致命伤害。", "受伤后持续回复，累计满 1 点时生效。", "受伤时命中敌人，有概率回复 1 点生命。",
	"所有武器先计算所属流派的加成，再乘伤害倍率。",
	"强化使用近战加成的武器。", "强化使用远程加成的武器。", "强化使用元素加成的武器。",
	"提高攻速能缩短武器的攻击间隔。", "角色与武器的暴击率相加，合计最高 100%。",
	"强化使用工程加成的武器，如扳手和铆钉枪。", "远程武器获得全额加成，近战和特殊武器获得一半。",
	"每次受到的伤害都会按护甲值调整。", "成功闪避时免受本次伤害。", "影响移动速度，便于躲避攻击和拾取掉落物。",
	"影响商店商品与升级选项的品质。", "每波结束时获得额外材料，负值不会扣除材料。",
]
const SCALING := [Stat.MELEE_DAMAGE, Stat.RANGED_DAMAGE, Stat.ELEMENTAL_DAMAGE, Stat.ENGINEERING]
const SOURCES := ["基础", "角色", "道具", "升级", "套装", "专属", "其他"]

var _attrs: AttributeSystem
var _weapons: Array
var _selected := 0
var _previous: Control
var _buttons: Array[Button] = []
var _values: Array[Label] = []
var _back: Button
var _title: Label
var _total: Label
var _tip: Label
var _limit: Label
var _sources: HBoxContainer
var _outcome: VBoxContainer


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open(attrs: AttributeSystem, weapons: Array, initial: int = 0) -> void:
	if not _back:
		_build_ui()
	if not visible:
		_previous = get_viewport().gui_get_focus_owner()
	_disconnect_stats()
	_attrs = attrs
	_weapons = weapons
	_attrs.attribute_changed.connect(_on_attribute_changed)
	show()
	_refresh(clampi(initial, 0, NAMES.size() - 1))
	_buttons[_selected].grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	_disconnect_stats()
	_weapons = []
	if is_instance_valid(_previous) and _previous.is_visible_in_tree():
		_previous.grab_focus()
	_previous = null
	closed.emit()


func _disconnect_stats() -> void:
	if is_instance_valid(_attrs) and _attrs.attribute_changed.is_connected(_on_attribute_changed):
		_attrs.attribute_changed.disconnect(_on_attribute_changed)
	_attrs = null


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		get_viewport().set_input_as_handled()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		close()


func _build_ui() -> void:
	var veil := ColorRect.new()
	veil.color = Color("100d21fc")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	center.add_child(body)
	var header := Control.new()
	header.custom_minimum_size.y = 58
	body.add_child(header)
	A.label(header, "属性详情", Rect2(0,0,180,58), 35, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	A.label(header, "点选属性查看来源和效果", Rect2(185,4,350,54), 18, A.DIM)
	_back = A.button(header, "返回", Rect2(1004,3,160,52), A.GOLD, false, 19)
	_back.pressed.connect(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	row.add_child(grid)
	for i in NAMES.size():
		var b := A.button(grid, "", Rect2())
		b.custom_minimum_size = Vector2(146, 118)
		A.icon(b, SpriteGenerator.get_sprite(ICONS[i]), Rect2(14,14,43,43))
		A.label(b, Guide.STATS[i], Rect2(69,14,64,43), 20, A.PAPER)
		_values.append(A.label(b, "", Rect2(8,60,130,45), 27, A.MINT, HORIZONTAL_ALIGNMENT_CENTER, true))
		b.focus_entered.connect(_select.bind(i))
		b.pressed.connect(_select.bind(i))
		_buttons.append(b)
	# 焦点只在本页循环，避免方向键或 Tab 选中背后的购买按钮。
	for i in _buttons.size():
		var b := _buttons[i]
		b.focus_neighbor_top = b.get_path_to(_buttons[i-4] if i >= 4 else _back)
		b.focus_neighbor_bottom = b.get_path_to(_buttons[i+4] if i < 12 else _back)
		b.focus_neighbor_left = b.get_path_to(_buttons[i-1] if i % 4 else _buttons[i+3])
		b.focus_neighbor_right = b.get_path_to(_buttons[i+1] if i % 4 != 3 else _buttons[i-3])
		b.focus_previous = b.get_path_to(_buttons[i-1] if i else _back)
		b.focus_next = b.get_path_to(_buttons[i+1] if i < 15 else _back)
	_back.focus_previous = _back.get_path_to(_buttons.back())
	_back.focus_next = _back.get_path_to(_buttons.front())
	_back.focus_neighbor_left = _back.focus_previous
	_back.focus_neighbor_right = _back.focus_next
	var detail := A.panel(row, Rect2(), Color("241e3d"), A.LINE)
	detail.custom_minimum_size = Vector2(520, 508)
	_title = A.label(detail, "", Rect2(26,15,240,55), 28, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_total = A.label(detail, "", Rect2(266,15,228,55), 35, A.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_tip = A.label(detail, "", Rect2(26,67,468,38), 17, A.PAPER)
	var source_panel := A.panel(detail, Rect2(23,119,474,86), A.INK, Color("393055"))
	_sources = HBoxContainer.new()
	A.place(source_panel, _sources, Rect2(5,5,464,76))
	_limit = A.label(detail, "", Rect2(26,210,468,32), 16, A.DIM)
	_outcome = VBoxContainer.new()
	A.place(detail, _outcome, Rect2(26,245,468,244))


func _on_attribute_changed(_stat: int, _value: float) -> void:
	_refresh(_selected)


func _refresh(selected: int) -> void:
	for i in _buttons.size():
		var value := _attrs.get_attribute(i)
		_values[i].text = _format(value, i)
		_tint(_values[i], A.CORAL if value < 0 else (A.MINT if value > 0 else A.DIM))
	_select(selected, true)


func _select(i: int, refresh := false) -> void:
	if i == _selected and not refresh:
		return
	_buttons[_selected].add_theme_stylebox_override("normal", A.box(A.CARD, A.LINE))
	_selected = i
	_buttons[i].add_theme_stylebox_override("normal", A.box(Color("473848"), A.GOLD, 3))
	_back.focus_neighbor_top = _back.get_path_to(_buttons[i])
	_back.focus_neighbor_bottom = _back.focus_neighbor_top
	_title.text = NAMES[i]
	_total.text = _values[i].text
	_tip.text = TIPS[i]
	_render_sources(i)
	_render_effect(i, _attrs.get_attribute(i))


func _num(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")


func _format(value: float, stat: int) -> String:
	return _num(value) + ("%" if stat in Guide.PERCENT else "")


func _tint(label: Label, color: Color) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", color)


func _render_sources(i: int) -> void:
	var parts := [AttributeSystem.BASE_VALUES[i], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var raw: float = parts[0]
	for mod in _attrs._modifiers[i]:
		var source: String = mod.source
		var group := 6
		if source.begins_with("character:") or source.begins_with("apprentice_passive") or source == "gladiator_unique":
			group = 1
		elif source.begins_with("item:"):
			group = 2
		elif source.begins_with("upgrade:"):
			group = 3
		elif source == BuildRules.SOURCE:
			group = 4
		elif source == "keepsake":
			group = 5
		parts[group] += mod.value
		raw += mod.value
	for child in _sources.get_children():
		child.free()
	for n in parts.size():
		if n >= 5 and parts[n] == 0:
			continue
		var number: float = parts[n]
		var tint := A.DIM if number == 0 else (A.MINT if number > 0 else A.CORAL)
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		_sources.add_child(cell)
		A.label(cell, SOURCES[n], Rect2(), 15, A.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		var text := ("+" if n > 0 and number > 0 else "") + _format(number,i)
		A.label(cell, text, Rect2(), 18, tint, HORIZONTAL_ALIGNMENT_CENTER)
	var cap := LevelUpManager.cap_for(i)
	var rule := ""
	if is_finite(cap):
		rule = "上限 " + _format(cap, i)
		if raw > cap:
			rule += "    ·    超出 " + _format(raw - cap, i)
	elif i == Stat.MAX_HP:
		rule = "最低 6 点"
	_limit.text = rule
	_tint(_limit, A.CORAL if raw > cap else A.DIM)


func _render_effect(i: int, value: float) -> void:
	for child in _outcome.get_children():
		child.free()
	var family := SCALING.find(i)
	if family == -1 and i not in [Stat.DAMAGE, Stat.CRIT_CHANCE, Stat.ATTACK_SPEED, Stat.RANGE]:
		_outcome.alignment = BoxContainer.ALIGNMENT_CENTER
		var lines := _example(i, value)
		A.label(_outcome, "实际效果", Rect2(), 16, A.GOLD)
		A.label(_outcome, lines[0], Rect2(), 26, A.MINT, HORIZONTAL_ALIGNMENT_LEFT, true)
		A.label(_outcome, lines[1], Rect2(), 17, A.DIM)
		return
	_outcome.alignment = BoxContainer.ALIGNMENT_BEGIN
	var column := "加成系数   /   单次伤害" if family >= 0 else "单次伤害"
	match i:
		Stat.CRIT_CHANCE: column = "实际暴击率   /   暴击伤害"
		Stat.ATTACK_SPEED: column = "基础间隔 → 当前间隔"
		Stat.RANGE: column = "基础距离 → 当前距离"
	A.label(_outcome, "当前武器    ·    " + column, Rect2(), 17, A.GOLD)
	for slot in _weapons:
		var weapon: WeaponData = slot.data
		if family != -1 and family != weapon.damage_scaling:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_outcome.add_child(row)
		var icon := A.icon(row, SpriteGenerator.get_sprite("icon_" + weapon.id), Rect2())
		icon.custom_minimum_size = Vector2(30, 30)
		var name_label := A.label(row, "%s   T%d" % [weapon.display_name, slot.tier + 1], Rect2(), 17, A.PAPER)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		A.label(row, _weapon_effect(i, value, weapon, slot.tier), Rect2(), 17, A.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	if _outcome.get_child_count() == 1:
		A.label(_outcome, "当前没有使用这项属性的武器", Rect2(), 18, A.DIM)


func _weapon_effect(i: int, value: float, weapon: WeaponData, tier: int) -> String:
	match i:
		Stat.ATTACK_SPEED:
			return "%.2f → %.2f 秒" % [DamageCalculator.cooldown(weapon, tier, null), DamageCalculator.cooldown(weapon, tier, _attrs)]
		Stat.RANGE:
			return "%d → %d 像素" % [roundi(DamageCalculator.reach(weapon, tier, null)), roundi(DamageCalculator.reach(weapon, tier, _attrs))]
		Stat.CRIT_CHANCE:
			var base := weapon.crit_chance[tier] if tier < weapon.crit_chance.size() else 0.0
			var chance := clampf(100.0 * base + value, 0.0, 100.0)
			var hit := DamageCalculator.calculate_damage(weapon, tier, _attrs)
			return "%s%%    /    %s" % [_num(chance), _num(DamageCalculator.apply_crit(hit, weapon))]
	var damage := _num(DamageCalculator.calculate_damage(weapon, tier, _attrs))
	if i in SCALING:
		var factor := weapon.damage_multiplier[tier] if tier < weapon.damage_multiplier.size() else 1.0
		return "×%s    /    %s" % [_num(factor), damage]
	return damage


func _example(i: int, value: float) -> Array:
	match i:
		Stat.MAX_HP:
			return ["每波初始生命为 %s 点" % _num(value), "受伤后最多只能回复到这个数值。"]
		Stat.HP_REGEN:
			return ["每 5 秒回复 %s 点生命" % _num(maxf(0, value)), "满血时停止积累回复量。"]
		Stat.LIFE_STEAL:
			return ["每次命中有 %s%% 概率吸血" % _num(clampf(value, 0, 100)), "两次吸血之间至少间隔 0.2 秒。"]
		Stat.ARMOR:
			var hit := DamageCalculator.apply_armor(10, value)
			return ["受到 10 点伤害时实际扣 %s 点" % _num(hit), "护甲为负数时，受到的伤害增加。"]
		Stat.DODGE:
			return ["每次受击有 %s%% 概率闪避" % _num(maxf(value, 0)), "先判断闪避，再计算护甲减伤。"]
		Stat.SPEED:
			return ["每秒移动 %s 像素" % _num(_attrs.get_move_speed()), "普通移速为每秒 200 像素。"]
		Stat.LUCK:
			var wave := maxi(1, GameManager.current_wave)
			var chance := clampf((wave - 1) * 6.0 + value * 0.5, 0.0, 60.0)
			return ["第 %d 波商店的 T2 抽取概率为 %s%%" % [wave, _num(chance)],
					"传说专武需第 %d 波起、幸运 %d、对应流派属性 %d。" % [ShopManager.Legend.FIRST_WAVE, ShopManager.Legend.LUCK, ShopManager.Legend.SPECIALTY]]
		Stat.HARVESTING:
			return ["波末额外获得 %d 材料" % floori(maxf(value, 0)), "每 1 点收获换 1 材料，小数部分向下取整。"]
	return []

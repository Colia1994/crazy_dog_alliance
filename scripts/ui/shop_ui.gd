extends "res://scripts/ui/screen_page.gd"

signal menu_requested

const A = preload("res://scripts/ui/arcade.gd")
const AttributePanel = preload("res://scripts/ui/attribute_panel.gd")
const LinkPanel = preload("res://scripts/ui/item_link_panel.gd")
const Guide = preload("res://scripts/ui/item_guide.gd")
const SCALING := BuildRules.NAMES
const STATS := Guide.STATS
const PERCENT := Guide.PERCENT
const SCHOOL_ICONS := ["icon_sword", "icon_pistol", "icon_torch", "icon_wrench"]
const SCHOOL_COLORS := Guide.SCHOOL_COLORS
const PAGE_SIZE := 10
const SET_HINT := "同系 2 / 4 件，工程 6 件"

signal item_purchased(index: int)
signal rerolled()
signal next_wave_pressed()
signal slot_locked(index: int)
signal weapon_sold(index: int)
signal merge_requested(index: int)
signal mix_requested(family: int)

class Offer:
	var panel: Panel
	var icon: TextureRect
	var kind: Label
	var badge: Label
	var cost_line: Label
	var title: Label
	var description: Label
	var preview: Label
	var synergy: Label
	var link_button: Button
	var link_summary: Label
	var inspect: Button
	var links: Dictionary
	var item: ItemData
	var lock: Button
	var buy: Button
	var locked := false
	var receipt := ""
	var merge_index := -1
	var reveal: Tween

class Equipped:
	var panel: Panel
	var inspect: Button
	var icon: TextureRect
	var title: Label
	var sell: Button
	var details := ""
	var price := 0
	var sale_loss := ""

class School:
	var summary: Panel
	var title: Label
	var pips: Array[ColorRect] = []
	var current: Label
	var upcoming: Label

var _offers: Array[Offer] = []
var _equipped: Array[Equipped] = []
var _slot_buy_buttons: Array[Button] = []
const Stat := GameEnums.Attribute
const QUICK_STATS := [Stat.MAX_HP, Stat.DAMAGE, Stat.ATTACK_SPEED, Stat.CRIT_CHANCE, Stat.ARMOR, Stat.SPEED]
var _stat_values := {}
var _stat_buttons := {}
var _attrs: AttributeSystem
var _weapon_slots: Array
var _owned_items: Array
var _base_discount := 0
var _attribute_panel := AttributePanel.new()
var _link_panel := LinkPanel.new()
var _bag_link: Button
var _bag_links: Dictionary
var _materials_label: Label
var _change: Label
var _change_tween: Tween
var _balance := -1
var _dog: TextureRect
var _keepsake := preload("res://scripts/ui/keepsake_view.gd").new()
var _hovered := -1
var _reroll_button: Button
var _locking := -1
var _rerolling := false
var _next_wave_button: Button
var _weapons_label: Label
var _wave_label: Label
var _details: Label
var _confirm_sale: Button
var _pending_sale := -1
var _build_button: Button
var _gear_view: Control
var _build_view: Control
var _schools: Array[School] = []
var _all_items: Array = []
var _filter := "全部"
var _filters := {}
var _bag: Array = []
var _bag_badge: Label
var _bag_names: Array[Label] = []
var _bag_count: Array[Label] = []
var _bag_buttons: Array[Button] = []
var _set_hint: Label
var _mix_hint: Label
var _mix_choices: HBoxContainer
var _mix_prompt: Label
var _mix_buttons: Array[Button] = []
var _mix_target := -1
var _bag_title: Label
var _bag_details: Label
var _bag_page: Label
var _prev_page: Button
var _next_page: Button
var _selected_item := 0
var _sections: Array[Callable] = []


func _ready() -> void:
	visible = false
	var bg := ColorRect.new()
	bg.color = Color("181429")
	add_child(bg)
	_fit_screen([bg])
	var menu := A.button(self, "菜单", Rect2(32,18,84,54))
	menu.pressed.connect(func(): menu_requested.emit())
	_dog = A.icon(self,null,Rect2(269,4,40,40))
	A.label(self,"天台小卖部",Rect2(130,8,191,39),25,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_wave_label = A.label(self,"",Rect2(131,44,250,30),16,A.DIM)
	A.place(self,_keepsake,Rect2(334,17,275,56))
	A.icon(self,SpriteGenerator.get_sprite("ui_material"),Rect2(626,26,38,38))
	_materials_label = A.label(self,"",Rect2(670,14,131,60),28,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_change = A.label(self,"",Rect2(549,21,73,44),20,A.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	_reroll_button = A.button(self,"",Rect2(807,18,192,54),A.LINE)
	_reroll_button.tooltip_text = "按 R 换一批，锁住的商品会留下"
	_reroll_button.pressed.connect(_reroll)
	_next_wave_button = A.button(self,"",Rect2(1020,18,212,54),A.GOLD,true,20)
	_next_wave_button.pressed.connect(func(): next_wave_pressed.emit())
	add_child(_attribute_panel)
	add_child(_link_panel)
	visibility_changed.connect(_reset_view)
	# 首波开场后每帧只建一小组，避免把出战的开销整体推给第一次进商店。
	for i in 4:
		_sections.append(_build_offer.bind(i))
	_sections.append_array([_build_gear, _build_stats, _build_loadout, _build_mix, _build_filters, _build_bag])
	GameManager.wave_ended.connect(_finish_setup.unbind(1), CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	if not get_tree().paused:
		_build_section()


func _build_section() -> void:
	var build: Callable = _sections.pop_front()
	build.call()
	if _sections.is_empty():
		set_process(false)
		move_child(_attribute_panel, -1)
		move_child(_link_panel, -1)


func _finish_setup() -> void:
	# 跳波或直接打开商店时，所有按钮仍然当帧可用。
	while not _sections.is_empty():
		_build_section()


func _build_offer(i: int) -> void:
	var offer := Offer.new()
	offer.panel = A.panel(self,Rect2(48+300*i,89,284,319))
	var p := offer.panel
	p.mouse_entered.connect(_preview_offer.bind(i))
	p.mouse_exited.connect(_leave_offer.bind(i))
	offer.inspect = Button.new()
	A.place(p, offer.inspect, Rect2(1,45,282,154))
	offer.inspect.flat = true
	offer.inspect.focus_mode = Control.FOCUS_NONE
	offer.inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	offer.inspect.pressed.connect(_show_offer_links.bind(i))
	for state in ["hover","pressed"]:
		offer.inspect.add_theme_stylebox_override(state,A.box(Color("ffffff09"),A.LINE,0))
	offer.badge = A.label(p,"",Rect2(108,13,82,30),17,A.DIM,HORIZONTAL_ALIGNMENT_LEFT)
	offer.kind = A.label(p,"",Rect2(18,13,91,30),16,A.DIM,HORIZONTAL_ALIGNMENT_LEFT)
	offer.cost_line = A.label(p,"",Rect2(10,144,264,26),16,A.CORAL,HORIZONTAL_ALIGNMENT_CENTER)
	offer.lock = A.button(p,"锁定",Rect2(190,10,80,34),A.LINE,false,17)
	offer.lock.pressed.connect(_lock.bind(i))
	offer.icon = A.icon(p,null,Rect2(117,40,50,50))
	offer.title = A.label(p,"",Rect2(8,90,268,36),23,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
	offer.description = A.label(p,"",Rect2(11,126,262,52),16,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	offer.description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer.description.add_theme_constant_override("line_spacing",0)
	offer.preview = A.label(p,"",Rect2(12,178,260,46),15,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	offer.preview.add_theme_constant_override("line_spacing", 0)
	offer.synergy = A.label(p,"",Rect2(10,224,264,30),15,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	offer.link_button = A.button(p, "", Rect2(14,201,256,44))
	offer.link_button.tooltip_text = "查看每把武器的变化和道具搭配"
	offer.link_button.pressed.connect(_show_offer_links.bind(i))
	offer.link_summary = A.label(offer.link_button,"",Rect2(12,1,216,42),16,A.PAPER)
	A.label(offer.link_button, "›", Rect2(229,1,24,42), 25, A.PAPER)
	offer.buy = A.button(p,"",Rect2(14,256,256,48),A.MINT,true)
	offer.buy.pressed.connect(_buy.bind(i))
	for action in [offer.lock, offer.link_button, offer.buy]:
		action.focus_entered.connect(_preview_offer.bind(i))
		action.focus_exited.connect(_leave_offer.bind(i))
	_slot_buy_buttons.append(offer.buy)
	_offers.append(offer)


func _build_gear() -> void:
	_gear_view = Control.new()
	_build_view = Control.new()
	for view in [_gear_view, _build_view]:
		A.place(self,view,Rect2(0,0,1280,720))
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_view.hide()
	_weapons_label = A.label(_gear_view,"",Rect2(48,470,204,44),18,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(_gear_view,"",Rect2(260,470,972,44),16,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	_confirm_sale = A.button(_gear_view,"",Rect2(1040,472,192,38),A.CORAL,true,16)
	_confirm_sale.hide()
	_confirm_sale.pressed.connect(_sell)
	for i in 6:
		var w := Equipped.new()
		w.panel = A.panel(_gear_view,Rect2(48+i*200,516,184,98))
		w.inspect = A.button(w.panel,"",Rect2(5,4,174,46))
		w.inspect.flat = true
		w.icon = A.icon(w.panel,null,Rect2(10,5,42,42))
		w.title = A.label(w.panel,"",Rect2(59,5,122,42),16)
		w.sell = A.button(w.panel,"",Rect2(10,54,164,34),A.LINE,false,14)
		w.sell.flat = true
		w.sell.add_theme_color_override("font_color", A.DIM)
		for button in [w.inspect, w.sell]:
			button.mouse_entered.connect(_inspect.bind(i))
			button.focus_entered.connect(_inspect.bind(i))
		w.inspect.pressed.connect(_select_equipped.bind(i))
		w.sell.pressed.connect(_request_sale.bind(i))
		_equipped.append(w)


func _build_stats() -> void:
	var strip := A.panel(_gear_view,Rect2(48,633,1184,58))
	strip.add_theme_stylebox_override("panel", A.box(Color("211c36"), A.LINE, 0))
	for column in QUICK_STATS.size():
		var i: int = QUICK_STATS[column]
		var rect := Rect2(56 + column*162,644,141,36)
		var stat := A.button(_gear_view, "", rect)
		stat.flat = true
		stat.tooltip_text = "查看%s的来源和实际效果" % STATS[i]
		stat.pressed.connect(_open_attribute.bind(i))
		_stat_buttons[i] = stat
		A.icon(stat, SpriteGenerator.get_sprite(AttributePanel.ICONS[i]), Rect2(7,5,26,26))
		A.label(stat, STATS[i], Rect2(39,0,42,36), 16, A.DIM)
		_stat_values[i] = A.label(stat, "", Rect2(78,0,58,36), 17, A.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	var all_stats := A.button(_gear_view,"全部属性    ›",Rect2(1048,639,178,46),A.LINE,false,17)
	all_stats.pressed.connect(_open_attribute.bind(Stat.MAX_HP))


func _wallet(materials: int) -> void:
	_materials_label.text = str(materials)
	if _balance >= 0 and materials != _balance:
		var amount := materials - _balance
		_change.text = "%+d" % amount
		_change.add_theme_color_override("font_color", A.MINT if amount > 0 else A.GOLD)
		if _change_tween:
			_change_tween.kill()
		_change.position.y = 27
		_change.modulate.a = 1
		_change_tween = _change.create_tween().set_parallel()
		_change_tween.tween_property(_change, "position:y", 13.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_change_tween.tween_property(_change, "modulate:a", 0.0, 0.24).set_delay(0.52)
	_balance = materials


func _buy(index: int) -> void:
	var o := _offers[index]
	if o.buy.disabled:
		return
	var focused := o.buy.has_focus()
	item_purchased.emit(index)
	# 成功时商店会同步清空商品。焦点落在非消费按钮上，连按不会买走下一件。
	if not o.buy.visible:
		if o.reveal:
			o.reveal.kill()
			o.panel.modulate = Color.WHITE
		Soundtrack.jingle()
		if focused and _build_button.visible:
			_build_button.grab_focus()


func _highlight(index: int, tint: Color) -> void:
	var slot := _equipped[index]
	var fill := A.CARD if slot.inspect.visible else Color("1f1b32")
	slot.panel.add_theme_stylebox_override("panel", A.box(fill.lerp(tint,0.09) if tint.a else fill, tint, 2 if tint.a else 0))


func _preview_offer(index: int) -> void:
	if _pending_sale >= 0 or _build_view.visible or _link_panel.visible or _attribute_panel.visible:
		return
	var offer := _offers[index]
	_hovered = index
	if offer.item:
		_details.text = "%s     %s" % [offer.links.weapon, offer.links.item]
		if offer.synergy.text and not offer.synergy.visible:
			_details.text += "     " + offer.synergy.text
		_details.add_theme_color_override("font_color", A.PAPER)
	elif offer.merge_index >= 0:
		_details.text = "合成会替换下方标出的武器，不占新格子"
		_details.add_theme_color_override("font_color",A.GOLD)
	else:
		_inspect(-1)
	for i in _equipped.size():
		var tint := Color.TRANSPARENT
		if i == offer.merge_index:
			tint = A.GOLD
		elif i < _weapon_slots.size() and not offer.links.is_empty():
			var slot = _weapon_slots[i]
			for row in offer.links.weapons:
				if row.name == slot.data.display_name and row.tier == slot.tier + 1:
					tint = A.MINT if row.dps.y > row.dps.x or row.reach.y > row.reach.x else A.CORAL
					break
		_highlight(i, tint)


func _leave_offer(index: int) -> void:
	if _hovered == index:
		_hovered = -1
		_inspect(-1)


func _input(event: InputEvent) -> void:
	if not visible or _link_panel.visible or _attribute_panel.visible or _pending_sale >= 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		for i in _offers.size():
			var offer := _offers[i]
			if offer.lock.visible and offer.panel.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				offer.lock.pressed.emit()
				return


func _open_attribute(index: int) -> void:
	_cancel_sale()
	_attribute_panel.open(_attrs, _weapon_slots, index)


func _show_offer_links(index: int) -> void:
	_cancel_sale()
	var offer := _offers[index]
	if offer.item:
		_link_panel.open(offer.item, offer.links, offer.synergy.text, false)


# 两个下栏共享上方商品，翻看背包时仍可锁定、刷新和购买。
func _build_loadout() -> void:
	_build_button = A.button(self,"背包与搭配    B",Rect2(48,424,184,42),A.GOLD,false,17)
	_build_button.pressed.connect(_toggle_build)
	_build_button.hide()
	_set_hint = A.label(_build_view,SET_HINT,Rect2(48,480,184,28),16,A.GOLD)
	A.label(_build_view,"合成不增加件数",Rect2(48,507,184,28),15,A.DIM)
	for i in SCALING.size():
		var school := School.new()
		_schools.append(school)
		var x := 248 + 250 * i
		var panel := A.panel(self,Rect2(x,424,234,42))
		panel.hide()
		school.summary = panel
		A.icon(panel,SpriteGenerator.get_sprite(SCHOOL_ICONS[i]),Rect2(12,6,30,30))
		school.title = A.label(panel,"",Rect2(50,4,89,34),17)
		var max_count: int = BuildRules.thresholds(i).back()
		var width := 10 if max_count == 6 else 16
		for n in max_count:
			var pip := ColorRect.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			A.place(panel,pip,Rect2(137 + (width + 4)*n + 5*floori(n/2.0),16,width,10))
			school.pips.append(pip)
		school.current = A.label(_build_view,"",Rect2(x,479,234,28),16,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		school.upcoming = A.label(_build_view,"",Rect2(x,507,234,28),15,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)


func _build_mix() -> void:
	_mix_hint = A.label(_build_view,"",Rect2(48,533,304,36),16,A.DIM)
	_mix_choices = HBoxContainer.new()
	_mix_choices.add_theme_constant_override("separation", 10)
	_mix_choices.alignment = BoxContainer.ALIGNMENT_END
	A.place(_build_view, _mix_choices, Rect2(370,533,850,34))
	_mix_prompt = A.label(_mix_choices,"",Rect2(),16,A.DIM)
	for i in SCALING.size():
		var button := A.button(_mix_choices, SCALING[i], Rect2(), SCHOOL_COLORS[i], false, 16)
		button.custom_minimum_size = Vector2(90,34)
		button.tooltip_text = "提高下批首件武器为%s的概率，获得副系后自动取消。再次点击取消偏好。" % SCALING[i]
		button.pressed.connect(_request_mix.bind(i))
		_mix_buttons.append(button)


func _build_filters() -> void:
	_bag_title = A.label(_build_view,"",Rect2(48,574,164,36),17,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 7)
	A.place(_build_view,bar,Rect2(219,574,777,34))
	for category in ["全部"] + Guide.CATEGORIES:
		var tab := A.button(bar,category,Rect2(),A.LINE,false,16)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_select_filter.bind(category))
		_filters[category] = tab
	_bag_page = A.label(_build_view,"",Rect2(1060,574,112,34),16,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_prev_page = A.button(_build_view,"‹",Rect2(1010,574,50,34),A.LINE,false,22)
	_next_page = A.button(_build_view,"›",Rect2(1182,574,50,34),A.LINE,false,22)
	_prev_page.pressed.connect(_change_page.bind(-1))
	_next_page.pressed.connect(_change_page.bind(1))


func _build_bag() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	A.place(_build_view,row,Rect2(48,619,1184,52))
	for i in PAGE_SIZE:
		var button := A.button(row,"",Rect2())
		button.custom_minimum_size = Vector2(111,52)
		A.icon(button,null,Rect2(6,10,32,32))
		_bag_count.append(A.label(button,"",Rect2(42,25,62,22),14,A.DIM,HORIZONTAL_ALIGNMENT_CENTER))
		_bag_names.append(A.label(button,"",Rect2(39,3,68,24),15,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER))
		button.mouse_entered.connect(_inspect_item.bind(i))
		button.focus_entered.connect(_inspect_item.bind(i))
		button.pressed.connect(_open_bag_item.bind(i))
		_bag_buttons.append(button)
	_bag_badge = A.label(_build_view,"",Rect2(48,681,94,30),16,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_bag_details = A.label(_build_view,"",Rect2(155,676,652,40),17,A.PAPER)
	_bag_link = A.button(_build_view, "", Rect2(816,678,416,36), A.LINE, false, 15)
	_bag_link.clip_text = true
	_bag_link.pressed.connect(_show_bag_links)


func _open_bag_item(index: int) -> void:
	_inspect_item(index)
	_show_bag_links()


func _show_bag_links() -> void:
	if _bag_link.visible:
		_link_panel.open(_bag[_selected_item].data, _bag_links, "", true)


func _reset_view() -> void:
	if visible:
		_finish_setup()
	_attribute_panel.close()
	if _link_panel.visible:
		_link_panel.close()
	_cancel_sale()
	_hovered = -1
	_selected_item = 0
	if _filter != "全部":
		_filter = "全部"
		_filter_items()
	if not visible:
		_balance = -1
		_change.text = ""
	_build_view.hide()
	_gear_view.show()
	_update_build_title()


func _update_build_title() -> void:
	if _build_view.visible:
		_build_button.text = "返回装备    Esc"
	elif _mix_target >= 0:
		_build_button.text = "道具 · 副系%s   B" % SCALING[_mix_target]
	elif _mix_choices.visible:
		_build_button.text = "背包与副系    B"
	else:
		_build_button.text = "搭配与道具    B"


func _request_mix(family: int) -> void:
	mix_requested.emit(-1 if _mix_target == family else family)


func _toggle_build() -> void:
	_cancel_sale()
	_build_view.visible = not _build_view.visible
	_gear_view.visible = not _build_view.visible
	_update_build_title()
	_build_button.grab_focus()
	if _build_view.visible:
		_refresh_bag()


func _fit_label(label: Label, caption: String, px: int) -> void:
	var font := label.get_theme_font("font")
	while px > 12 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > label.size.x:
		px -= 1
	label.add_theme_font_size_override("font_size",px)
	label.text = caption


func _refresh_build(build: Dictionary, limit: int) -> void:
	var sets: Array = build.get("sets", [])
	_build_button.visible = not build.is_empty()
	if build.is_empty():
		_reset_view()
	for i in _schools.size():
		var school := _schools[i]
		var shown := i < sets.size()
		school.summary.visible = shown
		school.current.visible = shown
		school.upcoming.visible = shown
		if not shown:
			continue
		var row: Dictionary = sets[i]
		var tint: Color = SCHOOL_COLORS[i]
		school.title.text = "%s   ×%d" % [row.name, row.count]
		school.title.add_theme_color_override("font_color",tint if row.count > 0 else A.DIM)
		for j in school.pips.size():
			school.pips[j].color = tint if j < row.count else A.LINE
		school.summary.add_theme_stylebox_override("panel",
			A.box(Color("211c36").lerp(tint,0.09 if row.count >= 2 else 0.0),tint.darkened(0.24),1 if row.count >= 2 else 0))
		var active: String = row.active if not row.active.is_empty() else "未激活"
		school.current.add_theme_color_override("font_color",A.MINT if not row.active.is_empty() else A.DIM)
		_fit_label(school.current,active,16)
		_fit_label(school.upcoming,row.next,15)
		if limit == 1:
			school.current.text = "已装备" if row.count > 0 else "未装备"
			school.upcoming.text = "无法激活套装"
		school.summary.tooltip_text = school.current.text + "\n" + school.upcoming.text
	var mixed := bool(build.get("mixed", false))
	_mix_hint.text = ("混搭生效" if mixed else "两系各装备 2 把") + "    ·    伤害 +%d%%" % BuildRules.MIX_DAMAGE
	_mix_hint.add_theme_color_override("font_color", A.MINT if mixed else A.DIM)
	var options: Array = build.get("mix_options", [])
	_mix_target = build.get("mix_target", -1)
	_mix_choices.visible = not options.is_empty()
	_mix_prompt.text = "下次想找哪一系？" if _mix_target < 0 else "再按一次取消"
	for i in _mix_buttons.size():
		var button := _mix_buttons[i]
		button.visible = i in options
		if not button.visible:
			continue
		button.text = SCALING[i] + ("优先" if _mix_target == i else "")
		A.style(button, SCHOOL_COLORS[i], _mix_target == i)
	_update_build_title()
	_all_items = build.get("bag", [])
	_filter_items()
	if _build_view.visible:
		_refresh_bag()


func _select_filter(category: String) -> void:
	_filter = category
	_selected_item = 0
	_filter_items()
	_refresh_bag()


func _filter_items() -> void:
	var totals := {"全部":_all_items.size()}
	for item in _all_items:
		var category: String = item.get("category", "通用")
		totals[category] = totals.get(category, 0) + 1
	if not totals.has(_filter):
		_filter = "全部"
		_selected_item = 0
	_bag = _all_items if _filter == "全部" else _all_items.filter(
			func(item): return item.get("category") == _filter)
	for category in _filters:
		var tab: Button = _filters[category]
		tab.disabled = not totals.has(category)
		tab.text = "%s  %d" % [category, totals.get(category, 0)]
		var tint := A.GOLD if category == "全部" else Guide.color(category)
		A.style(tab, tint if category == _filter else A.LINE, category == _filter)
		if category != _filter:
			tab.add_theme_color_override("font_color",tint)


func _change_page(step: int) -> void:
	var target := _selected_item - _selected_item % PAGE_SIZE + step * PAGE_SIZE
	if target < 0 or target >= _bag.size():
		return
	_selected_item = target
	_refresh_bag()
	_bag_buttons[0].grab_focus()


func _refresh_bag() -> void:
	_selected_item = clampi(_selected_item,0,maxi(0,_bag.size()-1))
	var page := floori(_selected_item / float(PAGE_SIZE))
	var pages := ceili(_bag.size() / float(PAGE_SIZE))
	_bag_title.text = "持有道具   %d 种" % _all_items.size()
	_bag_page.text = "%d / %d" % [page+1, pages]
	for control in [_bag_page,_prev_page,_next_page]:
		control.visible = pages > 1
	_prev_page.disabled = page == 0
	_next_page.disabled = page+1 >= pages
	for i in PAGE_SIZE:
		var button := _bag_buttons[i]
		var index := page * PAGE_SIZE + i
		button.visible = index < _bag.size()
		if button.visible:
			var item: Dictionary = _bag[index]
			button.get_child(0).texture = SpriteGenerator.get_sprite("item_" + item.id)
			_fit_label(_bag_names[i], item.name, 15)
			var category: String = item.get("category","通用")
			_bag_names[i].add_theme_color_override("font_color", A.TIERS[item.get("tier",0)])
			_bag_count[i].text = "%s ×%d" % [category,item.count]
			_bag_count[i].add_theme_color_override("font_color",Guide.color(category))
			button.tooltip_text = "%s  ·  %s道具\n%s" % [item.name, category, item.description]
	_bag_badge.visible = not _bag.is_empty()
	_bag_link.hide()
	if _bag.is_empty():
		_bag_details.text = "尚未买入道具"
	else:
		_inspect_item(_selected_item % PAGE_SIZE)


func _inspect_item(index: int) -> void:
	if not _bag_buttons[index].visible:
		return
	# 同一次点击可依次触发悬停、聚焦、按下。背包内容变化时 _refresh_bag 会先隐藏详情。
	if _bag_link.visible and index == _selected_item % PAGE_SIZE:
		return
	_selected_item = _selected_item - _selected_item % PAGE_SIZE + index
	var item: Dictionary = _bag[_selected_item]
	_badge(_bag_badge,item.get("category","通用"),"道具")
	_bag_link.visible = item.has("data")
	if _bag_link.visible:
		_bag_links = LinkPanel.Links.describe(item.data, _attrs, _weapon_slots, _owned_items, true, _base_discount)
		_bag_link.text = "%s  ·  %s    ›" % [_bag_links.weapon, _bag_links.item]
		A.style(_bag_link, A.MINT if _bag_links.benefit or _bag_links.stack else A.LINE)
	var cap: int = item.get("max_stack",-1)
	var amount := "×%d" % item.count + ("/%d" % cap if cap > 0 else "")
	_fit_label(_bag_details,"%s  %s     /     %s" % [item.name,amount,item.description],17)
	for i in _bag_buttons.size():
		A.style(_bag_buttons[i],A.MINT if index == i else A.LINE)


func refresh(slots: Array, materials: int, cost: int, hints: Array, owned: Array,
		limit: int, attrs: AttributeSystem, build: Dictionary = {}) -> void:
	_finish_setup()
	_cancel_sale()
	_refresh_reroll(slots, materials, cost)
	# 锁定和刷新只改变局部内容。购买、卖出和换波仍完整更新装备、属性及联动。
	if _locking >= 0 and _balance == materials:
		_update_lock(_offers[_locking], slots[_locking].is_locked)
		return
	_wallet(materials)
	_attrs = attrs
	_weapon_slots = build.get("weapon_slots", [])
	_base_discount = build.get("base_discount", 0)
	_owned_items = build.get("owned_items", [])
	var offers: Array = build.get("offers", [])
	var held_effects := {}
	for i in _offers.size():
		_render_offer(_offers[i], slots[i], materials, hints[i], attrs, offers[i] if i < offers.size() else "", held_effects)
	if _rerolling:
		if _hovered >= 0:
			_preview_offer(_hovered)
		return
	_refresh_build(build, limit)
	_set_hint.text = "单武器模式" if limit == 1 else SET_HINT
	_mix_hint.visible = limit > 1
	var sales: Array = build.get("sales", [])
	var dog := GameManager.current_character
	_dog.texture = SpriteGenerator.get_sprite("dog_" + (dog.id if dog else "well_rounded"))
	_keepsake.display(dog.id if dog else "well_rounded", build.get("keepsake",{}))
	_wave_label.text = "%s   Lv.%d     第 %d 波结束" % [dog.display_name if dog else "大黄",GameManager.current_level,GameManager.current_wave]
	_next_wave_button.text = "迎战首领   →" if GameManager.current_wave == 19 else "下一波    →"
	_weapons_label.text = "武器     %d / %d" % [owned.size(),limit]
	var selected := -1
	for i in _equipped.size():
		var w := _equipped[i]
		w.panel.visible = i < limit
		w.inspect.visible = i < owned.size()
		w.sell.visible = i < owned.size()
		w.icon.visible = w.sell.visible
		if i >= owned.size():
			w.sell.disabled = true
			w.details = ""
			w.title.text = "空位"
			w.title.position = Vector2(74,25)
			w.title.add_theme_color_override("font_color",A.DIM)
			continue
		var item: Dictionary = owned[i]
		w.icon.texture = SpriteGenerator.get_sprite("icon_" + item.id)
		w.title.position = Vector2(59,5)
		w.title.text = "%s  T%d" % [item.name,item.tier+1]
		w.title.add_theme_color_override("font_color",A.TIERS[item.tier])
		w.price = item.sell_price
		w.sale_loss = sales[i] if i < sales.size() else ""
		var data: WeaponData = item.get("data")
		w.details = _weapon_details(data, item.tier, attrs) if data else w.title.text
		w.sell.disabled = not item.can_sell
		w.sell.tooltip_text = "只剩这一把，得留着防身" if w.sell.disabled else "卖出前会再次确认"
		w.sell.text = "卖出   +%d" % w.price if item.can_sell else "最后一把"
		if w.inspect.has_focus() or w.sell.has_focus():
			selected = i
	_inspect(selected)
	if _hovered >= 0:
		_preview_offer(_hovered)
	for i in QUICK_STATS:
		var value := attrs.get_attribute(i)
		_stat_values[i].text = "%d%s" % [value,"%" if i in PERCENT else ""]
		_stat_values[i].add_theme_color_override("font_color",A.CORAL if value < 0 else (A.MINT if value > 0 else A.DIM))

func _refresh_reroll(slots: Array, materials: int, cost: int) -> void:
	_reroll_button.text = "R    刷新    %d 材料" % cost if cost else "免费刷新"
	var all_locked := slots.all(func(s): return s.is_locked)
	_reroll_button.disabled = materials < cost or all_locked
	if all_locked:
		_reroll_button.text = "全部已锁定"
	elif materials < cost:
		_reroll_button.text = "刷新   %d   ·   差 %d" % [cost, cost - materials]


func _update_lock(o: Offer, locked: bool) -> void:
	o.locked = locked
	o.lock.flat = not locked
	o.lock.text = "已锁定" if locked else "锁定"
	o.lock.tooltip_text = "再点一次解锁" if locked else "右键也能锁定，刷新和下一波都保留原价"
	A.style(o.lock,A.GOLD if locked else A.LINE,locked)


func _render_offer(o: Offer, slot, materials: int, hint: String, attrs: AttributeSystem,
		synergy: String, held_effects: Dictionary) -> void:
	var data: Resource = slot.item_data
	o.item = data as ItemData
	o.merge_index = -1
	o.links = {}
	for child in o.panel.get_children():
		child.visible = data != null
	if data == null:
		o.locked = false
		o.buy.disabled = true
		o.icon.visible = true
		o.icon.modulate.a = 0.62
		o.icon.position = Vector2(110,63)
		o.icon.size = Vector2(64,64)
		o.title.position = Vector2(8,133)
		o.title.size.x = 268
		o.preview.position.y = 181
		o.preview.size.y = 38
		o.preview.remove_theme_stylebox_override("normal")
		o.title.visible = true
		o.preview.visible = true
		o.preview.text = o.receipt
		o.preview.add_theme_color_override("font_color",A.MINT)
		o.panel.add_theme_stylebox_override("panel",A.box(A.INK,A.LINE,0))
		return
	o.cost_line.hide()
	o.preview.text = ""
	o.description.text = ""
	o.link_button.visible = not slot.is_weapon
	o.inspect.visible = not slot.is_weapon
	o.icon.position = Vector2(29,43)
	o.icon.size = Vector2(72,72)
	o.title.position = Vector2(99,61)
	o.title.size.x = 166
	o.description.position.y = 116
	o.description.size.y = 54
	o.description.add_theme_font_size_override("font_size",17)
	o.preview.position.y = 170
	o.preview.size.y = 50 if slot.is_weapon else 30
	o.synergy.position.y = 220 if slot.is_weapon else 170
	o.synergy.size.y = 30
	o.synergy.add_theme_color_override("font_color", A.DIM)
	o.preview.remove_theme_stylebox_override("normal")
	o.preview.add_theme_font_size_override("font_size",16)
	_fit_label(o.synergy, synergy, 17)
	o.icon.modulate.a = 1.0
	var tint: Color = A.TIERS[slot.item_tier]
	var surface := A.box(A.CARD.lerp(tint, 0.035 + slot.item_tier * 0.022), tint, 0, 3)
	surface.border_width_top = 4
	o.panel.add_theme_stylebox_override("panel",surface)
	o.title.add_theme_color_override("font_color", tint)
	o.title.add_theme_color_override("font_outline_color", tint)
	o.kind.add_theme_color_override("font_color",tint)
	o.kind.tooltip_text = A.RARITY[slot.item_tier]
	_update_lock(o, slot.is_locked)
	o.title.text = data.display_name
	var tier: int = slot.item_tier
	var merging := hint.begins_with("合成")
	if merging:
		o.merge_index = _weapon_slots.find_custom(func(w): return w.data.id == data.id and w.tier == tier)
	o.receipt = "已合成   T%d" % (tier + 2) if merging else "已买下"
	o.buy.disabled = materials < slot.price or (not merging and hint != "")
	var action := "合成" if merging else "买下"
	o.buy.text = "%s    %d 材料" % [action,slot.price]
	if materials < slot.price:
		o.buy.text = "%s  %d    ·    差 %d 材料" % [action,slot.price,slot.price - materials]
	if not merging and hint != "":
		o.buy.text = "先卖一把武器" if hint == "武器槽已满" else hint
	A.style(o.buy, A.GOLD if merging else A.MINT, true)
	o.buy.add_theme_color_override("font_disabled_color", A.DIM)
	o.preview.add_theme_color_override("font_color",A.MINT if merging or hint == "" else A.CORAL)
	o.description.text = data.description
	o.preview.text = hint
	if slot.is_weapon:
		_badge(o.badge, SCALING[data.damage_scaling], "武器")
		o.kind.text = "%s  T%d" % [A.RARITY[tier],tier+1]
		o.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var damage := DamageCalculator.calculate_damage(data,tier,attrs)
		var cd := DamageCalculator.cooldown(data,tier,attrs)
		var reach := roundi(DamageCalculator.reach(data,tier,attrs))
		var unit := _damage_unit(data)
		if merging:
			o.kind.text = "T%d → T%d" % [tier+1,tier+2]
			o.kind.tooltip_text = "%s合成%s" % [A.RARITY[tier], A.RARITY[tier+1]]
			var next_damage := DamageCalculator.calculate_damage(data, tier + 1, attrs)
			var next_cd := DamageCalculator.cooldown(data, tier + 1, attrs)
			var next_reach := roundi(DamageCalculator.reach(data, tier + 1, attrs))
			o.description.text += "\n%s   %.1f → %.1f" % [unit, damage, next_damage]
			o.preview.text = "间隔   %.2f → %.2f 秒\n距离   %d → %d" % [cd, next_cd, reach, next_reach]
		else:
			o.description.text += "\n%s %.1f      每 %.2f 秒" % [unit,damage,cd]
			if hint.is_empty():
				o.preview.text = "攻击距离   %d" % reach
				if synergy.begins_with("激活"):
					o.preview.text += "    /    未计入新搭配"
	else:
		_render_item(o, data, tier, attrs, hint, held_effects)


func _badge(label: Label, category: String, suffix: String) -> void:
	label.text = category + suffix
	label.add_theme_color_override("font_color",A.DIM)


func _render_item(o: Offer, item: ItemData, tier: int, attrs: AttributeSystem, hint: String,
		held_effects: Dictionary) -> void:
	_badge(o.badge, item.category, "道具")
	o.kind.text = "%s  T%d" % [A.RARITY[tier],tier + 1]
	o.icon.texture = SpriteGenerator.get_sprite("item_" + item.id)
	o.links = LinkPanel.Links.describe(item, attrs, _weapon_slots, _owned_items, false, _base_discount, held_effects)
	# 货架只放一行联动摘要，查看详情时再列出每把武器的数值。
	o.link_button.add_theme_stylebox_override("normal", A.box(A.INK.lightened(0.035), A.LINE, 0))
	var line := "暂无联动"
	var tint := A.DIM
	if o.links.stack:
		line = o.links.item
		tint = A.PAPER
	elif o.links.benefit or not o.links.weapons.is_empty():
		line = o.links.weapon
		tint = A.MINT if o.links.benefit else A.CORAL
	elif o.links.item != "暂无道具联动":
		line = o.links.item
	if o.links.stack and o.links.benefit:
		var others := "等%d件" % o.links.partners.size() if o.links.partners.size() > 1 else ""
		line = "联动   %d把武器、%s%s" % [o.links.weapons.size(),o.links.partners[0],others]
	_fit_label(o.link_summary,line,17)
	o.link_summary.add_theme_color_override("font_color", tint)
	var effect := Guide.effects(item, attrs)
	o.description.text = effect.gain
	if effect.gain.length() < 15:
		o.description.add_theme_font_size_override("font_size",18)
	if not effect.cost.is_empty():
		o.description.size.y = 28
		o.cost_line.text = "代价   " + effect.cost
		o.cost_line.show()
	if hint.is_empty():
		_fit_label(o.preview, effect.preview, 17)
	# 一行只显示一项决策信息。持有数量和完整搭配留给详情。
	o.synergy.visible = not item.pair_bonus.is_empty()
	o.preview.visible = not o.synergy.visible
	if o.synergy.visible:
		o.synergy.add_theme_color_override("font_color", A.MINT if o.synergy.text.begins_with("买入即激活") else A.GOLD)
	elif hint.is_empty():
		o.preview.add_theme_color_override("font_color", A.DIM)


func _damage_unit(data: WeaponData) -> String:
	return "每发伤害" if data.id == "shotgun" else "伤害"

func _weapon_details(data: WeaponData, tier: int, attrs: AttributeSystem) -> String:
	return "%s T%d    /    %s    ·    %s %.1f    ·    间隔 %.2f 秒    ·    距离 %d" % [
		data.display_name, tier + 1, data.description, _damage_unit(data),
		DamageCalculator.calculate_damage(data, tier, attrs), DamageCalculator.cooldown(data, tier, attrs),
		roundi(DamageCalculator.reach(data, tier, attrs))]

func _inspect(index: int) -> void:
	if _pending_sale >= 0:
		return
	if index >= 0:
		_hovered = -1
	var final_shop := GameManager.current_wave == GameManager.max_waves - 1
	if index >= 0:
		_details.text = _equipped[index].details
		_details.add_theme_color_override("font_color", A.MINT)
	elif final_shop:
		_details.text = "满血能扛一次致命重击。熔印爆发前走出火圈，地裂先斜移，再回十字线。"
		_details.add_theme_color_override("font_color", A.GOLD)
	else:
		_details.text = "右键锁定商品，下波还能买"
		_details.add_theme_color_override("font_color", A.DIM)
	for i in _equipped.size():
		_highlight(i, A.MINT if i == index else Color.TRANSPARENT)

func _select_equipped(index: int) -> void:
	_cancel_sale()
	_inspect(index)

# Confirm away from the original button. A double click there cancels instead of selling.
func _request_sale(index: int) -> void:
	var w := _equipped[index]
	if w.sell.disabled:
		return
	var cancel := _pending_sale == index
	_select_equipped(index)
	if cancel:
		return
	_pending_sale = index
	_details.text = "卖出 %s？" % w.title.text
	if not w.sale_loss.is_empty():
		_details.text += "    " + w.sale_loss
	_details.size.x = 760
	_details.add_theme_color_override("font_color", A.CORAL if not w.sale_loss.is_empty() else A.PAPER)
	w.sell.text = "取消卖出   Esc"
	w.sell.focus_next = w.sell.get_path_to(_confirm_sale)
	_confirm_sale.text = "确认卖出   +%d 材料" % w.price
	_confirm_sale.show()

func _cancel_sale() -> void:
	if _pending_sale < 0:
		return
	var w := _equipped[_pending_sale]
	_pending_sale = -1
	w.sell.text = "卖出   +%d" % w.price
	w.sell.focus_next = NodePath()
	_details.size.x = 972
	_confirm_sale.hide()
	_inspect(-1)

func _sell() -> void:
	if _pending_sale < 0:
		return
	var index := _pending_sale
	_cancel_sale()
	weapon_sold.emit(index)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and not event.is_command_or_control_pressed():
		if _pending_sale < 0 and not _reroll_button.disabled:
			get_viewport().set_input_as_handled()
			_reroll_button.pressed.emit()
		return
	if _build_button.visible and ((event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B)
			or (_build_view.visible and event.is_action_pressed("ui_cancel"))):
		get_viewport().set_input_as_handled()
		_toggle_build()
	elif _pending_sale >= 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_select_equipped(_pending_sale)
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		menu_requested.emit()

func _lock(index: int) -> void:
	_locking = index
	slot_locked.emit(index)
	_locking = -1


func _reroll() -> void:
	if _reroll_button.disabled:
		return
	_rerolling = true
	rerolled.emit()
	_rerolling = false
	_reveal_offers(true)

func _reveal_offers(unlocked_only: bool) -> void:
	for offer in _offers:
		if unlocked_only and offer.locked:
			continue
		if offer.reveal != null:
			offer.reveal.kill()
		offer.panel.modulate = Color(1, 1, 1, 0.85)
		offer.reveal = offer.panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		offer.reveal.tween_property(offer.panel, "modulate", Color.WHITE, 0.07)

func show_animated() -> void:
	visible = true
	_reveal_offers(false)
	if _build_button.visible:
		_build_button.grab_focus()

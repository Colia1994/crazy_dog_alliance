extends "res://scripts/ui/screen_page.gd"

signal menu_requested

const A = preload("res://scripts/ui/arcade.gd")
const Art := preload("res://scripts/ui/shop_art.gd")
const AttributePanel = preload("res://scripts/ui/attribute_panel.gd")
const LinkPanel = preload("res://scripts/ui/item_link_panel.gd")
const Guide = preload("res://scripts/ui/item_guide.gd")
const SCALING := BuildRules.NAMES
const STATS := Guide.STATS
const PERCENT := Guide.PERCENT
const SCHOOL_ICONS := ["icon_sword", "icon_pistol", "icon_torch", "icon_wrench"]
const SCHOOL_COLORS := Guide.SCHOOL_COLORS
const OFFER_ICON := Rect2(19,59,84,84)
const OFFER_TITLE := Rect2(119,60,161,42)
const PAGE_SIZE := 10
const SET_HINT := "同系 2 / 4 件，近战、元素和工程还有 6 件奖励"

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
	var price: Label
	var coin: TextureRect
	var locked := false
	var tier := 0
	var receipt := ""
	var reveal: Tween

class Equipped:
	var panel: Panel
	var inspect: Button
	var icon: TextureRect
	var merge_tier := -1
	var school: Label
	var title: Label
	var sell: Button
	var merge: Button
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
# 每个按钮持有自己的样式，锁和价格的内边距不能共用。记录上次配色，不缓存商品或购买状态。
var _button_styles: Dictionary[Button, Array] = {}
var _gear_emphasis := false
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
var _toolbar := Control.new()
var _veil := ColorRect.new()
var _shelf_hint: Label
var _gear_button: Button
var _weapon_view: Panel
var _gear_back: Button
var _build_back: Button
var _confirm_merge: Button
var _pending_weapon := -1
var _pocket_icons: Array[TextureRect] = []
var _pocket_names: Array[Label] = []
var _overflow: Label
var _reroll_button: Button
var _rerolling := false
var _next_wave_button: Button
var _weapons_label: Label
var _wave_label: Label
var _details: Label
var _confirm_sale: Button
var _build_button: Button
var _gear_view: Control # 主货架下方的武器、道具和属性入口。
var _build_view: Panel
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
var _guard_hint: Label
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
	var bg := preload("res://scripts/ui/shop_sky.gd").new()
	add_child(bg)
	_toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toolbar)
	_toolbar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color("09071be3")
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.hide()
	add_child(_veil)
	_fit_screen([bg, _veil])
	var menu := A.button(_toolbar, "菜单", Rect2(30,18,82,58),Color("667696"))
	menu.pressed.connect(func(): menu_requested.emit())
	_dog = A.icon(_toolbar,null,Rect2(132,12,68,68))
	A.label(_toolbar,"天台小卖部",Rect2(211,8,175,41),28,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_wave_label = A.label(_toolbar,"",Rect2(212,49,206,32),19,Art.MUTED)
	A.place(_toolbar,_keepsake,Rect2(424,18,275,56))
	A.icon(_toolbar,SpriteGenerator.get_sprite("ui_material"),Rect2(704,26,42,42))
	_materials_label = A.label(_toolbar,"",Rect2(752,16,100,60),31,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_change = A.label(_toolbar,"",Rect2(633,21,66,44),20,A.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	_reroll_button = A.button(_toolbar,"",Rect2(856,17,174,60),Color("8498bf"),false,19)
	_reroll_button.pressed.connect(_reroll)
	_next_wave_button = A.button(_toolbar,"",Rect2(1048,17,202,60),A.GOLD,true,22)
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
	offer.panel = A.panel(self, Rect2(30 + 310*i, 96, 290, 406))
	var p := offer.panel
	p.draw.connect(_draw_offer.bind(offer))
	offer.inspect = Button.new()
	A.place(p, offer.inspect, Rect2(4,57,282,200))
	offer.inspect.flat = true
	offer.inspect.focus_mode = Control.FOCUS_NONE
	offer.inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	offer.inspect.pressed.connect(_show_offer_links.bind(i))
	for state in ["hover","pressed"]:
		offer.inspect.add_theme_stylebox_override(state,A.box(Color("ffffff09"),A.LINE,0))
	offer.badge = A.label(p,"",Rect2(55,12,88,36),19,A.INK)
	offer.lock = A.button(p,"锁定",Rect2(178,6,103,50),Art.MUTED,false,20)
	offer.lock.pressed.connect(_lock.bind(i))
	offer.lock.draw.connect(_draw_lock.bind(offer))
	offer.icon = A.icon(p,null,OFFER_ICON)
	offer.title = A.label(p,"",OFFER_TITLE,27,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	offer.kind = A.label(p,"",Rect2(139,103,109,32),18)
	offer.description = A.label(p,"",Rect2(11,162,268,54),18,Art.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	offer.description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer.description.add_theme_constant_override("line_spacing",0)
	offer.cost_line = A.label(p,"",Rect2(11,190,268,27),18,Color("ffaeb0"),HORIZONTAL_ALIGNMENT_CENTER)
	offer.preview = A.label(p,"",Rect2(11,219,268,54),18,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
	offer.preview.add_theme_constant_override("line_spacing", 0)
	offer.synergy = A.label(p,"",Rect2(11,279,268,36),18,A.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	offer.synergy.add_theme_constant_override("line_spacing",0)
	offer.link_button = A.button(p, "", Rect2(14,264,262,52))
	offer.link_button.pressed.connect(_show_offer_links.bind(i))
	offer.link_button.draw.connect(_draw_link.bind(offer))
	offer.link_summary = A.label(offer.link_button,"",Rect2(37,1,201,50),18,A.PAPER)
	A.label(offer.link_button, "›", Rect2(239,0,22,50), 26, Art.MUTED)
	offer.buy = A.button(p,"",Rect2(14,330,262,62),A.MINT,true,22)
	offer.buy.pressed.connect(_buy.bind(i))
	offer.coin = A.icon(offer.buy,SpriteGenerator.get_sprite("ui_material"),Rect2(160,15,32,32))
	offer.price = A.label(offer.buy,"",Rect2(193,0,57,62),23,A.INK,HORIZONTAL_ALIGNMENT_CENTER)
	_slot_buy_buttons.append(offer.buy)
	_offers.append(offer)


func _draw_offer(o: Offer) -> void:
	if o.badge.visible:
		Art.header(o.panel, o.item == null, o.tier)


func _draw_link(o: Offer) -> void:
	if o.links.benefit or o.links.stack:
		Art.link_icon(o.link_button)


func _build_gear() -> void:
	_gear_view = Control.new()
	A.place(self, _gear_view, Rect2(Vector2.ZERO, DESIGN))
	_gear_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf_hint = A.label(_gear_view, "", Rect2(30,507,1220,41), 19, Art.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_gear_button = A.button(_gear_view, "", Rect2(30,553,348,68), Art.BLADE, false, 21)
	_entry_style(_gear_button, true)
	_gear_button.draw.connect(Art.emblem.bind(_gear_button,Vector2(34,34),true,Art.BLADE,Art.NIGHT))
	_gear_button.pressed.connect(_open_gear)
	# 遮罩吸收所有弹窗外的点击。两页共用同一层，联动和属性详情始终在上一层。
	move_child(_veil, -1)
	_weapon_view = A.panel(self, Rect2(96,68,1088,584), Color("221d39"), Color("827499"))
	_weapon_view.hide()
	_weapons_label = A.label(_weapon_view,"",Rect2(30,22,238,60),27,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.label(_weapon_view,"同名同级的两把武器可以合并",Rect2(279,22,604,60),19,A.DIM)
	_gear_back = A.button(_weapon_view,"返回商店",Rect2(894,22,164,58),A.GOLD,false,20)
	_gear_back.pressed.connect(_close_inventory)
	_details = A.label(_weapon_view,"",Rect2(30,480,1028,76),19,A.PAPER)
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_sale = A.button(_weapon_view,"",Rect2(810,484,246,68),A.CORAL,true,19)
	_confirm_sale.hide()
	_confirm_sale.pressed.connect(_commit_change.bind(false))
	_confirm_merge = A.button(_weapon_view,"",Rect2(810,484,246,68),A.GOLD,true,19)
	_confirm_merge.hide()
	_confirm_merge.pressed.connect(_commit_change.bind(true))
	for i in 6:
		var w := Equipped.new()
		w.panel = A.panel(_weapon_view,Rect2(30+(i%3)*348,102+floori(i/3.0)*184,332,170))
		w.inspect = A.button(w.panel,"",Rect2(6,5,320,84))
		w.inspect.flat = true
		w.icon = A.icon(w.panel,null,Rect2(16,12,70,70))
		w.title = A.label(w.panel,"",Rect2(97,10,222,39),22)
		w.school = A.label(w.panel,"",Rect2(98,49,218,31),19,A.DIM)
		w.merge = A.button(w.panel,"",Rect2(12,99,153,58),A.GOLD,true,18)
		w.sell = A.button(w.panel,"",Rect2(176,99,144,58),Color("ff95a7"),false,18)
		for button in [w.inspect, w.merge, w.sell]:
			button.mouse_entered.connect(_inspect.bind(i))
			button.focus_entered.connect(_inspect.bind(i))
		w.inspect.pressed.connect(_select_equipped.bind(i))
		w.sell.pressed.connect(_request_change.bind(i, false))
		w.merge.pressed.connect(_request_change.bind(i, true))
		_equipped.append(w)


func _build_stats() -> void:
	var strip := A.panel(_gear_view,Rect2(30,634,1220,66))
	strip.add_theme_stylebox_override("panel", A.box(Color("121a31d9"), A.LINE, 0))
	for column in QUICK_STATS.size():
		var i: int = QUICK_STATS[column]
		var stat := A.button(_gear_view, "", Rect2(40 + column*170,637,160,60))
		stat.flat = true
		stat.pressed.connect(_open_attribute.bind(i))
		_stat_buttons[i] = stat
		A.icon(stat, SpriteGenerator.get_sprite(AttributePanel.ICONS[i]), Rect2(7,14,31,31))
		A.label(stat, STATS[i], Rect2(44,0,42,60), 18, Art.MUTED)
		_stat_values[i] = A.label(stat, "", Rect2(92,0,66,60), 19, A.PAPER)
	var all_stats := A.button(_gear_view,"全部属性    ›",Rect2(1068,637,174,60),Color("566788"),false,19)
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
		if focused and _gear_button.visible:
			_gear_button.grab_focus(true)


func _highlight(index: int, tint: Color) -> void:
	var slot := _equipped[index]
	var fill := A.CARD if slot.inspect.visible else Color("1f1b32")
	slot.panel.add_theme_stylebox_override("panel", A.box(fill.lerp(tint,0.09) if tint.a else fill, tint, 2 if tint.a else 0))


func _set_inventory(view: Panel) -> void:
	_cancel_change()
	_veil.visible = view != null
	_weapon_view.visible = view == _weapon_view
	_build_view.visible = view == _build_view
	_gear_view.visible = not _veil.visible
	# 遮罩拦指针，禁用下层焦点阻止方向键、Tab 选中背后的购买按钮。
	var behavior := Control.FOCUS_BEHAVIOR_DISABLED if view else Control.FOCUS_BEHAVIOR_INHERITED
	_toolbar.focus_behavior_recursive = behavior
	for offer in _offers:
		offer.panel.focus_behavior_recursive = behavior


func _open_gear() -> void:
	_set_inventory(_weapon_view)
	_select_equipped(0)
	_equipped[0].inspect.grab_focus()


func _close_inventory() -> void:
	var opener := _gear_button if _weapon_view.visible else _build_button
	_set_inventory(null)
	opener.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or _link_panel.visible or _attribute_panel.visible or _veil.visible:
		return
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		for i in _offers.size():
			var offer := _offers[i]
			if offer.lock.visible and offer.panel.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				offer.lock.pressed.emit()
				return


func _open_attribute(index: int) -> void:
	_cancel_change()
	_attribute_panel.open(_attrs, _weapon_slots, index)


func _show_offer_links(index: int) -> void:
	_cancel_change()
	var offer := _offers[index]
	if offer.item:
		_link_panel.open(offer.item, offer.links, offer.synergy.text, false)


func _build_loadout() -> void:
	_build_button = A.button(_gear_view,"",Rect2(398,553,852,68),Art.BAG,false,20)
	_build_button.draw.connect(Art.emblem.bind(_build_button,Vector2(34,34),false,Art.BAG,Art.NIGHT))
	_entry_style(_build_button, false)
	_build_button.pressed.connect(_toggle_build)
	_build_button.hide()
	for i in 3:
		var x := 322 + i*146
		_pocket_icons.append(A.icon(_build_button, null, Rect2(x,11,46,46)))
		_pocket_names.append(A.label(_build_button, "", Rect2(x+48,9,91,50), 17))
	_overflow = A.label(_build_button,"",Rect2(759,0,73,68),20,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	_build_view = A.panel(self, Rect2(40,34,1200,652), Color("221d39"), Color("827499"))
	_build_view.hide()
	A.label(_build_view, "道具与搭配", Rect2(26,14,205,60), 27, A.PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_set_hint = A.label(_build_view,SET_HINT,Rect2(233,14,482,60),18,A.DIM)
	A.label(_build_view,"合成不增加件数",Rect2(745,14,243,60),19,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	_build_back = A.button(_build_view, "返回商店", Rect2(1012,15,164,58), A.GOLD, false, 20)
	_build_back.pressed.connect(_close_inventory)
	for i in SCALING.size():
		var school := School.new()
		_schools.append(school)
		var panel := A.panel(_build_view, Rect2(24 + 292*i,88,276,124))
		panel.hide()
		school.summary = panel
		A.icon(panel,SpriteGenerator.get_sprite(SCHOOL_ICONS[i]),Rect2(17,7,36,36))
		school.title = A.label(panel,"",Rect2(61,7,92,36),20)
		var max_count: int = BuildRules.thresholds(i).back()
		var width := 12 if max_count == 6 else 18
		for n in max_count:
			var pip := ColorRect.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			A.place(panel,pip,Rect2(152 + (width + 4)*n + 5*floori(n/2.0),19,width,11))
			school.pips.append(pip)
		school.current = A.label(panel,"",Rect2(21,49,234,34),18,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		school.upcoming = A.label(panel,"",Rect2(21,84,234,32),17,A.DIM,HORIZONTAL_ALIGNMENT_CENTER)
		school.current.add_theme_constant_override("line_spacing",0)
		school.upcoming.add_theme_constant_override("line_spacing",0)


func _build_mix() -> void:
	_mix_hint = A.label(_build_view,"",Rect2(24,225,355,27),18,A.DIM)
	_guard_hint = A.label(_build_view,"",Rect2(24,253,355,27),18,A.DIM)
	_mix_choices = HBoxContainer.new()
	_mix_choices.add_theme_constant_override("separation", 12)
	_mix_choices.alignment = BoxContainer.ALIGNMENT_END
	A.place(_build_view, _mix_choices, Rect2(400,227,776,51))
	_mix_prompt = A.label(_mix_choices,"",Rect2(),18,A.DIM)
	for i in SCALING.size():
		var button := A.button(_mix_choices, SCALING[i], Rect2(), SCHOOL_COLORS[i], false, 18)
		button.custom_minimum_size = Vector2(100,51)
		button.pressed.connect(_request_mix.bind(i))
		_mix_buttons.append(button)


func _build_filters() -> void:
	_bag_title = A.label(_build_view,"",Rect2(24,300,160,54),18,A.GOLD)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 7)
	A.place(_build_view,bar,Rect2(192,300,759,54))
	for category in ["全部"] + Guide.CATEGORIES:
		var tab := A.button(bar,category,Rect2(),A.LINE,false,19)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_select_filter.bind(category))
		_filters[category] = tab
	_bag_page = A.label(_build_view,"",Rect2(1033,300,81,54),18,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_prev_page = A.button(_build_view,"‹",Rect2(971,300,61,54),A.DIM,false,26)
	_next_page = A.button(_build_view,"›",Rect2(1115,300,61,54),A.DIM,false,26)
	_prev_page.pressed.connect(_change_page.bind(-1))
	_next_page.pressed.connect(_change_page.bind(1))


func _build_bag() -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	A.place(_build_view,grid,Rect2(24,372,1152,174))
	for i in PAGE_SIZE:
		var button := A.button(grid,"",Rect2())
		button.custom_minimum_size = Vector2(222,82)
		A.icon(button,null,Rect2(13,13,56,56))
		_bag_count.append(A.label(button,"",Rect2(77,42,135,30),18,A.DIM))
		_bag_names.append(A.label(button,"",Rect2(77,9,135,33),19))
		button.mouse_entered.connect(_inspect_item.bind(i))
		button.focus_entered.connect(_inspect_item.bind(i))
		button.pressed.connect(_open_bag_item.bind(i))
		_bag_buttons.append(button)
	_bag_badge = A.label(_build_view,"",Rect2(24,562,90,66),18,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	_bag_details = A.label(_build_view,"",Rect2(124,562,616,66),19,A.PAPER)
	_bag_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_link = A.button(_build_view, "", Rect2(752,564,424,62), A.LINE, false, 18)
	A.label(_bag_link, "›", Rect2(394,0,22,62), 26, Art.MUTED)
	_bag_link.pressed.connect(_show_bag_links)


func _refresh_pocket() -> void:
	for i in _pocket_icons.size():
		var present := i < _all_items.size()
		_pocket_icons[i].visible = present
		_pocket_names[i].visible = present
		if present:
			var item: Dictionary = _all_items[i]
			_pocket_icons[i].texture = SpriteGenerator.get_sprite("item_" + item.id)
			_fit_label(_pocket_names[i],item.name,18)
			_pocket_names[i].add_theme_color_override("font_color", A.TIERS[item.get("tier",0)])
	var extra := _all_items.size() - _pocket_icons.size()
	_overflow.text = "+%d   ›" % extra if extra > 0 else "›"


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
	if _build_view == null:
		return
	_set_inventory(null)
	_selected_item = 0
	if _filter != "全部":
		_filter = "全部"
		_filter_items()
	if not visible:
		_balance = -1
		_change.text = ""


func _update_build_title() -> void:
	var status := ""
	if _mix_target >= 0:
		status = "   %s优先" % SCALING[_mix_target]
	elif _mix_choices.visible:
		status = "   选副系"
	_build_button.text = "道具与搭配  %d种%s" % [_all_items.size(),status]


func _request_mix(family: int) -> void:
	mix_requested.emit(-1 if _mix_target == family else family)


func _toggle_build() -> void:
	if _build_view.visible:
		_close_inventory()
		return
	_set_inventory(_build_view)
	_refresh_bag()
	_build_back.grab_focus()


func _fit_label(label: Label, caption: String, px: int) -> void:
	var font := label.get_theme_font("font")
	while px > 12 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > label.size.x:
		px -= 1
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size",px)
	label.text = caption


# 只在完整加成之间断行，避免把“闪避”和“+6%”拆开。两件加成是最长的一级，
# 同一张搭配卡上它只会出现在已激活或下一档中的一处。
func _fit_effect(label: Label, caption: String, px: int) -> bool:
	if label.text.replace("\n"," ") == caption:
		return "\n" in label.text
	var font := label.get_theme_font("font")
	if caption.length() > 12 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x > label.size.x:
		var split := -1
		var shortest := INF
		for pos in range(1,caption.length()-1):
			if caption[pos] != " " or caption[pos-1] == "·" or caption[pos+1] == "·":
				continue
			var width := maxf(font.get_string_size(caption.left(pos),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,
					font.get_string_size(caption.substr(pos+1),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
			if width < shortest:
				shortest = width
				split = pos
		if split >= 0 and shortest <= label.size.x:
			label.add_theme_font_size_override("font_size",17)
			label.text = caption.left(split) + "\n" + caption.substr(split+1)
			return true
	_fit_label(label,caption,px)
	return false


func _restyle(button: Button, tint: Color, solid := false) -> bool:
	var previous: Variant = _button_styles.get(button)
	if previous != null and previous[0] == tint and previous[1] == solid:
		return false
	_button_styles[button] = [tint, solid]
	A.style(button, tint, solid)
	return true


func _refresh_build(build: Dictionary, limit: int) -> void:
	var sets: Array = build.get("sets", [])
	_build_button.visible = not build.is_empty()
	if build.is_empty() and _build_view.visible:
		_close_inventory()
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
		var upcoming: String = row.next
		if limit == 1:
			active = "已装备" if row.count > 0 else "未装备"
			upcoming = "无法激活套装"
		var current_wrap := _fit_effect(school.current,active,18)
		var next_wrap := _fit_effect(school.upcoming,upcoming,18)
		school.current.position.y = 44 if current_wrap or next_wrap else 49
		school.current.size = Vector2(234,50 if current_wrap else (27 if next_wrap else 34))
		school.upcoming.position.y = 94 if current_wrap else (71 if next_wrap else 84)
		school.upcoming.size = Vector2(234,50 if next_wrap else (27 if current_wrap else 32))
		school.summary.tooltip_text = school.current.text + "\n" + school.upcoming.text
	var mixed := bool(build.get("mixed", false))
	_mix_hint.text = ("混搭生效" if mixed else "两系各2把") + " · 伤害 +%d%%" % BuildRules.MIX_DAMAGE
	_mix_hint.add_theme_color_override("font_color", A.MINT if mixed else A.DIM)
	var guarded := bool(build.get("mixed_armor", false))
	_guard_hint.text = "远程和元素各2把 · 护甲 +%d（%s）" % [BuildRules.MIX_ARMOR, "已激活" if guarded else "未激活"]
	_guard_hint.add_theme_color_override("font_color", A.MINT if guarded else A.DIM)
	_all_items = build.get("bag", [])
	refresh_mix(build.get("mix_options", []), build.get("mix_target", -1))
	_refresh_pocket()
	_filter_items()
	if _build_view.visible:
		_refresh_bag()


# 选副系只影响下一批武器，保留玩家正在看的背包分页、选中项与当前货架。
func refresh_mix(options: Array, target: int) -> void:
	_mix_target = target
	_mix_choices.visible = not options.is_empty()
	_mix_prompt.text = "刷新时优先找哪一系？" if _mix_target < 0 else "再点一次取消优先"
	for i in _mix_buttons.size():
		var button := _mix_buttons[i]
		button.visible = i in options
		if not button.visible:
			continue
		button.text = SCALING[i] + ("优先" if _mix_target == i else "")
		_restyle(button, SCHOOL_COLORS[i], _mix_target == i)
	_update_build_title()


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
		if _restyle(tab, tint if category == _filter else A.LINE, category == _filter) and category != _filter:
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
			_fit_label(_bag_names[i], item.name, 19)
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
		_bag_link.text = "%s\n%s" % [_bag_links.weapon, _bag_links.item]
		_restyle(_bag_link, A.MINT if _bag_links.benefit or _bag_links.stack else A.LINE)
	var cap: int = item.get("max_stack",-1)
	var amount := "×%d" % item.count + ("/%d" % cap if cap > 0 else "")
	_bag_details.text = "%s  %s     /     %s" % [item.name,amount,item.description]
	for i in _bag_buttons.size():
		_restyle(_bag_buttons[i],A.MINT if index == i else A.LINE)


# 只有锁改变时，无须生成背包和各项报价。余额变动仍走完整刷新。
func refresh_lock(index: int, slots: Array, materials: int, cost: int) -> bool:
	if _balance != materials or index < 0 or index >= _offers.size() or index >= slots.size() or slots[index].item_data == null:
		return false
	_cancel_change()
	_refresh_reroll(slots, materials, cost)
	_update_lock(_offers[index], slots[index].is_locked)
	return true


func refresh(slots: Array, materials: int, cost: int, hints: Array, owned: Array,
		limit: int, attrs: AttributeSystem, build: Dictionary = {}) -> void:
	_finish_setup()
	_cancel_change()
	_refresh_reroll(slots, materials, cost)
	_wallet(materials)
	_attrs = attrs
	_weapon_slots = build.get("weapon_slots", [])
	_base_discount = build.get("base_discount", 0)
	_owned_items = build.get("owned_items", [])
	var offers: Array = build.get("offers", [])
	var links := LinkPanel.Links.shelf(slots, attrs, _weapon_slots, _owned_items, _base_discount, _rerolling)
	for i in _offers.size():
		_render_offer(_offers[i], slots[i], materials, hints[i], attrs, offers[i] if i < offers.size() else "", links[i])
	if _rerolling:
		return
	_refresh_build(build, limit)
	_set_hint.text = "单武器模式" if limit == 1 else SET_HINT
	_mix_hint.visible = limit > 1
	_guard_hint.visible = limit > 1
	var sales: Array = build.get("sales", [])
	var dog := GameManager.current_character
	_dog.texture = SpriteGenerator.get_sprite("dog_" + (dog.id if dog else "well_rounded"))
	_keepsake.display(dog.id if dog else "well_rounded", build.get("keepsake",{}))
	var wave := "%s  Lv.%d  第%d波结束" % [dog.display_name if dog else "大黄",GameManager.current_level,GameManager.current_wave]
	_fit_label(_wave_label, wave, 19)
	var next_wave := GameManager.current_wave + 1
	_next_wave_button.text = "下一波    →"
	if WaveData.has_boss(next_wave):
		_next_wave_button.text = "迎战首领   →"
	elif next_wave > WaveData.CAMPAIGN_WAVES:
		_next_wave_button.text = "无尽第 %d 波   →" % next_wave
	_shelf_hint.text = "锁定的商品保留到下一波，再点一次解锁"
	_shelf_hint.add_theme_color_override("font_color", A.DIM)
	if GameManager.current_wave == 4:
		_shelf_hint.text = "下一波有桶甲浣熊。它很难被击退，远程武器直击能打出 1.5 倍伤害。"
	elif WaveData.has_boss(next_wave):
		_shelf_hint.text = "满血能扛一次致命重击。熔印爆发前走出火圈，地裂先斜移，再回十字线。"
		_shelf_hint.add_theme_color_override("font_color", A.GOLD)
	elif next_wave > WaveData.CAMPAIGN_WAVES:
		var next_boss := next_wave + WaveData.BOSS_INTERVAL - (next_wave - WaveData.CAMPAIGN_WAVES) % WaveData.BOSS_INTERVAL
		_shelf_hint.text = "无尽挑战    ·    第 %d 波击败首领，再开金骨宝箱" % next_boss
		_shelf_hint.add_theme_color_override("font_color", A.GOLD)
	elif not build.get("legend_hint", "").is_empty():
		_shelf_hint.text = build.legend_hint
		_shelf_hint.add_theme_color_override("font_color", A.GOLD if attrs.get_attribute(GameEnums.Attribute.LUCK) >= ShopManager.Legend.LUCK else A.DIM)
	var warning: String = build.get("wave_hint", "")
	if not warning.is_empty():
		# 货架上保留传说门槛。把普通锁定提示暂时换成下波的躲法。
		var suffix := _shelf_hint.text if next_wave > WaveData.CAMPAIGN_WAVES or not build.get("legend_hint", "").is_empty() else ""
		_shelf_hint.text = "下一波  ·  " + warning + ("      " + suffix if suffix else "")
		_shelf_hint.add_theme_color_override("font_color", A.GOLD)
	_refresh_gear(owned, limit, sales)
	for i in QUICK_STATS:
		var value := attrs.get_attribute(i)
		_stat_values[i].text = "%d%s" % [value,"%" if i in PERCENT else ""]
		_stat_values[i].add_theme_color_override("font_color",A.CORAL if value < 0 else (A.MINT if value > 0 else A.DIM))


func _entry_style(button: Button, weapon: bool, merge := false) -> void:
	var bg := Color("31283c") if weapon else Color("1b3046")
	var edge := A.GOLD if merge else bg.lightened(0.15)
	var face := A.box(bg, edge, 1)
	face.content_margin_left = 64
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal","hover","pressed"]:
		var style := face.duplicate() as StyleBoxFlat
		if state != "normal":
			style.bg_color = bg.lightened(0.09) if state == "hover" else bg.darkened(0.12)
		button.add_theme_stylebox_override(state,style)


func _refresh_gear(owned: Array, limit: int, sales: Array) -> void:
	var can_merge := owned.any(func(slot): return slot.get("can_merge", false))
	_weapons_label.text = "我的武器   %d / %d" % [owned.size(),limit]
	_gear_button.text = "武器   %d / %d        %s    ›" % [owned.size(),limit,"可合并" if can_merge else "管理"]
	if _gear_emphasis != can_merge:
		_gear_emphasis = can_merge
		_entry_style(_gear_button, true, can_merge)
	_gear_button.disabled = owned.is_empty()
	var selected := 0
	for i in _equipped.size():
		var w := _equipped[i]
		w.panel.visible = i < limit
		for control in [w.inspect, w.icon, w.school, w.sell, w.merge]:
			control.visible = i < owned.size()
		if i >= owned.size():
			w.sell.disabled = true
			w.merge.disabled = true
			w.details = ""
			w.title.text = "空位"
			w.title.size.x = 164
			w.title.position = Vector2(136,65)
			w.title.add_theme_color_override("font_color",A.DIM)
			continue
		var item: Dictionary = owned[i]
		w.icon.texture = SpriteGenerator.get_sprite("icon_" + item.id)
		w.title.size.x = 222
		w.title.position = Vector2(97,10)
		w.title.text = "%s  T%d" % [item.name,item.tier+1]
		w.title.add_theme_color_override("font_color",A.TIERS[item.tier])
		w.price = item.sell_price
		w.sale_loss = sales[i] if i < sales.size() else ""
		var data: WeaponData = item.get("data")
		w.details = _weapon_details(data, item.tier, _attrs) if data else w.title.text
		w.school.text = "%s  ·  %s" % [SCALING[data.damage_scaling], A.RARITY[item.tier]] if data else ""
		w.sell.disabled = not item.can_sell
		w.sell.text = "卖出   +%d" % w.price if item.can_sell else "最后一把"
		w.merge_tier = item.get("merge_tier", -1)
		w.merge.disabled = not item.get("can_merge", false)
		w.merge.text = "合并至 T%d" % (w.merge_tier + 1) if not w.merge.disabled else ("已满级" if item.tier == 3 else "缺同级武器")
		if w.inspect.has_focus() or w.sell.has_focus() or w.merge.has_focus():
			selected = i
	if _weapon_view.visible:
		_inspect(selected)
		if _weapon_view.is_visible_in_tree() and get_viewport().gui_get_focus_owner() == null:
			_equipped[selected].inspect.grab_focus()


func _refresh_reroll(slots: Array, materials: int, cost: int) -> void:
	_reroll_button.text = "刷新   %d 材料" % cost if cost else "免费刷新"
	var all_locked := slots.all(func(s): return s.is_locked)
	_reroll_button.disabled = materials < cost or all_locked
	if all_locked:
		_reroll_button.text = "全部已锁定"
	elif materials < cost:
		_reroll_button.text = "刷新   %d   ·   差 %d" % [cost, cost - materials]


func _draw_lock(o: Offer) -> void:
	Art.lock_icon(o.lock, o.locked)


func _update_lock(o: Offer, locked: bool) -> void:
	o.locked = locked
	o.lock.text = "已锁定" if locked else "锁定"
	if _restyle(o.lock, A.GOLD if locked else Art.MUTED, locked):
		if not locked:
			o.lock.add_theme_stylebox_override("normal", A.box(Color.TRANSPARENT, Art.NIGHT, 0))
			o.lock.add_theme_color_override("font_color",Color("e0eafa"))
		for state in ["normal", "hover", "pressed"]:
			o.lock.get_theme_stylebox(state).content_margin_left = 29
		o.lock.queue_redraw()
	o.panel.add_theme_stylebox_override("panel",Art.surface(o.item == null, o.tier, locked))


# 是否合成只看商店的购买判定。下面的阶级列表仅用于说明哪些同款会保留。
func _held_tiers(id: String) -> String:
	var tiers := PackedStringArray()
	for weapon in _weapon_slots:
		if weapon.data.id == id:
			var tier := "T%d" % (weapon.tier + 1)
			if tier not in tiers:
				tiers.append(tier)
	tiers.sort()
	return "/".join(tiers)


func _price(o: Offer, price: int, materials: int, hint: String, merging: bool, held: String) -> void:
	var action := "买下"
	if merging:
		action = "合成 T%d" % (o.tier + 2)
	elif not held.is_empty():
		action = "另购 T%d" % (o.tier + 1)
	var blocked := not merging and not hint.is_empty()
	o.buy.disabled = blocked or materials < price
	o.price.add_theme_color_override("font_color",Art.MUTED if o.buy.disabled else A.INK)
	o.coin.modulate.a = 0.65 if o.buy.disabled else 1.0
	o.price.text = str(price)
	o.buy.text = action
	if blocked:
		o.buy.text = "先整理武器" if hint == "武器槽已满" else hint
	elif o.buy.disabled:
		o.buy.text = ("合成差 %d 材料" if merging else "差 %d 材料") % (price - materials)
	var offer_name := o.title.text if o.item else "%s T%d" % [o.title.text, o.tier + 1]
	o.buy.accessibility_name = "%s，%s，价格 %d 材料" % [offer_name, action, price]
	if o.buy.disabled:
		o.buy.accessibility_name += "，" + o.buy.text
	o.buy.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var px := 18 if o.buy.disabled else 22
	if o.buy.get_theme_font_size("font_size") != px:
		o.buy.add_theme_font_size_override("font_size", px)
	var tint := Art.BLADE if o.item == null else Art.BAG
	if not _restyle(o.buy, A.GOLD if merging else tint, true):
		return
	o.buy.add_theme_stylebox_override("disabled",A.box(Color("141d32"),Color("35425c"),1))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := o.buy.get_theme_stylebox(state)
		box.content_margin_left = 18 if state == "disabled" else 22
		box.content_margin_right = 105
	o.buy.add_theme_color_override("font_disabled_color", Art.MUTED)


func _render_offer(o: Offer, slot, materials: int, hint: String, attrs: AttributeSystem,
		synergy: String, links: Dictionary) -> void:
	var data: Resource = slot.item_data
	var merging := hint.begins_with("合成")
	var held := _held_tiers(data.id) if data and slot.is_weapon and not merging else ""
	# 仅刷新按钮的同步回调中，锁住的商品和配装都不变。扣费后仍要更新购买状态。
	if _rerolling and data and slot.is_locked:
		_price(o, slot.price, materials, hint, merging, held)
		return
	o.item = data as ItemData
	o.links = links
	for child in o.panel.get_children():
		child.visible = data != null
	if data == null:
		o.locked = false
		o.buy.disabled = true
		o.icon.visible = true
		o.icon.modulate.a = 0.62
		o.icon.scale = Vector2.ONE
		o.icon.position = Vector2(113,110)
		o.icon.size = Vector2(64,64)
		o.title.position = Vector2(11,186)
		o.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o.title.size.x = 268
		o.preview.position.y = 236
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
	o.icon.position = OFFER_ICON.position
	o.icon.size = OFFER_ICON.size
	o.title.position = OFFER_TITLE.position
	o.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	o.title.size.x = OFFER_TITLE.size.x
	o.kind.position.x = 139 + 12 * slot.item_tier
	o.description.size.y = 54
	o.description.add_theme_font_size_override("font_size",18)
	o.preview.position.y = 219
	o.preview.size.y = 54 if slot.is_weapon else 36
	var wrapped: bool = slot.is_weapon and _fit_effect(o.synergy,synergy,19)
	if not slot.is_weapon:
		_fit_label(o.synergy,synergy,19)
	o.synergy.position.y = (274 if wrapped else 279) if slot.is_weapon else 219
	o.synergy.size = Vector2(268,52 if wrapped else 36)
	o.synergy.add_theme_color_override("font_color", A.MINT if synergy.begins_with("激活") else A.DIM)
	o.preview.add_theme_font_size_override("font_size",18)
	o.icon.modulate.a = 1.0
	o.tier = slot.item_tier
	var tint: Color = A.TIERS[slot.item_tier]
	o.title.add_theme_color_override("font_color", tint)
	o.title.add_theme_color_override("font_outline_color", tint)
	o.kind.add_theme_color_override("font_color",tint)
	o.kind.tooltip_text = A.RARITY[slot.item_tier]
	_update_lock(o, slot.is_locked)
	_fit_label(o.title, data.display_name, 27)
	var tier: int = slot.item_tier
	o.receipt = "已买下 T%d" % (tier + 1) if slot.is_weapon else "已买下"
	if merging:
		o.receipt = "已合成 T%d   ·   T%d + T%d" % [tier + 2, tier + 1, tier + 1]
	elif not held.is_empty():
		o.receipt = "已另购 T%d   ·   保留 %s" % [tier + 1, held]
	_price(o, slot.price, materials, hint, merging, held)
	o.preview.add_theme_color_override("font_color",Art.BLADE if merging or hint.is_empty() else A.CORAL)
	o.description.text = data.description
	o.preview.text = hint
	if slot.is_weapon:
		_badge(o.badge, SCALING[data.damage_scaling], "武器")
		o.kind.text = "传说专武  T4" if data.legendary else "%s  T%d" % [A.RARITY[tier],tier+1]
		o.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var damage := DamageCalculator.calculate_damage(data,tier,attrs)
		var cd := DamageCalculator.cooldown(data,tier,attrs)
		var reach := roundi(DamageCalculator.reach(data,tier,attrs))
		var unit := _damage_unit(data)
		if merging:
			o.kind.text = "T%d + T%d → T%d" % [tier+1,tier+1,tier+2]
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
				if data.legendary and held.is_empty():
					o.preview.text += "\n幸运 %d  ·  %s %d" % [ShopManager.Legend.LUCK, SCALING[data.damage_scaling], ShopManager.Legend.SPECIALTY]
				elif tier == 3 and "T4" in held:
					o.preview.text += "\nT4 已满级，另加一把"
				elif not held.is_empty():
					o.preview.text += "\n保留 %s，另加 T%d" % [held, tier + 1]
			elif hint == "武器槽已满" and not held.is_empty():
				o.preview.text += "\nT4 已满级，无法合成" if tier == 3 else "\n需同款同阶才能合成"
	else:
		_render_item(o, data, tier, attrs, hint)


func _badge(label: Label, category: String, suffix: String) -> void:
	label.text = category + suffix
	label.add_theme_color_override("font_color", A.DIM if label == _bag_badge else A.INK)


func _render_item(o: Offer, item: ItemData, tier: int, attrs: AttributeSystem, hint: String) -> void:
	_badge(o.badge, item.category, "道具")
	o.kind.text = "%s  T%d" % [A.RARITY[tier],tier + 1]
	o.icon.texture = SpriteGenerator.get_sprite("item_" + item.id)
	# 货架只放一行联动摘要，查看详情时再列出每把武器的数值。
	var linked: bool = o.links.stack or o.links.benefit
	o.link_button.add_theme_stylebox_override("normal", A.box(Color("142137") if linked else Color("18263c"), A.LINE, 0))
	o.link_summary.position.x = 37 if linked else 14
	o.link_summary.size.x = 201 if linked else 224
	var line := "暂无联动"
	var tint := Art.MUTED
	if o.links.stack:
		line = o.links.item
		tint = A.PAPER
	elif o.links.benefit or not o.links.weapons.is_empty():
		line = o.links.weapon
		# 多把武器共用一条增减提示，货架显示数量和变化，点开再看逐把对比。
		var count: int = o.links.weapons.size()
		if count > 1:
			line = line.replace("%s等%d把" % [o.links.weapons[0].name, count], "%d把武器" % count)
		tint = A.MINT if o.links.benefit else A.CORAL
	elif o.links.item != "暂无道具联动":
		line = o.links.item
	if o.links.stack and o.links.benefit:
		var others := "等%d件" % o.links.partners.size() if o.links.partners.size() > 1 else ""
		line = "%d把武器·%s%s" % [o.links.weapons.size(),o.links.partners[0],others]
	_fit_label(o.link_summary,line,19)
	o.link_summary.add_theme_color_override("font_color", tint)
	var effect := Guide.effects(item, attrs, o.links.get("strike_boost", false))
	o.description.text = effect.gain
	if effect.gain.length() < 15 and not effect.gain.contains("\n"):
		o.description.add_theme_font_size_override("font_size",20)
	if not effect.cost.is_empty():
		o.description.add_theme_font_size_override("font_size",18)
		o.description.size.y = 28
		o.cost_line.text = "代价   " + effect.cost
		o.cost_line.show()
	if hint.is_empty():
		_fit_label(o.preview, effect.preview, 19)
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
	if _pending_weapon >= 0:
		return
	_details.text = _equipped[index].details if index >= 0 else ""
	_details.add_theme_color_override("font_color", A.PAPER)
	for i in _equipped.size():
		_highlight(i, A.MINT if i == index else Color.TRANSPARENT)


func _select_equipped(index: int) -> void:
	_cancel_change()
	_inspect(index)


# 把确认放到单独位置。在原按钮上连点两次只会取消操作。
func _request_change(index: int, merging: bool) -> void:
	var w := _equipped[index]
	var action := w.merge if merging else w.sell
	if action.disabled:
		return
	var confirm := _confirm_merge if merging else _confirm_sale
	var cancel := _pending_weapon == index and confirm.visible
	_select_equipped(index)
	if cancel:
		return
	_pending_weapon = index
	if merging:
		_details.text = "将两把 %s 合为一把 T%d？" % [w.title.text, w.merge_tier + 1]
		action.text = "取消合并"
		confirm.text = "确认合并"
	else:
		_details.text = "卖出 %s？" % w.title.text
		action.text = "取消卖出"
		confirm.text = "确认卖出   +%d 材料" % w.price
	_details.size.x = 760
	if not w.sale_loss.is_empty():
		# 放不下一整行时，将套装损失整体换行，避免数值孤零零地掉到下一行。
		var line := _details.text + "    " + w.sale_loss
		var font := _details.get_theme_font("font")
		var px := _details.get_theme_font_size("font_size")
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _details.size.x:
			line = _details.text + "\n" + w.sale_loss
		_details.text = line
	_details.add_theme_color_override("font_color", A.CORAL if not w.sale_loss.is_empty() else A.PAPER)
	action.focus_next = action.get_path_to(confirm)
	confirm.show()


func _cancel_change() -> void:
	var index := _pending_weapon
	if index < 0:
		return
	var w := _equipped[index]
	if _confirm_merge.visible:
		w.merge.text = "合并至 T%d" % (w.merge_tier + 1)
		w.merge.focus_next = NodePath()
	else:
		w.sell.text = "卖出   +%d" % w.price
		w.sell.focus_next = NodePath()
	_pending_weapon = -1
	_details.size.x = 1028
	_confirm_sale.hide()
	_confirm_merge.hide()
	_inspect(index)


func _commit_change(merging: bool) -> void:
	var confirm := _confirm_merge if merging else _confirm_sale
	if _pending_weapon < 0 or not confirm.visible:
		return
	var index := _pending_weapon
	_cancel_change()
	if merging:
		merge_requested.emit(index)
	else:
		weapon_sold.emit(index)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _attribute_panel.visible or _link_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed():
		if event.keycode == KEY_R and not _veil.visible and not _reroll_button.disabled:
			get_viewport().set_input_as_handled()
			_reroll_button.pressed.emit()
			return
		if event.keycode == KEY_B and _build_button.visible:
			get_viewport().set_input_as_handled()
			_toggle_build()
			return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _pending_weapon >= 0:
			_cancel_change()
		elif _veil.visible:
			_close_inventory()
		else:
			menu_requested.emit()


func _lock(index: int) -> void:
	slot_locked.emit(index)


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
		# 只动图标，按钮命中位置与文字始终固定。
		offer.icon.pivot_offset = OFFER_ICON.size * 0.5
		offer.icon.scale = Vector2.ONE * 0.9
		offer.reveal.parallel().tween_property(offer.icon,"scale",Vector2.ONE,0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func show_animated() -> void:
	visible = true
	_reveal_offers(false)
	_gear_button.grab_focus(true)

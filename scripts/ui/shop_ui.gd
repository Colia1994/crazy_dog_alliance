extends Control

const A = preload("res://scripts/ui/arcade.gd")
const UIEffects = preload("res://scripts/ui/ui_effects.gd")
const SCALING := ["近战", "远程", "元素", "工程"]
const STATS := ["生命", "回复", "吸血", "伤害", "近战", "远程", "元素", "攻速",
	"暴击", "工程", "射程", "护甲", "闪避", "移速", "幸运", "收获"]
const PERCENT := [2,3,7,8,10,12,13]

signal item_purchased(index: int)
signal rerolled()
signal next_wave_pressed()
signal slot_locked(index: int)
signal weapon_sold(index: int)

class Offer:
	var panel: Panel
	var icon: TextureRect
	var kind: Label
	var title: Label
	var description: Label
	var preview: Label
	var lock: Button
	var buy: Button
	var locked := false
	var receipt := ""
	var reveal: Tween

class Equipped:
	var panel: Panel
	var inspect: Button
	var icon: TextureRect
	var title: Label
	var sell: Button
	var details := ""
	var price := 0

var _offers: Array[Offer] = []
var _equipped: Array[Equipped] = []
var _slot_buy_buttons: Array[Button] = []
var _stat_values: Array[Label] = []
var _materials_label: Label
var _reroll_button: Button
var _next_wave_button: Button
var _weapons_label: Label
var _wave_label: Label
var _details: Label
var _confirm_sale: Button
var _pending_sale := -1

func _ready() -> void:
	visible = false
	_build_ui()
	visibility_changed.connect(_cancel_sale)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("130f23fa")
	A.place(self,bg,Rect2(0,0,1280,720))
	A.label(self,"天台补给站",Rect2(48,23,214,60),32,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_wave_label = A.label(self,"",Rect2(264,28,285,54),18,A.DIM)
	A.icon(self,SpriteGenerator.get_sprite("drop_material"),Rect2(597,37,36,36))
	_materials_label = A.label(self,"",Rect2(644,24,142,60),28,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_reroll_button = A.button(self,"",Rect2(807,28,192,54),A.LINE)
	_reroll_button.pressed.connect(_reroll)
	_next_wave_button = A.button(self,"",Rect2(1020,28,212,54),A.GOLD,true,20)
	_next_wave_button.pressed.connect(func(): next_wave_pressed.emit())
	for i in 4:
		var offer := Offer.new()
		offer.panel = A.panel(self,Rect2(48+300*i,109,284,319))
		var p := offer.panel
		offer.kind = A.label(p,"",Rect2(17,12,174,36),16,A.DIM)
		offer.lock = A.button(p,"锁定",Rect2(191,13,78,34),A.LINE,false,15)
		offer.lock.pressed.connect(func(): slot_locked.emit(i))
		offer.icon = A.icon(p,null,Rect2(111,42,62,62))
		offer.title = A.label(p,"",Rect2(8,104,268,36),23,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		offer.description = A.label(p,"",Rect2(15,140,254,56),16,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
		offer.description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		offer.preview = A.label(p,"",Rect2(8,196,268,52),15,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		offer.buy = A.button(p,"",Rect2(17,253,250,46),A.MINT,true)
		offer.buy.pressed.connect(func():
			if not offer.buy.disabled:
				item_purchased.emit(i))
		_slot_buy_buttons.append(offer.buy)
		_offers.append(offer)
	_weapons_label = A.label(self,"",Rect2(48,442,204,48),18,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_details = A.label(self,"",Rect2(260,442,972,48),16,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	_confirm_sale = A.button(self,"",Rect2(1040,445,192,40),A.CORAL,true,16)
	_confirm_sale.hide()
	_confirm_sale.pressed.connect(_sell)
	for i in 6:
		var w := Equipped.new()
		w.panel = A.panel(self,Rect2(48+i*200,494,184,92))
		w.inspect = A.button(w.panel,"",Rect2(5,4,174,46))
		w.inspect.flat = true
		w.icon = A.icon(w.panel,null,Rect2(9,10,42,42))
		w.title = A.label(w.panel,"",Rect2(53,10,128,42),16)
		w.sell = A.button(w.panel,"",Rect2(10,51,164,30),A.LINE,false,14)
		for button in [w.inspect, w.sell]:
			button.mouse_entered.connect(_inspect.bind(i))
			button.focus_entered.connect(_inspect.bind(i))
		w.inspect.pressed.connect(_select_equipped.bind(i))
		w.sell.pressed.connect(_request_sale.bind(i))
		_equipped.append(w)
	for i in STATS.size():
		var x := 51 + (i%8)*150
		var y := 612 + floori(i/8.0)*38
		A.label(self,STATS[i],Rect2(x,y,53,34),16,A.DIM)
		_stat_values.append(A.label(self,"",Rect2(x+54,y,82,34),18))

func refresh(slots: Array, materials: int, cost: int, hints: Array, owned: Array,
		limit: int, attrs: AttributeSystem) -> void:
	_cancel_sale()
	_materials_label.text = str(materials)
	_wave_label.text = "第 %02d 波完成    /    LV. %d" % [GameManager.current_wave,GameManager.current_level]
	_next_wave_button.text = "迎战首领   →" if GameManager.current_wave == 19 else "下一波   →"
	_reroll_button.text = "刷新    %d 材料" % cost if cost else "免费刷新"
	var all_locked := slots.all(func(s): return s.is_locked)
	_reroll_button.disabled = materials < cost or all_locked
	if all_locked:
		_reroll_button.text = "全部已锁定"
	elif materials < cost:
		_reroll_button.text = "刷新   %d   ·   差 %d" % [cost, cost - materials]
	for i in _offers.size():
		_render_offer(_offers[i],slots[i],materials,hints[i],attrs)
	_weapons_label.text = "已装备武器     %d / %d" % [owned.size(),limit]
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
			w.title.text = "空槽  %02d" % [i+1]
			w.title.add_theme_color_override("font_color",A.DIM)
			continue
		var item: Dictionary = owned[i]
		w.icon.texture = SpriteGenerator.get_sprite("icon_" + item.id)
		w.title.text = "%s  T%d" % [item.name,item.tier+1]
		w.title.add_theme_color_override("font_color",A.TIERS[item.tier])
		w.price = item.sell_price
		var data: WeaponData = item.get("data")
		w.details = _weapon_details(data, item.tier, attrs) if data else w.title.text
		w.sell.disabled = not item.can_sell
		w.sell.text = "卖出   +%d" % w.price if item.can_sell else "最后一把"
		if w.inspect.has_focus() or w.sell.has_focus():
			selected = i
	_inspect(selected)
	for i in STATS.size():
		var value := attrs.get_attribute(i)
		_stat_values[i].text = "%d%s" % [value,"%" if i in PERCENT else ""]
		_stat_values[i].add_theme_color_override("font_color",A.CORAL if value < 0 else (A.MINT if value > 0 else A.DIM))

func _render_offer(o: Offer, slot, materials: int, hint: String, attrs: AttributeSystem) -> void:
	var data: Resource = slot.item_data
	o.locked = slot.is_locked
	for child in o.panel.get_children():
		child.visible = data != null
	if data == null:
		o.buy.disabled = true
		o.icon.visible = true
		o.icon.modulate.a = 0.4
		o.title.visible = true
		o.preview.visible = true
		o.preview.text = o.receipt
		o.preview.add_theme_color_override("font_color",A.MINT)
		o.panel.add_theme_stylebox_override("panel",A.box(A.INK,A.LINE))
		return
	o.icon.modulate.a = 1.0
	var tint: Color = A.TIERS[slot.item_tier]
	o.panel.add_theme_stylebox_override("panel",A.box(A.CARD.lerp(tint,0.04),A.GOLD if slot.is_locked else tint.darkened(0.32),2,4))
	o.kind.add_theme_color_override("font_color",tint)
	o.lock.text = "已锁定" if slot.is_locked else "锁定"
	o.lock.tooltip_text = "点击解锁，允许刷新这件商品" if o.locked else "锁定后，刷新和进入下一波都会保留这件商品及价格"
	A.style(o.lock,A.GOLD if slot.is_locked else A.LINE,slot.is_locked)
	o.title.text = data.display_name
	var tier: int = slot.item_tier
	var merging := hint.begins_with("合成")
	o.receipt = "已合成   T%d" % (tier + 2) if merging else "已购入"
	o.buy.disabled = materials < slot.price or (not merging and hint != "")
	var action := "合成" if merging else "购买"
	o.buy.text = "%s    %d 材料" % [action,slot.price]
	if materials < slot.price:
		o.buy.text = "%s  %d    ·    差 %d 材料" % [action,slot.price,slot.price - materials]
	A.style(o.buy, A.GOLD if merging else A.MINT, true)
	o.buy.add_theme_color_override("font_disabled_color", A.DIM)
	o.preview.add_theme_color_override("font_color",A.MINT if merging or hint == "" else A.CORAL)
	o.description.text = data.description
	o.preview.text = hint
	if slot.is_weapon:
		o.kind.text = "T%d   /   %s武器" % [tier+1,SCALING[data.damage_scaling]]
		o.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var damage := DamageCalculator.calculate_damage(data,tier,attrs)
		var cd := DamageCalculator.cooldown(data,tier,attrs)
		var reach := roundi(DamageCalculator.reach(data,tier,attrs))
		var unit := _damage_unit(data)
		if merging:
			o.kind.text = "T%d → T%d   /   %s" % [tier+1,tier+2,SCALING[data.damage_scaling]]
			o.kind.add_theme_color_override("font_color", A.GOLD)
			var next_damage := DamageCalculator.calculate_damage(data, tier + 1, attrs)
			var next_cd := DamageCalculator.cooldown(data, tier + 1, attrs)
			var next_reach := roundi(DamageCalculator.reach(data, tier + 1, attrs))
			o.description.text += "\n%s   %.1f → %.1f" % [unit, damage, next_damage]
			o.preview.text = "间隔   %.2f → %.2f 秒\n距离   %d → %d" % [cd, next_cd, reach, next_reach]
		else:
			o.description.text += "\n%s   %.1f    /    %.2f 秒" % [unit,damage,cd]
			if hint.is_empty():
				o.preview.text = "攻击距离   %d" % reach
	else:
		o.kind.text = "T%d   /   道具" % [tier+1]
		o.icon.texture = SpriteGenerator.get_sprite("item_" + data.id)
		o.preview.text = "立即生效" if data.id != "coupon" else "刷新或下一波生效"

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
	_details.text = "选择武器查看详情    /    同名同阶自动合成，最高 T4" if index < 0 else _equipped[index].details
	_details.add_theme_color_override("font_color", A.DIM if index < 0 else A.MINT)
	for i in _equipped.size():
		_equipped[i].panel.add_theme_stylebox_override("panel", A.box(A.CARD,A.MINT if i == index else A.LINE,2,5))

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
	_details.size.x = 760
	_details.add_theme_color_override("font_color", A.PAPER)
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
	if _pending_sale >= 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_select_equipped(_pending_sale)

func _reroll() -> void:
	if _reroll_button.disabled:
		return
	rerolled.emit()
	_reveal_offers(true)

func _reveal_offers(unlocked_only: bool) -> void:
	for i in _offers.size():
		var offer := _offers[i]
		if unlocked_only and offer.locked:
			continue
		if offer.reveal != null:
			offer.reveal.kill()
		offer.reveal = UIEffects.fade_in(offer.panel,0.14,0.025*i)

func show_animated() -> void:
	visible = true
	_reveal_offers(false)

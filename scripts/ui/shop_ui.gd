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

class Equipped:
	var panel: Panel
	var icon: TextureRect
	var title: Label
	var sell: Button

var _offers: Array[Offer] = []
var _equipped: Array[Equipped] = []
var _slot_buy_buttons: Array[Button] = []
var _stat_values: Array[Label] = []
var _materials_label: Label
var _reroll_button: Button
var _next_wave_button: Button
var _weapons_label: Label
var _wave_label: Label

func _ready() -> void:
	visible = false
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("130f23fa")
	A.place(self,bg,Rect2(0,0,1280,720))
	A.label(self,"天台补给站",Rect2(48,23,214,60),32,A.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_wave_label = A.label(self,"",Rect2(264,28,285,54),18,A.DIM)
	A.icon(self,SpriteGenerator.get_sprite("drop_material"),Rect2(597,37,36,36))
	_materials_label = A.label(self,"",Rect2(644,24,142,60),28,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	_reroll_button = A.button(self,"",Rect2(807,28,192,54),A.LINE)
	_reroll_button.pressed.connect(func(): rerolled.emit())
	_next_wave_button = A.button(self,"",Rect2(1020,28,212,54),A.GOLD,true,20)
	_next_wave_button.pressed.connect(func(): next_wave_pressed.emit())
	for i in 4:
		var offer := Offer.new()
		offer.panel = A.panel(self,Rect2(48+300*i,109,284,319))
		var p := offer.panel
		offer.kind = A.label(p,"",Rect2(17,12,174,36),16,A.DIM)
		offer.lock = A.button(p,"锁定",Rect2(191,13,78,34),A.LINE,false,15)
		offer.lock.pressed.connect(func(): slot_locked.emit(i))
		offer.lock.tooltip_text = "锁定后，刷新和进入下一波都会保留这件商品及价格"
		offer.icon = A.icon(p,null,Rect2(108,46,68,68))
		offer.title = A.label(p,"",Rect2(8,115,268,38),23,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER,true)
		offer.description = A.label(p,"",Rect2(15,154,254,60),16,A.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
		offer.description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		offer.preview = A.label(p,"",Rect2(8,216,268,30),15,A.MINT,HORIZONTAL_ALIGNMENT_CENTER)
		offer.buy = A.button(p,"",Rect2(17,253,250,46),A.MINT,true)
		offer.buy.pressed.connect(func(): item_purchased.emit(i))
		_slot_buy_buttons.append(offer.buy)
		_offers.append(offer)
	_weapons_label = A.label(self,"",Rect2(48,442,420,48),18,A.GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
	A.label(self,"同名同阶自动合成，最高 T4",Rect2(512,442,720,48),16,A.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 6:
		var w := Equipped.new()
		w.panel = A.panel(self,Rect2(48+i*200,494,184,92))
		w.icon = A.icon(w.panel,null,Rect2(9,10,42,42))
		w.title = A.label(w.panel,"",Rect2(53,10,128,42),16)
		w.sell = A.button(w.panel,"",Rect2(10,51,164,30),A.LINE,false,14)
		w.sell.pressed.connect(func(): weapon_sold.emit(i))
		_equipped.append(w)
	for i in STATS.size():
		var x := 51 + (i%8)*150
		var y := 612 + floori(i/8.0)*38
		A.label(self,STATS[i],Rect2(x,y,53,34),16,A.DIM)
		_stat_values.append(A.label(self,"",Rect2(x+54,y,82,34),18))

func refresh(slots: Array, materials: int, cost: int, hints: Array, owned: Array,
		limit: int, attrs: AttributeSystem) -> void:
	_materials_label.text = str(materials)
	_wave_label.text = "第 %02d 波完成    /    LV. %d" % [GameManager.current_wave,GameManager.current_level]
	_next_wave_button.text = "迎战首领   →" if GameManager.current_wave == 19 else "下一波   →"
	_reroll_button.text = "刷新    %d 材料" % cost if cost else "免费刷新"
	_reroll_button.disabled = materials < cost or slots.all(func(s): return s.is_locked)
	for i in _offers.size():
		_render_offer(_offers[i],slots[i],materials,hints[i],attrs)
	_weapons_label.text = "已装备武器     %d / %d" % [owned.size(),limit]
	for i in _equipped.size():
		var w := _equipped[i]
		w.panel.visible = i < limit
		w.sell.visible = i < owned.size()
		w.icon.visible = w.sell.visible
		if i >= owned.size():
			w.title.text = "空槽  %02d" % [i+1]
			w.title.add_theme_color_override("font_color",A.DIM)
			continue
		var item: Dictionary = owned[i]
		w.icon.texture = SpriteGenerator.get_sprite("icon_" + item.id)
		w.title.text = "%s  T%d" % [item.name,item.tier+1]
		w.title.add_theme_color_override("font_color",A.TIERS[item.tier])
		w.sell.disabled = not item.can_sell
		w.sell.text = "卖出   +%d" % item.sell_price if item.can_sell else "最后一把"
	for i in STATS.size():
		var value := attrs.get_attribute(i)
		_stat_values[i].text = "%d%s" % [value,"%" if i in PERCENT else ""]
		_stat_values[i].add_theme_color_override("font_color",A.CORAL if value < 0 else (A.MINT if value > 0 else A.DIM))

func _render_offer(o: Offer, slot, materials: int, hint: String, attrs: AttributeSystem) -> void:
	var data: Resource = slot.item_data
	for child in o.panel.get_children():
		child.visible = data != null
	if data == null:
		o.buy.disabled = true
		o.title.visible = true
		o.title.text = "已购入"
		o.panel.add_theme_stylebox_override("panel",A.box(A.INK,A.LINE))
		return
	var tint: Color = A.TIERS[slot.item_tier]
	o.panel.add_theme_stylebox_override("panel",A.box(A.CARD.lerp(tint,0.04),A.GOLD if slot.is_locked else tint.darkened(0.32),2,4))
	o.kind.add_theme_color_override("font_color",tint)
	o.lock.text = "已锁定" if slot.is_locked else "锁定"
	A.style(o.lock,A.GOLD if slot.is_locked else A.LINE,slot.is_locked)
	o.title.text = data.display_name
	var merging := hint.begins_with("合成")
	o.buy.disabled = materials < slot.price or (not merging and hint != "")
	o.buy.text = "%s    %d 材料" % ["合成" if merging else "购买",slot.price]
	o.preview.add_theme_color_override("font_color",A.MINT if merging or hint == "" else A.CORAL)
	o.description.text = data.description
	o.preview.text = hint
	var tier: int = slot.item_tier
	if slot.is_weapon:
		o.kind.text = "T%d   /   %s武器" % [tier+1,SCALING[data.damage_scaling]]
		o.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var target := tier+1 if merging else tier
		var damage := DamageCalculator.calculate_damage(data,target,attrs)
		var cd := DamageCalculator.cooldown(data,target,attrs)
		o.description.text += "\n%.1f 伤害   /   %.2f 秒" % [damage,cd]
		if hint.is_empty():
			o.preview.text = "攻击距离   %d" % roundi(DamageCalculator.reach(data,tier,attrs))
	else:
		o.kind.text = "T%d   /   道具" % [tier+1]
		o.icon.texture = SpriteGenerator.get_sprite("item_" + data.id)
		o.preview.text = "立即生效" if data.id != "coupon" else "刷新或下一波生效"

func show_animated() -> void:
	visible = true
	for i in _offers.size():
		UIEffects.fade_in(_offers[i].panel,0.15,0.04*i)

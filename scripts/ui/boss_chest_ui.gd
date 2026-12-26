extends "res://scripts/ui/screen_page.gd"

signal claimed(index: int)
signal back_requested()

const A := preload("res://scripts/ui/arcade.gd")
const Chest := preload("res://scripts/ui/chest_art.gd")
const ToyDemo := preload("res://scripts/ui/toy_demo.gd")
const Toys := preload("res://scripts/economy/toy_box.gd")
const Links := preload("res://scripts/core/item_links.gd")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER

var _chest := Chest.new()
var _title: Label
var _subtitle: Label
var _choices: Array[Button] = []
var _cards: Array[Dictionary] = []
var _claim_btn: Button
var _back_btn: Button
var _skip_btn: Button
var _small := false
var _skipping := false
var _selected := -1
var _leaving := false
var _deal: Tween
var _last_tap: Rect2
var _repeat_until := 0
var _weapons: WeaponManager
var _shop: ShopManager
var _discount := 0
var _demo: ToyDemo


func track_loadout(weapons: WeaponManager, shop: ShopManager, discount: int) -> void:
	_weapons = weapons
	_shop = shop
	_discount = discount


func _ready() -> void:
	hide()
	var veil := ColorRect.new()
	veil.color = Color("100d21f5")
	add_child(veil)
	_fit_screen([veil])
	_back_btn = A.button(self, "返回战报", Rect2(76, 57, 166, 68), A.LINE, false, 23)
	_back_btn.pressed.connect(_back)
	_skip_btn = A.button(self, "放弃奖励", _back_btn.get_rect(), A.LINE, false, 23)
	_skip_btn.pressed.connect(_toggle_skip)
	A.place(self, _chest, Rect2(418, 24, 148, 126))
	_title = A.label(self, "", Rect2(580, 30, 412, 69), 44, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_subtitle = A.label(self, "", Rect2(581, 98, 560, 38), 21, A.PAPER)
	for i in 3:
		_add_card(i)
	_claim_btn = A.button(self, "", Rect2(406, 582, 468, 82), A.GOLD, true, 26)
	_claim_btn.pressed.connect(_claim)
	for card in _choices:
		card.focus_neighbor_bottom = card.get_path_to(_claim_btn)
	_back_btn.focus_neighbor_bottom = _back_btn.get_path_to(_choices[0])
	_skip_btn.focus_neighbor_bottom = _skip_btn.get_path_to(_choices[0])
	visibility_changed.connect(func():
		if not visible:
			_stop_demo())


func _add_card(i: int) -> void:
	var card := A.button(self, "", Rect2(48 + 402 * i, 163, 380, 385))
	_choices.append(card)
	card.pressed.connect(_select.bind(i))
	card.draw.connect(_draw_check.bind(i))
	var effect := A.label(card, "", Rect2(13, 216, 354, 90), 21, A.PAPER, CENTER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_constant_override("line_spacing", 0)
	var hint := A.label(card, "", Rect2(16, 314, 348, 53), 20, A.MINT, CENTER)
	hint.add_theme_stylebox_override("normal", A.box(A.INK, A.INK, 0))
	var icon := A.icon(card, null, Rect2(138, 57, 104, 104))
	icon.pivot_offset = icon.size * 0.5
	_cards.append({
		"rank": A.label(card, "", Rect2(17, 17, 104, 37), 19, A.INK, CENTER),
		"kind": A.label(card, "", Rect2(132, 17, 188, 37), 20),
		"icon": icon,
		"title": A.label(card, "", Rect2(12, 168, 356, 47), 32, A.PAPER, CENTER, true),
		"effect": effect,
		"hint": hint,
		"tint": A.LINE,
		"toy": "",
		"weapon": false,
	})


func show_chest(wave: int, options: Array[Dictionary], attrs: AttributeSystem, source: String = "") -> void:
	# 同一波可连续开箱，不能沿用上一箱的选中项或放弃确认。
	_stop_demo()
	_selected = -1
	_skipping = false
	_leaving = false
	_small = not source.is_empty()
	_skip_btn.visible = _small
	_back_btn.visible = not _small
	_title.text = "小宝箱" if _small else "金骨宝箱"
	for color in ["font_color", "font_outline_color"]:
		_title.add_theme_color_override(color, A.MINT if _small else A.GOLD)
	var prompt := "%s   ·   免费选一件" % source if _small else "选一件奖励带去下一波"
	_subtitle.text = "第 %d 波   ·   %s" % [wave, prompt]
	_refresh_action()
	if _deal:
		_deal.kill()
	_deal = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for i in _choices.size():
		_choices[i].visible = i < options.size()
		if _choices[i].visible:
			_choices[i].focus_neighbor_top = _choices[i].get_path_to(_skip_btn if _small else _back_btn)
			_fill_card(i, options[i], attrs)
			# 命中区域保持静止，只让图标依次弹出。
			var icon: TextureRect = _cards[i].icon
			icon.scale = Vector2.ONE * 0.76
			var pop := _deal.tween_property(icon, "scale", Vector2.ONE, 0.22)
			pop.set_delay(0.06 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chest.open(_small)
	show()


func _fill_card(i: int, option: Dictionary, attrs: AttributeSystem) -> void:
	var card := _cards[i]
	var data: Resource = option.data
	var tier: int = option.tier
	var tint: Color = A.TIERS[tier]
	var category := "道具"
	card.toy = data.id if data.id in Toys.IDS else ""
	card.weapon = data is WeaponData
	card.tint = tint
	card.title.text = data.display_name
	card.hint.text = option.hint
	card.hint.add_theme_color_override("font_color", A.MINT)
	if data is WeaponData:
		category = "武器升阶" if option.upgrade_index >= 0 else BuildRules.NAMES[data.damage_scaling] + "武器"
		card.icon.texture = SpriteGenerator.get_sprite("icon_" + data.id)
		var damage := DamageCalculator.calculate_damage(data, tier, attrs)
		var cooldown := DamageCalculator.cooldown(data, tier, attrs)
		card.effect.text = "%s %.1f    间隔 %.2f 秒\n%s" % [
			"每发伤害" if data.id == "shotgun" else "伤害", damage, cooldown, data.description]
	else:
		card.icon.texture = SpriteGenerator.get_sprite("item_" + data.id)
		card.effect.text = data.description
		category = data.category + "道具"
		if card.toy:
			category = "主人玩具 · 限一件"
			card.hint.add_theme_color_override("font_color", A.GOLD)
		elif _weapons and _shop and data.pair_bonus.is_empty():
			_preview_item(card.hint, data, attrs)
	card.rank.text = "%s  T%d" % [A.RARITY[tier], tier + 1]
	card.rank.add_theme_stylebox_override("normal", A.box(tint, tint, 0))
	card.kind.text = category
	card.kind.add_theme_color_override("font_color", A.GOLD if card.toy else A.DIM)
	_choices[i].accessibility_name = "%s，%s，%s，%s，%s" % [
		card.rank.text, card.kind.text, card.title.text, card.effect.text, card.hint.text]
	_style(i)


# 与商店使用同一份当前配装预览。成对加成、升阶层数、玩具说明保留自己的专门提示。
func _preview_item(hint: Label, item: ItemData, attrs: AttributeSystem) -> void:
	var links := Links.describe(item, attrs, _weapons.weapons, _shop.owned_items, false, _discount)
	if links.has("strike_boost"):
		hint.text = links.item if links.strike_boost else item.strike_hint()
	elif item.id == "coupon":
		hint.text = links.details[0].get_slice("·", 0).strip_edges().replace("    ", " ")
	elif not links.weapons.is_empty():
		hint.text = links.weapon
		if not links.benefit:
			hint.add_theme_color_override("font_color", A.CORAL)
	elif item.id == "dangerous_bunny":
		hint.text = links.details.back().replace("    ", " ")
	elif not links.details.is_empty():
		hint.text = links.details[0].replace("    ", " ")
	else:
		hint.text = "当前配装无额外提升"


func _style(i: int) -> void:
	var button := _choices[i]
	var tint: Color = _cards[i].tint
	var picked := _selected == i
	var edge := A.MINT if picked else tint
	var base := Color("37213f") if _cards[i].toy else A.CARD
	var bg := base.lerp(tint, 0.15 if picked else 0.04)
	var face := A.box(bg, edge, 4 if picked else 2, 4)
	face.border_width_top = 6
	face.set_corner_radius_all(18)
	button.add_theme_stylebox_override("normal", face)
	button.add_theme_stylebox_override("hover", face)
	var pressed := face.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.lightened(0.13)
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := A.box(Color.TRANSPARENT, A.PAPER if not picked else Color.TRANSPARENT)
	focus.set_expand_margin_all(4)
	button.add_theme_stylebox_override("focus", focus)
	button.queue_redraw()


func _draw_check(i: int) -> void:
	var card := _choices[i]
	var info := _cards[i]
	var tint: Color = info.tint
	var spot := Vector2(190, 109)
	if info.toy:
		if _selected != i or not _demo or not _demo.visible:
			_draw_paws(card)
	elif info.weapon:
		# 武器用斜切条，道具用圆盘，不只靠品质色区分。
		for dx in [-62, -43, 43, 62]:
			card.draw_line(spot + Vector2(dx - 10, 29), spot + Vector2(dx + 10, -29),
					Color(tint, 0.22 if absi(dx) == 43 else 0.09), 9, true)
	else:
		card.draw_circle(spot, 53, Color(A.INK, 0.42), true, -1, true)
		for a in [0.0, PI]:
			card.draw_arc(spot, 61, a - 0.46, a + 0.46, 14, Color(tint, 0.5), 3, true)
	var center := Vector2(345, 35)
	if _selected == i:
		card.draw_circle(center, 17, A.MINT, true, -1, true)
		card.draw_polyline(PackedVector2Array([center + Vector2(-9, 0), center + Vector2(-2, 7),
			center + Vector2(10, -7)]), A.INK, 4, true)
	else:
		card.draw_circle(center, 14, A.DIM, false, 2, true)


func _draw_paws(card: Button) -> void:
	var gold := Color(A.GOLD, 0.52)
	for side in [-1, 1]:
		for n in 2:
			var at := Vector2(190 + side * (82 + n * 38), 110 - side * 12 + n * 9)
			card.draw_set_transform(at, side * (0.48 + n * 0.4))
			card.draw_circle(Vector2.ZERO, 7, gold, true, -1, true)
			for toe in [Vector2(-9,-7), Vector2(0,-12), Vector2(9,-7)]:
				card.draw_circle(toe, 3.2, gold, true, -1, true)
	card.draw_set_transform(Vector2.ZERO)


func _stop_demo() -> void:
	if _demo and _demo.visible:
		_demo.stop()
		if _selected >= 0:
			_cards[_selected].icon.show()
			_choices[_selected].queue_redraw()


func _play_demo(index: int) -> void:
	if not _demo:
		_demo = ToyDemo.new()
		_demo.finished.connect(_stop_demo)
		add_child(_demo)
	_demo.position = _choices[index].position + Vector2(15, 55)
	_cards[index].icon.hide()
	_demo.play(_cards[index].toy, _cards[index].icon.texture, GameManager.current_character)
	_choices[index].queue_redraw()


func _select(index: int) -> void:
	if _leaving or not _choices[index].is_visible_in_tree():
		return
	_stop_demo()
	if _cards[index].toy:
		_play_demo(index)
	if _selected == index:
		return
	var previous := _selected
	_selected = index
	_skipping = false
	if previous >= 0:
		_style(previous)
	_style(index)
	_refresh_action()


func _toggle_skip() -> void:
	if _leaving or not _skip_btn.is_visible_in_tree():
		return
	_skipping = not _skipping
	_stop_demo()
	if _selected >= 0:
		var previous := _selected
		_selected = -1
		_style(previous)
	_refresh_action()


func _refresh_action() -> void:
	# 放弃与确认分居左上和底部，原位连点只会取消放弃。
	_skip_btn.text = "取消放弃" if _skipping else "放弃奖励"
	A.style(_claim_btn, A.CORAL if _skipping else A.GOLD, true)
	_claim_btn.disabled = _selected < 0 and not _skipping
	if _skipping:
		_claim_btn.text = "确认放弃本箱"
		_claim_btn.focus_neighbor_top = _claim_btn.get_path_to(_skip_btn)
	elif _selected >= 0:
		var action := "免费领取「%s」" if _small else "领取「%s」并整备"
		if _cards[_selected].toy:
			action = "本局带上「%s」"
		_claim_btn.text = action % _cards[_selected].title.text
		_claim_btn.focus_neighbor_top = _claim_btn.get_path_to(_choices[_selected])
	else:
		_claim_btn.text = "请先选择一件"


func _claim() -> void:
	if (_selected < 0 and not _skipping) or _leaving or not is_visible_in_tree():
		return
	_leaving = true
	_claim_btn.disabled = true
	_last_tap = _claim_btn.get_global_rect()
	_repeat_until = Time.get_ticks_msec() + 150
	claimed.emit(_selected)


func _back() -> void:
	if _leaving or not _back_btn.is_visible_in_tree():
		return
	_leaving = true
	back_requested.emit()


func _input(event: InputEvent) -> void:
	# 连点领取时，第二下不能落到刚出现的商店或升级页上。
	if _leaving and Time.get_ticks_msec() < _repeat_until and (event is InputEventScreenTouch or event is InputEventMouseButton):
		if event.pressed and _last_tap.has_point(event.position):
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _leaving or not event.pressed or event.echo:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _skipping:
			_toggle_skip()
		else:
			_back()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_3:
		get_viewport().set_input_as_handled()
		_select(event.keycode - KEY_1)
		_claim_btn.grab_focus()

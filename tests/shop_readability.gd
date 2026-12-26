extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/shop_readability.gd
var game
var ui
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _tap(button: Button) -> void:
	var center := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = center
		touch.pressed = down
		root.push_input(touch, false)
		var click := InputEventMouseButton.new()
		click.device = InputEvent.DEVICE_ID_EMULATION
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = center
		click.pressed = down
		root.push_input(click, false)


# 看实际排版后的字形，避免只验证 Label 的外框，漏掉换行、截断和溢出的数字。
func _check_text(control: Control) -> void:
	if control is Label:
		var box := Rect2(Vector2.ZERO, control.size).grow(1)
		for i in control.text.length():
			if control.text[i].strip_edges().is_empty():
				continue
			var glyph: Rect2 = control.get_character_bounds(i)
			if not glyph.has_area() or not box.encloses(glyph):
				_check(false, "glyph '%s' %s outside %s in %s" % [control.text[i], glyph, box, control.text])
				break
	elif control is Button and not control.text.is_empty():
		var font := control.get_theme_font("font")
		var px := control.get_theme_font_size("font_size")
		var text := font.get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var style := control.get_theme_stylebox("disabled" if control.disabled else "normal")
		var space := control.size - style.get_minimum_size()
		_check(text.x <= space.x + 1 and text.y <= space.y + 1, "button clipped " + control.text)


func _separate(nodes: Array, context: String, gap := 0.0) -> void:
	var seen: Array[Control] = []
	for field in nodes:
		if field.is_visible_in_tree():
			for other in seen:
				_check(not field.get_global_rect().grow(gap).intersects(other.get_global_rect()),
						context + " overlap " + str(field) + " / " + str(other))
			seen.append(field)


func _audit() -> void:
	await process_frame
	var bands := [ui._wave_label, ui._reroll_button, ui._next_wave_button,
			ui._shelf_hint, ui._gear_button, ui._build_button]
	for i in ui._offers.size():
		var card = ui._offers[i]
		bands.append(card.panel)
		_separate([card.kind, card.badge, card.lock, card.icon, card.title, card.description,
			card.cost_line, card.preview, card.synergy, card.link_button, card.buy], card.title.text)
		_separate([card.inspect, card.lock, card.link_button, card.buy], "hit areas")
		var slot = game.shop_manager.get_slot(i)
		if slot.item_data == null:
			_check(not card.inspect.visible and not card.buy.visible and not card.lock.visible, "sold")
			continue
		_check(card.title.text == slot.item_data.display_name and card.title.visible, "name")
		_check(card.lock.visible and card.buy.visible and card.kind.visible and card.badge.visible,
				"missing actions or tags on " + card.title.text)
		_check(card.coin.visible and card.price.visible and card.price.text == str(slot.price),
				"consistent price " + card.title.text)
		_separate([card.coin, card.price], "currency")
		var box: StyleBox = card.buy.get_theme_stylebox("disabled" if card.buy.disabled else "normal")
		_check(card.buy.size.x - box.content_margin_right <= card.coin.position.x, "reserve price column")
		_check(card.inspect.visible != slot.is_weapon and card.link_button.visible == card.inspect.visible,
				"stale item controls on " + card.title.text)
	_separate(bands, "shelf", 1.0)
	for node in ui.find_children("*", "Control", true, false):
		if node.is_visible_in_tree():
			_check_text(node)


func _stock(ids: Array) -> void:
	for i in ids.size():
		var slot = game.shop_manager.get_slot(i)
		var item = game.item_database.get_item_by_id(ids[i])
		slot.item_data = item if item else game.item_database.get_weapon_by_id(ids[i])
		slot.is_weapon = item == null
		slot.item_tier = i if slot.is_weapon else item.tier
		slot.price = 590 if i == 2 else 10
	game._refresh_shop_ui()
	await _audit()


func _check_categories(item, weapon) -> void:
	# 同品阶、都未锁定时，对比卡片本身，避免只靠品名、图标或品质色来区分类别。
	_check(item.tier == weapon.tier and not item.locked and not weapon.locked, "matched tier")
	var a: StyleBoxFlat = item.panel.get_theme_stylebox("panel")
	var b: StyleBoxFlat = weapon.panel.get_theme_stylebox("panel")
	_check(a.bg_color != b.bg_color or a.corner_radius_top_left != b.corner_radius_top_left,
			"weapon and item need distinct surfaces")


# 把每系两件联动的道具带齐，再从 1 件补到 2 件，同时激活混搭。
# 逐字检查货架、下一档和满套，最后切回短提示，防止沿用上一张卡的高度。
func _check_build_effects() -> void:
	var db = game.item_database
	var items: Array = db.get_all_items().filter(func(it): return not it.pair_bonus.is_empty())
	var weapons := ["sword","pistol","laser_gun","wrench"]
	var slot = load("res://scripts/economy/shop_manager.gd").ShopSlot.new()
	slot.price = 30
	slot.is_weapon = true
	var card = ui._offers[0]
	for pair in [[0,1],[1,2],[2,3],[3,0],[2,1]]:
		var family: int = pair[0]
		var other := {"data":db.get_weapon_by_id(weapons[pair[1]])}
		slot.item_data = db.get_weapon_by_id(weapons[family])
		var one := {"data":slot.item_data}
		var info := BuildRules.shop_info([one,other,other],items,[slot],[""])
		ui._render_offer(card,slot,200,"",ui._attrs,info.offers[0],{})
		await process_frame
		_check(card.synergy.is_visible_in_tree() and card.synergy.text.replace("\n"," ") == info.offers[0],
				"all pair and mix effects on shelf")
		_check(card.synergy.get_theme_font_size("font_size") >= 17 and card.synergy.size.x <= 268,
				"legible activation " + card.synergy.text)
		_check(card.synergy.get_theme_color("font_color") == ui.A.MINT, "new set stands out")
		_check_text(card.synergy)
		_separate([card.preview,card.synergy,card.buy],"activation")
		ui._build_button.pressed.emit()
		var school = ui._schools[family]
		ui._refresh_build(BuildRules.shop_info([one,one,other,other],items,[],[]),6)
		await process_frame
		_check_text(ui._mix_hint)
		_check_text(ui._guard_hint)
		_separate([ui._mix_hint,ui._guard_hint,ui._bag_title],"mixed bonuses")
		var guarded: bool = pair == [1,2] or pair == [2,1]
		_check(ui._mix_hint.get_theme_color("font_color") == ui.A.MINT
				and (ui._guard_hint.get_theme_color("font_color") == ui.A.MINT) == guarded, "independent colors")
		for count in [1,6,2,0]:
			var gear := []
			for i in count:
				gear.append(one)
			var rows: Array = BuildRules.shop_info(gear,items,[],[]).sets
			ui._refresh_build({"sets":rows},6)
			await process_frame
			var active: String = rows[family].active if count >= 2 else "未激活"
			_check(school.current.text.replace("\n"," ") == active
					and school.upcoming.text.replace("\n"," ") == rows[family].next, "all effects in bag")
			_separate([school.title,school.current,school.upcoming],"set rows")
			for label in [school.current,school.upcoming]:
				_check_text(label)
				_check(label.is_visible_in_tree() and label.get_theme_font_size("font_size") >= 17 and label.size.x <= 234
						and school.summary.get_global_rect().encloses(label.get_global_rect()), "set bounds " + label.text)
		ui._build_button.pressed.emit()
	ui._render_offer(card,slot,200,"",ui._attrs,"已满阶",{})
	await process_frame
	_check(card.synergy.size.y == 36 and card.synergy.position.y == 279, "restore single line")


func _run() -> void:
	root.size = Vector2i(667, 375)
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "tesla_coil")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	ui = game.shop_ui
	var wm = game.player.weapon_manager
	wm.add_weapon(game.item_database.get_weapon_by_id("shotgun"), 1)
	game.economy_manager.add_materials(100)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for frame in 20: await process_frame
	await _stock(["metal_detector", "shotgun", "dog_bone", "frost_bell"])
	var cards = ui._offers
	var balance: int = gm.current_materials
	_check_categories(cards[0], cards[1])
	_check_categories(cards[2], cards[3])
	_check(cards[0].cost_line.visible and cards[0].links.benefit, "cost and weapon link")
	_check(cards[2].buy.disabled, "insufficient funds")
	var lock_style := cards[3].lock.get_theme_stylebox("normal") as StyleBoxFlat
	var merge_style := cards[1].buy.get_theme_stylebox("normal") as StyleBoxFlat
	var price_style := cards[2].buy.get_theme_stylebox("normal") as StyleBoxFlat
	game._refresh_shop_ui()
	_check(cards[3].lock.get_theme_stylebox("normal") == lock_style
			and cards[1].buy.get_theme_stylebox("normal") == merge_style
			and cards[2].buy.get_theme_stylebox("normal") == price_style, "same styles survive a shelf update")
	_check(merge_style.bg_color == ui.A.GOLD and price_style.bg_color == ui.Art.BAG
			and lock_style.content_margin_left == 29 and price_style.content_margin_right == 105,
			"merge, item and lock have separate colors and margins")
	_tap(cards[0].link_button)
	_check(ui._link_panel.visible and "金属探测器" in ui._link_panel._title.text, "correct details")
	_tap(ui._link_panel._back)
	_tap(cards[2].buy)
	_tap(cards[3].lock)
	_check(cards[3].locked and gm.current_materials == balance, "locked without spending")
	_check(cards[3].lock.get_theme_stylebox("normal").bg_color == ui.A.GOLD, "lock highlights")
	_tap(cards[0].buy)
	_tap(cards[1].buy)
	await _audit()
	_check(gm.current_materials == balance - 20 and wm.weapons[1].tier == 2, "buy and merge once each")
	# 首波重抽先给两把武器。留一把武器在架上，让另两个已购槽位交换类型。
	_tap(ui._reroll_button)
	await _audit()
	_check(cards[3].locked and cards[3].title.text == "冰霜铃", "lock retained")
	_check(cards[0].item == null and cards[1].item != null, "sold slots change category on reroll")
	_check(cards[1].buy.get_theme_stylebox("normal").bg_color == ui.Art.BAG, "item replaces merge color")
	_tap(cards[3].lock)
	_check(not cards[3].locked, "unlock")
	_check(cards[3].lock.get_theme_stylebox("normal").bg_color == Color.TRANSPARENT, "unlock restores outline")
	await _stock(["tesla_coil", "twin_fang", "shotgun", "frost_bell"])
	_check("合成" in cards[2].buy.text, "equipped T3 shotgun available to merge")
	_tap(ui._gear_button)
	_tap(ui._equipped[1].sell)
	_tap(ui._confirm_sale)
	_tap(ui._gear_back)
	await _audit()
	_check(wm.weapons.size() == 1 and "合成" not in cards[2].buy.text, "no stale merge after sale")
	_check(cards[2].buy.get_theme_stylebox("normal").bg_color == ui.Art.BLADE,
			"sale restores weapon color even while unaffordable")
	game.economy_manager.add_materials(600)
	await _stock(["dog_bone", "exoskeleton", "metal_detector", "flux_core"])
	_check(cards[2].price.visible and cards[2].price.text == "590", "same slot can now show the price")
	_check(not cards[2].buy.disabled and cards[2].buy.get_theme_font_size("font_size") == 22
			and "590" in cards[2].buy.accessibility_name, "price, size and accessibility update with balance")
	var links: Dictionary = cards[0].links
	for card in cards:
		_tap(card.lock)
	_check(is_same(links,cards[0].links) and ui._reroll_button.disabled and "全部已锁定" in ui._reroll_button.text,
			"locking all keeps previews and disables rerolls")
	game.economy_manager.spend_materials(150)
	_tap(cards[1].lock)
	_check(not ui._reroll_button.disabled and cards[2].buy.disabled and ui._balance == gm.current_materials,
			"wallet change during lock needs a full price update")
	await _check_build_effects()
	print("Shop readability failures: ", failures)
	quit(int(failures > 0))

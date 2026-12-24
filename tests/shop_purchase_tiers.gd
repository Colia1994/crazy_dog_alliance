# godot --headless --fixed-fps 60 --script res://tests/shop_purchase_tiers.gd
extends SceneTree

const PRICE := 30
var failures := 0
var game
var wm
var card
var weapon: WeaponData
var charges: Array[int] = []
var merges: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _tap() -> void:
	var center: Vector2 = root.get_final_transform() * card.buy.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = center
		touch.pressed = down
		root.push_input(touch, false)
		var event := InputEventMouseButton.new()
		event.device = InputEvent.DEVICE_ID_EMULATION
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event, false)


func _check_labels() -> void:
	for field: Label in [card.kind, card.preview]:
		if not field.visible:
			continue
		_check(card.panel.get_global_rect().encloses(field.get_global_rect()), field.text + " outside card")
		var box := Rect2(Vector2.ZERO, field.size).grow(1)
		for i in field.text.length():
			if not field.text[i].strip_edges().is_empty():
				var glyph := field.get_character_bounds(i)
				_check(glyph.has_area() and box.encloses(glyph), "clipped " + field.text)


# 这里和断言都使用玩家看到的 T1 ~ T4，只在与游戏交互时换算。
func _case(owned: Array, tier: int, expected: Array, target := -1, balance := PRICE, same_id := true) -> void:
	var context := "%s + T%d, balance %d" % [owned, tier, balance]
	while wm.get_weapon_count():
		wm.remove_weapon(wm.get_weapon_count() - 1)
	var original: WeaponData = weapon if same_id else game.item_database.get_weapon_by_id("pistol")
	for level in owned:
		wm.add_weapon(original, level - 1)
	var before: Array = wm.weapons.duplicate()
	var slot = game.shop_manager.get_slot(0)
	slot.item_data = weapon
	slot.item_tier = tier - 1
	slot.is_weapon = true
	slot.price = PRICE
	game.economy_manager.set_materials(balance)
	charges.clear()
	merges.clear()
	game._refresh_shop_ui()
	await process_frame
	_check_labels()
	var merge := target >= 0
	var full: bool = owned.size() == wm.max_weapons and not merge
	var refused := full or balance < PRICE
	_check(card.buy.disabled == refused and card.price.text == str(PRICE), context + " quote")
	_check("T%d" % tier in card.kind.text, context + " offered tier")
	if merge:
		_check(card.kind.text == "T%d + T%d → T%d" % [tier, tier, tier + 1], context + " equation")
		_check("→" in card.description.text and card.preview.text.count("→") == 2, context + " stat changes")
		if not refused:
			_check(card.buy.text == "合成 T%d" % (tier + 1), context + " merge result")
	elif full:
		_check("武器槽已满" in card.preview.text and "合成" not in card.buy.text, context + " full")
	elif not same_id:
		_check(card.buy.text == "买下" and "保留" not in card.preview.text, context + " different model")
	elif not refused:
		_check(card.buy.text == "另购 T%d" % tier and "攻击距离" in card.preview.text, context + " new slot")
		if tier == 4 and 4 in owned:
			_check("已满级" in card.preview.text, context + " capped")
		else:
			_check("保留 T%d" % owned[0] in card.preview.text and "另加 T%d" % tier in card.preview.text,
					context + " preserve existing")
	_tap()
	_tap()
	await process_frame
	var actual := []
	for i in wm.weapons.size():
		actual.append(wm.weapons[i].tier + 1)
		if i < before.size():
			_check(before[i] == wm.weapons[i], context + " preserved slot " + str(i))
	_check(actual == expected, context + " actual " + str(actual))
	if refused:
		_check(charges.is_empty() and merges.is_empty() and slot.item_data == weapon
				and card.buy.visible and game.economy_manager.get_materials() == balance, context + " no purchase")
		return
	_check(charges == [PRICE] and game.economy_manager.get_materials() == balance - PRICE, context + " paid once")
	_check(merges == ([target] if merge else []), context + " exact merge target")
	_check(slot.item_data == null and not card.buy.visible and card.preview.visible, context + " sold")
	var receipt := "已合成 T%d" % (tier + 1) if merge else "已另购 T%d" % tier
	if not same_id:
		receipt = "已买下 T%d" % tier
	_check_labels()
	_check(receipt in card.preview.text, context + " receipt " + card.preview.text)


func _run() -> void:
	root.size = Vector2i(667, 375)
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	wm = game.player.weapon_manager
	weapon = wm.weapons[0].data
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for frame in 20:
		await process_frame
	card = game.shop_ui._offers[0]
	game.economy_manager.materials_spent.connect(func(value): charges.append(value))
	wm.weapon_merged.connect(func(index, _tier): merges.append(index))
	for old in range(1, 5):
		for offered in range(1, 5):
			if old == offered and old < 4:
				await _case([old], offered, [old + 1], 0)
			else:
				await _case([old], offered, [old, offered])
	await _case([1], 1, [1, 1], -1, PRICE, false)
	await _case([1, 2, 3], 4, [1, 2, 3, 4])
	await _case([1, 2, 3, 4], 4, [1, 2, 3, 4, 4])
	await _case([1, 2, 2, 3, 4, 4], 2, [1, 3, 2, 3, 4, 4], 1)
	await _case([1, 1, 1, 1, 1, 1], 2, [1, 1, 1, 1, 1, 1])
	await _case([4, 4, 4, 4, 4, 4], 4, [4, 4, 4, 4, 4, 4])
	await _case([1], 1, [1], 0, PRICE - 1)
	await _case([1], 2, [1], -1, PRICE - 1)
	print("Shop purchase tier checks failed: ", failures)
	quit(int(failures > 0))

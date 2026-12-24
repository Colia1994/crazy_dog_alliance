extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/supply_ui.gd
var failures := 0
var shop
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var slots := []
var hints := ["合成升级 → T2", "", "", ""]
var owned := []
var sales := []
var buys := []
var rerolls := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _refresh(materials := 100, cost := 2) -> void:
	shop.refresh(slots, materials, cost, hints, owned, 6, attrs)


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	shop = load("res://scripts/ui/shop_ui.gd").new()
	shop.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(shop)
	paused = true
	# A fixed projectile fixture makes numerical assertions independent of weapon tuning.
	var gun := WeaponData.new()
	gun.id = "shotgun"
	gun.display_name = "霰弹枪"
	gun.description = "每次扇形散射三发弹丸"
	gun.weapon_type = WeaponData.WeaponType.RANGED
	gun.damage_scaling = WeaponData.DamageScaling.RANGED_DMG
	gun.attack_cooldown = [0.8, 0.6, 0.4, 0.2] as Array[float]
	attrs.add_modifier("test", GameEnums.Attribute.DAMAGE, 50)
	attrs.add_modifier("test", GameEnums.Attribute.ATTACK_SPEED, 100)
	attrs.add_modifier("test", GameEnums.Attribute.RANGE, 20)
	for data in [gun, db.get_weapon_by_id("hammer"), db.get_item_by_id("coffee"), db.get_item_by_id("dog_bone")]:
		var slot = load("res://scripts/economy/shop_manager.gd").ShopSlot.new()
		slot.item_data = data
		slot.price = 17 if slots.size() < 3 else 349
		slot.is_weapon = data is WeaponData
		slots.append(slot)
		if slot.is_weapon:
			owned.append({"id": data.id, "name": data.display_name, "data": data, "tier": 0, "sell_price": 7, "can_sell": true})
	shop.weapon_sold.connect(func(index): sales.append(index))
	shop.slot_locked.connect(func(index):
		slots[index].is_locked = not slots[index].is_locked
		_refresh())
	shop.rerolled.connect(func(): rerolls += 1)
	shop.item_purchased.connect(func(index):
		buys.append(index)
		slots[index].item_data = null
		_refresh())
	_refresh(12, 20)
	shop.show_animated()
	for i in 20:
		await process_frame
	var first = shop._offers[0]
	_check("T1 → T2" in first.kind.text and "每发伤害" in first.description.text, "shotgun merge units")
	_check("12.0 → 24.0" in first.description.text, "damage after modifiers")
	_check("0.40 → 0.30" in first.preview.text and "60 → 66" in first.preview.text, "interval and distance")
	_check(first.buy.disabled and "差 5 材料" in first.buy.text, "material shortfall")
	_check(shop._reroll_button.disabled and "差 8" in shop._reroll_button.text, "refresh shortfall")
	first.buy.pressed.emit()
	shop._reroll_button.pressed.emit()
	_check(buys.is_empty() and rerolls == 0, "unaffordable actions blocked")
	for offer in shop._offers:
		for child in offer.panel.get_children():
			_check(offer.panel.get_global_rect().encloses(child.get_global_rect()), "card overflow " + str(child.get_global_rect()))
		_check(offer.description.get_line_count() <= 2, "description wraps over preview")
	var gm = root.get_node("GameManager")
	gm.current_wave = 19
	_refresh()
	_check("走出火圈" in shop._shelf_hint.text and "斜移" in shop._shelf_hint.text, "shop teaches boss counters")
	_check("满血" in shop._shelf_hint.text and "一次" in shop._shelf_hint.text and shop._shelf_hint.get_line_count() == 1,
			"boss tip explains one full-health guard on a single line")
	shop._gear_button.pressed.emit()
	_check("伤害" in shop._details.text, "hint never hides equipped stats")
	shop._gear_back.pressed.emit()
	_check("走出火圈" in shop._shelf_hint.text, "restore boss tip after inspect")
	gm.current_wave = 18
	_refresh()
	_check("走出火圈" not in shop._shelf_hint.text, "no premature boss tips")
	_check_sale()
	shop._gear_back.pressed.emit()
	_check_lock_and_buy()
	print("Supply UI checks failed: ", failures)
	quit(int(failures > 0))


func _check_sale() -> void:
	shop._gear_button.pressed.emit()
	var first = shop._equipped[0]
	var second = shop._equipped[1]
	first.inspect.grab_focus()
	_check("每发伤害 12.0" in shop._details.text and "间隔 0.40" in shop._details.text and "距离 60" in shop._details.text, "focus inspection")
	second.inspect.mouse_entered.emit()
	_check("骨头锤" in shop._details.text and "横扫" in shop._details.text, "hover inspection")
	second.sell.pressed.emit()
	_check(shop._confirm_sale.visible and "骨头锤" in shop._details.text and "+7" in shop._confirm_sale.text, "correct quote")
	_check(second.sell.find_next_valid_focus() == shop._confirm_sale, "keyboard can reach confirmation")
	_check(not shop._details.get_global_rect().intersects(shop._confirm_sale.get_global_rect()), "prompt does not overlap")
	second.sell.pressed.emit()
	_check(sales.is_empty() and not shop._confirm_sale.visible, "double click cancels")
	first.sell.pressed.emit()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	_check(not shop._confirm_sale.visible and sales.is_empty(), "escape cancels in paused shop")
	first.sell.pressed.emit()
	shop.hide()
	shop.show()
	_check(not shop._confirm_sale.visible, "pending sale cleared between waves")
	shop._gear_button.pressed.emit()
	first.sell.pressed.emit()
	_refresh()
	shop._confirm_sale.pressed.emit()
	_check(sales.is_empty(), "stale confirmation cancelled on refresh")
	second.sell.pressed.emit()
	shop._confirm_sale.pressed.emit()
	shop._confirm_sale.pressed.emit()
	_check(sales == [1], "emit one sale for confirmed slot")
	owned.pop_back()
	owned[0].can_sell = false
	_refresh()
	first.sell.pressed.emit()
	_check(first.sell.disabled and not shop._confirm_sale.visible and not second.inspect.visible, "protect last weapon")


func _check_lock_and_buy() -> void:
	var first = shop._offers[0]
	first.lock.pressed.emit()
	_check(first.locked and first.lock.text == "已锁定", "lock button")
	var locked_tween: Tween = first.reveal
	var other_tween: Tween = shop._offers[1].reveal
	shop._reroll_button.pressed.emit()
	_check(rerolls == 1 and first.reveal == locked_tween and shop._offers[1].reveal != other_tween, "locked card remains steady")
	for i in range(1, 4):
		shop._offers[i].lock.pressed.emit()
	shop._reroll_button.pressed.emit()
	_check(shop._reroll_button.disabled and rerolls == 1, "all locked")
	first.lock.pressed.emit()
	_check(not first.locked and not shop._reroll_button.disabled, "unlock")
	first.buy.pressed.emit()
	first.buy.pressed.emit()
	_check(buys == [0] and first.buy.disabled and "已合成" in first.preview.text, "single purchase and merge receipt")

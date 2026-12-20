extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/shop_guide.gd
var failures := 0
var game
var ui


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _offer(index: int, data: Resource) -> void:
	var slot = game.shop_manager.get_slot(index)
	slot.item_data = data
	slot.is_weapon = data is WeaponData
	slot.item_tier = 0 if slot.is_weapon else data.tier
	slot.price = 10


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 12345, "wrench")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	ui = game.shop_ui
	game.wave_manager._complete_wave()
	game.economy_manager.add_materials(200)
	var db = game.item_database
	_offer(0, db.get_item_by_id("coffee"))
	_offer(1, db.get_item_by_id("coupon"))
	_offer(2, db.get_item_by_id("flux_core"))
	_offer(3, db.get_weapon_by_id("tesla_coil"))
	game._refresh_shop_ui()
	for i in 20:
		await process_frame
	_check(paused and ui.visible, "shop fixture")
	var coffee = ui._offers[0]
	var coupon = ui._offers[1]
	var core = ui._offers[2]
	var coil = ui._offers[3]
	for i in 3:
		var badge = ui._offers[i].badge
		var item = game.shop_manager.get_slot(i).item_data
		_check(badge.is_visible_in_tree() and item.category in badge.text and "道具" in badge.text,
				"item type and purpose on " + item.id)
	_check("工程" in coil.badge.text and "武器" in coil.badge.text, "weapon and item of same family differ")
	_check("T1" in coffee.kind.text and "T3" in core.kind.text, "rarity remains separate from category")
	_check("攻速" in coffee.description.text and "伤害" not in coffee.description.text
			and coffee.preview.visible and "攻速" in coffee.preview.text and "→" in coffee.preview.text,
			"gain and projected speed remain separate from drawback")
	_check(coffee.cost_line.visible and "伤害" in coffee.cost_line.text and "-2%" in coffee.cost_line.text,
			"coffee drawback visible")
	_check(not coupon.cost_line.visible and "5%" in coupon.description.text and "生效" in coupon.preview.text,
			"discount is beneficial and explains when prices change")
	_check(core.synergy.visible and ("待激活" in core.synergy.text or "还差" in core.synergy.text),
			"one engineering weapon is short of the pair")

	coffee.buy.pressed.emit()
	_check(coffee.buy.disabled and not coffee.badge.visible and not coffee.cost_line.visible
			and not coffee.synergy.visible, "sold slot clears labels")
	coupon.buy.pressed.emit()
	coil.buy.pressed.emit()
	_check(core.synergy.visible and "激活" in core.synergy.text and "待激活" not in core.synergy.text
			and "还差" not in core.synergy.text and "护甲" in core.synergy.text, "pair bonus ready after purchase")
	ui._build_button.pressed.emit()
	_check(ui._filters["工程"].disabled, "weapons alone do not count as owned items")
	core.buy.pressed.emit()
	_check(not ui._filters["工程"].disabled, "new category available on purchase")
	_check(not core.badge.visible and not core.synergy.visible, "sold pair clears its condition")
	ui._filters["工程"].pressed.emit()
	_check(ui._bag.size() == 1 and ui._bag[0].id == "flux_core" and "磁通核心" in ui._bag_details.text,
			"engineering owns only the core")
	_check(ui._bag_buttons[0].visible and not ui._bag_buttons[1].visible, "filter hides stale items")
	ui._filters["输出"].pressed.emit()
	_check("咖啡" in ui._bag_details.text, "filter updates selected item")
	_offer(0, db.get_item_by_id("coffee"))
	game._refresh_shop_ui()
	coffee.buy.pressed.emit()
	_check(ui._bag.size() == 1 and ui._bag[0].id == "coffee" and ui._bag[0].count == 2,
			"refresh keeps the category and updates its stack")
	ui._filters["全部"].pressed.emit()
	_check(ui._bag.size() == 3 and ui._bag_buttons[2].visible, "restore all owned items")
	_offer(0, db.get_item_by_id("bandage"))
	game._refresh_shop_ui()
	_check(coffee.badge.visible and "生存" in coffee.badge.text and not coffee.cost_line.visible,
			"a fresh offer clears the previous downside")
	_offer(3, db.get_weapon_by_id("tesla_coil"))
	game._refresh_shop_ui()
	_check("武器" in coil.badge.text and "T2" in coil.kind.text and "合成" in coil.buy.text,
			"weapon category and merge result both remain visible")
	print("Shop guide checks failed: ", failures)
	quit(1 if failures else 0)

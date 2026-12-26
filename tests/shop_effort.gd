# godot --headless --fixed-fps 60 --script res://tests/shop_effort.gd
extends "res://tests/build_runs.gd"

var receipts := [0]


func _initialize() -> void:
	families = BUILDS.melee
	_run.call_deferred()


func _offer(game) -> void:
	for slot in game.shop_manager.get_slots():
		slot.item_data = game.item_database.get_weapon_by_id("fist")
		slot.price = 15
		slot.item_tier = 0
		slot.is_weapon = true
		slot.is_locked = false


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	var failures := 0
	for option in ["first-shelf", "one-reroll", ""]:
		var ok := await _check_policy(gm, option)
		if not ok:
			failures += 1
	print("Shop effort failures: ", failures)
	quit(0 if failures == 0 else 1)


func _check_policy(gm, option: String) -> bool:
	shop_policy = option
	shop_visits = 0
	shop_rerolls = 0
	purchases = 0
	receipts = [0]
	gm.start_new_game(null, 0, 218, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for i in 20:
		await process_frame
	# 每屏都放四件可买的武器，材料足够持续购买，排除提前没钱或无合适商品。
	game.economy_manager.set_materials(3000)
	_offer(game)
	game._refresh_shop_ui()
	game.shop_manager.shop_rerolled.connect(func():
		receipts.append(0)
		_offer(game))
	game.shop_manager.item_purchased.connect(func(_index): receipts[-1] += 1)
	await _shop(game, gm)
	var limit := 0 if option == "first-shelf" else (1 if option == "one-reroll" else 8)
	var ok := shop_visits == 1 and shop_rerolls == limit and receipts.size() == limit + 1
	if limit < 8:
		ok = ok and purchases == (limit + 1) * 4 and receipts.all(func(n): return n == 4)
	print("RECEIPTS ", receipts, " visits=", shop_visits, " rerolls=", shop_rerolls, " purchases=", purchases)
	return ok

extends SceneTree

var failures := 0
var gm
var game
var small


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	gm = root.get_node("GameManager")
	small = load("res://scripts/economy/small_chest.gd")
	var trees = load("res://scripts/core/snack_tree.gd")
	var winner := 0
	var chance := 0
	for id in range(1, 10001):
		if small.from_tree(id, 10):
			chance += 1
			if not winner and not trees.plan(id, 10, 60).is_empty():
				winner = id
	_check(chance > 700 and chance < 900, "8 percent independent tree reward")
	gm.progress = gm.Progress.new()
	gm.start_new_game(null, 0, winner, "fist")
	gm.go_to_game()
	await scene_changed
	game = current_scene
	var shop = game.shop_manager
	var wm = game.player.weapon_manager
	var states := [gm.loot_motion.state, shop._rng.state, wm.attribute_system.combat_rng.state]
	for id in 200:
		for source in [small.TREE, small.ELITE]:
			var choices: Array = small.roll(id, 16, source, shop, wm)
			_check(choices.size() == 3 and choices == small.roll(id, 16, source, shop, wm), "three stable offers")
			var seen := {}
			var categories := {}
			for choice in choices:
				var item: ItemData = choice.data
				_check(not seen.has(item.id) and shop.can_purchase_item(item) and item.tier == choice.tier, "valid unique items")
				seen[item.id] = true
				categories[item.category] = true
				_check(choice.tier <= (1 if source == small.TREE else 2), "no legendary loot")
			_check(categories.size() >= 2, "different tradeoffs")
			if source == small.ELITE:
				_check(choices[0].tier >= 1 and choices[1].tier == 1, "two quality elite picks")
	_check(states == [gm.loot_motion.state, shop._rng.state, wm.attribute_system.combat_rng.state], "isolated RNG")
	game._start_wave(10)
	game.spawner.set_physics_process(false)
	wm.set_physics_process(false)
	game._on_wave_timer_updated(game._tree_roll.remaining)
	var tree = game._snack_tree
	tree.take_damage(99999)
	tree.take_damage(99999)
	await process_frame
	var drops := get_nodes_in_group("drops")
	_check(drops.size() == 2, "one bonus plus the original tree drop")
	var box = drops.back()
	_check(box.drop_type == box.DropType.CHEST and box.get_node("Sprite2D").texture != null, "chest artwork")
	box._on_body_entered(game.player)
	box.force_collect()
	_check(game._small_chests == [small.TREE] and not paused, "pick up once without interrupting")
	for i in 16:
		game.spawner._spawn_one()
	var elite = game.hud._encounter
	elite.take_damage(99999)
	await process_frame
	game.wave_manager._complete_wave()
	var flights: Array = game._sweep._flights
	_check(flights.any(func(f): return f.kind == 4) and game._small_chests == [small.TREE, small.ELITE], "collect missed chest")
	game._sweep.finish()
	var ui = game.chest_ui
	var before: int = game.economy_manager.get_materials()
	var choice: ItemData = game._chest_options[0].data
	ui._choices[0].pressed.emit()
	ui._claim_btn.pressed.emit()
	ui._claim_btn.pressed.emit()
	_check(shop.owned_items == [choice] and game._small_chests == [small.ELITE] and ui.visible, "first free pick then second chest")
	_check(choice.id in game.player._runner._gear.worn.values(), "wear reward")
	ui._skip_btn.pressed.emit()
	ui._claim_btn.pressed.emit()
	_check(shop.owned_items.size() == 1 and not ui.visible and game._small_chests.is_empty(), "deliberate skip")
	_check(game.economy_manager.get_materials() == before, "no charge")
	while game.level_up_ui.visible:
		game.level_up_ui._option_buttons[0].pressed.emit()
		await process_frame
	_check(game.shop_ui.visible, "back to the shop")
	var slot = shop.get_slot(0)
	slot.item_data = game.item_database.get_item_by_id("crown")
	slot.is_weapon = false
	slot.item_tier = slot.item_data.tier
	slot.price = 1
	game._refresh_shop_ui()
	game.shop_ui._offers[0].buy.pressed.emit()
	_check("crown" in game.player._runner._gear.worn.values(), "wear purchase as well")
	print("Tree rolls: ", chance, "/10000, small chest failures: ", failures)
	quit(int(failures != 0))

extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.go_to_character_select()
	await scene_changed
	current_scene.set_run_seed(218)
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	var wm = game.player.weapon_manager
	var attrs: AttributeSystem = game.player.attribute_system
	var armor := attrs.get_attribute(GameEnums.Attribute.ARMOR)
	var weapon = wm.weapons[0].data
	game.wave_manager._complete_wave()
	game._sweep.finish()
	game.economy_manager.add_materials(30)
	# 先买 T2，再用 T1 把开局武器升成第二把 T2。
	for tier in [1, 0]:
		var offer = game.shop_manager.get_slot(0)
		offer.item_data = weapon
		offer.item_tier = tier
		offer.price = 10
		offer.is_weapon = true
		game._refresh_shop_ui()
		game.shop_ui.item_purchased.emit(0)
		if tier == 1:
			_check(wm.merge_partner(0) == -1, "different tiers cannot merge")
	_check(wm.merge_partner(1) == 0 and wm.merge_partner(0) == 1, "matching purchase and starter")
	_check(attrs.get_attribute(GameEnums.Attribute.ARMOR) == armor + 1, "two melee bonus")
	var balance: int = game.economy_manager.get_materials()
	for index in [-1, 4, 1, 1, 0]:
		game.shop_ui.merge_requested.emit(index)
	_check(wm.weapons.size() == 1 and wm.weapons[0].tier == 2, "one T3 survives repeated inputs")
	_check(attrs.get_attribute(GameEnums.Attribute.ARMOR) == armor, "remove lost bonus")
	_check(game.economy_manager.get_materials() == balance, "merging never pays out a sale")
	wm.add_weapon(weapon, 2)
	game._on_shop_next_wave()
	game.shop_ui.merge_requested.emit(0)
	_check(wm.weapons.size() == 2, "cannot merge during combat")
	wm.merge_weapon_at(0)
	wm.merge_weapon_at(1)
	_check(wm.merge_partner(0) < 0, "two T4 weapons cannot merge")
	print("Shop merge failures: ", failures)
	quit(int(failures != 0))

extends "res://tests/build_runs.gd"

# 和 build_runs 一样通过实际商店与战斗推进。在进入关卡前记录配装，避免按胜负倒推强弱。
func _run() -> void:
	root.size = Vector2i(844, 390)
	await super._run()


func _shop(game, gm) -> void:
	await super._shop(game, gm)
	if gm.current_wave == 2:
		print("VIEW ", root.size, " ", root.get_visible_rect())
		game.player.player_damaged.connect(func(loss):
			if gm.current_wave < 20:
				print("HURT ", JSON.stringify({"w":gm.current_wave,"loss":loss,
					"hp":game.player.current_hp, "max":game.player.max_hp})))
	if gm.current_wave in [9, 15, 20]:
		var nominal := 0.0
		var gear := []
		for slot in game.player.weapon_manager.weapons:
			var shots := 3 if slot.data.id == "shotgun" else 1
			nominal += shots * DamageCalculator.calculate_dps(slot.data, slot.tier, game.player.attribute_system)
			gear.append([slot.data.id, slot.tier + 1])
		var items := []
		for item in game.shop_manager.owned_items:
			items.append(item.id)
		print("LOADOUT ", JSON.stringify({"w":gm.current_wave,"dps":nominal,"gear":gear,"items":items,
			"stats":game.player.attribute_system.snapshot()}))

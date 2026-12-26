extends "res://tests/build_runs.gd"

const ToyBox := preload("res://scripts/economy/toy_box.gd")
var toy_result := {"id":"", "wave":0, "hits":0, "damage":0, "boss":0}

# 和 build_runs 一样通过实际商店与战斗推进。在进入关卡前记录配装，避免按胜负倒推强弱。
func _run() -> void:
	root.size = Vector2i(844, 390)
	await super._run()


# 可选的第七个参数 toys 或具体玩具 ID。只拿实际开到的奖励，默认仍拿第一件。
func _pick_small_chest(game) -> int:
	var args := OS.get_cmdline_user_args()
	if args.size() < 7 or not toy_result.id.is_empty():
		return 0
	for i in game._chest_options.size():
		var id: String = game._chest_options[i].data.id
		if id in ToyBox.IDS and args[6] in ["toys", id]:
			toy_result.id = id
			toy_result.wave = game._current_wave
			game.spawner.enemy_spawned.connect(func(enemy):
				enemy.damaged.connect(_measure_toy.bind(enemy)))
			return i
	return 0


func _measure_toy(amount: float, enemy) -> void:
	if enemy.impact_source != toy_result.id:
		return
	toy_result.hits += 1
	var effective := roundi(amount + minf(0, enemy.current_hp))
	toy_result.damage += effective
	if enemy.enemy_data.id == "boss":
		toy_result.boss += effective


func _report_loadout(game) -> void:
	super._report_loadout(game)
	if not toy_result.id.is_empty():
		print("TOY ", JSON.stringify(toy_result))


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

extends "res://tests/build_runs.gd"

const ToyBox := preload("res://scripts/economy/toy_box.gd")
var toy_result := {"id":"", "wave":0, "hits":0, "damage":0, "boss":0,
	"throws":0, "drops":0, "pickups":0, "heals":0, "snaps":0}
var tracking_toy := false
var was_active := false
var boss_totals := {}

# 和 build_runs 一样通过实际商店与战斗推进。在进入关卡前记录配装，避免按胜负倒推强弱。
func _run() -> void:
	root.size = Vector2i(844, 390)
	var args := OS.get_cmdline_user_args()
	if args.size() >= 8 and args[0] == "hunter" and args[7] == "snipe":
		boss_spacing = 300.0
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
	if not boss_totals.is_empty():
		print("BOSS_TOTALS ", JSON.stringify(boss_totals))
	var attrs: AttributeSystem = game.player.attribute_system
	if attrs.crew_id == &"hunter":
		print("SNIPER ", JSON.stringify({"direct":attrs.direct_hits, "boosted":attrs.sniper_hits,
				"wave":game._current_wave, "far":boss_spacing > 0.0}))
	if not toy_result.id.is_empty():
		print("TOY ", JSON.stringify(toy_result))


# 只统计第 20 波，按实际扣血计入各来源。穿透、溅射、追击打到小怪的部分不算首领伤害。
func _track_boss(game) -> void:
	var wm = game.player.weapon_manager
	var boss = tracked_enemy
	boss_totals = {"damage":{}, "attacks":{}, "healed":0.0}
	boss.damaged.connect(func(amount):
		var id: String = boss.impact_source
		var damage: Dictionary = boss_totals.damage
		damage[id] = damage.get(id, 0.0) + amount + minf(0.0, boss.current_hp))
	wm.weapon_fired.connect(func(slot):
		if game._current_wave == 20:
			var id: String = wm.weapons[slot].data.id
			boss_totals.attacks[id] = boss_totals.attacks.get(id, 0) + 1)
	game.player.player_healed.connect(func(amount):
		if game._current_wave == 20:
			boss_totals.healed += amount)


func _charge(steps: int, active: bool, toy) -> void:
	# 和 HUD 一样读实际充能通知，过期、波末收场与真正接到球分开计。
	if active and not was_active and steps == 0:
		if toy.id == ToyBox.DISC:
			toy_result.throws += 1
		elif toy.id == ToyBox.BALL:
			toy_result.drops += 1
	elif not active and was_active and toy._fade > 0:
		if toy.id == ToyBox.BALL:
			toy_result.pickups += 1
			toy_result.heals += int(toy._healed)
		elif toy.id == ToyBox.ROPE:
			toy_result.snaps += 1
	was_active = active


func _shop(game, gm) -> void:
	if not tracking_toy and not toy_result.id.is_empty() and game._toy:
		game._toy.charge_changed.connect(_charge.bind(game._toy))
		tracking_toy = true
	await super._shop(game, gm)
	if gm.current_wave == 20:
		_track_boss(game)
	if gm.current_wave == 2:
		print("VIEW ", root.size, " ", root.get_visible_rect())
		game.get_node("Arena").child_entered_tree.connect(func(child):
			if game._borrowed and child == game._toy:
				child.charge_changed.connect(func(_steps, _lit):
					print("TRIAL ", JSON.stringify({"id":child.id, "wave":game._current_wave})),
					CONNECT_ONE_SHOT))
		game.player.player_damaged.connect(func(loss):
			if gm.current_wave < 20:
				print("HURT ", JSON.stringify({"w":gm.current_wave,"loss":loss,
					"hp":maxf(0, game.player.current_hp), "max":game.player.max_hp})))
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

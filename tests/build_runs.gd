extends "res://tests/playthrough.gd"

# Example: -- engineer 12345 duel 20 tesla_coil engineering
# The same input policy runs against the old and new item pools.
const SPECIALTIES := ["melee_damage", "ranged_damage", "elemental_damage", "engineering"]
# hybrid 是旧记录的近战＋工程，保留它方便逐局回归。双系组合使用同一套买入、升阶和换牌规则。
const BUILDS := {
	"melee":[0], "ranged":[1], "element":[2], "engineering":[3],
	"melee+ranged":[0,1], "melee+element":[0,2], "hybrid":[0,3],
	"ranged+element":[1,2], "ranged+engineering":[1,3], "element+engineering":[2,3],
}
# 在 toys 等第七项之后追加策略，如 toys first-shelf 或 toys snipe one-reroll。
const SHOP_LIMITS := {"first-shelf":0, "one-reroll":1}
var shop_policy := ""
var shop_visits := 0
var shop_rerolls := 0
var build: String
var families: Array
var changed := 0
var milestones := ShopMilestones.new()
var choose_secondary := false
var picked_after := 0


class ShopMilestones:
	var four_after := 0
	var mixed_after := 0

	func record(wave: int, weapons: Array) -> void:
		if weapons.size() < 4:
			return
		if four_after == 0:
			four_after = wave
		if mixed_after == 0 and BuildRules._pairs(BuildRules.count_slots(weapons)) >= 2:
			mixed_after = wave


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 6 or not BUILDS.has(args[5]):
		push_error("Choose a build: " + ", ".join(BUILDS.keys()))
		quit(2)
		return
	build = args[5]
	families = BUILDS[build]
	choose_secondary = args.size() > 6 and args[6] == "target" and families.size() == 2
	for i in range(7, args.size()):
		if args[i] in SHOP_LIMITS:
			shop_policy = args[i]
			break
	super._initialize()


func _pick_upgrade(game) -> int:
	var levels = game.level_up_manager
	var weights := {"attack_speed": 8, "damage": 7, "crit_chance": 5,
		"max_hp": 5 if game.player.max_hp < 20 else 3, "armor": 4,
		"hp_regen": 3, "life_steal": 3, "dodge": 4, "harvesting": 3, "luck": 2}
	for family in families:
		weights[SPECIALTIES[family]] = 10 if families.size() == 1 else 7
	var pick := 0
	for attempt in 2:
		var best := -1
		var options: Array = levels.get_current_options()
		for i in options.size():
			var key: String = options[i].id.get_slice("_t", 0)
			var score: int = weights.get(key, 0) * (2 + int(options[i].tier))
			if score > best:
				best = score
				pick = i
		if attempt == 1 or best >= 14 or not levels.has_method("can_reroll") or not levels.can_reroll():
			break
		game.level_up_ui._reroll_button.pressed.emit()
		changed += 1
	return pick


func _shop(game, gm) -> void:
	if shop_visits == 0 and not shop_policy.is_empty():
		# 限制策略按成功交易计数，旧策略的统计及输出保持原样。
		game.shop_manager.item_purchased.connect(func(_index): purchases += 1)
	shop_visits += 1
	var ui = game.shop_ui
	var wm = game.player.weapon_manager
	for n in 8:
		var slots: Array = game.shop_manager.get_slots()
		# Buy compatible weapons before spending on support items.
		for weapon in [true, false]:
			for i in slots.size():
				var s = slots[i]
				if s.item_data == null or s.is_weapon != weapon or ui._slot_buy_buttons[i].disabled:
					continue
				if weapon:
					var family: int = s.item_data.damage_scaling
					if not family in families:
						continue
					if families.size() > 1 and wm.weapons.filter(func(w): return w.data.damage_scaling == family).size() >= 4:
						if not game.shop_manager.can_purchase_weapon(s.item_data, s.item_tier, wm).will_merge:
							continue
				else:
					var item = s.item_data
					var matched: bool = "affinity" in item and item.affinity in families
					if not matched and not item.id in ["coffee","focus","crown","dog_bone","clover","missile",
							"leather_vest","adrenaline","scope","bloody_hand","exoskeleton"]:
						if not (item.id == "book" and (2 in families or 3 in families)):
							continue
					if wm.get_weapon_count() < 3 and gm.current_materials - s.price < 19:
						continue
				ui._slot_buy_buttons[i].pressed.emit()
				if shop_policy.is_empty():
					purchases += 1
				await process_frame
		if choose_secondary and not picked_after and ui._mix_choices.visible:
			for family in families:
				if ui._mix_buttons[family].visible:
					ui._build_button.pressed.emit()
					ui._mix_buttons[family].pressed.emit()
					ui._build_button.pressed.emit()
					picked_after = gm.current_wave
					break
		if n >= SHOP_LIMITS.get(shop_policy, 8):
			break
		if gm.current_materials < 19 + gm.current_wave * 3 or ui._reroll_button.disabled:
			break
		ui._reroll_button.pressed.emit()
		await process_frame
	shop_rerolls += game.shop_manager.get_reroll_count()
	milestones.record(gm.current_wave, wm.weapons)
	ui._next_wave_button.pressed.emit()


func _report_loadout(game) -> void:
	var weapons := []
	var counts := [0, 0, 0, 0]
	for w in game.player.weapon_manager.weapons:
		weapons.append("%s:T%d" % [w.data.id, w.tier + 1])
		counts[w.data.damage_scaling] += 1
	var items := {}
	var bag: Array = game.shop_manager.owned_items if "owned_items" in game.shop_manager else game._owned_items
	for item in bag:
		items[item.id] = items.get(item.id, 0) + 1
	var record := {"build":build, "counts":counts, "weapons":weapons,
		"items":items, "four_after":milestones.four_after, "mixed_after":milestones.mixed_after,
		"changes":changed, "stats":game.player.attribute_system.snapshot()}
	if choose_secondary:
		record.picked_after = picked_after
	print("BUILD ", JSON.stringify(record))
	if not shop_policy.is_empty():
		print("SHOP ", JSON.stringify({"policy":shop_policy, "visits":shop_visits,
			"rerolls":shop_rerolls, "purchases":purchases}))

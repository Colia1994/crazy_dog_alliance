extends SceneTree

# Verify scene wiring, permanent vs. equipment bonuses, and real shop/upgrade controls.
const A := GameEnums.Attribute
const MIX := BuildRules.MIX_DAMAGE
const ARMOR := BuildRules.ENGINEERING_ARMOR
var failures := 0
var game
var shop
var ui
var db
var wm


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(message)


func _run() -> void:
	var gm = root.get_node("GameManager")
	change_scene_to_file(gm.CHARACTER_SELECT_SCENE)
	await scene_changed
	current_scene.set_run_seed(12345)
	current_scene._buttons_by_id.well_rounded.pressed.emit()
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	_open_shop()
	_check_purchase_and_sale()
	await _check_upgrade_queue()
	_check_all_families()
	_check_shop_milestones()
	_check_offers()
	gm.start_new_game(gm.current_character, gm.danger_level, 12345, "rivet_gun")
	gm.go_to_game()
	await scene_changed
	_open_shop()
	_check_engineering()
	_check_bloody_hand()
	gm.start_new_game(gm.current_character, gm.danger_level, 12345, "laser_gun")
	gm.go_to_game()
	await scene_changed
	_open_shop()
	_check_element()
	gm.start_new_game(gm.current_character, gm.danger_level, 12345, "pistol")
	gm.go_to_game()
	await scene_changed
	_open_shop()
	_check_mixed_guard()
	print("Build integration checks failed: ", failures)
	quit(1 if failures else 0)


func _open_shop() -> void:
	game = current_scene
	db = game.item_database
	wm = game.player.weapon_manager
	shop = game.shop_manager
	ui = game.shop_ui
	game.wave_manager._complete_wave()
	game._sweep.finish()
	game.economy_manager.add_materials(600)
	_check(paused and ui.visible and wm.get_weapon_count() == 1, "shop fixture")


func _offer(data: Resource) -> void:
	var slot = shop.get_slot(0)
	slot.item_data = data
	slot.price = 10
	slot.is_weapon = data is WeaponData
	slot.item_tier = 0 if slot.is_weapon else data.tier
	game._refresh_shop_ui()


func _buy(data: Resource) -> void:
	_offer(data)
	_check(not ui._slot_buy_buttons[0].disabled, "unexpected blocked purchase " + data.id)
	ui._slot_buy_buttons[0].pressed.emit()


func _check_purchase_and_sale() -> void:
	var stats = game.player.attribute_system
	var base: Dictionary = stats.snapshot()
	var medal = db.get_item_by_id("wolf_medal")
	_buy(medal)
	_check(stats.get_attribute(A.ATTACK_SPEED) == base[A.ATTACK_SPEED], "pair bonus before two weapons")
	_check(stats.get_attribute(A.MAX_HP) == base[A.MAX_HP]+1 and "最大生命+1" in medal.description,
			"medal shows its permanent bonus")
	_offer(db.get_weapon_by_id("sword"))
	_check("激活近战2件" in ui._offers[0].synergy.text and "攻速+8%" in ui._offers[0].synergy.text, "pair preview")
	ui._slot_buy_buttons[0].pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == base[A.ARMOR]+1, "pair armor")
	_check(stats.get_attribute(A.ATTACK_SPEED) == base[A.ATTACK_SPEED]+8, "medal activated")
	_buy(db.get_weapon_by_id("sword"))
	_check(wm.get_weapon_count() == 2 and wm.weapons[1].tier == 1, "merge must not advance threshold")
	_buy(db.get_weapon_by_id("hammer"))
	_buy(db.get_weapon_by_id("spear"))
	_check(stats.get_attribute(A.MELEE_DAMAGE) == base[A.MELEE_DAMAGE]+3, "four stacks")
	_buy(db.get_weapon_by_id("knife"))
	_check(game.player.max_hp == base[A.MAX_HP]+1, "five weapons have only the medal")
	_offer(db.get_weapon_by_id("twin_fang"))
	_check(ui._offers[0].synergy.text == "激活近战6件 · 最大生命+2", "sixth melee preview")
	var old_hp: float = game.player.current_hp
	ui._slot_buy_buttons[0].pressed.emit()
	_check(game.player.max_hp == base[A.MAX_HP]+3 and game.player.current_hp == old_hp, "new cap grants no free heal")
	game.player.heal(100)
	ui._equipped[5].sell.pressed.emit()
	_check("失去 近战6件 · 最大生命+2" in ui._details.text, "warn about losing max HP")
	ui._confirm_sale.pressed.emit()
	_check(game.player.max_hp == base[A.MAX_HP]+1 and game.player.current_hp == game.player.max_hp,
			"sell clamps actual HP without removing the medal")
	ui._equipped[4].sell.pressed.emit()
	ui._confirm_sale.pressed.emit()
	ui._equipped[3].sell.pressed.emit()
	_check("失去 近战4件" in ui._details.text and "攻速" not in ui._details.text, "only four-piece lost")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.MELEE_DAMAGE) == base[A.MELEE_DAMAGE], "revert four-piece")
	ui._equipped[2].sell.pressed.emit()
	ui._confirm_sale.pressed.emit()
	ui._equipped[1].sell.pressed.emit()
	_check("护甲+1" in ui._details.text and "攻速+8%" in ui._details.text, "pair and medal sale warning")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.ATTACK_SPEED) == base[A.ATTACK_SPEED], "revert conditional bonus")
	_check(stats.get_attribute(A.MAX_HP) == base[A.MAX_HP]+1, "keep permanent bonus")
	_offer(medal.duplicate())
	var wallet: int = game.economy_manager.get_materials()
	_check(ui._slot_buy_buttons[0].disabled, "maxed duplicate offered")
	game._on_shop_item_purchased(0)
	_check(not shop.purchase_slot(0).success and shop.owned_items.size() == 1, "bypass cap")
	_check(wallet == game.economy_manager.get_materials(), "invalid purchase charged")
	_buy(db.get_weapon_by_id("knife"))
	_check(stats.get_attribute(A.ATTACK_SPEED) == base[A.ATTACK_SPEED]+8, "reactivate once")
	for i in 2:
		_buy(db.get_item_by_id("hand_wrap"))
	ui._build_button.pressed.emit()
	_check("已激活" in ui._bag_details.text and ui._bag[1].count == 2, "bag activation and stack")
	_check(game._build_pause_data().items.size() == 2, "grouped pause inventory")
	var preference = ui._mix_buttons[3]
	_check(preference.is_visible_in_tree() and not ui._mix_buttons[0].visible, "offer other allowed families")
	ui._bag_buttons[1].pressed.emit()
	var bag_before: Array = ui._all_items
	var selection: String = ui._bag_details.text
	var shop_state: int = shop._rng.state
	var balance: int = game.economy_manager.get_materials()
	var offers := []
	for slot in shop.get_slots():
		offers.append([slot.item_data, slot.is_locked, slot.item_tier, slot.price])
	preference.pressed.emit()
	_check(shop.mix_target == 3 and preference.text == "工程优先", "mark engineering for the next roll")
	preference.pressed.emit()
	_check(shop.mix_target == -1 and preference.text == "工程", "cancel preference")
	preference.pressed.emit()
	_check(game.economy_manager.get_materials() == balance, "selection does not charge")
	_check(is_same(bag_before,ui._all_items) and selection == ui._bag_details.text and shop._rng.state == shop_state,
			"switching priority preserves selection, bag and future rolls")
	for i in offers.size():
		var actual = shop.get_slot(i)
		_check(offers[i] == [actual.item_data, actual.is_locked, actual.item_tier, actual.price], "current offers untouched")
	ui._build_button.pressed.emit()
	_check("工程" in ui._build_button.text, "show active preference on gear page")
	# Keep an existing damage bonus to distinguish additive from multiplicative scaling.
	_buy(db.get_item_by_id("dog_bone"))
	_buy(db.get_weapon_by_id("rivet_gun"))
	_check(shop.mix_target == -1 and not ui._mix_choices.visible, "acquiring another family clears preference")
	_offer(db.get_weapon_by_id("wrench"))
	var damage: float = stats.get_attribute(A.DAMAGE)
	var first = wm.weapons[0]
	var before := DamageCalculator.calculate_damage(first.data, first.tier, stats)
	_check("混搭伤害+%d%%" % MIX in ui._offers[0].synergy.text, "second pair preview")
	ui._slot_buy_buttons[0].pressed.emit()
	ui._build_button.pressed.emit()
	_check("混搭生效" in ui._mix_hint.text and "伤害 +%d%%" % MIX in ui._mix_hint.text, "mix shown in inventory")
	_check(stats.get_attribute(A.DAMAGE) == damage + MIX, "mix activates")
	var mixed := DamageCalculator.calculate_damage(first.data, first.tier, stats)
	_check(is_equal_approx(mixed, before * (100 + damage + MIX) / (100 + damage)), "mix adds to damage percent")
	ui._build_button.pressed.emit()
	ui._equipped[3].sell.pressed.emit()
	_check("混搭伤害+%d%%" % MIX in ui._details.text, "mix loss in confirmation")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.DAMAGE) == damage, "mix lost after sale")
	_check(is_equal_approx(DamageCalculator.calculate_damage(first.data, first.tier, stats), before),
		"sale restores hit damage")


func _check_bloody_hand() -> void:
	var stats = game.player.attribute_system
	var base: Dictionary = stats.snapshot()
	var hand = db.get_item_by_id("bloody_hand")
	_check(hand.tier == ItemData.ItemTier.TIER_4 and hand.base_price == 100, "keep blood hand rarity and price")
	_check("生命窃取+6%" in hand.description and "伤害+10%" in hand.description, "blood hand card")
	for copies in [1, 2]:
		_buy(hand)
		_check(stats.get_attribute(A.LIFE_STEAL) == base[A.LIFE_STEAL] + copies * 6, "blood hand leech")
		_check(stats.get_attribute(A.DAMAGE) == base[A.DAMAGE] + copies * 10, "blood hand damage")
		_check(stats.get_attribute(A.ARMOR) == base[A.ARMOR], "keep engineering armor")


func _check_engineering() -> void:
	var stats = game.player.attribute_system
	var paired_armor: float = stats.get_attribute(A.ARMOR) + 2 # flux core
	var school = ui._schools[WeaponData.DamageScaling.ENGINEERING]
	var bonus := "护甲+%d" % ARMOR
	_buy(db.get_item_by_id("flux_core"))
	for id in ["wrench", "impact_drill", "tesla_coil", "rivet_gun"]:
		_buy(db.get_weapon_by_id(id))
	_offer(db.get_weapon_by_id("rivet_gun"))
	_check(ui._offers[0].synergy.text == "工程 5/6 · " + bonus, "progress towards specialization")
	ui._slot_buy_buttons[0].pressed.emit()
	var wrench = db.get_weapon_by_id("wrench")
	_offer(wrench)
	_check(ui._offers[0].synergy.text == "合成保留工程 5件", "merge preview keeps five weapons")
	ui._slot_buy_buttons[0].pressed.emit()
	_check(wm.get_weapon_count() == 5 and stats.get_attribute(A.ARMOR) == paired_armor, "only flux core at five")
	var active: String = school.current.text
	_check("护甲+2" in active and "攻速+6%" in active and school.upcoming.text == "6件 " + bonus,
		"five engineering slots retain pair and four-piece benefits")
	_offer(wrench)
	_check(ui._offers[0].synergy.text == "激活工程6件 · " + bonus, "specialization preview")
	ui._slot_buy_buttons[0].pressed.emit()
	game._recompute_dynamic_passives()
	_check(stats.get_attribute(A.ARMOR) == paired_armor + ARMOR, "specialization stacks once with flux core")
	var combined := active.replace("护甲+2", "护甲+%d" % (2 + ARMOR))
	_check(school.current.text == combined and school.upcoming.text == "已满阶", "show the combined armor once")
	ui._equipped[5].sell.pressed.emit()
	_check("失去 工程6件 · " + bonus in ui._details.text, "specialization loss in confirmation")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == paired_armor and school.current.text == active, "sale retains flux core")
	_buy(wrench)
	_check(stats.get_attribute(A.ARMOR) == paired_armor + ARMOR, "repurchase restores specialization once")


func _check_element() -> void:
	var stats: AttributeSystem = game.player.attribute_system
	var regen := stats.get_attribute(A.HP_REGEN)
	_offer(db.get_weapon_by_id("torch"))
	_check("激活元素2件 · 移速+4% 回复+1" in ui._offers[0].synergy.text.replace("\n", " "), "first regen preview")
	for id in ["torch","flamethrower","frost_bell","torch","torch","laser_gun"]:
		_buy(db.get_weapon_by_id(id))
	_check(wm.get_weapon_count() == 5 and stats.get_attribute(A.HP_REGEN) == regen + 1, "merges do not count as six")
	_offer(db.get_weapon_by_id("laser_gun"))
	_check(ui._offers[0].synergy.text == "激活元素6件 · 回复+1", "elemental specialization preview")
	ui._slot_buy_buttons[0].pressed.emit()
	_buy(db.get_weapon_by_id("laser_gun"))
	_check(wm.get_weapon_count() == 6 and wm.merge_partner(0) >= 0, "two T2 lasers")
	_check(stats.get_attribute(A.HP_REGEN) == regen + 2 and not ui._mix_hint.text.contains("生效"),
			"regen once, no hybrid damage")
	ui._equipped[0].merge.pressed.emit()
	_check("失去 元素6件 · 回复+1" in ui._details.text, "manual merge warns before losing regen")
	ui._confirm_merge.pressed.emit()
	_check(wm.get_weapon_count() == 5 and stats.get_attribute(A.HP_REGEN) == regen + 1,
			"merge keeps only the pair regen")
	_buy(db.get_weapon_by_id("sword"))
	_check(stats.get_attribute(A.HP_REGEN) == regen + 1 and not ui._mix_hint.text.contains("生效"),
			"five plus one gets pair regen without mixed damage")


func _check_mixed_guard() -> void:
	var stats: AttributeSystem = game.player.attribute_system
	var armor := stats.get_attribute(A.ARMOR)
	var damage := stats.get_attribute(A.DAMAGE)
	var bonus := "护甲+%d" % BuildRules.MIX_ARMOR
	for id in ["smg", "laser_gun"]:
		_buy(db.get_weapon_by_id(id))
	_check(stats.get_attribute(A.ARMOR) == armor and "未激活" in ui._guard_hint.text, "one pair alone")
	_offer(db.get_weapon_by_id("torch"))
	_check(bonus in ui._offers[0].synergy.text and "伤害+%d%%" % MIX in ui._offers[0].synergy.text,
		"second pair previews damage and armor")
	ui._slot_buy_buttons[0].pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == armor + BuildRules.MIX_ARMOR and "已激活" in ui._guard_hint.text,
		"ranged and elements protect on purchase")
	ui._equipped[1].sell.pressed.emit()
	_check(bonus in ui._details.text and "混搭伤害" in ui._details.text, "sale lists both losses")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == armor and stats.get_attribute(A.DAMAGE) == damage, "sale removes both")
	for id in ["rivet_gun", "wrench"]:
		_buy(db.get_weapon_by_id(id))
	_offer(db.get_weapon_by_id("smg"))
	_check(bonus in ui._offers[0].synergy.text and "伤害+" not in ui._offers[0].synergy.text,
		"third pair previews only new bonuses")
	ui._slot_buy_buttons[0].pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == armor + BuildRules.MIX_ARMOR and stats.get_attribute(A.DAMAGE) == damage + MIX,
		"three pairs still apply bonuses once")
	ui._equipped[0].sell.pressed.emit()
	_check(bonus in ui._details.text and "混搭伤害" not in ui._details.text, "third pair protects damage only")
	ui._confirm_sale.pressed.emit()
	_check(stats.get_attribute(A.ARMOR) == armor and stats.get_attribute(A.DAMAGE) == damage + MIX,
		"other two pairs keep damage")


func _check_upgrade_queue() -> void:
	ui._next_wave_button.pressed.emit()
	var levels = game.level_up_manager
	var cards = game.level_up_ui
	levels.add_xp(19)
	game.wave_manager._complete_wave()
	game._sweep.finish()
	for level in [2, 3]:
		_check(game._offered_level == level and cards.visible and not cards._reroll_button.disabled, "fresh reroll")
		var before: Array = levels.get_current_options()
		var wallet: int = game.economy_manager.get_materials()
		cards._reroll_button.pressed.emit()
		var after: Array = levels.get_current_options()
		for i in 4:
			_check(before[i].tier == after[i].tier and before[i].id != after[i].id, "swap kept tier")
		_check(wallet == game.economy_manager.get_materials() and cards._reroll_button.disabled, "free swap once")
		game._on_upgrade_reroll()
		_check(levels.get_current_options() == after, "double swap")
		cards._option_buttons[0].pressed.emit()
		for i in 22: await process_frame
	_check(ui.visible and not cards.visible and not levels.has_pending_upgrade(), "queue drained to shop")


func _check_all_families() -> void:
	var attrs := AttributeSystem.new()
	root.add_child(attrs)
	var items := [db.get_item_by_id("aurora_lamp"),db.get_item_by_id("flux_core")]
	var slots := []
	for id in ["laser_gun","torch","rivet_gun","impact_drill","wrench","tesla_coil"]:
		slots.append({"data":db.get_weapon_by_id(id)})
	_check(BuildRules.count_slots(slots) == [0,0,2,4], "scaling independent of weapon type")
	for i in 3:
		BuildRules.apply(attrs,slots,items)
	_check(attrs.get_attribute(A.DAMAGE) == MIX, "mixed 2+4 is applied once")
	var report := BuildRules.shop_info(slots,items,[],[])
	_check(report.mixed and "混搭伤害+%d%%" % MIX in report.sales[0] and "混搭" not in report.sales[2],
		"selling either of two loses mix, selling fourth keeps mix")
	var three_pairs := slots.slice(0,4)
	three_pairs.append({"data":db.get_weapon_by_id("pistol")})
	three_pairs.append({"data":db.get_weapon_by_id("smg")})
	var triple := BuildRules.shop_info(three_pairs,items,[],[])
	_check(triple.mixed and not "混搭" in triple.sales[0], "third pair protects mix")
	_check(attrs.get_attribute(A.SPEED) == 4 and attrs.get_attribute(A.DODGE) == 6 and
		attrs.get_attribute(A.HP_REGEN) == 1, "element pair with aurora lamp")
	_check(attrs.get_attribute(A.ENGINEERING) == 1 and attrs.get_attribute(A.ARMOR) == 2 and
		attrs.get_attribute(A.ATTACK_SPEED) == 6, "engineering four, no duplication")
	BuildRules.apply(attrs,three_pairs,items)
	_check(attrs.get_attribute(A.DAMAGE) == MIX and attrs.get_attribute(A.ARMOR) == 2 + BuildRules.MIX_ARMOR and
		attrs.get_attribute(A.HP_REGEN) == 1, "three pairs get one mix and one elemental pair")
	three_pairs.pop_back()
	BuildRules.apply(attrs,three_pairs,items)
	_check(attrs.get_attribute(A.DAMAGE) == MIX and attrs.get_attribute(A.ARMOR) == 2,
		"two pairs protect mix and keep the flux core bonus after selling a third")
	slots.clear()
	for id in ["pistol","smg","shotgun","crossbow"]:
		slots.append({"data":db.get_weapon_by_id(id)})
	BuildRules.apply(attrs,slots,[db.get_item_by_id("hawk_lens")])
	_check(attrs.get_attribute(A.DAMAGE) == 0, "loss of second pair reverts damage")
	_check(attrs.get_attribute(A.CRIT_CHANCE) == 4 and attrs.get_attribute(A.RANGED_DAMAGE) == 5, "ranged four")
	_check(attrs.get_attribute(A.DODGE) == 0 and attrs.get_attribute(A.ARMOR) == 0 and
		attrs.get_attribute(A.HP_REGEN) == 0, "inactive effects removed")
	for id in ["sword", "pistol", "torch", "wrench"]:
		slots.clear()
		for i in 6:
			slots.append({"data":db.get_weapon_by_id(id)})
		BuildRules.apply(attrs, slots.slice(0, 4), [])
		var four := attrs.snapshot()
		BuildRules.apply(attrs, slots.slice(0, 5), [])
		_check(attrs.snapshot() == four, "no reward at five " + id)
		BuildRules.apply(attrs, slots, [])
		var expected := four.duplicate()
		if id == "sword": expected[A.MAX_HP] += 2
		if id == "torch": expected[A.HP_REGEN] += 1
		if id == "wrench": expected[A.ARMOR] += 1
		_check(attrs.snapshot() == expected, "only the listed bonus at six " + id)
		_check(BuildRules.shop_info(slots, [], [], []).sales[0].is_empty() == (id == "pistol"), "set sale warning " + id)


func _check_shop_milestones() -> void:
	const Runs := preload("res://tests/build_runs.gd")
	var pairs := Runs.BUILDS.values().filter(func(axes): return axes.size() == 2)
	_check(pairs.size() == 6 and Runs.BUILDS.hybrid == [0, 3], "retain legacy melee and engineering run")
	for a in 4:
		for b in range(a + 1, 4):
			_check(pairs.count([a, b]) == 1, "every two-family combination has one run")
	var progress := Runs.ShopMilestones.new()
	var slots := []
	for id in ["rivet_gun", "wrench", "laser_gun"]:
		slots.append({"data":db.get_weapon_by_id(id)})
	progress.record(2, slots)
	_check(progress.four_after == 0 and progress.mixed_after == 0, "early defeat before four slots")
	slots.append({"data":db.get_weapon_by_id("impact_drill")})
	progress.record(3, slots)
	_check(progress.four_after == 3 and progress.mixed_after == 0, "3+1 has four slots but no mix")
	slots.append({"data":db.get_weapon_by_id("torch")})
	progress.record(5, slots)
	progress.record(6, slots)
	_check(progress.four_after == 3 and progress.mixed_after == 5, "keep the first paired shop wave")


func _check_offers() -> void:
	var chars := CharacterSystem.new()
	root.add_child(chars)
	shop.configure_loadout(chars.get_character_by_id("ranger"),wm)
	_check(not shop.can_purchase_item(db.get_item_by_id("iron_bracer")), "ranger melee-only offer")
	shop.configure_loadout(chars.get_character_by_id("brawler"),wm)
	_check(not shop.can_purchase_item(db.get_item_by_id("drum_mag")), "brawler ranged-only offer")
	var solo = load("res://scripts/core/weapon_manager.gd").new()
	solo.max_weapons = 1
	solo.add_weapon(db.get_weapon_by_id("rivet_gun"))
	shop.configure_loadout(chars.get_character_by_id("one_armed"),solo)
	_check(shop.can_purchase_item(db.get_item_by_id("brass_gear")), "solo engineering starter")
	_check(not shop.can_purchase_item(db.get_item_by_id("frost_prism")), "solo wrong family")
	_check(not shop.can_purchase_item(db.get_item_by_id("flux_core")), "solo impossible pair")
	var levels = game.level_up_manager
	levels.weapons = solo
	_check(levels._available("engineering") and not levels._available("ranged_damage"), "solo scaling upgrades")
	levels.weapons = wm
	solo.free()
	shop.configure_loadout(chars.get_character_by_id("well_rounded"),wm)
	_check(db.get_item_by_id("scope").max_stack == 3 and db.get_item_by_id("coffee").max_stack == 4,
		"generic range and speed limits")
	for item in db.get_all_items():
		if item.max_stack > 0:
			for i in item.max_stack - BuildRules.owned_count(shop.owned_items,item.id):
				shop.owned_items.append(item)
	for id in ["wrench","torch","spear","sword"]:
		wm.add_weapon(db.get_weapon_by_id(id))
	for weapon in wm.weapons:
		weapon.tier = 2
	for s in 256:
		shop.set_run_seed(s)
		shop.generate_shop(1,0)
		for slot in shop.get_slots():
			_check(not slot.is_weapon, "low tier roll silently promoted to T3")
		shop.generate_shop(19,100)
		var seen := {}
		for slot in shop.get_slots():
			if slot.item_data == null:
				_check(false, "exhausted T3 item pool left a hole")
				continue
			_check(not seen.has(slot.item_data.id), "duplicate fallback")
			seen[slot.item_data.id] = true
			if not slot.is_weapon:
				_check(slot.item_data.max_stack < 0, "offered capped item")

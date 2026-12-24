extends SceneTree

# godot --headless --script res://tests/rewards.gd
const SAMPLES := 256

var db := ItemDatabase.new()
var shop
var levels := LevelUpManager.new()
var weapons
var characters := CharacterSystem.new()
var offered: Array[int] = []
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# --script 初始化后再加载依赖 SpriteGenerator 单例的脚本。
	weapons = load("res://scripts/core/weapon_manager.gd").new()
	shop = load("res://scripts/economy/shop_manager.gd").new()
	for node in [db, shop, levels, characters]:
		root.add_child(node)
	shop.item_database = db
	weapons.add_weapon(db.get_weapon_by_id("fist"))
	shop.configure_loadout(characters.get_character_by_id("well_rounded"), weapons)
	levels.level_up.connect(func(level: int, _options: Array): offered.append(level))
	_sample_rewards()
	_check_locks()
	_check_mix_target()
	_check_mixed_offers()
	_check_loadouts()
	_check_queue()
	weapons.free()
	print("Reward checks failed: ", errors)
	quit(1 if errors else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		if errors <= 10:
			push_error(message)


func _snapshot() -> Array:
	var result := []
	var ids := {}
	for slot in shop.get_slots():
		if slot.item_data == null:
			_check(false, "unexpected empty slot")
			continue
		var id: String = slot.item_data.id
		_check(not ids.has(id), "duplicate offer " + id)
		ids[id] = true
		if slot.is_weapon:
			_check(shop.can_purchase_weapon(slot.item_data, slot.item_tier, weapons).can_buy, "cannot buy " + id)
		result.append([id, slot.item_tier, slot.price])
	_check(result.size() == 4, "expected four offers")
	return result


func _sample_rewards() -> void:
	var merge_count := 0
	var related_count := 0
	var shop_high := [0, 0]
	var upgrade_high := [0, 0]
	for s in SAMPLES:
		shop.set_run_seed(s)
		shop.generate_shop(1, 0.0)
		var first := _snapshot()
		_check(shop.get_slot(0).is_weapon and shop.get_slot(1).is_weapon, "two early weapons")
		_check(shop.get_slot(0).item_tier == 0 and shop.get_slot(0).price == 17, "starter price")
		if first[0][0] == "fist":
			merge_count += 1
		if shop.get_slot(0).item_data.weapon_type == WeaponData.WeaponType.MELEE:
			related_count += 1
		shop.reroll(1, 0.0)
		var second := _snapshot()
		shop.set_run_seed(s)
		db.set_run_seed(s)
		var random_id := db.get_random_item().id
		db.set_run_seed(s)
		_check(db.get_random_item().id == random_id, "database seed")
		levels.reset()
		levels.set_run_seed(s)
		levels.add_xp(8)
		var picks := _option_ids()
		shop.generate_shop(1, 0.0)
		_check(_snapshot() == first, "unrelated random draws changed shop seed %d" % s)
		shop.reroll(1, 0.0)
		_check(_snapshot() == second, "reroll seed %d" % s)
		levels.reset()
		levels.set_run_seed(s)
		levels.add_xp(8)
		_check(_option_ids() == picks, "upgrade seed %d" % s)
		for j in 2:
			var luck := 40.0 * j
			shop.set_run_seed(s)
			shop.generate_shop(6, luck)
			_snapshot()
			for slot in shop.get_slots():
				if slot.item_tier > 0:
					shop_high[j] += 1
			levels.set_run_seed(s)
			if levels._roll_upgrade_tier(15, luck) >= 2:
				upgrade_high[j] += 1
	_check(merge_count > SAMPLES / 5 and merge_count < SAMPLES / 2, "insufficient build diversity")
	_check(related_count > SAMPLES / 2 and related_count < SAMPLES, "same-family weighting")
	_check(shop_high[1] > shop_high[0] and upgrade_high[1] > upgrade_high[0], "luck should improve tiers")
	print("Seeds=%d first fist=%d first melee=%d wave 6 T2+ out of %d at luck 0/40=%s level 15 T3+=%s"
		% [SAMPLES, merge_count, related_count, SAMPLES * 4, shop_high, upgrade_high])


func _option_ids() -> Array[String]:
	var ids: Array[String] = []
	var attributes := {}
	for option in levels.get_current_options():
		ids.append(option.id)
		attributes[option.id.rsplit("_t", true, 1)[0]] = true
	_check(ids.size() == 4 and attributes.size() == 4, "upgrade attributes must differ")
	return ids


func _check_locks() -> void:
	shop.generate_shop(1, 0.0)
	var initial := _snapshot()
	shop.lock_slot(0)
	shop.lock_slot(3)
	for i in 5:
		_check(shop.reroll(1, 0.0) == 2 + 2 * i, "early reroll cost")
		var next := _snapshot()
		_check(next[0] == initial[0] and next[3] == initial[3], "reroll locks")
	shop.generate_shop(2, 100.0)
	var kept := _snapshot()
	_check(kept[0] == initial[0] and kept[3] == initial[3], "cross-wave locks")
	_check(shop.get_reroll_count() == 0, "reroll reset")
	_check(shop.purchase_slot(0).success and not shop.get_slot(0).is_locked, "purchase unlocks")
	_check(not shop.purchase_slot(0).success, "second purchase")
	shop.lock_slot(3)


func _check_mix_target() -> void:
	var target := WeaponData.DamageScaling.MELEE_DMG
	_check(shop.mix_options().is_empty() and shop.mix_target == -1, "no target on first weapon")
	weapons.remove_weapon(0)
	for id in ["wrench", "impact_drill", "tesla_coil", "rivet_gun"]:
		weapons.add_weapon(db.get_weapon_by_id(id))
	_check(shop.mix_options() == [0, 1, 2], "two slots remain and four weapons all scale with engineering")
	shop.set_mix_target(WeaponData.DamageScaling.ENGINEERING)
	_check(shop.mix_target == -1, "cannot target primary")
	shop.generate_shop(1, 0.0)
	var initial := _snapshot()
	var state: int = shop._rng.state
	shop.set_mix_target(target)
	_check(shop.mix_target == target and shop._rng.state == state and _snapshot() == initial,
		"selection must not change the current offers or consume a roll")
	var directed := 0
	var plain := 0
	for s in SAMPLES:
		for preference in [-1, target]:
			shop.set_mix_target(preference)
			_check(shop.mix_target == preference, "selection or cancellation")
			shop.set_run_seed(s)
			shop.generate_shop(1, 0.0)
			var first = shop.get_slot(0)
			_check(first.price == 17 and first.item_tier == 0, "target must keep regular quotes")
			if first.item_data.damage_scaling == target:
				if preference == -1:
					plain += 1
				else:
					directed += 1
	_check(directed - plain > 0.4 * SAMPLES and directed > 0.65 * SAMPLES and directed < 0.9 * SAMPLES,
		"opt-in raises secondary supply and leaves random offers")
	print("Seeds=%d engineering x4 first melee default/selected=%d/%d" % [SAMPLES, plain, directed])

	shop.lock_slot(0)
	var kept: Array = _snapshot()[0]
	shop.reroll(1, 0.0)
	_check(_snapshot()[0] == kept, "secondary preference respects locked weapons")
	shop.lock_slot(0)
	weapons.add_weapon(db.get_weapon_by_id("wrench"), 1)
	_check(shop.mix_target == -1 and shop.mix_options().is_empty(), "one free slot clears preference")
	while weapons.get_weapon_count() > 2:
		weapons.remove_weapon(weapons.get_weapon_count() - 1)
	shop.set_mix_target(target)
	weapons.add_weapon(db.get_weapon_by_id("torch"))
	weapons.remove_weapon(2)
	_check(shop.mix_target == -1, "buying and selling a different secondary clears preference")
	shop.set_mix_target(target)
	shop.configure_loadout(characters.get_character_by_id("ranger"), weapons)
	_check(shop.mix_target == -1 and shop.mix_options() == [1, 2], "reconfigure clears target and filters bans")
	shop.set_mix_target(target)
	_check(shop.mix_target == -1, "cannot select banned family")
	shop.configure_loadout(characters.get_character_by_id("well_rounded"), weapons)
	weapons.remove_weapon(1)
	weapons.remove_weapon(0)
	weapons.add_weapon(db.get_weapon_by_id("fist"))


func _check_mixed_offers() -> void:
	# The same preference roll must still allow a merge when no pair can be added.
	var merge_seed := -1
	for s in SAMPLES:
		shop.set_run_seed(s)
		if shop._rng.randf() < 0.25:
			merge_seed = s
			break
	_check(merge_seed >= 0, "need a merge roll")
	var first = shop.get_slot(0)
	shop.set_run_seed(merge_seed)
	shop._pick_weapon(first, 0, {}, false, true)
	_check(first.item_data.id == "fist", "single family retains merge preference")
	weapons.add_weapon(db.get_weapon_by_id("wrench"))
	var options := {}
	for s in SAMPLES:
		shop.set_run_seed(s)
		var roll: float = shop._rng.randf()
		if roll >= 0.68:
			continue
		shop.set_run_seed(s)
		shop._pick_weapon(first, 0, {}, false, true)
		_check(not shop.can_purchase_weapon(first.item_data, 0, weapons).will_merge, "1+1 needs another slot")
		options[first.item_data.damage_scaling] = true
	_check(options.size() == 2 and options.has(WeaponData.DamageScaling.MELEE_DMG)
		and options.has(WeaponData.DamageScaling.ENGINEERING), "1+1 can build either pair")

	weapons.add_weapon(db.get_weapon_by_id("sword"))
	var completed := 0
	for s in SAMPLES:
		shop.set_run_seed(s)
		shop.generate_shop(1, 0.0)
		if first.item_data.damage_scaling == WeaponData.DamageScaling.ENGINEERING \
				and not shop.can_purchase_weapon(first.item_data, first.item_tier, weapons).will_merge:
			completed += 1
	_check(completed > 0.6 * SAMPLES and completed < 0.85 * SAMPLES, "2+1 keeps an exploration chance")
	print("Seeds=%d first offer completes 2+1=%d" % [SAMPLES, completed])

	shop.configure_loadout(characters.get_character_by_id("brawler"), weapons)
	var used := {"tesla_coil":true, "coil_hook":true}
	shop.set_run_seed(merge_seed)
	shop._pick_weapon(first, 0, used, false, true)
	_check(first.item_data.id == "impact_drill", "exclude locked, banned and merge-only engineering weapons")
	used.impact_drill = true
	shop.set_run_seed(merge_seed)
	shop._pick_weapon(first, 0, used, false, true)
	_check(shop.can_purchase_weapon(first.item_data, 0, weapons).will_merge, "no pair option falls back to merge")
	weapons.add_weapon(db.get_weapon_by_id("impact_drill"))
	weapons.add_weapon(db.get_weapon_by_id("torch"))
	shop.set_run_seed(merge_seed)
	shop._pick_weapon(first, 0, {}, false, true)
	_check(shop.can_purchase_weapon(first.item_data, 0, weapons).will_merge, "2+2+1 already has mixed bonus")
	while weapons.get_weapon_count() > 1:
		weapons.remove_weapon(1)


func _check_loadouts() -> void:
	for id in ["brawler", "gladiator", "ranger"]:
		var character := characters.get_character_by_id(id)
		shop.configure_loadout(character, weapons)
		var banned := db.get_weapon_by_id("fist" if id == "ranger" else "pistol")
		_check(not shop.can_purchase_weapon(banned, 0, weapons).can_buy, "ban " + id)
		for s in SAMPLES:
			shop.set_run_seed(s)
			shop.generate_shop(3, 120.0)
			_snapshot()
			_check(shop.get_slot(0).item_tier == 0 and shop.get_slot(1).is_weapon, "early tier guarantee")
	weapons.max_weapons = 1
	shop.configure_loadout(characters.get_character_by_id("one_armed"), weapons)
	for tier in 4:
		weapons.weapons[0].tier = tier
		shop.generate_shop(3, 200.0)
		_snapshot()
		if tier < 3:
			var first = shop.get_slot(0)
			_check(first.is_weapon and first.item_tier == tier and first.item_data.id == "fist", "full loadout")
		else:
			for slot in shop.get_slots():
				_check(not slot.is_weapon, "no useless weapons when all maxed")
	weapons.max_weapons = 6
	shop.configure_loadout(characters.get_character_by_id("well_rounded"), weapons)
	for id in ["sword", "laser_gun", "crossbow", "wrench", "hammer"]:
		weapons.add_weapon(db.get_weapon_by_id(id), weapons.get_weapon_count() % 4)
	for s in SAMPLES:
		shop.set_run_seed(s)
		shop.generate_shop(12, 0.0)
		_snapshot()
		for slot in shop.get_slots():
			if slot.is_weapon:
				_check(shop.can_purchase_weapon(slot.item_data, slot.item_tier, weapons).will_merge,
					"full loadout must offer matching tiers")


func _check_queue() -> void:
	levels.reset()
	offered.clear()
	levels.add_xp(19)
	var first := _option_ids()
	levels.add_xp(15)
	levels.select_upgrade(-1)
	_check(levels.get_current_level() == 4 and levels.get_current_xp() == 1, "level overrun")
	_check(_option_ids() == first and offered == [2], "pending upgrade cannot be replaced")
	for i in 3:
		_check(offered.back() == 2 + i and levels.has_pending_upgrade(), "upgrade order")
		levels.select_upgrade(0)
	_check(not levels.has_pending_upgrade() and offered == [2, 3, 4], "queue drained")
	levels.add_xp(5000)
	levels.reset()
	_check(not levels.has_pending_upgrade(), "reset clears queued choices")
	for s in SAMPLES:
		levels.set_run_seed(s)
		levels.reset()
		levels.add_xp(800)
		while levels.has_pending_upgrade():
			_option_ids()
			levels.select_upgrade(0)

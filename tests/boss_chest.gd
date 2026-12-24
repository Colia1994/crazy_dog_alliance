extends SceneTree

# godot --headless --script res://tests/boss_chest.gd
var chest
var failures := 0
var rolls := 0
var roster := CharacterSystem.new()
var db := ItemDatabase.new()
var shop
var wm


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(message)


func _run() -> void:
	chest = load("res://scripts/economy/boss_chest.gd")
	shop = load("res://scripts/economy/shop_manager.gd").new()
	wm = load("res://scripts/core/weapon_manager.gd").new()
	for node in [roster, db, shop]:
		root.add_child(node)
	shop.item_database = db
	_check_roster()
	_check_signature()
	_check_full_loadout()
	_check_isolation()
	shop.configure_loadout(null, null)
	wm.free()
	print("Boss chests: ", rolls, " rolls, ", failures, " failures")
	quit(int(failures != 0))


func _roll(run_seed: int, wave := 20) -> Array[Dictionary]:
	var rewards: Array[Dictionary] = chest.roll(run_seed, wave, shop, wm)
	rolls += 1
	var ids := {}
	var weapons := 0
	var guaranteed := false
	for reward in rewards:
		_check(reward.tier in [2, 3] and reward.hint.length() in range(1, 15), "high tier with short hint")
		ids[reward.data.id] = true
		if reward.data is WeaponData:
			weapons += 1
			_check(reward.tier == 3 and shop._character.allows_weapon(reward.data), "allowed T4 weapon")
			if reward.upgrade_index >= 0:
				var slot = wm.weapons[reward.upgrade_index]
				_check(slot.data == reward.data and slot.tier < 3, "eligible upgrade")
				_check("T%d → T4" % (slot.tier + 1) in reward.hint, "show actual tier")
			else:
				_check(shop.can_purchase_weapon(reward.data, 3, wm).can_buy, "fits and usable")
		else:
			var item: ItemData = reward.data
			_check(reward.upgrade_index == -1 and reward.tier == item.tier, "item metadata")
			_check(shop.can_purchase_item(item), "stack cap or role restriction")
			guaranteed = guaranteed or item.tier == 3
	_check(rewards.size() == 3 and ids.size() == 3 and guaranteed and weapons <= 1,
			"three unique options with a legendary item")
	return rewards


func _check_roster() -> void:
	for dog in roster.get_all_characters():
		wm.weapons.clear()
		wm.max_weapons = dog.max_weapons
		shop.configure_loadout(dog, wm)
		var starter := db.get_weapon_by_id(dog.default_weapon_id())
		wm.add_weapon(starter)
		var matched := 0
		for run_seed in range(1, 65):
			var first := _roll(run_seed)[0]
			_check(first.data is WeaponData, "weapon available")
			if dog.max_weapons == 1:
				_check(first.upgrade_index == 0 and first.data == starter, "one-armed upgrade")
			else:
				_check(first.upgrade_index == -1 and first.data != starter, "new weapon for open slot")
				if first.data.damage_scaling == starter.damage_scaling:
					matched += 1
		if dog.max_weapons > 1:
			_check(matched > 32, "weapon favors current family for " + dog.id)
		wm.weapons[0].tier = 3
		while wm.get_weapon_count() < wm.max_weapons:
			wm.add_weapon(starter, 3)
		_check(_roll(12345, 25).all(func(r): return r.data is ItemData), "maxed slots get three items")
		wm.weapons[0].tier = 2
		var up := _roll(12345, 30)[0]
		_check(up.upgrade_index == 0 and up.data == starter, "upgrade only remaining slot, including signature")


func _check_signature() -> void:
	wm.weapons.clear()
	wm.max_weapons = 6
	wm.add_weapon(db.get_weapon_by_id("fist"))
	shop.configure_loadout(roster.get_character_by_id("xiaoxue"), wm)
	var found := false
	for run_seed in range(1, 65):
		if _roll(run_seed)[0].data.id == "snow_claw":
			found = true
	_check(found, "owner can roll an unequipped signature weapon")


func _check_full_loadout() -> void:
	wm.weapons.clear()
	wm.max_weapons = 6
	shop.configure_loadout(roster.get_character_by_id("well_rounded"), wm)
	for id in ["fist", "knife", "pistol", "smg", "wrench", "torch"]:
		wm.add_weapon(db.get_weapon_by_id(id), wm.weapons.size() % 4)
	shop.owned_items.append(db.get_item_by_id("wolf_medal"))
	var slots := {}
	for run_seed in range(1, 65):
		var offers := _roll(run_seed, 25)
		slots[offers[0].upgrade_index] = true
		_check(offers[2].data.id == "hawk_lens" and "远程+3" in offers[2].hint,
				"prefer the active pair that is not at its cap")
	_check(slots.size() == 5 and not slots.has(3), "random eligible upgrade slots")
	for slot in wm.weapons:
		slot.tier = 3
	shop.owned_items.clear()
	for item in db.get_all_items():
		if item.tier == 2:
			for i in item.max_stack:
				shop.owned_items.append(item)
	_check(_roll(87, 10000).all(func(r): return r.data is ItemData and r.tier == 3),
			"full epic inventory leaves usable legendary choices")


func _check_isolation() -> void:
	var attrs := AttributeSystem.new()
	root.add_child(attrs)
	wm.attribute_system = attrs
	var combat_state := attrs.combat_rng.state
	shop.set_run_seed(603)
	shop.generate_shop(19, 0)
	shop.lock_slot(0)
	var locked = shop.get_slot(0).item_data
	var shop_state: int = shop._rng.state
	var db_state := db._rng.state
	seed(101)
	var expected := randi()
	seed(101)
	var first := _roll(101)
	var varied := false
	for wave in range(25, 60, 5):
		varied = _roll(101, wave) != first or varied
	_check(varied and _roll(101) == first, "seeded by wave and repeatable")
	_check(randi() == expected and shop_state == shop._rng.state and db_state == db._rng.state,
			"does not consume global or shop random numbers")
	_check(combat_state == attrs.combat_rng.state, "does not consume combat randomness")
	_check(shop.get_slot(0).is_locked and shop.get_slot(0).item_data == locked, "locked offer unchanged")

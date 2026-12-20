extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
const A := GameEnums.Attribute
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var wm
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _equip(ids: Array, items: Array) -> void:
	attrs.reset()
	wm.weapons.clear()
	for id in ids:
		wm.add_weapon(db.get_weapon_by_id(id))
	for it in items:
		attrs.apply_item_bonuses(it)
	BuildRules.apply(attrs, wm.weapons, items)


func _show(id: String, items := [], owned := false) -> Dictionary:
	return Links.describe(db.get_item_by_id(id), attrs, wm.weapons, items, owned)


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	wm = load("res://scripts/core/weapon_manager.gd").new()
	root.add_child(wm)
	_equip(["revolver"], [])
	_check(_show("tracer_round").benefit and "左轮" in _show("tracer_round").weapon, "matching damage")
	_check(not _show("hand_wrap").benefit and not _show("bandage").benefit, "no matching damage")
	_check("-5%" in _show("metal_detector").weapon, "negative DPS")
	_check("待激活" in _show("hawk_lens").details[0], "missing pair")
	var bag := [db.get_item_by_id("tracer_round")]
	_equip(["revolver", "pistol"], bag)
	var lens := _show("hawk_lens", bag)
	_check("已激活" in lens.details[0] and "曳光弹" in lens.item and "远程" in lens.item, "conditional stacking")
	_check(lens.weapons.size() == 2 and lens.weapons.all(func(row):
		return row.dps.y > row.dps.x and row.reach.y > row.reach.x), "two weapon effects")
	var drum := _show("drum_mag", bag)
	_check("射程↓" in drum.weapon and drum.weapons.all(func(row):
		return row.dps.y > row.dps.x and row.reach.y < row.reach.x), "don't hide shorter range")
	var coupon := db.get_item_by_id("coupon")
	var stack := [coupon, coupon, coupon, coupon, coupon]
	var full_discount := Links.describe(coupon, attrs, wm.weapons, stack, false, 25)
	_check(not full_discount.stack and "上限" in full_discount.item, "entrepreneur discount cap")
	_check(Links.describe(coupon, attrs, wm.weapons, stack, true, 25).stack, "fifth copy contributes")
	_check(not _show("tracer_round", bag, true).stack, "no self links")
	bag.append(bag[0])
	_equip(["revolver"], bag)
	_check(_show("tracer_round", bag, true).stack, "second copy stacks")
	_check(not _show("tracer_round", bag).benefit and "上限" in _show("tracer_round", bag).item, "stack cap")
	bag = [db.get_item_by_id("coffee")]
	_equip(["revolver"], bag)
	_check("互补" in _show("tracer_round", bag).item, "attack speed complements damage")
	_check("代价" in _show("focus", bag).item, "offset a penalty")
	_equip(["knife"], bag)
	attrs.add_modifier("range", A.RANGE, 80)
	attrs.add_modifier("crit", A.CRIT_CHANCE, 99)
	var scope := _show("scope", bag)
	_check(not scope.benefit and not scope.stack and "上限" in str(scope.details), "weapon crit and range caps")
	attrs.add_modifier("fast", A.ATTACK_SPEED, 5000)
	_check(not _show("coffee", bag).benefit, "cooldown floor")
	bag = [db.get_item_by_id("scope")]
	_equip(["pistol"], bag)
	attrs.add_modifier("range", A.RANGE, 83)
	attrs.add_modifier("crit", A.CRIT_CHANCE, 120)
	_check(not _show("scope", bag, true).benefit, "remove one item before clamping")
	_check_catalog()
	var full := db.get_all_items()
	_equip(["knife", "fist", "pistol", "smg", "wrench", "laser_gun"], full)
	for it in full:
		var links := Links.describe(it, attrs, wm.weapons, full, true)
		_check(links.item.length() <= 15 and links.weapon.length() <= 15, it.id + " full inventory hints")
	print("Item links failed: ", failures)
	quit(int(failures > 0))


func _check_catalog() -> void:
	var ids := ["sword", "fist", "revolver", "smg", "laser_gun", "wrench"]
	var bag := [db.get_item_by_id("coffee"), db.get_item_by_id("hand_wrap")]
	for item in db.get_all_items():
		_equip(ids, bag)
		var state := attrs.snapshot()
		var counter := attrs._instance_counter
		var stream := attrs.combat_rng.state
		var preview := Links.describe(item, attrs, wm.weapons, bag)
		_check(state == attrs.snapshot() and counter == attrs._instance_counter and stream == attrs.combat_rng.state,
				item.id + " modified live attributes or RNG")
		_check(preview.weapon.length() <= 15 and preview.item.length() <= 15 and (not preview.details.is_empty() or not preview.weapons.is_empty()),
				item.id + " missing or oversized summary")
		_equip(ids, bag + [item])
		var owned := Links.describe(item, attrs, wm.weapons, bag + [item], true)
		_check(owned == preview, item.id + " shop and inventory disagree")

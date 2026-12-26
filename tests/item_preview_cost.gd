# godot --headless --fixed-fps 60 --script res://tests/item_preview_cost.gd [-- cost]
extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
const A := GameEnums.Attribute
const OFFERS := ["coffee", "hawk_lens", "drum_mag", "focus"]
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var gear
var failures := 0
var notifications := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _equip(state: AttributeSystem, items: Array) -> void:
	state.reset()
	state.add_modifier("upgrade", A.RANGE, 67.0)
	state.add_modifier("upgrade", A.RANGE, 17.0)
	state.add_modifier("upgrade", A.DAMAGE, -3.25)
	state.add_modifier("upgrade", A.DAMAGE, 14.75)
	state.add_modifier("upgrade", A.CRIT_CHANCE, 97.0)
	state.add_modifier("upgrade", A.DODGE, 54.0)
	for item in items:
		state.apply_item_bonuses(item)
	BuildRules.apply(state, gear.weapons, items)


func _state() -> PackedByteArray:
	return var_to_bytes([attrs._modifiers, attrs.snapshot(), attrs._instance_counter,
			attrs.combat_rng.state, notifications])


func _compare(bag: Array) -> void:
	_equip(attrs, bag)
	var original := _state()
	var shared := {}
	var slots := [{"item_data":null},{"is_weapon":true,"item_data":gear.weapons[0].data}]
	for id in OFFERS:
		slots.append({"is_weapon":false,"item_data":db.get_item_by_id(id)})
	var batch := Links.shelf(slots,attrs,gear.weapons,bag,0)
	_check(batch.size() == slots.size() and batch[0].is_empty() and batch[1].is_empty(), "preserve empty and weapon slots")
	for i in OFFERS.size():
		var id: String = OFFERS[i]
		var item := db.get_item_by_id(id)
		var offer := Links.describe(item, attrs, gear.weapons, bag, false, 0, shared)
		_check(var_to_bytes(batch[i+2]) == var_to_bytes(offer), "same shelf details " + id)
		var equipped := AttributeSystem.new()
		_equip(equipped, bag + [item])
		var rows := Links._weapon_rows(gear.weapons, attrs, equipped)
		_check(var_to_bytes(offer.weapons) == var_to_bytes(rows), id + " matches full recalculation")
		var owned := Links.describe(item, equipped, gear.weapons, bag + [item], true, 0, shared)
		_check(var_to_bytes(offer) == var_to_bytes(owned), id + " same text, partner order and amounts")
		equipped.free()
	_check(_state() == original, "no player mutation or notifications")
	# Different bonuses to the same capped stat must not share the result of a probe.
	_check(not shared.adrenaline.has(A.DODGE) and shared.clover.has(A.DODGE), "dodge contributions")
	var before := Links._preview(attrs, gear.weapons, bag)
	before.add_modifier("probe", A.DAMAGE, 1.5)
	var raw := var_to_bytes(before._modifiers)
	Links._changes(db.get_item_by_id("coffee"), BuildRules.count_slots(gear.weapons), before, gear.weapons, [])
	_check(raw == var_to_bytes(before._modifiers), "a reduction only removes its own modifier")
	before.free()
	# 覆盖联动、满层、折扣和仅影响战斗的道具。每次换装后重新对照单件预览。
	slots.clear()
	for item in db.get_all_items():
		slots.append({"is_weapon":false,"item_data":item})
	batch = Links.shelf(slots,attrs,gear.weapons,bag,15)
	for i in slots.size():
		var item = slots[i].item_data
		var single := Links.describe(item,attrs,gear.weapons,bag,false,15)
		_check(var_to_bytes(batch[i]) == var_to_bytes(single),"batch mismatch " + item.id)
	_check(_state() == original, "shelf leaves live inventory and active bonuses untouched")


# Timings are diagnostic. Repeat on the old implementation with the same test file.
func _cost() -> void:
	var items := db.get_all_items().filter(func(it): return it.id not in OFFERS)
	var goods := OFFERS.map(func(id): return db.get_item_by_id(id))
	var slots := goods.map(func(item): return {"is_weapon":false,"item_data":item})
	var chest := [{"data":goods[0]}, {"data":goods[3]}, {"data":db.get_item_by_id("scope")}]
	for count in [0, 10, 34]:
		var bag := items.slice(0, count)
		_equip(attrs, bag)
		for kind in ["shelf", "batch", "bag", "chest"]:
			if kind == "bag" and bag.is_empty():
				continue
			var times := PackedInt64Array()
			for i in 90:
				var start := Time.get_ticks_usec()
				match kind:
					"shelf":
						var shared := {}
						for item in goods:
							Links.describe(item, attrs, gear.weapons, bag, false, 0, shared)
					"batch":
						Links.shelf(slots, attrs, gear.weapons, bag, 0)
					"bag":
						Links.describe(bag[0], attrs, gear.weapons, bag, true)
					"chest":
						Links.chest_hints(chest, attrs, gear.weapons, bag, 0)
				if i >= 10:
					times.append(Time.get_ticks_usec() - start)
			times.sort()
			print("%s count=%d median_us=%d p95_us=%d" % [kind, count, times[40], times[75]])


func _run() -> void:
	root.add_child(db)
	gear = load("res://scripts/core/weapon_manager.gd").new()
	for id in ["revolver", "revolver", "laser_gun", "frost_bell", "wrench", "rivet_gun"]:
		gear.add_weapon(db.get_weapon_by_id(id))
	if "cost" in OS.get_cmdline_user_args():
		_cost()
	else:
		attrs.attribute_changed.connect(func(_a, _v): notifications += 1)
		var bag := ["tracer_round", "coffee", "coffee", "adrenaline", "clover", "ember_flask"].map(
				func(id): return db.get_item_by_id(id))
		_compare(bag)
		_check(gear.merge_weapons(1, 0), "combine revolvers")
		_compare(bag)
		_check(gear.remove_weapon(2) != null, "sell elemental weapon")
		_compare(bag)
		print("Item preview failures: ", failures)
	gear.free()
	attrs.free()
	quit(int(failures > 0))

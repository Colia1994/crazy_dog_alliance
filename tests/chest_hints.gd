# godot --headless --fixed-fps 60 --script res://tests/chest_hints.gd
extends SceneTree

const Links := preload("res://scripts/core/item_links.gd")
const Toys := preload("res://scripts/economy/toy_box.gd")
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var shop
var gear
var panel
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(label)


func _run() -> void:
	root.size = Vector2i(667, 375)
	shop = load("res://scripts/economy/shop_manager.gd").new()
	gear = load("res://scripts/core/weapon_manager.gd").new()
	panel = load("res://scripts/ui/boss_chest_ui.gd").new()
	for node in [db, attrs, shop, panel]:
		root.add_child(node)
	shop.item_database = db
	panel.preview_items = Links.chest_hints.bind(gear.weapons, shop.owned_items, 25)
	_strikes()
	_prices()
	_changes()
	_disc()
	await _layout()
	gear.free()
	print("Chest hint failures: ", failures)
	quit(int(failures != 0))


func _equip(weapons: Array, bag: Array) -> void:
	gear.weapons.clear()
	shop.owned_items.clear()
	attrs.reset()
	for id in weapons:
		gear.add_weapon(db.get_weapon_by_id(id), 2)
	for id in bag:
		var item := db.get_item_by_id(id)
		shop.owned_items.append(item)
		attrs.apply_item_bonuses(item)
	BuildRules.apply(attrs, gear.weapons, shop.owned_items)


func _open(ids: Array) -> void:
	var offers: Array[Dictionary] = []
	for id in ids:
		var item := db.get_item_by_id(id)
		var hint := "额外道具"
		if not item.pair_bonus.is_empty():
			hint = "%s成对 · %s" % [item.category, BuildRules._text(item.pair_bonus)]
		offers.append({"data":item, "tier":item.tier, "hint":hint})
	var original := offers.duplicate(true)
	var bag: Array = shop.owned_items.duplicate()
	var state := [attrs.snapshot(), attrs._instance_counter, attrs.combat_rng.state, shop._rng.state]
	panel.show_chest(18, offers, attrs, "精英")
	_check(state == [attrs.snapshot(), attrs._instance_counter, attrs.combat_rng.state, shop._rng.state]
			and bag == shop.owned_items and original == offers, "preview modified state")
	_check(panel._selected == -1 and panel._claim_btn.disabled, "opened with a selection")


func _hint(i := 0) -> String:
	return panel._cards[i].hint.text


func _strikes() -> void:
	for i in 4:
		var main: String = ItemData.STRIKERS[i]
		var assist: String = ItemData.ASSISTS[i]
		var weapon: String = ["fist","shotgun","laser_gun","wrench"][i]
		_equip([], [assist])
		_open([main])
		_check("未装备" in _hint() and "3~5" not in _hint(), "no attack without matching weapon")
		var links := Links.describe(db.get_item_by_id(main), attrs, gear.weapons, shop.owned_items)
		_check(not links.get("strike_boost", false), "unarmed strike not active")
		_equip([weapon], [])
		_open([main, assist])
		_check("4~6" in _hint() and "待激活" in _hint(1), "single school hit and inactive pair")
		_check("缺少" in panel._cards[1].effect.text, "missing main piece")
		_equip([weapon], [assist])
		_open([main])
		_check("3~5" in _hint() and db.get_item_by_id(assist).display_name in _hint(), "one weapon enables combo")
		_equip([weapon, weapon], [main])
		_open([assist])
		_check("成对" in _hint() and "3~5" in panel._cards[0].effect.text, "assist shows both bonuses")
		_equip([weapon, weapon], ["coffee", main, assist])
		_open([main, assist])
		_check("不叠加" in _hint() and "咖啡" not in _hint(), "duplicate must not promise another proc")
		_check("上限" in _hint(1), "unique assist")


func _prices() -> void:
	_equip([], ["coupon", "coupon", "coupon", "coupon", "dangerous_bunny"])
	_open(["coupon", "dangerous_bunny"])
	_check("45% → 50%" in _hint() and "1 → 2" in _hint(1), "discount with character and free rerolls")
	_equip([], ["coupon", "coupon", "coupon", "coupon", "coupon"])
	_open(["coupon", "dangerous_bunny"])
	_check("50%" in _hint() and "上限" in _hint() and "0 → 1" in _hint(1), "cap and changed bag")


func _changes() -> void:
	_equip(["fist", "wrench"], [])
	_open(["metal_detector", "copper_wire", "drum_mag"])
	_check("1把升" in _hint() and "1把降" in _hint(), "mixed weapon effects " + _hint())
	_check("1把升" in _hint(1) and "1把降" in _hint(1) and "射程↑" in _hint(1), "mixed reach " + _hint(1))
	_check("秒伤↑" in _hint(2) and "射程↓" in _hint(2), "range cost retained")
	_equip(["pistol"], [])
	_open(["metal_detector", "scope", "bandage"])
	_check("秒伤-5%" in _hint() and "秒伤+" in _hint(1) and "0 → 1" in _hint(2), "single weapon and stats")
	attrs.add_modifier("test", GameEnums.Attribute.DODGE, 60)
	_open(["adrenaline"])
	_check("闪避已达上限" == _hint(), "capped dodge " + _hint())
	_equip(["knife"], [])
	attrs.add_modifier("test", GameEnums.Attribute.RANGE, 80)
	attrs.add_modifier("test", GameEnums.Attribute.CRIT_CHANCE, 99)
	_open(["scope"])
	_check("暴击已达上限" in _hint(), "per-weapon crit cap " + _hint())


func _disc() -> void:
	var offers: Array[Dictionary] = [
		{"data":db.get_weapon_by_id("fetch_disc"), "tier":1, "hint":"新增武器", "upgrade_index":-1},
		{"data":db.get_item_by_id(Toys.DISC), "tier":1, "hint":Toys.tip(Toys.DISC, 11)}]
	panel.show_chest(10, offers, attrs)
	_check(panel._cards[0].weapon and not panel._cards[0].toy and _hint() == "新增武器", "weapon disc")
	_check(panel._cards[1].toy == Toys.DISC and _hint(1) == offers[1].hint, "toy tip retained")


func _layout() -> void:
	_equip(["fist","knife","pistol","shotgun","laser_gun","wrench"],
			["coffee","clover","bandage","scope","leather_vest","paw_wax","adrenaline","iron_bracer",
			"reel_leash","lucky_bell","snack_tin","piggy_bank","book","running_shoes","roof_garden"])
	var items := db.get_all_items()
	for start in range(0, items.size(), 3):
		var ids := items.slice(start, start + 3).map(func(item): return item.id)
		_open(ids)
		await process_frame
		for i in ids.size():
			var card: Dictionary = panel._cards[i]
			var label: Label = card.hint
			var width := label.get_theme_font("font").get_string_size(label.text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			_check(width <= 348 and label.get_line_count() == 1, "hint overflow " + label.text)
			_check(card.effect.get_line_count() <= card.effect.get_visible_line_count()
					and not card.effect.get_rect().intersects(label.get_rect()), "subtitle clipped " + ids[i])

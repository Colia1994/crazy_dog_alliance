# godot --headless --fixed-fps 60 --script res://tests/rooftop_items.gd
extends SceneTree

const A := GameEnums.Attribute
const PAIRS := {
	"paw_spikes": ["fist", A.MELEE_DAMAGE, 1],
	"wind_sock": ["pistol", A.RANGE, 12],
	"static_pin": ["torch", A.ATTACK_SPEED, 6],
	"roof_solar": ["wrench", A.ENGINEERING, 1],
}
var failures := 0
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var guide = load("res://scripts/ui/item_guide.gd")
	var shop = load("res://scripts/economy/shop_manager.gd").new()
	for node in [db, attrs, shop]:
		root.add_child(node)
	shop.item_database = db
	var fresh := db.get_all_items().slice(32)
	var kinds := [0, 0, 0, 0, 0]
	var luck_sources := 0
	var costs := 0
	for item in fresh:
		kinds[item.affinity + 1] += 1
		var effects: Dictionary = guide.effects(item, attrs)
		luck_sources += int(item.luck_bonus > 0)
		costs += int(not effects.cost.is_empty())
		_check(item.display_name.length() <= 5 and not effects.gain.is_empty(), item.id + " shop summary")
		_check(item.max_stack in [1, 2, 3] and item.base_price > 0, item.id + " limited stack")
		shop.owned_items.clear()
		for i in item.max_stack:
			_check(shop.can_purchase_item(item), item.id + " before cap")
			shop.owned_items.append(item)
		_check(not shop.can_purchase_item(item), item.id + " at cap")
	_check(kinds == [16, 2, 2, 2, 2] and luck_sources == 8 and costs >= 12, "new item distribution")
	attrs.apply_item_bonuses(db.get_item_by_id("wish_tag"))
	attrs.apply_item_bonuses(db.get_item_by_id("lucky_bell"))
	_check(attrs.get_attribute(A.LUCK) == 20 and attrs.get_attribute(A.SPEED) == -2
			and attrs.get_attribute(A.HARVESTING) == -3, "two early luck pieces with costs")
	_check(db.get_item_by_id("swallow_kite").luck_bonus == 20, "single epic luck option")
	for id in PAIRS:
		_pair(db.get_item_by_id(id), PAIRS[id])
	print("Rooftop item checks failed: ", failures)
	quit(int(failures > 0))


func _pair(item: ItemData, expected: Array) -> void:
	var slot := {"data": db.get_weapon_by_id(expected[0]), "tier": 0}
	var key: int = expected[1]
	attrs.reset()
	attrs.apply_item_bonuses(item)
	BuildRules.apply(attrs, [slot, slot], [])
	var baseline := attrs.get_attribute(key)
	for i in 3:
		BuildRules.apply(attrs, [slot, slot], [item])
	_check(item.max_stack == 1 and attrs.get_attribute(key) == baseline + expected[2], item.id + " active once")
	BuildRules.apply(attrs, [slot], [item])
	var after := attrs.snapshot()
	BuildRules.apply(attrs, [slot], [])
	_check(after == attrs.snapshot(), item.id + " selling a weapon cancels the pair")

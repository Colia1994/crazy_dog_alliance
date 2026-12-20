class_name BuildRules
extends RefCounted

# 武器按实际伤害加成分系。每个装备槽只计一把，合成升阶不改变件数。
const NAMES := ["近战", "远程", "元素", "工程"]
const A := GameEnums.Attribute
const PAIR := [{A.ARMOR: 1}, {A.CRIT_CHANCE: 4}, {A.SPEED: 4}, {A.ENGINEERING: 1}]
const FOUR := [{A.MELEE_DAMAGE: 3}, {A.RANGED_DAMAGE: 2}, {A.ELEMENTAL_DAMAGE: 2}, {A.ATTACK_SPEED: 6}]
const LABELS := {A.ARMOR:"护甲", A.CRIT_CHANCE:"暴击", A.SPEED:"移速", A.ENGINEERING:"工程",
	A.MELEE_DAMAGE:"近战", A.RANGED_DAMAGE:"远程", A.ELEMENTAL_DAMAGE:"元素",
	A.ATTACK_SPEED:"攻速", A.DODGE:"闪避"}
const PERCENT := [A.CRIT_CHANCE, A.SPEED, A.ATTACK_SPEED, A.DODGE]
const SOURCE := "loadout_bonus"
const MIX_DAMAGE := 36


# 单槽角色不能卖掉最后一把武器，开局后只能合成。
static func fixed_family(weapons: Node) -> int:
	if weapons != null and weapons.max_weapons == 1 and not weapons.weapons.is_empty():
		return weapons.weapons[0].data.damage_scaling
	return -1


static func count_slots(slots: Array) -> Array[int]:
	var counts: Array[int] = [0, 0, 0, 0]
	for slot in slots:
		counts[slot.data.damage_scaling] += 1
	return counts


# 配对道具与两件奖励同时生效、同时失效，常驻部分仍由 AttributeSystem 单独管理。
static func _threshold(family: int, count: int, items: Array) -> Dictionary:
	if count == 4:
		return FOUR[family]
	var result: Dictionary = PAIR[family].duplicate()
	for item in items:
		if item.affinity == family:
			for attr in item.pair_bonus:
				result[attr] = result.get(attr, 0) + item.pair_bonus[attr]
	return result


static func _pairs(counts: Array[int]) -> int:
	var total := 0
	for n in counts:
		if n >= 2:
			total += 1
	return total


static func apply(attrs: AttributeSystem, weapons: Array, items: Array) -> void:
	var counts := count_slots(weapons)
	attrs.remove_all_from_source(SOURCE)
	# 两系各有两把即可触发，第三系不重复叠加。
	if _pairs(counts) >= 2:
		attrs.add_modifier(SOURCE, A.DAMAGE, MIX_DAMAGE)
	for family in counts.size():
		for needed in [2, 4]:
			if counts[family] < needed:
				continue
			var bonus := _threshold(family, needed, items)
			for attr in bonus:
				attrs.add_modifier(SOURCE, attr, bonus[attr])


static func _text(bonus: Dictionary) -> String:
	var parts: Array[String] = []
	for attr in bonus:
		parts.append("%s+%d%s" % [LABELS[attr], bonus[attr], "%" if attr in PERCENT else ""])
	return " ".join(parts)


static func _pair_text(item: ItemData, counts: Array[int]) -> String:
	var family := item.affinity
	var state := "已激活" if counts[family] >= 2 else "待激活"
	return "%s%d/2 · %s %s" % [NAMES[family], mini(2, counts[family]), _text(item.pair_bonus), state]


static func owned_count(items: Array, id: String) -> int:
	var count := 0
	for item in items:
		if item.id == id:
			count += 1
	return count


static func inventory(items: Array, counts: Array[int]) -> Array:
	var bag := {}
	for item in items:
		if not bag.has(item.id):
			var details: String = item.description
			if not item.pair_bonus.is_empty():
				details += "  /  " + _pair_text(item, counts)
			bag[item.id] = {"id":item.id, "name":item.display_name, "description":details, "tier":int(item.tier), "count":0}
		bag[item.id].count += 1
	return bag.values()


static func shop_info(weapons: Array, items: Array, slots: Array, hints: Array) -> Dictionary:
	var counts := count_slots(weapons)
	var pairs := _pairs(counts)
	var sets := []
	var sales := []
	var offers := []
	var bag := inventory(items, counts)
	for family in counts.size():
		var n := counts[family]
		var pair := _text(_threshold(family, 2, items))
		var four := _text(FOUR[family])
		var active := pair if n >= 2 else ""
		if n >= 4:
			active += " " + four
		var upcoming := "2件 " + pair if n < 2 else ("4件 " + four if n < 4 else "已满阶")
		sets.append({"name":NAMES[family], "count":n, "active":active, "next":upcoming})
	for weapon in weapons:
		var f: int = weapon.data.damage_scaling
		var n := counts[f]
		var loss := _text(_threshold(f, n, items)) if n in [2,4] else ""
		if n == 2 and pairs == 2:
			loss += " 混搭伤害+%d%%" % MIX_DAMAGE
		sales.append("失去 %s%d件 · %s" % [NAMES[f], n, loss] if loss else "")
	for i in slots.size():
		var slot = slots[i]
		var data = slot.item_data
		var hint := ""
		if data != null and slot.is_weapon:
			var f: int = data.damage_scaling
			var n := counts[f]
			if hints[i].begins_with("合成"):
				hint = "合成保留%s %d件" % [NAMES[f], n]
			elif hints[i].is_empty():
				if n + 1 in [2,4]:
					hint = "激活%s%d件 · %s" % [NAMES[f], n + 1, _text(_threshold(f, n + 1, items))]
					if n == 1 and pairs == 1:
						hint += " 伤害+%d%%" % MIX_DAMAGE
				elif n < 4:
					var target := 2 if n == 0 else 4
					hint = "%s %d/%d · %s" % [NAMES[f], n + 1, target, _text(_threshold(f, target, items))]
				else:
					hint = "%s已满阶" % NAMES[f]
		elif data != null:
			if not data.pair_bonus.is_empty():
				hint = _pair_text(data, counts)
			else:
				var owned := owned_count(items, data.id)
				var family: String = NAMES[data.affinity] + " · " if data.affinity >= 0 else ""
				var cap := "/%d" % data.max_stack if data.max_stack > 0 else ""
				if owned or cap:
					hint = "%s持有 %d%s" % [family, owned, cap]
		offers.append(hint)
	return {"sets":sets, "sales":sales, "offers":offers, "bag":bag, "mixed":pairs >= 2}

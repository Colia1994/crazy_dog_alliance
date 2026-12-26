class_name BuildRules
extends RefCounted

# 武器按实际伤害加成分系。每个装备槽只计一把，合成升阶不改变件数。
const NAMES := ["近战", "远程", "元素", "工程"]
const A := GameEnums.Attribute
const PAIR := [{A.ARMOR: 1}, {A.CRIT_CHANCE: 4}, {A.SPEED: 4, A.HP_REGEN: 1}, {A.ENGINEERING: 1}]
const FOUR := [{A.MELEE_DAMAGE: 3}, {A.RANGED_DAMAGE: 2}, {A.ELEMENTAL_DAMAGE: 2}, {A.ATTACK_SPEED: 6}]
const ENGINEERING_ARMOR := 1
# 元素两件先拿一点回复，六件再加一点。混搭伤害仍只触发一次。
const SIX := {
	WeaponData.DamageScaling.MELEE_DMG: {A.MAX_HP: 2},
	WeaponData.DamageScaling.ELEMENTAL_DMG: {A.HP_REGEN: 1},
	WeaponData.DamageScaling.ENGINEERING: {A.ARMOR: ENGINEERING_ARMOR},
}
const LABELS := {A.ARMOR:"护甲", A.CRIT_CHANCE:"暴击", A.SPEED:"移速", A.ENGINEERING:"工程",
	A.MAX_HP:"最大生命", A.HP_REGEN:"回复",
	A.MELEE_DAMAGE:"近战", A.RANGED_DAMAGE:"远程", A.ELEMENTAL_DAMAGE:"元素",
	A.ATTACK_SPEED:"攻速", A.DODGE:"闪避", A.RANGE:"射程"}
const PERCENT := [A.CRIT_CHANCE, A.SPEED, A.ATTACK_SPEED, A.DODGE, A.RANGE]
const SOURCE := "loadout_bonus"
const MIX_DAMAGE := 30
const MIX_ARMOR := 2
const GUARDED_PAIR := [WeaponData.DamageScaling.RANGED_DMG, WeaponData.DamageScaling.ELEMENTAL_DMG]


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


static func thresholds(family: int) -> Array:
	return [2, 4, 6] if SIX.has(family) else [2, 4]


static func _sum_bonus(total: Dictionary, bonus: Dictionary) -> void:
	for attr in bonus:
		total[attr] = total.get(attr, 0) + bonus[attr]


# 配对道具与两件奖励同时生效、同时失效，常驻部分仍由 AttributeSystem 单独管理。
static func _threshold(family: int, count: int, items: Array) -> Dictionary:
	if count == 6:
		return SIX[family]
	if count == 4:
		return FOUR[family]
	var result: Dictionary = PAIR[family].duplicate()
	for item in items:
		if item.affinity == family:
			_sum_bonus(result, item.pair_bonus)
	return result


static func _pairs(counts: Array[int]) -> int:
	var total := 0
	for n in counts:
		if n >= 2:
			total += 1
	return total


# 实际装备、补到两把的预览和拆掉一把的损失共用同一条件。
static func _has_guard(counts: Array[int], family := -1, change := 0) -> bool:
	for required in GUARDED_PAIR:
		if counts[required] + (change if required == family else 0) < 2:
			return false
	return true


static func apply(attrs: AttributeSystem, weapons: Array, items: Array) -> void:
	var counts := count_slots(weapons)
	attrs.remove_all_from_source(SOURCE)
	# 两系各有两把即可触发，第三系不重复叠加。
	if _pairs(counts) >= 2:
		attrs.add_modifier(SOURCE, A.DAMAGE, MIX_DAMAGE)
		if _has_guard(counts):
			attrs.add_modifier(SOURCE, A.ARMOR, MIX_ARMOR)
	for family in counts.size():
		for needed in thresholds(family):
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


static func _pair_active(item: ItemData, counts: Array[int]) -> bool:
	return not item.pair_bonus.is_empty() and counts[item.affinity] >= 2


static func _pair_text(item: ItemData, counts: Array[int]) -> String:
	var family := item.affinity
	var state := "已激活" if _pair_active(item, counts) else "待激活"
	return "%s%d/2 · %s %s" % [NAMES[family], mini(2, counts[family]), _text(item.pair_bonus), state]


static func _weapon_hint(family: int, count: int, pairs: int, items: Array, gains_guard: bool) -> String:
	for target in thresholds(family):
		if target <= count:
			continue
		var effect := _text(_threshold(family, target, items))
		if count + 1 < target:
			return "%s %d/%d · %s" % [NAMES[family], count + 1, target, effect]
		if gains_guard:
			effect += " 护甲+%d" % MIX_ARMOR
			if pairs == 1:
				# 先写混搭伤害，给最多四项联动留出两行空间。
				return "激活%s2件·伤害+%d%% %s" % [NAMES[family], MIX_DAMAGE, effect]
		if count == 1 and pairs == 1:
			effect += " 混搭伤害+%d%%" % MIX_DAMAGE
		return "激活%s%d件 · %s" % [NAMES[family], target, effect]
	return "%s已满阶" % NAMES[family]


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
			var pair_hint := ""
			if not item.pair_bonus.is_empty():
				pair_hint = _pair_text(item, counts)
				details += "  /  " + pair_hint
			bag[item.id] = {
				"data":item, "id":item.id, "name":item.display_name, "description":details, "tier":int(item.tier), "count":0,
				"category":item.category, "max_stack":item.max_stack, "affinity":item.affinity,
				"base_description":item.description, "pair_hint":pair_hint, "pair_active":_pair_active(item, counts),
			}
		bag[item.id].count += 1
	return bag.values()


static func shop_info(weapons: Array, items: Array, slots: Array, hints: Array) -> Dictionary:
	var counts := count_slots(weapons)
	var pairs := _pairs(counts)
	var guarded := _has_guard(counts)
	var sets := []
	var sales := []
	var offers := []
	var bag := inventory(items, counts)
	for family in counts.size():
		var n := counts[family]
		var active := {}
		var upcoming := "已满阶"
		for needed in thresholds(family):
			var effect := _threshold(family, needed, items)
			if n < needed:
				upcoming = "%d件 %s" % [needed, _text(effect)]
				break
			_sum_bonus(active, effect)
		sets.append({"name":NAMES[family], "count":n, "active":_text(active), "next":upcoming})
	for weapon in weapons:
		var f: int = weapon.data.damage_scaling
		var n := counts[f]
		var loss := _text(_threshold(f, n, items)) if n in thresholds(f) else ""
		if n == 2 and pairs == 2:
			loss += " 混搭伤害+%d%%" % MIX_DAMAGE
		if n == 2 and guarded and not _has_guard(counts, f, -1):
			loss += " 护甲+%d" % MIX_ARMOR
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
				var gains_guard := n == 1 and not guarded and _has_guard(counts, f, 1)
				hint = _weapon_hint(f, n, pairs, items, gains_guard)
		elif data != null:
			if not data.pair_bonus.is_empty():
				var missing: int = maxi(0, 2 - counts[data.affinity])
				var condition := "还差 %d 把%s武器" % [missing, NAMES[data.affinity]] if missing else "买入即激活"
				hint = condition + "  ·  " + _text(data.pair_bonus)
			else:
				var owned := owned_count(items, data.id)
				var family: String = NAMES[data.affinity] + " · " if data.affinity >= 0 else ""
				var cap := "/%d" % data.max_stack if data.max_stack > 0 else ""
				if owned or cap:
					hint = "%s持有 %d%s" % [family, owned, cap]
		offers.append(hint)
	return {"sets":sets, "sales":sales, "offers":offers, "bag":bag, "mixed":pairs >= 2, "mixed_armor":guarded}

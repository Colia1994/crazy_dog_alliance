extends RefCounted

const A := GameEnums.Attribute
const Toys := preload("res://scripts/economy/toy_box.gd")
const FAMILY := [A.MELEE_DAMAGE, A.RANGED_DAMAGE, A.ELEMENTAL_DAMAGE, A.ENGINEERING]
const LABEL := ["生命", "回复", "吸血", "伤害", "近战", "远程", "元素", "攻速",
	"暴击", "工程", "射程", "护甲", "闪避", "移速", "幸运", "收获"]


# 两边始终按“无这一件 → 有这一件”显示。已持有时只扣除一份。
static func describe(item: ItemData, attrs: AttributeSystem, weapons: Array, items: Array, owned := false,
		base_discount := 0, held_effects: Dictionary = {}) -> Dictionary:
	var details: Array[String] = []
	var result := {"weapon":"当前武器无加成", "item":"暂无道具联动",
			"details":details, "weapons":[], "partners":[], "benefit":false, "stack":false}
	if item == null or attrs == null:
		return result
	if item.id in Toys.IDS:
		result.weapon = "武器命中留下球" if item.id == Toys.BALL else "随走位触发"
		result.item = "主人玩具 · 本局限一件"
		result.details = Toys.details(item.id)
		result.details.append("伤害随波次成长，最多按 40 波计算。不暴击、不吸血，不触发追击。")
		return result
	var bag := items.duplicate()
	if owned:
		# 查看背包时会临时扣掉当前道具，不能复用货架的完整背包计算。
		held_effects = {}
		for i in range(bag.size() - 1, -1, -1):
			if bag[i].id == item.id:
				bag.remove_at(i)
				break
	elif item.max_stack >= 0 and BuildRules.owned_count(bag, item.id) >= item.max_stack:
		result.item = "已达持有上限"
		details.append("%s 已持有 %d 件，不能再买" % [item.display_name, item.max_stack])
		return result
	if item.id == "coupon":
		var copies := BuildRules.owned_count(bag, item.id)
		var rate := int(item.tags[0].get_slice(":", 1))
		var discount := mini(50, base_discount + rate * copies)
		result.weapon = "经济道具 · 无武器提升"
		if discount == 50:
			result.item = "折扣已达上限"
		elif copies > 0:
			_record(result, item.display_name, "与已有优惠券叠加")
		details.append("新报价总折扣   %d%% → %d%%    ·    刷新或下一波生效" % [discount, mini(50, discount + rate)])
		return result
	var before := _preview(attrs, weapons, bag)
	var after := _preview(attrs, weapons, bag + [item])
	var counts := BuildRules.count_slots(weapons)
	if not item.pair_bonus.is_empty():
		details.append(BuildRules._pair_text(item, counts))
	_strike(result, item, bag, counts)
	_weapons(result, item, weapons, before, after)
	var change := _changes(item, counts, after, weapons, details)
	# 同批待购商品共享购买前的状态。按背包顺序计算一次，保留原有联动提示顺序。
	if not change.is_empty():
		var seen := {}
		for other in bag:
			if seen.has(other.id):
				continue
			seen[other.id] = true
			if not held_effects.has(other.id):
				held_effects[other.id] = _changes(other, counts, before, weapons, [])
			_link(result, other, change, held_effects[other.id])
	if result.weapons.is_empty():
		for key in A.values():
			var a := before.get_attribute(key)
			var b := after.get_attribute(key)
			if not is_equal_approx(a, b):
				var unit := "%" if key in [A.DAMAGE,A.ATTACK_SPEED,A.LIFE_STEAL,A.RANGE,A.CRIT_CHANCE,A.DODGE,A.SPEED] else ""
				details.append("%s    %d%s → %d%s" % [LABEL[key], a, unit, b, unit])
		if item.id == "dangerous_bunny":
			details.append("每波免费刷新次数    %d → %d" % [BuildRules.owned_count(bag, item.id), BuildRules.owned_count(bag, item.id) + 1])
	before.free()
	after.free()
	return result


static func _strike(result: Dictionary, item: ItemData, bag: Array, counts: Array) -> void:
	var f := item.affinity
	if f < 0 or item.id not in [ItemData.STRIKERS[f], ItemData.ASSISTS[f]]:
		return
	var main: bool = item.id == ItemData.STRIKERS[f]
	var partner: String = ItemData.ASSISTS[f] if main else ItemData.STRIKERS[f]
	var linked := false
	for other in bag:
		if other.id == partner:
			linked = true
			if counts[f] > 0 and BuildRules.owned_count(bag, item.id) == 0:
				_record(result, other.display_name, "搭配%s · %s提前1击" % [other.display_name, ItemData.STRIKE_NAMES[f]])
			break
	if not main and not linked:
		result.details.append(item.strike_hint() + "，需装备" + BuildRules.NAMES[f] + "武器")
		return
	var interval := ItemData.strike_interval(linked)
	result["strike_boost"] = linked
	var label: String = BuildRules.NAMES[f] + ("未装备" if counts[f] == 0 else "命中")
	result.details.append("%s · 每%s击%s · %.2f秒冷却" % [label, interval, ItemData.STRIKE_NAMES[f], ItemData.STRIKE_COOLDOWN])
	var action: String = ["在命中处追爪", "优先折向近敌，单体折回", "在命中处延迟焰爆", "向命中点牵引近敌"][f]
	result.details.append("%s · 伤害%d%% · 最多%d个目标" % [action, ItemData.STRIKE_PERCENT[f], ItemData.STRIKE_LIMIT[f]])
	result.details.append("单次上限为波次＋%d。追击不叠加，不吸血，冷却时不计数。" % ItemData.STRIKE_BASE_CAP)


# 只复制非道具来源的原始修正，避免先截断到上限再减道具；套装按当前武器重算。
static func _preview(attrs: AttributeSystem, weapons: Array, items: Array) -> AttributeSystem:
	var shadow := AttributeSystem.new()
	shadow.reset()
	for attr in attrs._modifiers:
		for mod in attrs._modifiers[attr]:
			if mod.source != BuildRules.SOURCE and not mod.source.begins_with("item:"):
				shadow.add_modifier(mod.source, attr, mod.value)
	for it in items:
		shadow.apply_item_bonuses(it)
	BuildRules.apply(shadow, weapons, items)
	return shadow


static func _weapons(result: Dictionary, item: ItemData, weapons: Array, before: AttributeSystem, after: AttributeSystem) -> void:
	var gains: Array[String] = []
	var losses: Array[String] = []
	var summary := ""
	for slot in weapons:
		var w: WeaponData = slot.data
		var d0 := DamageCalculator.calculate_dps(w, slot.tier, before)
		var d1 := DamageCalculator.calculate_dps(w, slot.tier, after)
		var r0 := DamageCalculator.reach(w, slot.tier, before)
		var r1 := DamageCalculator.reach(w, slot.tier, after)
		var hint := ""
		if not is_equal_approx(d0, d1):
			var pct := (d1 / d0 - 1.0) * 100
			hint = "秒伤%+d%%" % roundi(pct) if absf(pct) >= 0.5 else ("秒伤微升" if pct > 0 else "秒伤微降")
		if not is_equal_approx(r0, r1) and hint.is_empty():
			hint = "射程%+d" % roundi(r1 - r0)
		if hint.is_empty():
			continue
		result.weapons.append({"name": w.display_name, "tier": slot.tier + 1,
				"dps": Vector2(d0, d1), "reach": Vector2(r0, r1)})
		var up := d1 > d0 or r1 > r0
		if gains.is_empty() and (up or losses.is_empty()):
			summary = w.display_name + " " + hint
		if up:
			gains.append(w.display_name)
		else:
			losses.append(w.display_name)
	result.benefit = not gains.is_empty()
	if not gains.is_empty() and not losses.is_empty():
		result.weapon = "%d把提升，%d把降低" % [gains.size(), losses.size()]
	elif not gains.is_empty() and result.weapons.any(func(row): return row.reach.y < row.reach.x):
		result.weapon = "%s%s 秒伤↑ 射程↓" % [gains[0], "等%d把" % gains.size() if gains.size() > 1 else ""]
	elif gains.size() > 1:
		var stat := "秒伤" if result.weapons.all(func(row): return row.dps.y > row.dps.x) else "射程"
		result.weapon = "%s等%d把%s提高" % [gains[0], gains.size(), stat]
	elif losses.size() > 1:
		result.weapon = "%s等%d把降低" % [losses[0], losses.size()]
	elif summary:
		result.weapon = summary
	elif item.category == "生存":
		result.weapon = "生存道具 · 无武器提升"
	elif item.category == "经济":
		result.weapon = "经济道具 · 无武器提升"


# 只保留会实际改变数值的属性。已持有道具用临时减项核验其贡献，绝不写入实战属性。
static func _changes(it: ItemData, counts: Array[int], state: AttributeSystem, weapons: Array, details: Array) -> Dictionary:
	var raw := AttributeSystem.new()
	raw.reset()
	raw.apply_item_bonuses(it)
	if BuildRules._pair_active(it, counts):
		for attr in it.pair_bonus:
			raw.add_modifier("pair", attr, it.pair_bonus[attr])
	var effects := {}
	for attr in A.values():
		var bonus := raw.get_attribute(attr) - float(AttributeSystem.BASE_VALUES[attr])
		if is_zero_approx(bonus):
			continue
		var value := _effective(attr, state, weapons)
		state.add_modifier("probe", attr, -bonus)
		var previous := _effective(attr, state, weapons)
		state.remove_modifier("probe", attr)
		if not is_equal_approx(value, previous):
			effects[attr] = bonus
		elif not weapons.is_empty() and bonus > 0 and attr in [A.RANGE, A.CRIT_CHANCE, A.DODGE, A.ATTACK_SPEED]:
			details.append(LABEL[attr] + "已达上限")
	raw.free()
	if it.id == "dangerous_bunny":
		effects["免费重抽"] = 1.0
	return effects


static func _effective(attr: int, attrs: AttributeSystem, weapons: Array) -> float:
	var value := attrs.get_attribute(attr)
	if attr == A.LIFE_STEAL:
		return clampf(value, 0, 100)
	if not _power(attr) and attr != A.RANGE:
		return value
	var total := 0.0
	for slot in weapons:
		if attr == A.RANGE:
			total += DamageCalculator.reach(slot.data, slot.tier, attrs)
		else:
			total += DamageCalculator.calculate_dps(slot.data, slot.tier, attrs)
	return total


static func _link(result: Dictionary, other: ItemData, change: Dictionary, effects: Dictionary) -> void:
	var name := other.display_name
	for key in change:
		if not effects.has(key):
			continue
		var label := _label(key)
		var message := ""
		if change[key] > 0 and effects[key] > 0:
			message = "与%s叠加%s" % [name, label]
		elif change[key] * effects[key] < 0:
			message = "缓解%s的%s代价" % [name, label] if change[key] > 0 else "%s缓解%s代价" % [name, label]
		if message:
			_record(result, name, message)
			return
	# 秒伤公式中相乘的因子可以互补，不同系的两种基础伤害不会互相放大。
	for a in change:
		for b in effects:
			if change[a] <= 0 or effects[b] <= 0 or not a is int or not b is int or a == b:
				continue
			if (a in FAMILY and b in FAMILY) or not _power(a) or not _power(b):
				continue
			_record(result, name, "与%s互补增伤" % name,
					"%s加%s，这件加%s，两项一起算入秒伤。" % [name, _label(b), _label(a)])
			return


static func _label(key: Variant) -> String:
	if key is String:
		return key
	if key == A.CRIT_CHANCE:
		return "暴击率"
	if key == A.ENGINEERING:
		return "工程学"
	return LABEL[key] + "伤害" if key in FAMILY else LABEL[key]


static func _power(attr) -> bool:
	return attr in FAMILY or attr in [A.CRIT_CHANCE, A.ATTACK_SPEED, A.DAMAGE]


static func _record(result: Dictionary, partner: String, text: String, detail := "") -> void:
	if partner not in result.partners:
		result.partners.append(partner)
	if not result.stack:
		result.item = text
	result.stack = true
	result.details.append(detail if detail else text)

extends RefCounted

const A := GameEnums.Attribute
const Toys := preload("res://scripts/economy/toy_box.gd")
const FAMILY := [A.MELEE_DAMAGE, A.RANGED_DAMAGE, A.ELEMENTAL_DAMAGE, A.ENGINEERING]
const LABEL := ["生命", "回复", "吸血", "伤害", "近战", "远程", "元素", "攻速",
	"暴击", "工程", "射程", "护甲", "闪避", "移速", "幸运", "收获"]


# 同一次货架刷新只重建一次购买前的配装。武器、售罄位和跳过的锁定商品仍占原下标。
static func shelf(slots: Array, attrs: AttributeSystem, weapons: Array, items: Array,
		base_discount: int, skip_locked := false) -> Array[Dictionary]:
	var links: Array[Dictionary] = []
	var held_effects := {}
	var before: AttributeSystem
	for slot in slots:
		if not slot.item_data or slot.is_weapon or (skip_locked and slot.is_locked):
			links.append({})
			continue
		if not before and attrs:
			before = _preview(attrs, weapons, items)
		links.append(describe(slot.item_data, attrs, weapons, items, false, base_discount, held_effects, before))
	if before:
		before.free()
	return links


# 两边始终按“无这一件 → 有这一件”显示。已持有时只扣除一份。
static func describe(item: ItemData, attrs: AttributeSystem, weapons: Array, items: Array, owned := false,
		base_discount := 0, held_effects: Dictionary = {}, shelf_before: AttributeSystem = null) -> Dictionary:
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
	var bag := items
	if owned:
		# 查看背包时会临时扣掉当前道具，不能复用货架的完整背包计算。
		bag = items.duplicate()
		shelf_before = null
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
		var discount := _discounts(item, copies, base_discount)
		result.weapon = "经济道具 · 无武器提升"
		if discount.x == discount.y:
			result.item = "折扣已达上限"
		elif copies > 0:
			_record(result, item.display_name, "与已有优惠券叠加")
		details.append("新报价总折扣   %d%% → %d%%    ·    刷新或下一波生效" % [discount.x, discount.y])
		return result
	var before := shelf_before if shelf_before else _preview(attrs, weapons, bag)
	var after := _with_item(before, item)
	if not item.pair_bonus.is_empty():
		BuildRules.apply(after, weapons, bag + [item])
	var counts := BuildRules.count_slots(weapons)
	if not item.pair_bonus.is_empty():
		details.append(BuildRules._pair_text(item, counts))
	_strike(item, bag, counts, result)
	_weapons(result, item, weapons, before, after)
	var change := _changes(item, counts, after, weapons, details)
	# 同批待购商品共享购买前的状态。按背包顺序计算一次，保留原有联动提示顺序。
	if not change.is_empty():
		var seen := {}
		var probes := {}
		for other in bag:
			if seen.has(other.id):
				continue
			seen[other.id] = true
			if not held_effects.has(other.id):
				held_effects[other.id] = _changes(other, counts, before, weapons, [], probes)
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
	if not shelf_before:
		before.free()
	after.free()
	return result


static func _discounts(item: ItemData, copies: int, base_discount: int) -> Vector2i:
	var rate := int(item.tags[0].get_slice(":", 1))
	var current := mini(50, base_discount + rate * copies)
	return Vector2i(current, mini(50, current + rate))


# 追击与同系两件套分开判定。第一把同系武器即可触发追击，重复拿主件只叠属性。
static func _strike(item: ItemData, bag: Array, counts: Array, result := {}) -> String:
	var f := item.affinity
	if f < 0 or item.id not in [ItemData.STRIKERS[f], ItemData.ASSISTS[f]]:
		return ""
	var main: bool = item.id == ItemData.STRIKERS[f]
	var partner: String = ItemData.ASSISTS[f] if main else ItemData.STRIKERS[f]
	var name := ""
	for other in bag:
		if other.id == partner:
			name = other.display_name
			break
	var linked := not name.is_empty()
	var duplicate := BuildRules.owned_count(bag, item.id) > 0
	var action_name: String = ItemData.STRIKE_NAMES[f]
	var summary := ""
	if counts[f] == 0:
		summary = "未装备%s武器，无法%s" % [BuildRules.NAMES[f], action_name]
	elif not main and not linked:
		summary = "缺少主件，暂不触发" + action_name
	elif duplicate:
		summary = "只叠加属性，%s不叠加" % action_name
	elif linked:
		summary = "搭配%s · 每%s击%s" % [name, ItemData.strike_interval(true), action_name]
	else:
		summary = item.strike_hint()
	# 宝箱只需要一句提示。商店还要展示伙伴与详细规则。
	if result.is_empty():
		return summary
	if counts[f] == 0 or (not main and not linked):
		result.details.append(summary)
		return summary
	if linked and not duplicate:
		_record(result, name, "搭配%s · %s提前1击" % [name, action_name])
	if duplicate:
		result.details.append(summary)
	var interval := ItemData.strike_interval(linked)
	result["strike_boost"] = linked
	var label: String = BuildRules.NAMES[f] + "命中"
	result.details.append("%s · 每%s击%s · %.2f秒冷却" % [label, interval, ItemData.STRIKE_NAMES[f], ItemData.STRIKE_COOLDOWN])
	var action: String = ["在命中处追爪", "优先折向近敌，单体折回", "在命中处延迟焰爆", "向命中点牵引近敌"][f]
	result.details.append("%s · 伤害%d%% · 最多%d个目标" % [action, ItemData.STRIKE_PERCENT[f], ItemData.STRIKE_LIMIT[f]])
	result.details.append("单次上限为波次＋%d。追击不叠加，不吸血，冷却时不计数。" % ItemData.STRIKE_BASE_CAP)
	return summary


# 只复制非道具来源的原始修正，避免先截断到上限再减道具；套装按当前武器重算。
static func _preview(attrs: AttributeSystem, weapons: Array, items: Array) -> AttributeSystem:
	var shadow := AttributeSystem.new()
	shadow.reset()
	for attr in attrs._modifiers:
		var kept: Array = shadow._modifiers.get_or_add(attr, [])
		for mod in attrs._modifiers[attr]:
			if mod.source != BuildRules.SOURCE and not mod.source.begins_with("item:"):
				kept.append(mod)
		if not kept.is_empty():
			shadow._recalculate(attr)
	for it in items:
		shadow.apply_item_bonuses(it)
	BuildRules.apply(shadow, weapons, items)
	return shadow


# 同一次预览沿用领取前的原始修正。只复制各属性的列表，不先截断到上限。
static func _with_item(before: AttributeSystem, item: ItemData) -> AttributeSystem:
	var after := AttributeSystem.new()
	for attr in before._modifiers:
		after._modifiers[attr] = before._modifiers[attr].duplicate()
	after._cached_values = before._cached_values.duplicate()
	after._instance_counter = before._instance_counter
	after.apply_item_bonuses(item)
	return after


# 同箱最多三件奖励共享一份领取前的属性。不扫描背包中的道具伙伴，不跨箱存储。
static func chest_hints(options: Array, attrs: AttributeSystem, weapons: Array, items: Array,
		base_discount: int) -> Array[Dictionary]:
	var counts := BuildRules.count_slots(weapons)
	var hints: Array[Dictionary] = []
	var before: AttributeSystem
	for option in options:
		var item := option.data as ItemData
		var hint := {}
		hints.append(hint)
		if not item or item.id in Toys.IDS:
			continue
		var copies := BuildRules.owned_count(items, item.id)
		if item.max_stack >= 0 and copies >= item.max_stack:
			hint.text = "已达持有上限"
			hint.loss = true
			continue
		if item.id == "coupon":
			var rates := _discounts(item, copies, base_discount)
			hint.text = "新报价折扣 %d%% → %d%%" % [rates.x, rates.y] if rates.x != rates.y else "折扣已达上限 50%"
			hint.loss = rates.x == rates.y
			continue
		if item.id == "dangerous_bunny":
			hint.text = "每波免费刷新 %d → %d 次" % [copies, copies + 1]
			continue
		var strike := _strike(item, items, counts)
		if not item.pair_bonus.is_empty():
			# 辅件的连击说明不能覆盖双武器激活的永久加成。
			if not BuildRules._pair_active(item, counts):
				hint.text = BuildRules._pair_text(item, counts)
			if strike:
				hint.note = strike
			continue
		if strike:
			hint.text = strike
			continue
		if not before:
			before = _preview(attrs, weapons, items)
		# 普通奖励不会改变套装，沿用领取前全部原始修正，不重新遍历道具。
		var after := _with_item(before, item)
		_reward_effect(hint, item, weapons, before, after)
		after.free()
	if before:
		before.free()
	return hints


static func _reward_effect(hint: Dictionary, item: ItemData, weapons: Array,
		before: AttributeSystem, after: AttributeSystem) -> void:
	var rows := _weapon_rows(weapons, before, after)
	if not rows.is_empty():
		var up := 0
		var down := 0
		var reach := 0
		for row in rows:
			up += int(row.dps.y > row.dps.x)
			down += int(row.dps.y < row.dps.x)
			reach += int(signf(row.reach.y - row.reach.x))
		var parts: PackedStringArray = []
		if rows.size() == 1:
			parts.append(rows[0].name + " " + _weapon_change(rows[0]))
			if reach and up + down:
				parts.append("射程↑" if reach > 0 else "射程↓")
		else:
			if up and down:
				parts.append("秒伤 %d把升 %d把降" % [up, down])
			elif up or down:
				parts.append("%d把秒伤%s" % [up + down, "↑" if up else "↓"])
			if reach:
				parts.append("%d把射程%s" % [absi(reach), "↑" if reach > 0 else "↓"])
		hint.text = " · ".join(parts)
		hint.loss = not up and reach <= 0
		hint.mixed = not hint.loss and (down > 0 or reach < 0)
		return
	for attr in A.values():
		# 武器已经按实际暴击率与冷却计算，不用面板原值再报一次提升。
		if not weapons.is_empty() and (_power(attr) or attr == A.RANGE):
			continue
		var a := _effective(attr, before, weapons)
		var b := _effective(attr, after, weapons)
		if not is_equal_approx(a, b):
			var unit := "%" if attr in [A.DAMAGE,A.ATTACK_SPEED,A.LIFE_STEAL,A.RANGE,A.CRIT_CHANCE,A.DODGE,A.SPEED] else ""
			hint.text = "%s %d%s → %d%s" % [LABEL[attr], a, unit, b, unit]
			hint.loss = b < a
			return
	if item.dodge_bonus > 0:
		hint.text = "闪避已达上限"
	elif item.crit_chance_bonus > 0 and not weapons.is_empty() and before.get_attribute(A.CRIT_CHANCE) >= 0:
		hint.text = "当前武器暴击已达上限"
	elif item.range_bonus > 0 and before.get_attribute(A.RANGE) >= AttributeSystem.ATTRIBUTE_CAPS[A.RANGE]:
		hint.text = "射程已达上限"
	else:
		hint.text = "当前配装无额外提升"


static func _weapon_rows(weapons: Array, before: AttributeSystem, after: AttributeSystem) -> Array:
	var rows := []
	for slot in weapons:
		var w: WeaponData = slot.data
		var d0 := DamageCalculator.calculate_dps(w, slot.tier, before)
		var d1 := DamageCalculator.calculate_dps(w, slot.tier, after)
		var r0 := DamageCalculator.reach(w, slot.tier, before)
		var r1 := DamageCalculator.reach(w, slot.tier, after)
		if not is_equal_approx(d0, d1) or not is_equal_approx(r0, r1):
			rows.append({"name": w.display_name, "tier": slot.tier + 1,
					"dps": Vector2(d0, d1), "reach": Vector2(r0, r1)})
	return rows


static func _weapon_change(row: Dictionary) -> String:
	if not is_equal_approx(row.dps.x, row.dps.y):
		var pct: float = (row.dps.y / row.dps.x - 1.0) * 100
		return "秒伤%+d%%" % roundi(pct) if absf(pct) >= 0.5 else ("秒伤微升" if pct > 0 else "秒伤微降")
	return "射程%+d" % roundi(row.reach.y - row.reach.x)


static func _weapons(result: Dictionary, item: ItemData, weapons: Array, before: AttributeSystem, after: AttributeSystem) -> void:
	var gains: Array[String] = []
	var losses: Array[String] = []
	var summary := ""
	result.weapons = _weapon_rows(weapons, before, after)
	for row in result.weapons:
		var up: bool = row.dps.y > row.dps.x or row.reach.y > row.reach.x
		if gains.is_empty() and (up or losses.is_empty()):
			summary = row.name + " " + _weapon_change(row)
		if up:
			gains.append(row.name)
		else:
			losses.append(row.name)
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
static func _changes(it: ItemData, counts: Array[int], state: AttributeSystem, weapons: Array,
		details: Array, probes := {}) -> Dictionary:
	var raw := AttributeSystem.new()
	raw.reset()
	raw.apply_item_bonuses(it)
	if BuildRules._pair_active(it, counts):
		for attr in it.pair_bonus:
			raw.add_modifier("pair", attr, it.pair_bonus[attr])
	var effects := {}
	for attr in A.values():
		if raw._modifiers[attr].is_empty():
			continue
		var bonus := raw.get_attribute(attr) - float(AttributeSystem.BASE_VALUES[attr])
		if is_zero_approx(bonus):
			continue
		if _contributes(attr, bonus, state, weapons, probes):
			effects[attr] = bonus
		elif not weapons.is_empty() and bonus > 0 and attr in [A.RANGE, A.CRIT_CHANCE, A.DODGE, A.ATTACK_SPEED]:
			details.append(LABEL[attr] + "已达上限")
	raw.free()
	if it.id == "dangerous_bunny":
		effects["免费重抽"] = 1.0
	return effects


# 只在同一份临时配装内复用。输出属性共用当前总秒伤，减项按具体属性和增量区分。
static func _contributes(attr: int, bonus: float, state: AttributeSystem, weapons: Array, probes: Dictionary) -> bool:
	var tested: Dictionary = probes.get_or_add(attr, {})
	if tested.has(bonus):
		return tested[bonus]
	var current: float
	if _power(attr):
		if not probes.has("dps"):
			probes.dps = _effective(attr, state, weapons)
		current = probes.dps
	else:
		current = _effective(attr, state, weapons)
	# 只撤销末尾这一次非零减项，同名的其他来源不受影响。
	state.add_modifier("probe", attr, -bonus)
	var previous := _effective(attr, state, weapons)
	state._modifiers[attr].pop_back()
	state._recalculate(attr)
	tested[bonus] = not is_equal_approx(current, previous)
	return tested[bonus]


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

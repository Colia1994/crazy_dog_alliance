extends RefCounted

# 一次发牌共用一个副本。复制原始修正，才能正确预览血量下限、负值和属性上限。
static func copy_stats(attrs: AttributeSystem) -> AttributeSystem:
	var sample := AttributeSystem.new()
	sample.reset()
	for attr in attrs._modifiers:
		for mod in attrs._modifiers[attr]:
			sample.add_modifier("current", attr, mod.value)
	return sample


static func _value(key: String, w: WeaponData, tier: int, attrs: AttributeSystem) -> float:
	match key:
		"range":
			return DamageCalculator.reach(w, tier, attrs)
		"attack_speed":
			return DamageCalculator.cooldown(w, tier, attrs)
		"crit_chance":
			# 还原一次命中的期望伤害。暴击上限由计算器处理，不调用随机数。
			return DamageCalculator.calculate_dps(w, tier, attrs) * DamageCalculator.cooldown(w, tier, attrs)
	return DamageCalculator.calculate_damage(w, tier, attrs)


static func _metric(key: String, w: WeaponData) -> String:
	match key:
		"range": return "射程"
		"attack_speed": return "冷却"
		"crit_chance": return "每弹均伤" if w.id == "shotgun" else "每击均伤"
	return "每弹伤害" if w.id == "shotgun" else "普通伤害"


static func _weapon(key: String, family: int, slots: Array, attrs: AttributeSystem, sample: AttributeSystem) -> Array:
	var name := ""
	var change := ""
	var count := 0
	for slot in slots:
		var w: WeaponData = slot.data
		if family >= 0 and w.damage_scaling != family:
			continue
		var a := _value(key, w, slot.tier, attrs)
		var b := _value(key, w, slot.tier, sample)
		if is_equal_approx(a, b):
			continue
		count += 1
		if count == 1:
			name = "%s T%d" % [w.display_name, slot.tier + 1]
			change = _compare(_metric(key, w), a, b, "秒" if key == "attack_speed" else "")
	if count == 0:
		return ["当前武器效果不变", ""]
	return ["%s   ·   %d 把受益" % [name, count], change]


static func _compare(label: String, a: float, b: float, unit := "") -> String:
	# 无尽模式数值达到四位后，减少小数位，保留完整的前后数字。
	var magnitude := maxf(absf(a), absf(b))
	var precision := 0 if magnitude >= 10000 else (1 if magnitude >= 1000 else 2)
	for digits in range(precision, 4):
		var lhs := String.num(a, digits).trim_suffix(".0")
		var rhs := String.num(b, digits).trim_suffix(".0")
		if lhs != rhs:
			return "%s  %s → %s%s" % [label, lhs, rhs, unit]
	return label + ("略有缩短" if a > b else "略有提升")


# 前一行说明对象，后一行说明该对象的实际变化。无额外信息时保留单行说明。
static func describe(key: String, family: int, slots: Array, attrs: AttributeSystem, sample: AttributeSystem,
		before: float, after: float) -> Array:
	if before == after:
		return ["当前属性不变", ""]
	if family >= 0 or key in ["damage", "attack_speed", "range", "crit_chance"]:
		if slots.is_empty():
			return ["近战和特殊武器加成减半" if key == "range" else "还没装备武器", ""]
		return _weapon(key, family, slots, attrs, sample)
	match key:
		"armor":
			return ["受到 10 点伤害时", _compare("扣血", DamageCalculator.apply_armor(10, before),
					DamageCalculator.apply_armor(10, after))]
		"speed":
			return ["全速奔跑时", _compare("每秒", attrs.get_move_speed(), sample.get_move_speed(), "像素")]
		"hp_regen":
			if after > 0:
				return ["受伤后每 5 秒", _compare("回血", maxf(before, 0), after)]
			return ["回复为正时才回血", ""]
		"harvesting":
			if floorf(after) > 0:
				return ["每波结束额外获得", _compare("材料", maxf(floorf(before), 0), floorf(after))]
			return ["收获为正才有额外材料", ""]
		"life_steal", "dodge":
			if after <= 0:
				return ["当前无法触发", ""]
			return ["命中时有机会回 1 点血" if key == "life_steal" else "闪开这一下就不掉血", ""]
		"max_hp":
			return ["提高血量上限，每波回满", ""]
		"luck":
			return ["商店和升级更容易出好货", ""]
	return ["", ""]

extends RefCounted

# 每只狗自带一件，不进商店和背包。条件只看当下的武器、波次和等级。
const SOURCE := "keepsake"
const A := GameEnums.Attribute
const F := WeaponData.DamageScaling
const LABELS := {A.HARVESTING:"收获", A.HP_REGEN:"回复", A.LUCK:"幸运"}
const RULES := {
	"well_rounded": {"name":"搪瓷饭盆", "wave":4, "attr":A.HARVESTING, "value":2},
	"apprentice": {"name":"沙发弹簧", "level":5, "attr":A.ATTACK_SPEED, "value":5},
	"brawler": {"name":"铆钉项圈", "pair":F.MELEE_DMG, "attr":A.ARMOR, "value":1},
	"one_armed": {"name":"竞速钉鞋", "tier":2, "attr":A.SPEED, "value":6},
	"gladiator": {"name":"百宝腰包", "distinct":3, "attr":A.DODGE, "value":4},
	"ranger": {"name":"巡回飞盘", "pair":F.RANGED_DMG, "attr":A.SPEED, "value":5},
	"hunter": {"name":"棱镜发夹", "tier":2, "attr":A.CRIT_CHANCE, "value":4},
	"mage": {"name":"火花铃铛", "pair":F.ELEMENTAL_DMG, "attr":A.ATTACK_SPEED, "value":5},
	"engineer": {"name":"磁力扳手", "pair":F.ENGINEERING, "attr":A.HP_REGEN, "value":1},
	"entrepreneur": {"name":"集点卡", "wave":4, "attr":A.LUCK, "value":8},
	"chunky": {"name":"夜巡哨", "wave":4, "attr":A.ARMOR, "value":1},
	"schnauzer": {"name":"胡须梳", "tier":3, "attr":A.CRIT_CHANCE, "value":4},
	"xiaoxue": {"name":"雪花发夹", "pair":F.MELEE_DMG, "attr":A.DODGE, "value":4},
	"collie": {"name":"口哨", "pair":F.RANGED_DMG, "attr":A.ATTACK_SPEED, "value":5},
	"samoyed": {"name":"奶油围巾", "pair":F.ELEMENTAL_DMG, "attr":A.HP_REGEN, "value":1},
	"dachshund": {"name":"卷尺", "pair":F.ENGINEERING, "attr":A.RANGE, "value":8},
}


static func describe(id: String, weapons: Array, wave: int, level: int) -> Dictionary:
	if not RULES.has(id):
		return {}
	var rule: Dictionary = RULES[id]
	var condition: String
	var active: bool
	if rule.has("wave"):
		condition = "第 %d 波起" % rule.wave
		active = wave >= rule.wave
	elif rule.has("level"):
		condition = "%d 级起" % rule.level
		active = level >= rule.level
	elif rule.has("pair"):
		condition = "2 把%s" % BuildRules.NAMES[rule.pair]
		active = BuildRules.count_slots(weapons)[rule.pair] >= 2
	elif rule.has("tier"):
		condition = "1 把 T%d 及以上" % rule.tier
		active = weapons.any(func(slot): return slot.tier + 1 >= rule.tier)
	else:
		condition = "%d 种不同武器" % rule.distinct
		var unique := {}
		for slot in weapons:
			unique[slot.data.id] = true
		active = unique.size() >= rule.distinct
	var label: String = BuildRules.LABELS.get(rule.attr, LABELS.get(rule.attr))
	var effect := "%s +%d%s" % [label, rule.value, "%" if rule.attr in BuildRules.PERCENT else ""]
	return {"name":rule.name, "condition":condition, "effect":effect, "active":active}


static func apply(attrs: AttributeSystem, id: String, weapons: Array, wave: int, level: int) -> Dictionary:
	var info := describe(id, weapons, wave, level)
	attrs.remove_all_from_source(SOURCE)
	if info.get("active", false):
		var rule: Dictionary = RULES[id]
		attrs.add_modifier(SOURCE, rule.attr, rule.value)
	return info

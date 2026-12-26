extends RefCounted

# 货架、背包和暂停页共用同一套用途标记。品质仍沿用 Arcade.TIERS。
const A = preload("res://scripts/ui/arcade.gd")
const SCHOOL_COLORS := [A.CORAL, Color("66cffb"), Color("d4a0ff"), A.GOLD]
const CATEGORIES := ["输出", "生存", "经济", "近战", "远程", "元素", "工程"]
const STATS := ["生命", "回复", "吸血", "伤害", "近战", "远程", "元素", "攻速",
	"暴击", "工程", "射程", "护甲", "闪避", "移速", "幸运", "收获"]
const PERCENT := [2,3,7,8,10,12,13]


static func color(category: String) -> Color:
	match category:
		"输出": return Color("ff9b71")
		"生存": return A.MINT
		"经济": return Color("c2e582")
	var index := BuildRules.NAMES.find(category)
	return SCHOOL_COLORS[index] if index >= 0 else A.DIM


# 货架第二行提示追击。套装加成的开关由当前武器数单独判定。
static func effects(item: ItemData, attrs: AttributeSystem, linked := false) -> Dictionary:
	var gains: Array[String] = []
	var costs: Array[String] = []
	var preview := ""
	for attr in GameEnums.Attribute.values():
		var field: String = GameEnums.Attribute.keys()[attr].to_lower() + "_bonus"
		var amount := int(item.get(field))
		if amount == 0:
			continue
		var unit := "%" if attr in PERCENT else ""
		var value := "%s%+d%s" % [STATS[attr], amount, unit]
		if amount < 0:
			costs.append(value)
			continue
		gains.append(value)
		if preview.is_empty():
			var before := attrs.get_attribute(attr)
			var cap: float = AttributeSystem.ATTRIBUTE_CAPS.get(attr, INF)
			var after := minf(before + amount, cap)
			preview = "%s   %d%s  →  %d%s" % [STATS[attr], before, unit, after, unit]
			if after == cap:
				preview += "  已达上限" if before == cap else "  达上限"
	var description := "   ".join(gains)
	if gains.size() > 3:
		description = "   ".join(gains.slice(0, 3)) + "\n" + "   ".join(gains.slice(3))
	# 价格折扣、拾取半径和免费刷新不属于常规属性，保留实际道具说明。
	if not item.tags.is_empty() or gains.is_empty():
		description = item.description
	var hint := item.strike_hint(linked)
	if hint:
		description += "\n" + hint
	match item.id:
		"coupon": preview = "刷新或下一波生效"
		"dangerous_bunny": preview = "本次商店就能用"
	if not item.pair_bonus.is_empty():
		preview = "基础立即生效    ·    限 1 件"
	return {"gain":description, "cost":"   ".join(costs), "preview":preview}

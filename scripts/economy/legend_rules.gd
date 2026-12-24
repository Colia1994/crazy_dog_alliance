extends RefCounted

const LUCK := 20
const SPECIALTY := 8
const FIRST_WAVE := 8
const A := GameEnums.Attribute
const STATS := [A.MELEE_DAMAGE, A.RANGED_DAMAGE, A.ELEMENTAL_DAMAGE, A.ENGINEERING]


static func requirement(family: int, attrs: AttributeSystem) -> String:
	if not attrs or attrs.get_attribute(A.LUCK) < LUCK:
		return "需幸运 %d" % LUCK
	if attrs.get_attribute(STATS[family]) < SPECIALTY:
		return "需%s %d" % [BuildRules.NAMES[family], SPECIALTY]
	return ""


static func hint(attrs: AttributeSystem, weapons: Array[WeaponData], dog: CharacterData) -> String:
	var luck := floori(attrs.get_attribute(A.LUCK))
	var families := PackedStringArray()
	var best := -1
	var high := -INF
	for w in weapons:
		if not w.legendary or (dog and not dog.allows_weapon(w)):
			continue
		var family := w.damage_scaling
		var value := attrs.get_attribute(STATS[family])
		if value > high:
			high = value
			best = family
		if requirement(family, attrs).is_empty():
			families.append(w.display_name)
	if not families.is_empty():
		return "幸运 %d    ·    %s已达标，有机会刷出" % [luck, "、".join(families)]
	if best < 0:
		return ""
	return "传说专武    幸运 %d / %d    ·    %s %d / %d    （任一可用流派达标）" % [
		luck, LUCK, BuildRules.NAMES[best], floori(high), SPECIALTY]

class_name LevelUpManager
extends Node

# LevelUpManager - 管理玩家经验值、等级与升级选项的生成/应用。
# 依赖 AttributeSystem 用于读取 Luck 与应用升级。

signal xp_changed(current_xp: int, xp_needed: int)
signal level_up(new_level: int, options: Array)
signal upgrade_selected(upgrade: UpgradeData)

@export var attribute_system: AttributeSystem = null

var character: CharacterData
var _current_level: int = 1
# 已展示到哪一级。当前等级与它的差值就是后续待选次数。
var _offered_level: int = 1
var _current_xp: int = 0
var _current_options: Array[UpgradeData] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 缓存按 tier 分组的升级模板，避免重复构建。
var _templates_by_tier: Dictionary = {}


func _ready() -> void:
	_build_templates()


# ---------- 公共接口 ----------

func set_run_seed(value: int) -> void:
	_rng.seed = hash(["upgrades", value])


func has_pending_upgrade() -> bool:
	return not _current_options.is_empty() or _offered_level < _current_level


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	_current_xp += amount
	# 可能跨多个等级。
	while _current_xp >= xp_to_next_level():
		var need: int = xp_to_next_level()
		_current_xp -= need
		_current_level += 1
	xp_changed.emit(_current_xp, xp_to_next_level())
	_offer_next_upgrade()


func _offer_next_upgrade() -> void:
	if not _current_options.is_empty() or _offered_level >= _current_level:
		return
	_offered_level += 1
	_current_options = _generate_options()
	level_up.emit(_offered_level, _current_options.duplicate())


func xp_to_next_level() -> int:
	return 5 + _current_level * 3


func get_xp_progress() -> float:
	var need: int = xp_to_next_level()
	if need <= 0:
		return 0.0
	return clamp(float(_current_xp) / float(need), 0.0, 1.0)


func get_current_level() -> int:
	return _current_level


func get_current_xp() -> int:
	return _current_xp


func get_current_options() -> Array[UpgradeData]:
	return _current_options.duplicate()


# 选择升级选项(0..3)。会把对应 UpgradeData 应用到 attribute_system，
# 并清空当前选项，触发 upgrade_selected 信号。
func select_upgrade(index: int) -> void:
	if index < 0 or index >= _current_options.size():
		return
	var upgrade: UpgradeData = _current_options[index]
	if upgrade == null:
		return
	if attribute_system != null:
		attribute_system.apply_upgrade(upgrade)
	_current_options.clear()
	upgrade_selected.emit(upgrade)
	_offer_next_upgrade()


func reset() -> void:
	_current_level = 1
	_offered_level = 1
	_current_xp = 0
	_current_options.clear()
	xp_changed.emit(_current_xp, xp_to_next_level())


# ---------- 选项生成 ----------

func _generate_options() -> Array[UpgradeData]:
	var luck: float = 0.0
	if attribute_system != null:
		luck = attribute_system.get_attribute(GameEnums.Attribute.LUCK)
	var options: Array[UpgradeData] = []
	# 各品质由同一模板按固定属性顺序生成，先无放回抽属性，再独立定品质。
	var remaining := range(_templates_by_tier[0].size())
	for index in range(remaining.size() - 1, -1, -1):
		var id: String = _templates_by_tier[0][index].id.get_slice("_t", 0)
		var attr: int = GameEnums.Attribute[id.to_upper()]
		if character != null:
			if id == "melee_damage" and "MELEE" in character.banned_weapon_types:
				remaining.remove_at(index)
				continue
			if id == "ranged_damage" and "RANGED" in character.banned_weapon_types:
				remaining.remove_at(index)
				continue
		if attribute_system != null and attribute_system.get_attribute(attr) >= AttributeSystem.ATTRIBUTE_CAPS.get(attr, INF):
			remaining.remove_at(index)
	for i in 4:
		var index: int = remaining.pop_at(_rng.randi_range(0, remaining.size() - 1))
		var tier := _roll_upgrade_tier(_offered_level, luck)
		options.append(_clone_upgrade(_templates_by_tier[tier][index]))
	return options


# 累计概率（至少 T2 / T3 / T4）。保留零幸运的原有等级曲线，
# 同一掷点下增加幸运不会使品质下降，T3 / T4 分别在 10 / 20 级开放。
func _roll_upgrade_tier(level: int, luck: float) -> int:
	var stage := mini(4, floori(level / 5.0))
	var t2 := clampf([0, 30, 55, 80, 85][stage] + luck * 0.5, 0.0, 95.0)
	var t3 := clampf([0, 0, 15, 30, 40][stage] + luck * 0.3, 0.0, 65.0) if level >= 10 else 0.0
	var t4 := clampf(5.0 + luck * 0.2, 0.0, 20.0) if level >= 20 else 0.0
	var roll := _rng.randf() * 100.0
	if roll < t4:
		return 3
	if roll < t3:
		return 2
	if roll < t2:
		return 1
	return 0


# ---------- 模板构建 ----------

func _build_templates() -> void:
	_templates_by_tier[0] = _build_tier_templates(0,
		3, 5.0, 4.0, 2, 1, 1, 3.0, 8, 1, 3.0, 4.0, 5.0, 5)
	_templates_by_tier[1] = _build_tier_templates(1,
		5, 8.0, 6.0, 3, 2, 2, 4.0, 12, 2, 4.0, 6.0, 8.0, 8)
	_templates_by_tier[2] = _build_tier_templates(2,
		7, 11.0, 8.0, 4, 3, 3, 5.0, 16, 3, 6.0, 8.0, 11.0, 11)
	_templates_by_tier[3] = _build_tier_templates(3,
		9, 14.0, 10.0, 5, 4, 4, 7.0, 20, 4, 8.0, 10.0, 14.0, 14)


func _build_tier_templates(tier: int,
		hp: int, atk_speed: float, dmg: float,
		melee: int, ranged: int, ele: int,
		crit: float, rng: int, armor: int,
		dodge: float, speed: float, luck: float, harvest: int) -> Array:
	var t: UpgradeData.UpgradeTier = tier as UpgradeData.UpgradeTier
	var arr: Array = []
	arr.append(_make_upg("max_hp", "+%d 最大生命" % hp, t, {"max_hp_change": hp}))
	arr.append(_make_upg("attack_speed", "+%d%% 攻击速度" % int(atk_speed), t, {"attack_speed_change": atk_speed}))
	arr.append(_make_upg("damage", "+%d%% 伤害加成" % int(dmg), t, {"damage_change": dmg}))
	arr.append(_make_upg("melee_damage", "+%d 近战伤害" % melee, t, {"melee_damage_change": melee}))
	arr.append(_make_upg("ranged_damage", "+%d 远程伤害" % ranged, t, {"ranged_damage_change": ranged}))
	arr.append(_make_upg("elemental_damage", "+%d 元素伤害" % ele, t, {"elemental_damage_change": ele}))
	arr.append(_make_upg("engineering", "+%d 工程学" % ele, t, {"engineering_change": ele}))
	arr.append(_make_upg("crit_chance", "+%d%% 暴击率" % int(crit), t, {"crit_chance_change": crit}))
	arr.append(_make_upg("range", "+%d%% 射程" % rng, t, {"range_change": rng}))
	arr.append(_make_upg("armor", "+%d 护甲" % armor, t, {"armor_change": armor}))
	arr.append(_make_upg("dodge", "+%d%% 闪避" % int(dodge), t, {"dodge_change": dodge}))
	arr.append(_make_upg("speed", "+%d%% 移动速度" % int(speed), t, {"speed_change": speed}))
	arr.append(_make_upg("luck", "+%d 幸运" % int(luck), t, {"luck_change": luck}))
	arr.append(_make_upg("harvesting", "+%d 收获" % harvest, t, {"harvesting_change": harvest}))
	return arr


func _make_upg(key: String, display: String, tier: UpgradeData.UpgradeTier, changes: Dictionary) -> UpgradeData:
	var u := UpgradeData.new()
	u.id = "%s_t%d" % [key, int(tier) + 1]
	u.display_name = display
	u.description = display
	u.tier = tier
	_apply_changes(u, changes)
	return u


func _apply_changes(u: UpgradeData, c: Dictionary) -> void:
	u.max_hp_change = int(c.get("max_hp_change", 0))
	u.hp_regen_change = float(c.get("hp_regen_change", 0.0))
	u.life_steal_change = float(c.get("life_steal_change", 0.0))
	u.damage_change = float(c.get("damage_change", 0.0))
	u.melee_damage_change = int(c.get("melee_damage_change", 0))
	u.ranged_damage_change = int(c.get("ranged_damage_change", 0))
	u.elemental_damage_change = int(c.get("elemental_damage_change", 0))
	u.attack_speed_change = float(c.get("attack_speed_change", 0.0))
	u.crit_chance_change = float(c.get("crit_chance_change", 0.0))
	u.engineering_change = int(c.get("engineering_change", 0))
	u.range_change = int(c.get("range_change", 0))
	u.armor_change = int(c.get("armor_change", 0))
	u.dodge_change = float(c.get("dodge_change", 0.0))
	u.speed_change = float(c.get("speed_change", 0.0))
	u.luck_change = float(c.get("luck_change", 0.0))
	u.harvesting_change = int(c.get("harvesting_change", 0))


func _clone_upgrade(src: UpgradeData) -> UpgradeData:
	if src == null:
		return null
	var u := UpgradeData.new()
	u.id = src.id
	u.display_name = src.display_name
	u.description = src.description
	u.tier = src.tier
	u.max_hp_change = src.max_hp_change
	u.hp_regen_change = src.hp_regen_change
	u.life_steal_change = src.life_steal_change
	u.damage_change = src.damage_change
	u.melee_damage_change = src.melee_damage_change
	u.ranged_damage_change = src.ranged_damage_change
	u.elemental_damage_change = src.elemental_damage_change
	u.attack_speed_change = src.attack_speed_change
	u.crit_chance_change = src.crit_chance_change
	u.engineering_change = src.engineering_change
	u.range_change = src.range_change
	u.armor_change = src.armor_change
	u.dodge_change = src.dodge_change
	u.speed_change = src.speed_change
	u.luck_change = src.luck_change
	u.harvesting_change = src.harvesting_change
	return u

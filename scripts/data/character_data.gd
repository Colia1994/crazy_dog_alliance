class_name CharacterData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var role: String = ""
@export var tactic: String = ""
@export var description: String = ""
@export var sprite: Texture2D = null

# 初始属性修正(相对于基础值的加减)
@export var max_hp_bonus: int = 0
@export var hp_regen_bonus: float = 0.0
@export var life_steal_bonus: float = 0.0
@export var damage_bonus: float = 0.0  # 百分比
@export var melee_damage_bonus: int = 0
@export var ranged_damage_bonus: int = 0
@export var elemental_damage_bonus: int = 0
@export var attack_speed_bonus: float = 0.0  # 百分比
@export var crit_chance_bonus: float = 0.0
@export var engineering_bonus: int = 0
@export var range_bonus: int = 0
@export var armor_bonus: int = 0
@export var dodge_bonus: float = 0.0
@export var speed_bonus: float = 0.0  # 百分比
@export var luck_bonus: float = 0.0
@export var harvesting_bonus: int = 0
@export var pickup_radius_bonus: int = 0
@export var compact_arena := false

# 武器限制
@export var banned_weapon_types: Array[String] = []  # 禁用的武器类型标签
@export var max_weapons: int = 6  # 最大武器数量

# 初始装备
@export var starting_weapons: Array[String] = []  # 武器ID列表
@export var starting_items: Array[String] = []  # 道具ID列表

# 被动能力(用脚本路径指定自定义逻辑)
@export var passive_script: Script = null
@export var passive_description: String = ""
@export var restriction_description: String = ""

# 解锁条件
@export var unlocked_by_default: bool = false
@export var unlock_after := "" # 前置队员 ID
@export var unlock_condition: String = ""  # 解锁条件描述


func allows_weapon(weapon: WeaponData) -> bool:
	return weapon != null and (weapon.owner_id.is_empty() or weapon.owner_id == id) \
			and WeaponData.WeaponType.find_key(weapon.weapon_type) not in banned_weapon_types


func default_weapon_id() -> String:
	return starting_weapons[0] if not starting_weapons.is_empty() else "fist"


# 自选武器后只提醒影响当前搭配的条件，玩家仍可自由选择。
func opener_hint(weapon: WeaponData) -> String:
	if weapon.id == default_weapon_id():
		return tactic
	var ranged := weapon.weapon_type == WeaponData.WeaponType.RANGED
	var scaling := weapon.damage_scaling
	match id:
		"one_armed":
			return "全局只带这一把，优先合并升阶"
		"hunter":
			if not ranged:
				return "这把不发射弹丸，无法触发远射"
		"mage":
			if scaling in [WeaponData.DamageScaling.MELEE_DMG, WeaponData.DamageScaling.RANGED_DMG]:
				return "这把受减伤影响，元素武器更合适"
		"engineer":
			if scaling != WeaponData.DamageScaling.ENGINEERING:
				return "这把不计入工程武器数量"
		"xiaoxue":
			return "用冰霜铃减速，再用近战追击"
		"samoyed":
			if not ranged or weapon.attack_pattern != WeaponData.AttackPattern.AREA:
				return "这把没有溅射，无法触发减速"
		"dachshund":
			if ranged or scaling != WeaponData.DamageScaling.ENGINEERING or weapon.knockback[0] <= 0:
				return "工程武器近身击退才有额外推力"
	return weapon.description

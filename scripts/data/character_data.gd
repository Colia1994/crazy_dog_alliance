class_name CharacterData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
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

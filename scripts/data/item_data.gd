class_name ItemData
extends Resource

enum ItemTier { TIER_1, TIER_2, TIER_3, TIER_4 }

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var category: String = "通用"  # 仅供展示，流派判定仍用 affinity。
@export var tier: ItemTier = ItemTier.TIER_1
@export var base_price: int = 20
@export var sprite: Texture2D = null
@export var max_stack: int = -1  # -1 = 无限

# 匹配 WeaponData.DamageScaling。装备至少两把同系武器时才激活额外加成。
var affinity: int = -1  # -1 = 通用
var pair_bonus: Dictionary = {}  # GameEnums.Attribute -> 增量

# 属性加成
@export var max_hp_bonus: int = 0
@export var hp_regen_bonus: float = 0.0
@export var life_steal_bonus: float = 0.0
@export var damage_bonus: float = 0.0
@export var melee_damage_bonus: int = 0
@export var ranged_damage_bonus: int = 0
@export var elemental_damage_bonus: int = 0
@export var attack_speed_bonus: float = 0.0
@export var crit_chance_bonus: float = 0.0
@export var engineering_bonus: int = 0
@export var range_bonus: int = 0
@export var armor_bonus: int = 0
@export var dodge_bonus: float = 0.0
@export var speed_bonus: float = 0.0
@export var luck_bonus: float = 0.0
@export var harvesting_bonus: int = 0

# 特殊效果(用脚本路径指定自定义逻辑)
@export var effect_script: Script = null
@export var tags: Array[String] = []

class_name UpgradeData
extends Resource

enum UpgradeTier { TIER_1, TIER_2, TIER_3, TIER_4 }

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var tier: UpgradeTier = UpgradeTier.TIER_1
@export var sprite: Texture2D = null

# 属性变更(单次升级的增量)
@export var max_hp_change: int = 0
@export var hp_regen_change: float = 0.0
@export var life_steal_change: float = 0.0
@export var damage_change: float = 0.0
@export var melee_damage_change: int = 0
@export var ranged_damage_change: int = 0
@export var elemental_damage_change: int = 0
@export var attack_speed_change: float = 0.0
@export var crit_chance_change: float = 0.0
@export var engineering_change: int = 0
@export var range_change: int = 0
@export var armor_change: int = 0
@export var dodge_change: float = 0.0
@export var speed_change: float = 0.0
@export var luck_change: float = 0.0
@export var harvesting_change: int = 0

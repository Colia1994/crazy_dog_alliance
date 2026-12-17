class_name EnemyData
extends Resource

enum EnemyType { BASIC, FAST, TANK, RANGED, ELITE, BOSS }

@export var id: String = ""
@export var display_name: String = ""
@export var enemy_type: EnemyType = EnemyType.BASIC
@export var sprite: Texture2D = null

# 基础属性
@export var base_hp: int = 10
@export var base_damage: int = 5
@export var base_speed: float = 60.0
@export var contact_damage: int = 1  # 碰撞伤害

# 掉落
@export var material_drop_min: int = 1
@export var material_drop_max: int = 3
@export var xp_value: int = 1

# 行为
@export var attack_range: float = 0.0  # 0=仅碰撞
@export var attack_cooldown: float = 1.0
@export var scene: PackedScene = null

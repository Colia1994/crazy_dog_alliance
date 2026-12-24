class_name WeaponData
extends Resource

enum WeaponType { MELEE, RANGED, SPECIAL }
enum AttackPattern { THRUST, SWEEP, PROJECTILE, AREA, SPAWN }
enum DamageScaling { MELEE_DMG, RANGED_DMG, ELEMENTAL_DMG, ENGINEERING }

@export var id: String = ""
# 传说专武仅由达标的商店抽出。普通武器合成的 T4 仍是原武器。
@export var legendary := false
@export var owner_id := "" # 留空为公共武器
@export var display_name: String = ""
@export var description: String = ""
@export var weapon_type: WeaponType = WeaponType.MELEE
@export var attack_pattern: AttackPattern = AttackPattern.THRUST
@export var damage_scaling: DamageScaling = DamageScaling.MELEE_DMG

# 基础数值(按Tier 1-4)
@export var base_damage: Array[int] = [8, 16, 32, 64]
@export var attack_cooldown: Array[float] = [0.5, 0.45, 0.4, 0.35]
@export var crit_chance: Array[float] = [0.0, 0.0, 0.0, 0.0]
@export var crit_multiplier: float = 2.0
@export var damage_multiplier: Array[float] = [1.0, 1.0, 1.0, 1.0]  # 属性倍率

# 武器特性
@export var range_value: Array[int] = [50, 55, 60, 70]  # 射程/攻击距离
@export var knockback: Array[float] = [0.0, 0.0, 0.0, 0.0]
@export var pierce: int = 0  # 穿透数量
@export var bounce: int = 0  # 反弹数量
@export var life_steal: Array[float] = [0.0, 0.0, 0.0, 0.0]  # 生命窃取%

# 视觉/场景
@export var sprite: Texture2D = null
@export var projectile_scene: PackedScene = null

# 标签(用于角色限制匹配)
@export var tags: Array[String] = []

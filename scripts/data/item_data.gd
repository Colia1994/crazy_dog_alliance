class_name ItemData
extends Resource

enum ItemTier { TIER_1, TIER_2, TIER_3, TIER_4 }

# 顺序与 WeaponData.DamageScaling 一致。每系最多一组追击，多份道具只叠加常驻属性。
const STRIKERS := ["hand_wrap", "tracer_round", "ember_flask", "brass_gear"]
const ASSISTS := ["paw_spikes", "wind_sock", "static_pin", "roof_solar"]
const STRIKE_NAMES := ["追爪", "折射", "焰爆", "磁吸"]
const STRIKE_COLORS := [Color("83ffd2"), Color("81eaff"), Color("ff9f42"), Color("d5aaff")]
const STRIKE_PERCENT := [36, 52, 29, 25]
const STRIKE_LIMIT := [2, 1, 3, 3]
const STRIKE_MIN := 4
const STRIKE_MAX := 6
const STRIKE_COOLDOWN := 0.65
const STRIKE_BASE_CAP := 4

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


static func strike_interval(linked: bool) -> String:
	return "%d~%d" % [STRIKE_MIN - int(linked), STRIKE_MAX - int(linked)]


func strike_hint(linked := false) -> String:
	if affinity < 0:
		return ""
	if id == STRIKERS[affinity]:
		return "每%s击%s" % [strike_interval(linked), STRIKE_NAMES[affinity]]
	if id == ASSISTS[affinity]:
		return "让%s提前1击" % ["拳带", "曳光弹", "火种瓶", "黄铜齿轮"][affinity]
	return ""

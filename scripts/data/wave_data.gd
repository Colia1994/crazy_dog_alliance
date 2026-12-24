class_name WaveData
extends Resource

const CAMPAIGN_WAVES := 20
const BOSS_INTERVAL := 5


static func has_boss(wave: int) -> bool:
	return wave >= CAMPAIGN_WAVES and (wave - CAMPAIGN_WAVES) % BOSS_INTERVAL == 0


@export var wave_number: int = 1
@export var duration: float = 30.0  # 秒
@export var is_boss_wave: bool = false

# 敌人生成配置
@export var enemy_types: Array[String] = []  # 敌人ID列表
@export var spawn_rate_start: float = 1.0  # 初始每秒生成数
@export var spawn_rate_end: float = 2.0  # 结束时每秒生成数
@export_range(0.0, 1.0) var surge_strength := 0.0
@export var max_enemies_alive: int = 30
@export var total_enemies: int = 50

# 精英/Boss配置
@export var has_elite: bool = false
@export var elite_id: String = ""
@export var boss_id: String = ""


# 三个等长起伏，波峰与低谷互相抵消，保留整波出怪预算。
func spawn_rate_at(progress: float) -> float:
	var rate := lerpf(spawn_rate_start, spawn_rate_end, progress)
	return rate * (1.0 - surge_strength * cos(3.0 * TAU * progress))

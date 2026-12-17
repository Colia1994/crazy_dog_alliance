class_name WaveData
extends Resource

@export var wave_number: int = 1
@export var duration: float = 30.0  # 秒
@export var is_boss_wave: bool = false

# 敌人生成配置
@export var enemy_types: Array[String] = []  # 敌人ID列表
@export var spawn_rate_start: float = 1.0  # 初始每秒生成数
@export var spawn_rate_end: float = 2.0  # 结束时每秒生成数
@export var max_enemies_alive: int = 30
@export var total_enemies: int = 50

# 精英/Boss配置
@export var has_elite: bool = false
@export var elite_id: String = ""
@export var boss_id: String = ""

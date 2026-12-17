class_name WaveManager
extends Node

# 波次管理器。
# - 管理 20 波(含 Boss 波)的完整流程
# - 通过 get_wave_config() 在内存中生成默认 WaveData，无需 .tres 文件
# - 波次开始时调用 EnemySpawner.start_wave，并启动倒计时
# - 计时器归零或所有敌人死亡 -> wave_completed
# - 波次结束时收集所有未拾取的 DropItem


signal wave_started(wave_number: int)
signal wave_timer_updated(time_remaining: float)
signal wave_completed(wave_number: int)


const MAX_WAVE: int = 20


@export var spawner_path: NodePath = NodePath()


var _spawner: EnemySpawner = null
var _danger_level: GameEnums.DangerLevel = GameEnums.DangerLevel.D0

var _current_wave: int = 0
var _current_wave_data: WaveData = null
var _time_remaining: float = 0.0
var _wave_active: bool = false
var _spawning_stopped: bool = false


func _ready() -> void:
	set_process(false)
	if spawner_path != NodePath() and has_node(spawner_path):
		set_spawner(get_node(spawner_path) as EnemySpawner)


func set_spawner(spawner: EnemySpawner) -> void:
	if _spawner != null and _spawner.all_enemies_dead.is_connected(_on_all_enemies_dead):
		_spawner.all_enemies_dead.disconnect(_on_all_enemies_dead)
	_spawner = spawner
	if _spawner != null:
		_spawner.all_enemies_dead.connect(_on_all_enemies_dead)


func set_danger_level(level: GameEnums.DangerLevel) -> void:
	_danger_level = level


func start_wave(wave_number: int) -> void:
	_current_wave = wave_number
	_current_wave_data = get_wave_config(wave_number)
	_time_remaining = _current_wave_data.duration
	_wave_active = true
	_spawning_stopped = false

	if _spawner != null:
		_spawner.start_wave(_current_wave_data, _danger_level, wave_number)

	wave_started.emit(wave_number)
	wave_timer_updated.emit(_time_remaining)
	set_process(true)


func get_time_remaining() -> float:
	return _time_remaining


func get_current_wave() -> int:
	return _current_wave


func get_current_wave_data() -> WaveData:
	return _current_wave_data


func is_wave_active() -> bool:
	return _wave_active


func _process(delta: float) -> void:
	if not _wave_active:
		return
	if _time_remaining > 0.0:
		_time_remaining = max(_time_remaining - delta, 0.0)
		wave_timer_updated.emit(_time_remaining)
		if _time_remaining <= 0.0:
			# 计时器归零: 停止生成，立即视为本波结束(剩余敌人在场)。
			if _spawner != null and not _spawning_stopped:
				_spawner.stop_spawning()
				_spawning_stopped = true
			_complete_wave()


func _on_all_enemies_dead() -> void:
	if not _wave_active:
		return
	# 所有敌人(已生成的)清空: 提前结束本波。
	_complete_wave()


func _complete_wave() -> void:
	if not _wave_active:
		return
	_wave_active = false
	set_process(false)
	_collect_remaining_drops()
	wave_completed.emit(_current_wave)


func _collect_remaining_drops() -> void:
	var drops: Array = get_tree().get_nodes_in_group("drops")
	for drop in drops:
		if drop != null and drop.has_method("force_collect"):
			drop.force_collect()


# 通过代码生成默认波次配置，无需手动维护 .tres 文件。
# 公式来源于任务规格说明。
func get_wave_config(wave_number: int) -> WaveData:
	var data: WaveData = WaveData.new()
	data.wave_number = wave_number
	data.enemy_types = ["basic"] as Array[String]

	if wave_number <= 5:
		data.duration = 20.0 + float(wave_number) * 4.0
		data.spawn_rate_start = 0.5
		data.spawn_rate_end = 1.5
		data.max_enemies_alive = 15 + wave_number * 3
		data.total_enemies = 20 + wave_number * 6
	elif wave_number <= 10:
		data.duration = 60.0
		data.spawn_rate_start = 1.0
		data.spawn_rate_end = 2.5
		data.max_enemies_alive = 25 + wave_number * 2
		data.total_enemies = 50 + wave_number * 5
	elif wave_number <= 15:
		data.duration = 60.0
		data.spawn_rate_start = 1.5
		data.spawn_rate_end = 3.0
		data.max_enemies_alive = 35 + wave_number * 2
		data.total_enemies = 70 + wave_number * 5
	elif wave_number <= 19:
		data.duration = 60.0
		data.spawn_rate_start = 2.0
		data.spawn_rate_end = 3.5
		data.max_enemies_alive = 45 + wave_number * 2
		data.total_enemies = 90 + wave_number * 5
	else:
		# Wave 20: Boss
		data.duration = 90.0
		data.is_boss_wave = true
		data.spawn_rate_start = 1.0
		data.spawn_rate_end = 2.0
		data.max_enemies_alive = 20
		data.total_enemies = 30

	return data

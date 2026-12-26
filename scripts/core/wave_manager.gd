class_name WaveManager
extends Node

# 波次管理器。
# - 主线 20 波，通关后每 5 波再战首领
# - 通过 get_wave_config() 在内存中生成默认 WaveData，无需 .tres 文件
# - 波次开始时调用 EnemySpawner.start_wave，并启动倒计时
# - 普通波生存至计时归零或清场，首领波限时击败首领
# - 波次结束时收集所有未拾取的 DropItem


signal wave_started(wave_number: int)
signal wave_timer_updated(time_remaining: float)
signal wave_cleared(drops: Array[Node])
signal wave_completed(wave_number: int)


const MAX_WAVE := WaveData.CAMPAIGN_WAVES
const Pacing := preload("res://scripts/core/frame_pacing.gd")
const ELITE_WAVES := {
	10: "elite_ram", 12: "elite_oracle",
	14: "elite_ram", 16: "elite_oracle",
	18: "elite_ram", 19: "elite_oracle",
}


@export var spawner_path: NodePath = NodePath()
var frame_pacing := Pacing.new()


var _spawner: EnemySpawner = null
var _danger_level: GameEnums.DangerLevel = GameEnums.DangerLevel.D0

var _current_wave: int = 0
var _current_wave_data: WaveData = null
var _time_remaining: float = 0.0
var _wave_active: bool = false
var boss_defeated: bool = false


func _ready() -> void:
	Pacing.get_mode()
	process_physics_priority = 3
	set_clock_enabled(false)
	if spawner_path != NodePath() and has_node(spawner_path):
		set_spawner(get_node(spawner_path) as EnemySpawner)


func set_spawner(spawner: EnemySpawner) -> void:
	if _spawner != null:
		_spawner.all_enemies_dead.disconnect(_complete_wave)
		_spawner.boss_killed.disconnect(_complete_wave)
	_spawner = spawner
	if _spawner != null:
		_spawner.all_enemies_dead.connect(_complete_wave)
		_spawner.boss_killed.connect(_complete_wave)


func set_danger_level(level: GameEnums.DangerLevel) -> void:
	_danger_level = level


func start_wave(wave_number: int) -> void:
	frame_pacing.reset()
	_current_wave = wave_number
	_current_wave_data = get_wave_config(wave_number)
	_time_remaining = _current_wave_data.duration
	_wave_active = true
	boss_defeated = false

	if _spawner != null:
		_spawner.start_wave(_current_wave_data, _danger_level, wave_number)

	wave_started.emit(wave_number)
	wave_timer_updated.emit(_time_remaining)
	set_clock_enabled(true)


func set_clock_enabled(enabled: bool) -> void:
	set_process(enabled)
	set_physics_process(enabled)


func get_time_remaining() -> float:
	return _time_remaining


func get_current_wave() -> int:
	return _current_wave


func get_current_wave_data() -> WaveData:
	return _current_wave_data


func is_wave_active() -> bool:
	return _wave_active


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		frame_pacing.interrupt()


func _process(_delta: float) -> void:
	# 性能采样始终看实际显示间隔，一帧补两步物理时只计一次。
	frame_pacing.sample(Time.get_ticks_usec())


func _physics_process(delta: float) -> void:
	# 先处理本步最后一击和掉落。旧波的延迟通知不能扣掉下一波时间。
	_advance.call_deferred(delta, _current_wave_data)


func _advance(delta: float, wave: WaveData = _current_wave_data) -> void:
	if wave != _current_wave_data or not _wave_active or not is_physics_processing() or not can_process():
		return
	if _time_remaining > 0.0:
		# 50 秒连减 3000 次后可能还剩极小的正数，不能为舍入误差额外打一个物理步。
		_time_remaining = _time_remaining - delta if _time_remaining > delta + 1e-9 else 0.0
		wave_timer_updated.emit(_time_remaining)
		if _time_remaining <= 0.0:
			_complete_wave()


func _complete_wave() -> void:
	if not _wave_active:
		return
	_wave_active = false
	set_clock_enabled(false)
	var drops := get_tree().get_nodes_in_group("drops")
	boss_defeated = _spawner != null and _spawner.boss_defeated
	if not WaveData.has_boss(_current_wave) or boss_defeated:
		# 先留住撤场前的坐标。实际奖励仍在 wave_completed 前一次结清。
		wave_cleared.emit(drops)
	if _spawner != null:
		_spawner.clear_wave()
	_collect_remaining_drops(drops)
	wave_completed.emit(_current_wave)


func _collect_remaining_drops(drops := get_tree().get_nodes_in_group("drops")) -> void:
	for drop in drops:
		if drop != null and drop.has_method("force_collect"):
			drop.force_collect()


# 每一组按 enemy_types 的份额出怪，快速型与重甲型分阶段登场。
func get_wave_config(wave_number: int) -> WaveData:
	var data: WaveData = WaveData.new()
	data.wave_number = wave_number
	data.enemy_types = ["basic"] as Array[String]

	if WaveData.has_boss(wave_number):
		data.is_boss_wave = true
		data.boss_id = "boss"
		data.enemy_types = ["basic", "basic", "fast", "basic", "tank"] as Array[String]
		data.duration = 90.0
		data.spawn_rate_start = 0.8
		data.spawn_rate_end = 2.2
		data.max_enemies_alive = 24
	elif wave_number > MAX_WAVE:
		# 每次打完首领先给一个短波。逐步恢复到第 19 波的刷怪上限，手机负载不随层数增长。
		var stage := (wave_number - MAX_WAVE) % WaveData.BOSS_INTERVAL
		data.duration = 40.0 + stage * 5.0
		data.spawn_rate_start = 2.90 + stage * 0.12
		data.spawn_rate_end = data.spawn_rate_start + 1.3
		data.max_enemies_alive = 47 + stage * 4
		data.surge_strength = 0.50 + stage * 0.10
		data.enemy_types = ["basic", "fast", "basic", "tank", "basic", "basic"] as Array[String]
		if stage == 2 or stage == 4:
			data.enemy_types[5] = "tank"
		elif stage == 3:
			data.enemy_types[5] = "fast"
		if stage >= 3:
			data.elite_id = "elite_ram" if stage == 3 else "elite_oracle"
			data.has_elite = true
	elif wave_number <= 5:
		if wave_number >= 3:
			data.enemy_types = ["basic", "basic", "fast", "basic", "basic"] as Array[String]
		if wave_number == 5:
			data.enemy_types.append("tank")
		data.duration = 20.0 + wave_number * 4.0
		data.spawn_rate_start = 0.6 + 0.12 * wave_number
		data.spawn_rate_end = data.spawn_rate_start + 0.8
		data.max_enemies_alive = 15 + wave_number * 3
	else:
		data.duration = minf(60.0, 32.0 + wave_number * 2.0)
		data.spawn_rate_start = 1.3 + (wave_number - 6) * 0.16
		data.spawn_rate_end = data.spawn_rate_start + 1.3
		data.max_enemies_alive = 25 + wave_number * 2
		data.elite_id = ELITE_WAVES.get(wave_number, "")
		data.has_elite = not data.elite_id.is_empty()
		# 第九波从零散追赶转为三轮围攻。总数与掉落预算不变，波峰后给捡东西的空档。
		if wave_number >= 9:
			data.surge_strength = minf(0.90, 0.40 + (wave_number - 9) * 0.05)
		# 常规混编间隔穿插快攻和重甲波，保留短暂的缓冲。
		data.enemy_types = ["basic", "fast", "basic", "tank", "basic", "basic"] as Array[String]
		if wave_number % 3 == 0:
			data.enemy_types = ["basic", "tank", "basic", "fast", "basic", "tank"] as Array[String]
		elif wave_number % 3 == 1 or wave_number >= 16:
			data.enemy_types[5] = "fast"

	# 第 4 波每 12 只中有 1 名辣椒鸽，第 5 波和首领波每 10 只 1 名，其余每 8 只 1 名。
	if wave_number == 4 or data.is_boss_wave:
		data.enemy_types.append_array(["basic", "ranged", "basic", "fast", "basic"])
		if wave_number == 4:
			data.enemy_types.append_array(["basic", "basic"])
	elif wave_number == 5:
		data.enemy_types.append_array(["basic", "ranged", "basic", "basic"])
	elif wave_number >= 6:
		data.enemy_types.append_array(["basic", "ranged"])

	data.total_enemies = ceili(data.duration * (data.spawn_rate_start + data.spawn_rate_end) * 0.5)
	if data.is_boss_wave:
		data.total_enemies += 1
	return data

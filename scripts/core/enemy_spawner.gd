class_name EnemySpawner
extends Node2D

# 敌人生成器。
# - 在玩家周围 [SPAWN_RADIUS_MIN, SPAWN_RADIUS_MAX] 环形随机生成
# - 生成速率从 spawn_rate_start 线性插值到 spawn_rate_end
# - 受 max_enemies_alive(同时存活上限) 与 total_enemies(总数上限) 双重限制
# - 通过 register_enemy_data() 注册 id->EnemyData 查表
# - 自身只负责生成，波次时长由 WaveManager 管理


signal enemy_spawned(enemy: EnemyBase)
signal all_enemies_dead()


# 竞技场为固定矩形 1200x640，中心 (0,0)。敷人在边框外随机生成，
# 生成点到边框的距离在 [SPAWN_MARGIN_MIN, SPAWN_MARGIN_MAX] 之间。
const ARENA_HALF_WIDTH: float = 600.0
const ARENA_HALF_HEIGHT: float = 320.0
const SPAWN_MARGIN_MIN: float = 50.0
const SPAWN_MARGIN_MAX: float = 100.0


@export var enemy_scene: PackedScene = null
# 生成的敌人将作为该节点的子节点；留空则挂到本节点下。
@export var enemies_container_path: NodePath = NodePath()


var target_player: Node2D = null


var _wave_data: WaveData = null
var _danger_level: GameEnums.DangerLevel = GameEnums.DangerLevel.D0
var _wave_number: int = 1
var _enemy_data_lookup: Dictionary = {}  # String -> EnemyData

var _is_spawning: bool = false
var _spawn_finished: bool = false  # 已达到 total_enemies 或外部 stop_spawning
var _wave_elapsed: float = 0.0
var _spawn_accum: float = 0.0
var _spawned_count: int = 0
var _alive_count: int = 0


func _ready() -> void:
	set_process(false)


func register_enemy_data(data: EnemyData) -> void:
	if data == null or data.id.is_empty():
		return
	_enemy_data_lookup[data.id] = data


func set_target_player(player: Node2D) -> void:
	target_player = player


func start_wave(wave_data: WaveData, danger_level: GameEnums.DangerLevel, wave_number: int = 1) -> void:
	_wave_data = wave_data
	_danger_level = danger_level
	_wave_number = wave_number
	_wave_elapsed = 0.0
	_spawn_accum = 0.0
	_spawned_count = 0
	_alive_count = 0
	_spawn_finished = false
	_is_spawning = true
	set_process(true)
	print(
		"[SPAWN] start_wave w=", wave_data.wave_number,
		" total=", wave_data.total_enemies,
		" max_alive=", wave_data.max_enemies_alive,
		" rate_start=", wave_data.spawn_rate_start,
		" enemy_scene=", enemy_scene,
		" lookup_size=", _enemy_data_lookup.size()
	)


func stop_spawning() -> void:
	_is_spawning = false
	_spawn_finished = true


func get_alive_count() -> int:
	return _alive_count


func get_spawned_count() -> int:
	return _spawned_count


func _process(delta: float) -> void:
	if _wave_data == null:
		return

	if _is_spawning:
		_wave_elapsed += delta

		var duration: float = max(_wave_data.duration, 0.0001)
		var t: float = clampf(_wave_elapsed / duration, 0.0, 1.0)
		var rate: float = lerpf(
			_wave_data.spawn_rate_start, _wave_data.spawn_rate_end, t
		)
		rate = max(rate, 0.0001)
		var interval: float = 1.0 / rate

		_spawn_accum += delta
		while _spawn_accum >= interval and _can_spawn_more():
			_spawn_accum -= interval
			_spawn_one()

		if _spawned_count >= _wave_data.total_enemies:
			_is_spawning = false
			_spawn_finished = true

	if _spawn_finished and _alive_count <= 0:
		set_process(false)
		all_enemies_dead.emit()


func _can_spawn_more() -> bool:
	if _wave_data == null:
		return false
	if _spawned_count >= _wave_data.total_enemies:
		return false
	if _alive_count >= _wave_data.max_enemies_alive:
		return false
	return true


func _spawn_one() -> void:
	if enemy_scene == null:
		push_warning("EnemySpawner: enemy_scene 未配置")
		return

	var enemy: EnemyBase = enemy_scene.instantiate() as EnemyBase
	if enemy == null:
		push_warning("EnemySpawner: enemy_scene 根节点不是 EnemyBase")
		return

	var container: Node = self
	if enemies_container_path != NodePath() and has_node(enemies_container_path):
		container = get_node(enemies_container_path)
	container.add_child(enemy)

	var data: EnemyData = _select_enemy_data()
	if data != null:
		enemy.setup(data, _danger_level, _wave_number)

	var pos: Vector2 = _random_spawn_position()
	enemy.global_position = pos
	print("[SPAWN] Spawning enemy at: ", pos, " (#", _spawned_count + 1, "/", _wave_data.total_enemies, ")")

	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)

	_spawned_count += 1
	_alive_count += 1
	enemy_spawned.emit(enemy)


func _select_enemy_data() -> EnemyData:
	if _wave_data == null or _wave_data.enemy_types.is_empty():
		# 注册表非空时回退到第一个
		if not _enemy_data_lookup.is_empty():
			return _enemy_data_lookup.values()[0]
		return null
	var ids: Array = _wave_data.enemy_types
	var id: String = ids[randi() % ids.size()]
	return _enemy_data_lookup.get(id, null)


# 在竞技场矩形边框外随机选一边，距离边框 50~100 像素生成。
# 不再依赖玩家位置（玩家被限制在竞技场内，镜头也固定），
# 从而保证生成点始终落在可视区域外。
func _random_spawn_position() -> Vector2:
	var side: int = randi() % 4
	var margin: float = randf_range(SPAWN_MARGIN_MIN, SPAWN_MARGIN_MAX)
	match side:
		0:  # 上边
			return Vector2(
				randf_range(-ARENA_HALF_WIDTH, ARENA_HALF_WIDTH),
				-ARENA_HALF_HEIGHT - margin
			)
		1:  # 下边
			return Vector2(
				randf_range(-ARENA_HALF_WIDTH, ARENA_HALF_WIDTH),
				ARENA_HALF_HEIGHT + margin
			)
		2:  # 左边
			return Vector2(
				-ARENA_HALF_WIDTH - margin,
				randf_range(-ARENA_HALF_HEIGHT, ARENA_HALF_HEIGHT)
			)
		3:  # 右边
			return Vector2(
				ARENA_HALF_WIDTH + margin,
				randf_range(-ARENA_HALF_HEIGHT, ARENA_HALF_HEIGHT)
			)
	return Vector2.ZERO


func _on_enemy_died(_enemy: EnemyBase, _pos: Vector2) -> void:
	_alive_count = max(0, _alive_count - 1)
	if _spawn_finished and _alive_count <= 0:
		set_process(false)
		all_enemies_dead.emit()

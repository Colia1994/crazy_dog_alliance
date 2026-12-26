class_name EnemySpawner
extends Node2D

signal enemy_spawned(enemy: EnemyBase)
signal all_enemies_dead()
signal boss_killed()

const ELITE_SCRIPT := preload("res://scripts/core/elite_enemy.gd")
const CROW_SCRIPT := preload("res://scripts/core/rooftop_crow.gd")
const BARREL_SCRIPT := preload("res://scripts/core/rolling_raccoon.gd")
const PEPPER_SCRIPT := preload("res://scripts/core/pepper_pair.gd")
const Watch := preload("res://scripts/core/roof_watch.gd")
const ARENA_HALF_WIDTH := ArenaBorder.ARENA_HALF_WIDTH
const ARENA_HALF_HEIGHT := ArenaBorder.ARENA_HALF_HEIGHT
const SPAWN_MARGIN_MIN: float = 50.0
const SPAWN_MARGIN_MAX: float = 100.0

@export var enemy_scene: PackedScene = null
@export var enemies_container_path: NodePath = NodePath()

var target_player: Node2D = null
var field := ArenaBorder.FIELD
var camera: Camera2D
var boss_defeated: bool = false

var _wave_data: WaveData
var _danger_level: GameEnums.DangerLevel = GameEnums.DangerLevel.D0
var _wave_number: int = 1
var _enemy_data_lookup: Dictionary = {}
var _living: Dictionary[EnemyBase, bool] = {}
var _is_spawning: bool = false
var _wave_elapsed: float = 0.0
var _spawn_accum: float = 0.0
var _spawned_count: int = 0
var _casters_spawned := 0
var _mice_spawned := 0
var _crows_spawned := 0
var _barrels_spawned := 0
var watch: int = Watch.Trick.NONE

var _run_seed: int = randi()
var _formation_rng := RandomNumberGenerator.new()
var _position_rng := RandomNumberGenerator.new()
var _loot_rng := RandomNumberGenerator.new()
var _formation: Array[String] = []
var _sides: Array[int] = []


func _ready() -> void:
	# 投射物、玩家、怪群和空投先完成本步。先收本步击杀，再补怪，最后由 WaveManager 判超时。
	process_physics_priority = 2
	set_physics_process(false)
	_register_default("basic", "偷粮鼠", EnemyData.EnemyType.BASIC, 8, 60, 1, 1, 2, 1)
	_register_default("fast", "飞贼鸦", EnemyData.EnemyType.FAST, 5, 125, 1, 1, 2, 1)
	_register_default("ranged", "辣椒鸽", EnemyData.EnemyType.RANGED, 12, 80, 1, 2, 3, 1)
	_register_default("tank", "桶甲浣熊", EnemyData.EnemyType.TANK, 24, 48, 2, 3, 5, 2)
	_register_default("elite_ram", "雷角铁卫", EnemyData.EnemyType.ELITE, 510, 88, 1, 22, 22, 6)
	_register_default("elite_oracle", "霜火祭司", EnemyData.EnemyType.ELITE, 420, 78, 1, 22, 22, 6)
	# 延长二阶段的交战时间，保持单击伤害和预警时长。
	_register_default("boss", "赤角魔王", EnemyData.EnemyType.BOSS, 10500, 77, 2, 0, 0, 0)


func _register_default(id: String, title: String, type: EnemyData.EnemyType, hp: int,
		speed: float, contact: int, loot_min: int, loot_max: int, xp: int) -> void:
	if _enemy_data_lookup.has(id):
		return
	var data := EnemyData.new()
	data.id = id
	data.display_name = title
	data.enemy_type = type
	data.base_hp = hp
	data.base_speed = speed
	data.contact_damage = contact
	data.material_drop_min = loot_min
	data.material_drop_max = loot_max
	data.xp_value = xp
	register_enemy_data(data)


func register_enemy_data(data: EnemyData) -> void:
	if data != null and not data.id.is_empty():
		_enemy_data_lookup[data.id] = data


func set_target_player(player: Node2D) -> void:
	target_player = player


func set_run_seed(value: int) -> void:
	_run_seed = value


func start_wave(wave_data: WaveData, danger_level: GameEnums.DangerLevel, wave_number: int = 1) -> void:
	clear_wave()
	_wave_data = wave_data
	_danger_level = danger_level
	_wave_number = wave_number
	_wave_elapsed = 0.0
	_spawn_accum = 0.0
	_spawned_count = 0
	_casters_spawned = 0
	_mice_spawned = 0
	_crows_spawned = 0
	_barrels_spawned = 0
	watch = Watch.Trick.NONE if wave_data.has_elite or wave_data.is_boss_wave else Watch.pick(_run_seed, wave_number)
	boss_defeated = false
	# 波次与随机流独立。打得慢、少杀敌或重抽商店都不会改变下一波阵容。
	_formation_rng.seed = hash([_run_seed, wave_number, "formation"])
	_position_rng.seed = hash([_run_seed, wave_number, "position"])
	_loot_rng.seed = hash([_run_seed, wave_number, "loot"])
	_formation.clear()
	_sides.clear()
	_is_spawning = true
	set_physics_process(true)
	if wave_data.is_boss_wave:
		_spawn_one()


func stop_spawning() -> void:
	_is_spawning = false


# 超时撤场不产生掉落或击杀。先从索敌组移除，避免同帧开下一波仍能选中。
func clear_wave() -> void:
	stop_spawning()
	set_physics_process(false)
	for enemy in _living:
		if is_instance_valid(enemy):
			enemy.retire()
	_living.clear()


func get_alive_count() -> int:
	return _living.size()


func get_spawned_count() -> int:
	return _spawned_count


func _physics_process(delta: float) -> void:
	# _finish_death 也在延迟队列。留在同一物理步，等掉落、击杀信号先结清。
	_advance.call_deferred(delta, _wave_data)


func _advance(delta: float, wave: WaveData = _wave_data) -> void:
	if wave != _wave_data or not is_physics_processing() or not can_process():
		return
	if boss_defeated:
		set_physics_process(false)
		boss_killed.emit()
		return
	if _is_spawning:
		_wave_elapsed += delta
		var t := clampf(_wave_elapsed / _wave_data.duration, 0.0, 1.0)
		_spawn_accum += delta * _wave_data.spawn_rate_at(t)
		while _spawn_accum >= 1.0 and _can_spawn_more():
			_spawn_accum -= 1.0
			_spawn_one()
		# 不积攒满场期间的刷怪额度，避免清场后扎堆刷新。
		_spawn_accum = minf(1.0, _spawn_accum)
		if _spawned_count >= _wave_data.total_enemies:
			stop_spawning()

	if not _is_spawning and _living.is_empty():
		set_physics_process(false)
		all_enemies_dead.emit()


func _can_spawn_more() -> bool:
	return _spawned_count < _wave_data.total_enemies and _living.size() < _wave_data.max_enemies_alive


func _spawn_one() -> void:
	if enemy_scene == null:
		push_warning("EnemySpawner 未配置敌人场景")
		return
	var enemy := enemy_scene.instantiate() as EnemyBase
	if enemy == null:
		push_warning("EnemySpawner 需要 EnemyBase 根节点")
		return
	var data := _select_enemy_data()
	# 每场只改一类敌人。先出普通个体，再穿插变招，不挤掉其他出怪名额。
	var return_lane := false
	if data.enemy_type == EnemyData.EnemyType.ELITE:
		enemy.set_script(ELITE_SCRIPT)
	elif watch == Watch.Trick.BARREL and data.enemy_type == EnemyData.EnemyType.TANK:
		_barrels_spawned += 1
		if _barrels_spawned % 3 == 2:
			enemy.set_script(BARREL_SCRIPT)
	elif watch == Watch.Trick.PEPPERS and data.enemy_type == EnemyData.EnemyType.RANGED:
		if _casters_spawned % 3 == 1:
			enemy.set_script(PEPPER_SCRIPT)
	elif data.enemy_type == EnemyData.EnemyType.FAST and _wave_number >= 9 and not _wave_data.is_boss_wave:
		# 每三只一只俯冲，两只照常截击，留出辣椒鸽与精英的预警时间。
		if _crows_spawned % 3 == 0:
			enemy.set_script(CROW_SCRIPT)
			return_lane = watch == Watch.Trick.RETURN and _crows_spawned > 0
		_crows_spawned += 1
	var container: Node = get_node_or_null(enemies_container_path) if not enemies_container_path.is_empty() else self
	if container == null:
		container = self
	# 进树时物理服务器就登记实体和受击区。先摆到出生点，避免在地图中央短暂推开旧怪。
	var spawn_point := _random_spawn_position()
	enemy.position = (container as Node2D).to_local(spawn_point) if container is Node2D else spawn_point
	container.add_child(enemy)
	enemy.target = target_player
	enemy.field = field
	enemy.camera = camera
	enemy.setup(data, _danger_level, _wave_number, _loot_rng)
	if return_lane:
		(enemy as CROW_SCRIPT).returns_once = true
	if data.enemy_type == EnemyData.EnemyType.BASIC and _wave_number >= 9 and not _wave_data.is_boss_wave:
		_mice_spawned += 1
		enemy.cut_off = _mice_spawned % 2 == 0
	elif data.enemy_type == EnemyData.EnemyType.RANGED:
		_casters_spawned += 1
		# 分组使用预判落点，避免一整波都封锁玩家前路。
		var interval := 2 if _wave_number >= 15 else maxi(3, 12 - _wave_number)
		enemy.lead_strike = _wave_number >= 6 and _casters_spawned % interval == 0
	enemy.died.connect(_on_enemy_died)
	_spawned_count += 1
	_living[enemy] = true
	enemy_spawned.emit(enemy)


func _select_enemy_data() -> EnemyData:
	if _wave_data.is_boss_wave and _spawned_count == 0:
		return _enemy_data_lookup[_wave_data.boss_id]
	if _wave_data.enemy_types.is_empty():
		return _enemy_data_lookup["basic"]
	# 随机旋转每一组的出场顺序，保证配额，组内快怪和坦克之间留有普通怪。
	if _formation.is_empty():
		var ids := _wave_data.enemy_types
		var first := _formation_rng.randi_range(0, ids.size() - 1)
		for i in ids.size():
			_formation.append(ids[(first + i) % ids.size()])
		# 精英接替第二组的一只飞贼鸦，不挤占辣椒鸽名额或改变后续出场顺序。
		if _wave_data.has_elite and _spawned_count == ids.size():
			var slot := _formation.find("fast")
			_formation[maxi(slot, 0)] = _wave_data.elite_id
	return _enemy_data_lookup.get(_formation.pop_back(), _enemy_data_lookup["basic"])


func _random_spawn_position() -> Vector2:
	# 四边无放回，每四次恰好各来一只，同侧连刷最多两次。
	if _sides.is_empty():
		_sides = [0, 1, 2, 3] as Array[int]
	var side := _sides.pop_at(_position_rng.randi_range(0, _sides.size() - 1)) as int
	var margin := _position_rng.randf_range(SPAWN_MARGIN_MIN, SPAWN_MARGIN_MAX)
	var sign_side: float = -1.0 if side % 2 == 0 else 1.0
	# 大天台沿镜头外缘进场。贴着围栏时从围栏外进入，不能直接刷在狗狗身上。
	var area := field
	if camera and field != ArenaBorder.FIELD:
		area = field.intersection(camera.play_area())
	var center := area.get_center()
	var half := area.size * 0.5
	var along := _position_rng.randf_range(-1.0, 1.0)
	var spot := center + (Vector2(along * half.x, sign_side * (half.y + margin)) if side < 2
		else Vector2(sign_side * (half.x + margin), along * half.y))
	if is_instance_valid(target_player) and spot.distance_squared_to(target_player.global_position) < 230.0 ** 2:
		var axis := Vector2.AXIS_X if side < 2 else Vector2.AXIS_Y
		spot[axis] = center[axis] + half[axis] * (0.78 if target_player.global_position[axis] <= center[axis] else -0.78)
	return spot


func _on_enemy_died(enemy: EnemyBase, _position: Vector2) -> void:
	if _living.erase(enemy) and enemy.enemy_data.enemy_type == EnemyData.EnemyType.BOSS:
		boss_defeated = true

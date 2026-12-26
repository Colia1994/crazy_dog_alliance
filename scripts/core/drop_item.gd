class_name DropItem
extends Area2D

# 掉落物(材料 / 经验 / 红心果 / 金骨饼干)。
# - 出生时做小幅抛物线弹射
# - 玩家进入拾取范围后被磁吸
# - 碰到玩家身体或被磁吸到极近距离即视为拾取
# - 波次结束时由 WaveManager 回收材料、经验和小宝箱，未捡的红心果和饼干消失


enum DropType { MATERIAL, XP, TREAT, BISCUIT, CHEST }


signal collected(type: int, value: int)


const SnackTreeArt := preload("res://scripts/utils/snack_tree_art.gd")
# 掉落图标在圆角内侧着地。吸向玩家时可越过留白到达边线。
const LANDING_MARGIN := Vector2(16, 16)
const LANDING_LIMIT := ArenaBorder.FIELD.end - LANDING_MARGIN
const ATTRACT_SPEED: float = 600.0
const COLLECT_DISTANCE: float = 8.0
const BOUNCE_DURATION: float = 0.35
const BOUNCE_DAMPING: float = 200.0
const DEFAULT_PICKUP_RADIUS: float = 60.0


@export var pickup_shape: CircleShape2D
@export var initial_type: int = DropType.MATERIAL
@export var initial_value: int = 1
@export var auto_setup_on_ready: bool = false


var field := ArenaBorder.FIELD
var drop_type: int = DropType.MATERIAL
var value: int = 1
var bonus_xp: int = 0
var bounce_rng: RandomNumberGenerator


var _bounce_velocity: Vector2 = Vector2.ZERO
var _bounce_time: float = 0.0
var _attracted: bool = false
var _collected: bool = false
var _player: Node2D
var _resting: RestingDrops
var _cell: Vector2i


func setup(type: int, val: int) -> void:
	drop_type = type
	value = val
	_apply_visual_for_type()
	_start_bounce()


func _ready() -> void:
	# 在原点直接登记共享的拾取圆，省去每件掉落的碰撞子节点。
	if pickup_shape != null and get_shape_owners().is_empty():
		shape_owner_add_shape(create_shape_owner(self), pickup_shape)
	z_index = -1
	add_to_group("drops")
	# 掉落只主动检测玩家，不作为怪物攻击区或其他掉落物的检测对象。
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if auto_setup_on_ready:
		setup(initial_type, initial_value)
	else:
		_apply_visual_for_type()
		_start_bounce()


func _exit_tree() -> void:
	_leave_grid()


func _apply_visual_for_type() -> void:
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	var tex: Texture2D
	var size := 18.0
	if drop_type == DropType.CHEST:
		tex = SnackTreeArt.chest()
		size = 40.0
		z_index = 0
	elif drop_type == DropType.TREAT:
		tex = SnackTreeArt.treat()
		size = 24.0
	elif drop_type == DropType.BISCUIT:
		tex = SnackTreeArt.biscuit()
		size = 32.0
	else:
		tex = SpriteGenerator.battle["drop_xp" if drop_type == DropType.XP else "drop_material"]
	if tex != null:
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.scale = Vector2.ONE * (size / tex.get_width())
		spr.modulate = Color.WHITE
	else:
		# Fallback to the legacy modulate-only behaviour if generator is
		# somehow unavailable (e.g. running this script in isolation).
		if drop_type == DropType.XP:
			spr.modulate = Color(0.4, 0.85, 1.0, 1.0)
		else:
			spr.modulate = Color(1.0, 0.85, 0.3, 1.0)


func _start_bounce() -> void:
	_leave_grid()
	var limit := field.end - LANDING_MARGIN
	global_position = global_position.clamp(-limit, limit)
	var rng := bounce_rng if bounce_rng != null else GameManager.loot_motion
	var angle: float = rng.randf() * TAU
	var strength: float = rng.randf_range(60.0, 120.0)
	_bounce_velocity = Vector2(cos(angle), sin(angle)) * strength
	_bounce_time = 0.0


func _physics_process(delta: float) -> void:
	if _collected:
		return

	var player: Node2D = _find_player()

	# 出生弹射动画。
	if _bounce_time < BOUNCE_DURATION:
		_bounce_time += delta
		var limit := field.end if _attracted else field.end - LANDING_MARGIN
		var next := global_position + _bounce_velocity * delta
		global_position = next.clamp(-limit, limit)
		# 分别反射越界的分量，贴边时保留沿边的速度，撞角时两轴一起反弹。
		if absf(next.x) > limit.x:
			_bounce_velocity.x = -_bounce_velocity.x
		if absf(next.y) > limit.y:
			_bounce_velocity.y = -_bounce_velocity.y
		_bounce_velocity = _bounce_velocity.move_toward(
			Vector2.ZERO, BOUNCE_DAMPING * delta
		)

	# 磁吸/拾取逻辑。
	if player == null:
		return

	var to_player: Vector2 = player.global_position - global_position
	var distance_sq := to_player.length_squared()
	if distance_sq <= COLLECT_DISTANCE * COLLECT_DISTANCE:
		_finalize_collect(player)
		return

	if not _attracted:
		var radius := _get_pickup_radius(player)
		if distance_sq > radius * radius:
			if _bounce_time >= BOUNCE_DURATION and _resting == null:
				_enter_grid(player, radius)
			return
		_attracted = true
		_leave_grid()
	_move_toward(player.global_position, ATTRACT_SPEED, delta)


func _enter_grid(player: Node2D, radius: float) -> void:
	_resting = player.get_node_or_null(^"RestingDrops") as RestingDrops
	if _resting == null:
		_resting = RestingDrops.new()
		_resting.name = "RestingDrops"
		player.add_child(_resting)
	_resting.park(self, radius)


func _leave_grid() -> void:
	if _resting != null:
		_resting.remove(self)
		_resting = null
		set_physics_process(true)


func force_collect() -> void:
	if _collected:
		return
	if drop_type == DropType.TREAT or drop_type == DropType.BISCUIT:
		_collected = true
		queue_free()
		return
	_finalize_collect(_find_player())


func _move_toward(target_pos: Vector2, speed: float, delta: float) -> void:
	var diff: Vector2 = target_pos - global_position
	var step: float = speed * delta
	if diff.length() <= step:
		global_position = target_pos
	else:
		global_position += diff.normalized() * step


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body != null and body.is_in_group("player"):
		_finalize_collect(body)


func _finalize_collect(player: Node) -> void:
	if _collected:
		return
	_collected = true
	collected.emit(drop_type, value)

	if player != null:
		if drop_type == DropType.MATERIAL:
			if player.has_method("add_materials"):
				player.add_materials(value)
			elif Engine.has_singleton("GameManager") or _has_global_gm():
				GameManager.current_materials += value
		elif drop_type == DropType.XP:
			if player.has_method("add_xp"):
				player.add_xp(value)
			elif _has_global_gm():
				GameManager.current_xp += value
		elif drop_type == DropType.TREAT and player is PlayerController:
			player.heal(minf(value, player.max_hp - player.current_hp))
		elif drop_type == DropType.BISCUIT and player is PlayerController:
			player.add_materials(value)
			player.add_xp(bonus_xp)
	else:
		# 没有玩家，仍写回全局以避免资源丢失。
		if _has_global_gm():
			if drop_type == DropType.MATERIAL:
				GameManager.current_materials += value
			elif drop_type == DropType.XP:
				GameManager.current_xp += value

	queue_free()


func _has_global_gm() -> bool:
	# GameManager 在 project.godot 中以 autoload 注册。
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	return tree.root.has_node("GameManager")


func _find_player() -> Node2D:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player


static func _get_pickup_radius(player: Node) -> float:
	if player == null:
		return DEFAULT_PICKUP_RADIUS
	if player is PlayerController:
		return player.get_pickup_radius()
	if player.has_method("get_pickup_radius"):
		return float(player.call("get_pickup_radius"))
	if "pickup_radius" in player:
		return float(player.get("pickup_radius"))
	return DEFAULT_PICKUP_RADIUS


# 落地后仅玩家拾取圈穿过的格子需要逐帧检查。physics_frame 早于所有
# 物理回调，睡眠和唤醒不受画面刷新率影响，同一物理步内按场景顺序结算。
class RestingDrops extends Node:
	const CELL_SIZE := 64.0
	var cells: Dictionary[Vector2i, Dictionary] = {}
	var active: Rect2i
	@onready var player := get_parent() as Node2D


	func _enter_tree() -> void:
		get_tree().physics_frame.connect(_refresh)


	func _exit_tree() -> void:
		get_tree().physics_frame.disconnect(_refresh)
		for bucket: Dictionary in cells.values():
			for drop: DropItem in bucket:
				drop._resting = null
				drop.set_physics_process(true)
		cells.clear()


	func park(drop: DropItem, radius: float) -> void:
		if cells.is_empty():
			active = _coverage(radius)
		var key := Vector2i((drop.global_position / CELL_SIZE).floor())
		var bucket: Dictionary = cells.get_or_add(key, {})
		bucket[drop] = true
		drop._cell = key
		drop.set_physics_process(active.has_point(key))


	func remove(drop: DropItem) -> void:
		var bucket: Dictionary = cells[drop._cell]
		bucket.erase(drop)
		if bucket.is_empty():
			cells.erase(drop._cell)


	func _coverage(radius: float) -> Rect2i:
		var reach := maxf(absf(radius), COLLECT_DISTANCE)
		# 步首预先唤醒这一步能碰到的格子。角色移动后再按原半径测距，急转、波末均不晚一拍。
		if player is PlayerController and player.is_physics_processing() and player.attribute_system:
			reach += absf(player.attribute_system.get_move_speed()) * player.get_physics_process_delta_time()
		var extent := Vector2.ONE * reach
		var first := Vector2i(((player.global_position - extent) / CELL_SIZE).floor())
		var last := Vector2i(((player.global_position + extent) / CELL_SIZE).floor())
		return Rect2i(first, last - first + Vector2i.ONE)


	func _refresh() -> void:
		if cells.is_empty() or not can_process():
			return
		var bounds := _coverage(DropItem._get_pickup_radius(player))
		if bounds == active:
			return
		# 移动只影响进出拾取圈的格子。掉落稀少或扩大拾取圈时，直接检查有物品的格子更省。
		if active.get_area() + bounds.get_area() < cells.size():
			_switch_cells(active, bounds, false)
			_switch_cells(bounds, active, true)
		else:
			for key: Vector2i in cells:
				var nearby := bounds.has_point(key)
				if active.has_point(key) != nearby:
					for drop: DropItem in cells[key]:
						drop.set_physics_process(nearby)
		active = bounds


	func _switch_cells(region: Rect2i, keep: Rect2i, wake: bool) -> void:
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var key := Vector2i(x, y)
				if not keep.has_point(key) and cells.has(key):
					for drop: DropItem in cells[key]:
						drop.set_physics_process(wake)

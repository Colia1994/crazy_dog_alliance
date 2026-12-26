extends Camera2D

# 镜头只动世界层。冲击后立刻回正，冷却期间不叠加，狗狗受伤可以打断。
const PULSE := 0.105
const REST := 0.42
const HUD_HEIGHT := 78.0
var field := ArenaBorder.FIELD
var _target: Node2D
var _visible_size := Vector2.ZERO
var _travel := Vector2.ZERO
var _home := Vector2.ZERO
var _kick := Vector2.ZERO
var _elapsed := REST


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func follow(player: Node2D, bounds: Rect2) -> void:
	_target = player
	field = bounds
	_fit()


# 只取 HUD 下方稳定的可玩区域，不让冲击抖动影响刷怪和技能判定。
func play_area() -> Rect2:
	return Rect2(global_position - _visible_size * 0.5, _visible_size)


func _fit() -> void:
	var screen := get_viewport_rect().size
	# 保留上下侧的角色半径和顶部计量栏，不缩放物理坐标。
	zoom = Vector2.ONE * minf((screen.y - HUD_HEIGHT) / 712.0, screen.x / 1312.0)
	_home = Vector2(0, -HUD_HEIGHT * 0.5 / zoom.y)
	_visible_size = (screen - Vector2(0, HUD_HEIGHT)) / zoom
	_travel = Vector2.ZERO if field == ArenaBorder.FIELD else (
			(field.grow(ArenaBorder.VIEW_MARGIN).size - _visible_size) * 0.5).max(Vector2.ZERO)
	set_physics_process(_travel != Vector2.ZERO and is_instance_valid(_target))
	global_position = _target.global_position.clamp(-_travel, _travel) if is_instance_valid(_target) else Vector2.ZERO
	_reset()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target):
		set_physics_process(false)
		return
	# 跟随与击打偏移分别处理。限制最大滞后，切换位置时也不会让角色跑出屏幕。
	var goal := _target.global_position.clamp(-_travel, _travel)
	var trail := (global_position - goal).limit_length(36) * exp(-12.0 * delta)
	global_position = goal + trail


func punch(axis: Vector2, strength: float, priority := false) -> void:
	if (_elapsed < REST and not priority) or get_tree().paused:
		return
	_elapsed = 0.0
	var direction := Vector2.DOWN if axis.is_zero_approx() else axis.normalized()
	_kick = direction * minf(strength, 3.0) / zoom.x
	offset = _home + _kick
	set_process(true)


func _process(delta: float) -> void:
	# 物理帧触发后，首个渲染帧仍显示冲击峰值，30 FPS 下也不会直接跳到回弹。
	if _elapsed == 0.0:
		# punch 已写入峰值。首帧偶发超时也应显示这一次，下一帧正常归位。
		_elapsed = minf(delta, PULSE)
		return
	if _elapsed < PULSE:
		var t := _elapsed / PULSE
		offset = _home + _kick * (1.0 - t) * (1.0 - t) * cos(TAU * t)
	if _elapsed <= PULSE and _elapsed + delta >= PULSE:
		offset = _home
	_elapsed += delta
	if _elapsed >= REST:
		_reset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_reset()


func _reset() -> void:
	offset = _home
	_elapsed = REST
	set_process(false)


# 仅在战斗暂停后取全景。锚定 HUD 下方中心，避免拉远时狗狗被顶栏挡住。
func frame_roof(blend: float, start: Vector2) -> void:
	var space := get_viewport_rect().size - Vector2(0, HUD_HEIGHT)
	var view := field.grow_individual(78, 196, 78, 78)
	var far := space / view.size
	var normal := space.y / _visible_size.y
	zoom = Vector2.ONE * lerpf(normal, minf(normal, minf(far.x, far.y)), blend)
	# 屏幕空间插值，靠在墙边也不会在缩放途中跑出取景范围。
	global_position = (start.clamp(-_travel, _travel) * normal).lerp(view.get_center() * minf(far.x, far.y), blend) / zoom
	offset = Vector2(0, -HUD_HEIGHT * 0.5 / zoom.y)
	force_update_scroll()

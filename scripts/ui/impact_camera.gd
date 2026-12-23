extends Camera2D

# 镜头只动世界层。冲击后立刻回正，冷却期间不叠加，狗狗受伤可以打断。
const PULSE := 0.105
const REST := 0.42
var _home := Vector2.ZERO
var _kick := Vector2.ZERO
var _elapsed := REST


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var screen := get_viewport_rect().size
	# 保留上下侧的角色半径和顶部计量栏，不缩放物理坐标。
	zoom = Vector2.ONE * minf((screen.y - 78.0) / 712.0, screen.x / 1312.0)
	_home = Vector2(0, -39.0 / zoom.y)
	_reset()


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
	if _elapsed < PULSE:
		var t := _elapsed / PULSE
		offset = _home + _kick * (1.0 - t) * (1.0 - t) * cos(TAU * t)
		if _elapsed + delta >= PULSE:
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

extends EnemyBase

# 小部分辣椒鸽同时瞄准现在的位置和前路。共享一次蓄力、一次命中，不多占预警名额。
const GAP := 126.0
var second: Vector2


func _tick_cast(delta: float) -> bool:
	if _is_dead or not _can_cast:
		return false
	var aiming := _cast_time > 0
	var busy := super._tick_cast(delta)
	if not aiming and _cast_time > 0:
		var origin := target.global_position.clamp(-ranged_limit, ranged_limit)
		_strike_position = origin
		var along := (target as CharacterBody2D).velocity if target is CharacterBody2D else Vector2.ZERO
		if along.length_squared() < 20 * 20:
			along = global_position.direction_to(origin).orthogonal()
		if along.is_zero_approx():
			along = Vector2.RIGHT
		second = (origin + along.normalized() * GAP).clamp(-ranged_limit, ranged_limit)
		# 贴着围栏时沿场内方向铺第二圈。两圈之间仍留一条能穿过的缝。
		if origin.distance_squared_to(second) < 110.0 * 110.0:
			second = origin.move_toward(Vector2.ZERO, GAP)
	return busy


func _pepper_move() -> StringName:
	return &"pepper_pair"


func _pepper_hits(point: Vector2) -> bool:
	return super._pepper_hits(point) or second.distance_squared_to(point) <= STRIKE_RADIUS * STRIKE_RADIUS


func _draw_strike() -> void:
	super._draw_strike()
	_draw_pepper(second - global_position)

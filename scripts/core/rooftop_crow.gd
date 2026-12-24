extends EnemyBase

# 飞贼鸦只有一次俯冲机会。借用铁卫的扫掠与预警，直线可躲，落地后短暂停顿。
const WINDUP := 0.64
const REACH := 310.0
const FLIGHT := 560.0
const RADIUS := 23.0


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	super.setup(data, danger_level, wave_number, loot_rng)
	_can_cast = true


func _tick_cast(delta: float) -> bool:
	match _phase:
		BossPhase.PURSUE:
			var point := target.global_position
			if global_position.distance_squared_to(point) > REACH * REACH or not _in_view():
				return false
			if get_tree().has_group("ranged_warning") or not field.has_point(global_position):
				return false
			if target is CharacterBody2D:
				var lead := WINDUP + global_position.distance_to(point) / FLIGHT
				point += (target as CharacterBody2D).velocity.limit_length(215.0) * lead
			# 两轴各留 15，角落到终点的对角距离仍在俯冲半径内。
			var limit := field.end - Vector2(15, 15)
			_dash_end = global_position.move_toward(point, 460.0).clamp(-limit, limit)
			if global_position.distance_squared_to(_dash_end) < 85.0 * 85.0:
				return false
			add_to_group("ranged_warning")
			_phase = BossPhase.WINDUP
			_phase_time = WINDUP
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
		BossPhase.WINDUP:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.DASH
		BossPhase.DASH:
			if _advance_dash(delta, FLIGHT, RADIUS):
				remove_from_group("ranged_warning")
				_phase = BossPhase.RECOVER
				_phase_time = 0.48
		BossPhase.RECOVER:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.PURSUE
				_can_cast = false
				knockback_velocity = Vector2.ZERO
			return true
	queue_redraw()
	return true


func _draw() -> void:
	super._draw()
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		var t := clampf(1.0 - _phase_time / WINDUP, 0.0, 1.0)
		_draw_lane(Color("ffbf52").lerp(Color("ff525c"), t), t, RADIUS)

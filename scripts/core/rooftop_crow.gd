extends EnemyBase

# 普通飞贼只俯冲一次。折返的飞贼沿原路飞回，第二程独立预警和判伤。
const WINDUP := 0.64
const RETURN_WINDUP := 0.84
const TURN_TIME := 0.22
const REACH := 310.0
const RETURN_REACH := 405.0
const FLY_PAST := 164.0
const FLIGHT := 560.0
const RADIUS := 23.0
const TURN_OFFSET := 42.0
static var _turn_arrow := PackedVector2Array([
	Vector2(9, 8), Vector2(-4, 8), Vector2(-9, 5), Vector2(-10, 0),
	Vector2(-9, -3), Vector2(-5, -6), Vector2(10, -6), Vector2(4, -12),
])

var returns_once := false
var _takeoff := Vector2.ZERO
var _returning := false


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	super.setup(data, danger_level, wave_number, loot_rng)
	_can_cast = true


func _tick_cast(delta: float) -> bool:
	if _is_dead or not _can_cast:
		return false
	if _returning and not _in_view():
		# 镜头移开后取消整段，重新入镜也不能接着偷袭。
		_land()
		queue_redraw()
		return true
	match _phase:
		BossPhase.PURSUE:
			var point := target.global_position
			var trigger := RETURN_REACH if returns_once else REACH
			if global_position.distance_squared_to(point) > trigger * trigger or not _in_view():
				return false
			if get_tree().has_group("ranged_warning") or not field.has_point(global_position):
				return false
			if target is CharacterBody2D:
				var lead := WINDUP + global_position.distance_to(point) / FLIGHT
				var motion := (target as CharacterBody2D).velocity
				point += motion.limit_length(215.0) * lead
				# 追跑动中的狗时穿过预计交点再回头。第一程就画出整条路线，
				# 近身开火仍可打断，停步时也不把落点伸到狗的身后。
				if returns_once and motion.length_squared() > 20.0 * 20.0:
					point += global_position.direction_to(point) * FLY_PAST
			# 两轴各留 15，角落到终点的对角距离仍在俯冲半径内。
			var limit := field.end - Vector2(15, 15)
			_dash_end = global_position.move_toward(point, 607.0 if returns_once else 460.0).clamp(-limit, limit)
			if global_position.distance_squared_to(_dash_end) < 85.0 * 85.0:
				return false
			if returns_once:
				_takeoff = global_position
			add_to_group("ranged_warning")
			z_index = 1 # 后入场的追兵不能遮住路线，玩家仍在上方。
			_phase = BossPhase.WINDUP
			_phase_time = WINDUP
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
		BossPhase.WINDUP:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.DASH
		BossPhase.DASH:
			if _advance_dash(delta, FLIGHT, RADIUS) and not _is_dead:
				# 两程之间不松开预警位。精英已排队时让它先出手，飞贼只俯冲一次。
				if returns_once and not _returning and _in_view() \
						and get_tree().get_node_count_in_group("ranged_warning") == 1:
					_returning = true
					_dash_end = _takeoff
					_dash_hit = false
					_phase = BossPhase.WINDUP
					_phase_time = RETURN_WINDUP
				else:
					_land()
		BossPhase.RECOVER:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.PURSUE
				_can_cast = false
				knockback_velocity = Vector2.ZERO
			return true
	queue_redraw()
	return true


func _deal_skill_damage(amount: float) -> void:
	Incoming.apply(target, amount, &"crow_return" if _returning else &"crow_dive")


func _land() -> void:
	_returning = false
	z_index = 0
	remove_from_group("ranged_warning")
	_phase = BossPhase.RECOVER
	_phase_time = 0.48


func turn_marker() -> Vector2:
	if _returning and _phase == BossPhase.WINDUP:
		return global_position + global_position.direction_to(_dash_end) * TURN_OFFSET
	return Vector2.INF


func _process(delta: float) -> void:
	super._process(delta)
	if not _returning or _phase != BossPhase.WINDUP or _hurt_left > 0 or _is_dead:
		return
	# 在翅膀最窄的一帧转身。只收拢美术节点，预警和碰撞中心留在原位。
	var turn := (RETURN_WINDUP - _phase_time) / TURN_TIME
	if turn < 1.0:
		var fold := sin(PI * turn)
		if turn < 0.5 and absf(_dash_end.x - global_position.x) > 6.0:
			_art.flip_h = _dash_end.x < global_position.x
		_art.scale *= Vector2(1.0 - 0.36 * fold, 1.0 + 0.10 * fold)
		_art.position.y += 5.5 * fold


func _draw() -> void:
	super._draw()
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		var duration := RETURN_WINDUP if _returning else WINDUP
		var t := clampf(1.0 - _phase_time / duration, 0.0, 1.0)
		var start := Color("ff8ce0") if _returning else Color("ffbf52")
		_draw_lane(start.lerp(Color("ff525c"), t), t, RADIUS)
		if _returning and _phase == BossPhase.WINDUP:
			# 用固定大小的折返箭头盖住第一枚直箭头，箭尖朝向原起点。
			var along := global_position.direction_to(_dash_end)
			draw_set_transform(along * TURN_OFFSET, along.angle())
			draw_circle(Vector2.ZERO, 20, Color("191329"), true, -1, true)
			draw_circle(Vector2.ZERO, 18, Color("7c497d"), false, 2, true)
			draw_arc(Vector2.ZERO, 18, -PI / 2, TAU * t - PI / 2, 22, Color("ff9ce7"), 3, true)
			draw_polyline(_turn_arrow, Color("fff5cb"), 4, true)
			draw_line(Vector2(10, -6), Vector2(4, 0), Color("fff5cb"), 4, true)
			draw_set_transform(Vector2.ZERO)

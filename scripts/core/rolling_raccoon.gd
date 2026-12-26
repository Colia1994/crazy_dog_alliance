extends EnemyBase

# 每只桶甲只滚一次。沿用普通浣熊的生命、受击圆、接触伤害和掉落。
const WINDUP := 1.10
const MIN_RANGE := 155.0
const REACH := 330.0
const ROLL_SPEED := 490.0
const RADIUS := 25.0
const MARGIN := 15.0

var _start := Vector2.ZERO


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	super.setup(data, danger_level, wave_number, loot_rng)
	_can_cast = true


func _tick_cast(delta: float) -> bool:
	if _is_dead or not _can_cast:
		return false
	match _phase:
		BossPhase.PURSUE:
			var aim := target.global_position
			var dist := global_position.distance_squared_to(aim)
			if dist < MIN_RANGE * MIN_RANGE or dist > REACH * REACH:
				return false
			if not is_visible_in_tree() or not _in_view() or get_tree().has_group("ranged_warning"):
				return false
			# 起点和落点都让出桶的半径。矩形内整段都能通过，墙角仍落在冲撞范围内。
			var inside := field.grow(-MARGIN)
			if not inside.has_point(global_position):
				return false
			if target is CharacterBody2D:
				aim += ((target as CharacterBody2D).velocity * 0.42).limit_length(84.0)
			_start = global_position
			_dash_end = aim.clamp(inside.position, inside.end)
			add_to_group("ranged_warning")
			_phase = BossPhase.WINDUP
			_phase_time = WINDUP
			velocity = Vector2.ZERO
			knockback_velocity = Vector2.ZERO
			z_index = 1
		BossPhase.WINDUP:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.DASH
		BossPhase.DASH:
			if _advance_dash(delta, ROLL_SPEED, RADIUS) and not _is_dead:
				_recover()
		BossPhase.RECOVER:
			_phase_time -= delta
			if _phase_time <= 0:
				_phase = BossPhase.PURSUE
				_can_cast = false
				knockback_velocity = Vector2.ZERO
				z_index = 0
	queue_redraw()
	return true


# _advance_dash 对普通冲刺另加 2 点。滚桶只结算一次原接触伤害。
func _deal_skill_damage(_amount: float) -> void:
	Incoming.apply(target, damage, &"barrel")


# 蓄力时往后坐，出发时前倾。只改美术姿势，受击压扁和闪白仍由基类接管。
func _process(delta: float) -> void:
	super._process(delta)
	if _is_dead or _hurt_left > 0.0 or _phase == BossPhase.PURSUE:
		return
	var facing := 1.0 if _art.flip_h else -1.0
	if _phase == BossPhase.WINDUP:
		var tuck := smoothstep(0.0, 1.0, 1.0 - _phase_time / WINDUP)
		_art.rotation = -0.16 * facing * tuck
		_art.position = Vector2(-2.5 * facing, 2.0) * tuck
		_art.scale = _rest_scale * Vector2(1.0 + tuck * 0.08, 1.0 - tuck * 0.10)
	elif _phase == BossPhase.DASH:
		_art.rotation = 0.22 * facing
		_art.position = Vector2.ZERO


func _draw() -> void:
	super._draw()
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		var charge := clampf(1.0 - _phase_time / WINDUP, 0.0, 1.0)
		var tint := Color("ffb542").lerp(Color("ff5062"), charge)
		_draw_lane(tint, charge, RADIUS)
		# 收紧桶箍，出发后按实际滚动路程转动亮边。脸和盔甲保持正向可辨。
		var turn := global_position.distance_to(_start) / RADIUS
		if _dash_end.x < _start.x:
			turn = -turn
		for i in 3:
			var angle := turn + i * TAU / 3.0
			draw_arc(Vector2.ZERO, 28.0 - charge * 5.0, angle, angle + 0.5 + charge,
					9, Color("fff1be"), 3, true)
	elif _phase == BossPhase.RECOVER:
		var rest := _phase_time / RECOVERY_TIME
		draw_arc(Vector2.ZERO, 23.0, PI * 0.5 - rest, PI * 0.5 + rest, 16, Color("78e4cf"), 3, true)
		var dust := (RECOVERY_TIME - _phase_time) / 0.26
		if dust < 1.0:
			for side in [-1, 1]:
				draw_circle(Vector2(side * (16 + 18 * dust), 15 - 9 * dust), 6 - 4 * dust,
						Color(Color("ffe7bf"), 0.72 * (1.0 - dust)), true, -1, true)

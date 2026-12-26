extends Node2D

# 每局至多一件。玩具和受击共享物理时钟，暂停/扫场不会留下独立动画或攻击节点。
signal charge_changed(steps: int, active: bool)

const Box := preload("res://scripts/economy/toy_box.gd")
const LEG := 0.38
const THROW := 310.0
const BALL_LIFE := 4.0
const SPLASH := 115.0
const GRAB := 54.0
const FETCH := 104.0
const DRAW_SPEED := 250.0
const LINE_REACH := 40.0
const KNOT_REACH := 82.0
const CHECK_INTERVAL := 0.05
const FADE := 0.2
# 普通敌人的击退按指数快速衰减，抵消追击后，绳子能拉开约半个身位。
const PULL := 490.0
const PUSH := 350.0
const DISC_INK := Color("72ffda")
const BALL_INK := Color("ffcc68")
const ROPE_INK := Color("d0abff")

var id: String
var icon: Texture2D
var _player: PlayerController
var _targets: Dictionary[EnemyBase, bool]
var _power: int
var _active := false
var _meter := -1
var _lit := false
var _clock := 0.0
var _cooldown := 0.0
var _fade := 0.0
var _previous: Vector2
var _anchor: Vector2
var _tip: Vector2
var _distance := 0.0
var _goal: Vector2
var _returning := false
var _healed := false
var _contacts: Array[int] = []


func equip(item: ItemData, sprite: Texture2D, dog: PlayerController, enemies: Dictionary[EnemyBase, bool]) -> void:
	id = item.id
	icon = sprite
	_player = dog
	_targets = enemies
	# 球和飞盘要能从小怪群中认出来。绳线留在脚下，避免横穿整排怪的脸。
	z_index = -1 if id == Box.ROPE else 1
	clear()


func clear() -> void:
	set_physics_process(false)
	hide()
	_active = false
	_meter = -1
	_clock = 0
	_distance = 0
	_cooldown = 0
	_fade = 0
	_healed = false
	_contacts.clear()


func begin(wave: int) -> void:
	clear()
	_power = Box.damage(id, wave)
	_previous = _player.global_position
	_tip = _previous
	_anchor = _previous
	_active = id == Box.ROPE
	_publish(1.0 if id == Box.BALL else 0.0)
	show()
	queue_redraw()
	set_physics_process(true)


func _publish(progress: float) -> void:
	var notch := clampi(floori(progress * Box.METER_STEPS), 0, Box.METER_STEPS)
	if notch != _meter or _lit != _active:
		_meter = notch
		_lit = _active
		charge_changed.emit(notch, _active)


# 只响应武器的首次有效命中。等下一帧再判断拾取，避免在伤害信号里嵌套伤害。
func on_weapon_hit(at: Vector2) -> void:
	if id != Box.BALL or _active or _cooldown > 0 or not is_physics_processing():
		return
	var field := _player.field.grow(-16)
	_anchor = at.clamp(field.position, field.end)
	_active = true
	_clock = 0
	_cooldown = Box.BALL_PERIOD
	_publish(0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	var here := _player.global_position
	_cooldown = maxf(0, _cooldown - delta)
	if _fade > 0:
		_fade = maxf(0, _fade - delta)
		queue_redraw()
	match id:
		Box.DISC: _disc(here, delta)
		Box.BALL: _ball(here, delta)
		Box.ROPE: _rope(here)
	_previous = here


func _disc(here: Vector2, delta: float) -> void:
	_distance = minf(Box.DISC_STEP, _distance + here.distance_to(_previous))
	if not _active and _distance >= Box.DISC_STEP and _cooldown <= 0:
		# 蓄满但没有目标时保留飞盘，低频检查。不会朝空场发射。
		var best := THROW * THROW
		var aim := Vector2.ZERO
		for enemy in _targets:
			var d := here.distance_squared_to(enemy.global_position)
			if d < best and enemy.current_hp > 0:
				best = d
				aim = enemy.global_position - here
				if aim.is_zero_approx():
					aim = Vector2.RIGHT
		if aim != Vector2.ZERO:
			_active = true
			_anchor = here
			_tip = here
			_goal = here + aim.normalized() * THROW
			_distance = 0
			_clock = 0
			_returning = false
			_contacts.clear()
		else:
			_cooldown = 0.1
	if _active:
		# 跨越折返点的大步拆成两段，伤害线就是飞盘本帧走过的线。
		_clock += delta
		if not _returning and _clock >= LEG:
			_sweep(_tip, _goal, 27, 3, 60)
			_tip = _goal
			_contacts.clear()
			_returning = true
		var t := minf(_clock / LEG, 2)
		var tip := _goal.lerp(here, (t - 1.0) * (t - 1.0)) if _returning else _anchor.lerp(_goal, t * (2 - t))
		_sweep(_tip, tip, 27, 3, 60)
		_tip = tip
		_active = t < 2
		queue_redraw()
	_publish(_distance / Box.DISC_STEP)


func _ball(here: Vector2, delta: float) -> void:
	if _active:
		_clock += delta
		# 主动跑向球才让它滚来接应。停在原地、擦肩远离时不会自动吃到。
		if _clock > 0.22 and _clock < BALL_LIFE:
			var to_ball := _anchor - here
			if to_ball.length_squared() < FETCH * FETCH and (here - _previous).dot(to_ball) > 0:
				_anchor = _anchor.move_toward(here, delta * DRAW_SPEED)
		if _clock >= BALL_LIFE:
			_active = false
		elif _clock >= 0.16 and here.distance_squared_to(_anchor) <= GRAB * GRAB:
			_active = false
			_fade = FADE
			var before := _player.current_hp
			_player.heal(Box.HEAL)
			_healed = _player.current_hp > before
			_contacts.clear()
			_sweep(_anchor, _anchor, SPLASH, 4, PUSH)
		queue_redraw()
	_publish(1.0 - _cooldown / Box.BALL_PERIOD)


func _rope(here: Vector2) -> void:
	if not _active and _cooldown <= 0:
		_anchor = here
		_tip = here
		_active = true
		queue_redraw()
	if _active:
		var span := here.distance_to(_anchor)
		if here != _previous:
			_tip = here
			queue_redraw()
		if span >= Box.ROPE_SPAN - 0.001:
			# 没撞到东西时拖着绳结跑。转弯、回头都能把绳子带到追兵面前。
			_anchor = here.move_toward(_anchor, Box.ROPE_SPAN)
			if _cooldown <= 0:
				_contacts.clear()
				_sweep(here, _anchor, LINE_REACH, 5, PULL)
				_sweep(_anchor, _anchor, KNOT_REACH, 5, PULL)
				if not _contacts.is_empty():
					_active = false
					_cooldown = Box.ROPE_PERIOD
					_fade = FADE
					queue_redraw()
				else:
					_cooldown = CHECK_INTERVAL
		_publish(minf(1.0, span / Box.ROPE_SPAN) if _active else 0.0)
	else:
		_publish(1.0 - _cooldown / Box.ROPE_PERIOD)


func _sweep(start: Vector2, end: Vector2, reach: float, limit: int, force: float) -> void:
	if _contacts.size() >= limit:
		return
	var line := end - start
	var center := (start + end) * 0.5
	var bounds := line.abs() * 0.5 + Vector2.ONE * reach
	for enemy in _targets:
		var at := enemy.global_position
		if absf(at.x - center.x) > bounds.x or absf(at.y - center.y) > bounds.y or enemy.current_hp <= 0:
			continue
		var near := start if line.is_zero_approx() else Geometry2D.get_closest_point_to_segment(at, start, end)
		if near.distance_squared_to(at) > reach * reach or enemy.get_instance_id() in _contacts:
			continue
		_contacts.append(enemy.get_instance_id())
		var axis := line
		if id == Box.BALL:
			axis = at - _anchor
			if axis.is_zero_approx():
				axis = at - _player.global_position
		elif id == Box.ROPE:
			axis = _anchor - at
		enemy.take_weapon_hit(_power, axis, force, false, id)
		if _contacts.size() >= limit:
			break


func _stamp(at: Vector2, angle: float, size: float) -> void:
	draw_set_transform(at, angle)
	draw_texture_rect(icon, Rect2(-size / 2, -size / 2, size, size), false)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if not _active and _fade <= 0:
		return
	var at := to_local(_anchor)
	var tip := to_local(_tip)
	var fade := _fade / FADE
	match id:
		Box.DISC:
			var axis := (_goal.direction_to(_previous) if _returning else _anchor.direction_to(_goal))
			var length := 12.0 + 34.0 * minf(1.0, absf(1.0 - _clock / LEG))
			draw_line(tip - axis * length, tip, Color(DISC_INK, 0.55), 3.0, true)
			draw_line(tip - axis * length * 0.6 + axis.orthogonal() * 6, tip, DISC_INK, 1.6, true)
			_stamp(tip, TAU * _clock * 2.4, 34)
		Box.BALL:
			if _active:
				var lift := sin(minf(1.0, _clock / 0.30) * PI) * 14.0
				draw_arc(at, 21, -PI / 2, TAU * (1 - _clock / BALL_LIFE) - PI / 2, 26, BALL_INK, 2.0, true)
				_stamp(at - Vector2(0, lift), 0.12 * sin(_clock * 8), 36)
			else:
				for i in 6:
					var a := i * TAU / 6
					draw_arc(at, SPLASH * (1 - fade * fade), a, a + 0.68, 7, Color(BALL_INK, fade), 3.5, true)
				if _healed:
					var plus := at + Vector2(0, -42 + fade * 14)
					draw_line(plus - Vector2(8,0), plus + Vector2(8,0), DISC_INK, 4)
					draw_line(plus - Vector2(0,8), plus + Vector2(0,8), DISC_INK, 4)
		Box.ROPE:
			var tension := minf(at.distance_to(tip) / Box.ROPE_SPAN, 1.0)
			var ink := ROPE_INK.lerp(Color("fff2b7"), smoothstep(0.64, 1, tension))
			if _active:
				if tension < 0.15:
					return
				draw_line(at, tip, Color("271c39"), 5.0, true)
				draw_line(at, tip, ink, 2.3, true)
				if tension >= 0.999:
					# 绳结的吸引范围随绳结走。只画四段刻度，留出怪物轮廓。
					for i in 4:
						draw_arc(at, KNOT_REACH, i * PI / 2 - 0.17, i * PI / 2 + 0.17, 5, Color(ink, 0.75), 2.3, true)
				_stamp(at, 0, 28)
			else:
				var snap := at.lerp(tip, fade)
				draw_line(at, snap, Color(ink, fade), 2.5 + 4 * fade, true)
				var side := at.direction_to(tip).orthogonal() * 7
				draw_line(snap + side, snap - side, Color(Color("fff2b7"), fade), 4, true)
				draw_circle(at, 14.0 + fade * fade * (KNOT_REACH - 14.0), Color(ink, fade), false, 2.5, true)

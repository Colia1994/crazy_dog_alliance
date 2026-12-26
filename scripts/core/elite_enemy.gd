class_name EliteEnemy
extends EnemyBase

# 铁卫预判冲锋，祭司沿跑动方向同时落下三枚印记。
enum State { PURSUE, WINDUP, RUSH, RECOVER, ECHO }

const RUSH_WINDUP := 0.8
const RUSH_SPEED := 720.0
const RUSH_RADIUS := 32.0
const RUSH_RANGE := 510.0
const SEAL_RANGE := 340.0
const SEAL_WINDUP := 1.05
const MARK_RADIUS := 56.0
const ECHO_WINDUP := 0.95
const ECHO_RADIUS := 64.0
const ELITE_HP := {10: 1.15, 12: 1.20, 14: 1.25, 16: 1.35, 18: 1.45, 19: 1.50}
const REST_TIME := 1.15

var state := State.PURSUE
var marks: Array[Vector2] = []
var echo_center := Vector2.ZERO
var _has_echo := false
var _ram := false
var _remaining := 0.45


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	super.setup(data, danger_level, wave_number, loot_rng)
	_ram = data.id == "elite_ram"
	_has_echo = not _ram and (wave_number == 16 or wave_number >= 19)
	# 无尽保留末波精英的耐久加成，后续成长由 EnemyBase 统一计算。
	var tuning_wave := mini(wave_number, WaveData.CAMPAIGN_WAVES - 1)
	if ELITE_HP.has(tuning_wave):
		max_hp = roundf(max_hp * ELITE_HP[tuning_wave])
		current_hp = max_hp
	_can_cast = true
	collision_mask = 0
	z_index = 1
	for path in ["CollisionShape2D", "HitboxArea/CollisionShape2D", "HurtboxArea/CollisionShape2D"]:
		var shape := CircleShape2D.new()
		shape.radius = 17
		get_node(path).shape = shape


func _facing_offset() -> float:
	if state == State.WINDUP or state == State.RUSH:
		return (_dash_end.x if _ram else marks[1].x) - global_position.x
	if state == State.ECHO:
		return echo_center.x - global_position.x
	return super._facing_offset()


func encounter_hint() -> String:
	match state:
		State.WINDUP, State.RUSH:
			return "侧移避开冲锋" if _ram else "转向躲开三印"
		State.ECHO:
			return "追印 · 离开圆圈"
		State.RECOVER:
			return "硬直中，贴近反击"
		_:
			return "留意冲锋方向" if _ram else "留意脚下印记"


# 只有追击时沿用普通怪的移动和接触伤害。蓄力、冲锋和反击窗口全程禁用接触判定。
func _tick_cast(delta: float) -> bool:
	_remaining -= delta
	match state:
		State.PURSUE:
			var entry := global_position.clamp(-ranged_limit, ranged_limit)
			if entry != global_position:
				global_position = global_position.move_toward(entry, speed * delta)
				return true
			var reach := RUSH_RANGE if _ram else SEAL_RANGE
			knockback_velocity = knockback_velocity.limit_length(56.0)
			if _remaining > 0 or global_position.distance_to(target.global_position) > reach or not _in_view():
				if is_in_group("ranged_warning"):
					remove_from_group("ranged_warning")
				return false
			# 让已经显示的火圈先落下，预留下一次预警，防止辣椒鸽连续抢占。
			if not is_in_group("ranged_warning"):
				add_to_group("ranged_warning")
			if get_tree().get_node_count_in_group("ranged_warning") > 1:
				return false
			_lock_attack()
		State.WINDUP:
			if _remaining <= 0:
				if _ram:
					state = State.RUSH
				else:
					for point in marks:
						if target.global_position.distance_to(point) <= MARK_RADIUS:
							_hit_target()
							break
					if _has_echo:
						# 三印落下时锁定新的落点，保留预警占位直到追印结算。
						echo_center = target.global_position
						state = State.ECHO
						_remaining = ECHO_WINDUP
					else:
						_recover()
		State.ECHO:
			if _remaining <= 0:
				if target.global_position.distance_to(echo_center) <= ECHO_RADIUS and target.has_method("take_damage"):
					Incoming.apply(target, damage + 3, &"echo")
				_recover()
		State.RUSH:
			if _advance_dash(delta, RUSH_SPEED, RUSH_RADIUS):
				_recover()
		State.RECOVER:
			if _remaining <= 0:
				state = State.PURSUE
				_remaining = 1.85
				knockback_velocity = Vector2.ZERO
	queue_redraw()
	return true


func _lock_attack() -> void:
	state = State.WINDUP
	_remaining = RUSH_WINDUP if _ram else SEAL_WINDUP
	velocity = Vector2.ZERO
	var aim := target.global_position
	var motion := Vector2.ZERO
	if target is CharacterBody2D:
		motion = (target as CharacterBody2D).velocity.limit_length(220.0)
	if _ram:
		_dash_hit = false
		# 冲锋的飞行时间也算入预判，只在起手时修正两次。
		var lead := RUSH_WINDUP + global_position.distance_to(aim) / RUSH_SPEED
		for i in 3:
			var goal := (aim + motion * lead).clamp(-ranged_limit, ranged_limit)
			_dash_end = global_position.move_toward(goal, 610.0)
			lead = RUSH_WINDUP + global_position.distance_to(_dash_end) / RUSH_SPEED
		if global_position.distance_to(_dash_end) < 48:
			var inward := -global_position.normalized() if global_position != Vector2.ZERO else Vector2.RIGHT
			_dash_end = global_position + inward * 220.0
	else:
		# 整排平移入界，避免三印在墙角缩成一个点。静止时沿横向铺开。
		var arm := motion.normalized() * 104.0 if motion != Vector2.ZERO else Vector2(104, 0)
		var limit := ranged_limit - arm.abs()
		var middle := (aim + motion * SEAL_WINDUP * 0.5).clamp(-limit, limit)
		marks = [middle - arm, middle, middle + arm]


func _hit_target() -> void:
	if target.has_method("take_damage"):
		Incoming.apply(target, damage + 2, &"three_marks")


func _recover() -> void:
	remove_from_group("ranged_warning")
	state = State.RECOVER
	_remaining = REST_TIME


func _draw() -> void:
	super._draw()
	if state == State.PURSUE:
		return
	if state == State.ECHO:
		_draw_echo()
		return
	if state == State.RECOVER:
		draw_arc(Vector2.ZERO, Art.ELITE_ARC, -PI / 2, TAU * _remaining / REST_TIME - PI / 2, 36, Color("#62f4c8"), 3, true)
		var flash := 1.0 - (REST_TIME - _remaining) / IMPACT_DURATION
		if _has_echo and flash > 0:
			draw_circle(echo_center - global_position, ECHO_RADIUS, Color(1.0, 0.55, 0.23, 0.6 * flash), true, -1.0, true)
		elif not _ram and flash > 0:
			for point in marks:
				draw_circle(point - global_position, MARK_RADIUS, Color(0.65, 0.95, 1.0, 0.6 * flash), true, -1.0, true)
		return
	var progress := 1.0 - maxf(0.0, _remaining) / (RUSH_WINDUP if _ram else SEAL_WINDUP)
	var tint := Color("#ffbe43").lerp(Color("#ff3e5f"), progress)
	draw_arc(Vector2.ZERO, Art.ELITE_ARC, -PI / 2, TAU * progress - PI / 2, 36, tint, 4, true)
	if _ram:
		_draw_lane(tint, progress, RUSH_RADIUS)
	else:
		for point in marks:
			var center := point - global_position
			draw_circle(center, MARK_RADIUS, Color(tint, 0.16 + 0.12 * progress), true, -1.0, true)
			draw_arc(center, MARK_RADIUS, 0, TAU, 48, tint, 3, true)
			draw_arc(center, maxf(1.0, MARK_RADIUS * (1.0 - progress)), 0, TAU, 40, Color("#acefff"), 2, true)
			var diamond := PackedVector2Array([center + Vector2.UP * 10, center + Vector2.RIGHT * 7,
				center + Vector2.DOWN * 10, center + Vector2.LEFT * 7, center + Vector2.UP * 10])
			draw_polyline(diamond, Color("#d7ffff"), 2, true)


func _draw_echo() -> void:
	var center := echo_center - global_position
	var elapsed := ECHO_WINDUP - _remaining
	if elapsed < IMPACT_DURATION:
		for point in marks:
			draw_circle(point - global_position, MARK_RADIUS, Color(0.65, 0.95, 1.0, 0.6 * (1.0 - elapsed / IMPACT_DURATION)), true, -1.0, true)
	var progress := elapsed / ECHO_WINDUP
	var tint := Color("#ffb14e").lerp(Color("#ff3054"), progress)
	draw_circle(center, ECHO_RADIUS, Color(tint, 0.18 + progress * 0.16), true, -1.0, true)
	draw_arc(center, ECHO_RADIUS, 0, TAU, 56, tint, 3, true)
	draw_arc(center, maxf(1.0, ECHO_RADIUS * (1.0 - progress)), 0, TAU, 48, Color("#fff0b2"), 2, true)
	for i in 8:
		var spoke := Vector2.from_angle(i * TAU / 8)
		draw_line(center + spoke * (ECHO_RADIUS - 9), center + spoke * ECHO_RADIUS, tint, 3, true)
	# 贴墙落点也可通过祭司身上的读条判断剩余时间。
	draw_arc(Vector2.ZERO, Art.ELITE_ARC, -PI / 2, TAU * progress - PI / 2, 36, tint, 4, true)

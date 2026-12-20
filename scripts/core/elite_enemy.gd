class_name EliteEnemy
extends EnemyBase

# 铁卫预判冲锋，祭司沿跑动方向同时落下三枚印记。
enum State { PURSUE, WINDUP, RUSH, RECOVER }

const RUSH_WINDUP := 0.8
const RUSH_SPEED := 720.0
const RUSH_RADIUS := 32.0
const RUSH_RANGE := 510.0
const SEAL_RANGE := 340.0
const SEAL_WINDUP := 1.05
const MARK_RADIUS := 56.0
const REST_TIME := 1.15

var state := State.PURSUE
var marks: Array[Vector2] = []
var _ram := false
var _remaining := 0.45
var _rush_hit := false


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	super.setup(data, danger_level, wave_number, loot_rng)
	_ram = data.id == "elite_ram"
	_can_cast = true
	collision_mask = 0
	z_index = 1
	for path in ["CollisionShape2D", "HitboxArea/CollisionShape2D", "HurtboxArea/CollisionShape2D"]:
		var shape := CircleShape2D.new()
		shape.radius = 17
		get_node(path).shape = shape
	if data.sprite == null:
		$Sprite2D.texture = SpriteGenerator.get_sprite("enemy_" + data.id)
		$Sprite2D.scale = Vector2(2, 2)


func encounter_hint() -> String:
	match state:
		State.WINDUP, State.RUSH:
			return "侧移避开冲锋" if _ram else "转向躲开三印"
		State.RECOVER:
			return "硬直中，贴近反击"
		_:
			return "留意冲锋方向" if _ram else "留意脚下印记"


# 只有追击时沿用普通怪的移动和接触伤害。蓄力、冲锋和反击窗口全程禁用接触判定。
func _tick_cast(delta: float) -> bool:
	_remaining -= delta
	match state:
		State.PURSUE:
			var entry := global_position.clamp(-RANGED_LIMIT, RANGED_LIMIT)
			if entry != global_position:
				global_position = global_position.move_toward(entry, speed * delta)
				return true
			var reach := RUSH_RANGE if _ram else SEAL_RANGE
			if _remaining > 0 or global_position.distance_to(target.global_position) > reach:
				knockback_velocity = knockback_velocity.limit_length(56.0)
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
					_recover()
		State.RUSH:
			var start := global_position
			global_position = start.move_toward(_dash_end, RUSH_SPEED * delta)
			var closest := Geometry2D.get_closest_point_to_segment(target.global_position, start, global_position)
			if not _rush_hit and target.global_position.distance_to(closest) <= RUSH_RADIUS:
				_rush_hit = true
				_hit_target()
			if global_position == _dash_end:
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
	add_to_group("ranged_warning")
	velocity = Vector2.ZERO
	var aim := target.global_position
	var motion := Vector2.ZERO
	if target is CharacterBody2D:
		motion = (target as CharacterBody2D).velocity.limit_length(220.0)
	if _ram:
		_rush_hit = false
		# 冲锋的飞行时间也算入预判，只在起手时修正两次。
		var lead := RUSH_WINDUP + global_position.distance_to(aim) / RUSH_SPEED
		for i in 3:
			var goal := (aim + motion * lead).clamp(-RANGED_LIMIT, RANGED_LIMIT)
			_dash_end = global_position.move_toward(goal, 610.0)
			lead = RUSH_WINDUP + global_position.distance_to(_dash_end) / RUSH_SPEED
		if global_position.distance_to(_dash_end) < 48:
			var inward := -global_position.normalized() if global_position != Vector2.ZERO else Vector2.RIGHT
			_dash_end = global_position + inward * 220.0
	else:
		# 整排平移入界，避免三印在墙角缩成一个点。静止时沿横向铺开。
		var arm := motion.normalized() * 104.0 if motion != Vector2.ZERO else Vector2(104, 0)
		var limit := RANGED_LIMIT - arm.abs()
		var middle := (aim + motion * SEAL_WINDUP * 0.5).clamp(-limit, limit)
		marks = [middle - arm, middle, middle + arm]


func _hit_target() -> void:
	if target.has_method("take_damage"):
		target.take_damage(damage + 2)


func _recover() -> void:
	remove_from_group("ranged_warning")
	state = State.RECOVER
	_remaining = REST_TIME


func _draw() -> void:
	super._draw()
	if state == State.PURSUE:
		return
	if state == State.RECOVER:
		draw_arc(Vector2.ZERO, 27, -PI / 2, TAU * _remaining / REST_TIME - PI / 2, 36, Color("#62f4c8"), 3)
		var flash := 1.0 - (REST_TIME - _remaining) / IMPACT_DURATION
		if not _ram and flash > 0:
			for point in marks:
				draw_circle(point - global_position, MARK_RADIUS, Color(0.65, 0.95, 1.0, 0.6 * flash))
		return
	var progress := 1.0 - maxf(0.0, _remaining) / (RUSH_WINDUP if _ram else SEAL_WINDUP)
	var tint := Color("#ffbe43").lerp(Color("#ff3e5f"), progress)
	draw_arc(Vector2.ZERO, 27, -PI / 2, TAU * progress - PI / 2, 36, tint, 4)
	if _ram:
		_draw_lane(tint, progress)
	else:
		for point in marks:
			var center := point - global_position
			draw_circle(center, MARK_RADIUS, Color(tint, 0.16 + 0.12 * progress))
			draw_arc(center, MARK_RADIUS, 0, TAU, 48, tint, 3)
			draw_arc(center, maxf(1.0, MARK_RADIUS * (1.0 - progress)), 0, TAU, 40, Color("#acefff"), 2)
			var diamond := PackedVector2Array([center + Vector2.UP * 10, center + Vector2.RIGHT * 7,
				center + Vector2.DOWN * 10, center + Vector2.LEFT * 7, center + Vector2.UP * 10])
			draw_polyline(diamond, Color("#d7ffff"), 2)


func _draw_lane(tint: Color, progress: float) -> void:
	var end := _dash_end - global_position
	var along := end.normalized()
	var side := along.orthogonal()
	var fill := Color(tint, 0.18 + progress * 0.12)
	draw_line(Vector2.ZERO, end, fill, RUSH_RADIUS * 2)
	draw_circle(Vector2.ZERO, RUSH_RADIUS, fill)
	draw_arc(Vector2.ZERO, RUSH_RADIUS, along.angle() + PI / 2, along.angle() + PI * 1.5, 24, tint, 3)
	draw_circle(end, RUSH_RADIUS, fill)
	draw_arc(end, RUSH_RADIUS, along.angle() - PI / 2, along.angle() + PI / 2, 24, tint, 3)
	for sign_side in [-1.0, 1.0]:
		var edge: Vector2 = side * RUSH_RADIUS * sign_side
		draw_line(edge, end + edge, tint, 3)
	for i in range(36, int(end.length()), 54):
		var tip := along * (i + 12 * progress)
		draw_polyline(PackedVector2Array([tip - along * 12 + side * 10, tip, tip - along * 12 - side * 10]),
			Color("#fff2b4"), 3)

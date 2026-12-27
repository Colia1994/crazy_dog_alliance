class_name Projectile
extends Area2D

# Generic ranged-weapon projectile.
# Configured at spawn time via setup(); travels along `direction` at
# `speed` px/s, dealing damage to enemies it overlaps. Pierce decrements
# on each hit; when it reaches zero the projectile is freed. Bounce
# allows the projectile to be redirected toward the next-closest enemy.

const Art = preload("res://scripts/utils/shot_art.gd")
const SHOT_Z := -2
const DEFAULT_RANGE := 600.0

@export var speed: float = 600.0
var recycle: Callable
var _shot := "bullet_normal"
var _rolling: Sprite2D
var _trail_length := 0.0
var _incoming_angle := 0.0
var _incoming_trail := 0.0
var _segment := 0.0
var _sweep := CapsuleShape2D.new()
@onready var _hitbox: CollisionShape2D = $CollisionShape2D

var direction: Vector2 = Vector2.RIGHT
var weapon: WeaponData = null
var tier: int = 0
var attribute_system: AttributeSystem = null

var damage: float = 0.0
var crit_multiplier: float = 2.0
var crit_chance_total: float = 0.0
var knockback_force: float = 0.0

var pierce_remaining: int = 0
var bounce_remaining: int = 0
var max_range: float = DEFAULT_RANGE
var distance_traveled: float = 0.0

# Track which enemies this projectile already hit so it doesn't re-hit
# the same target while it lingers inside the area.
var _hit_targets: Dictionary = {}

# 同一物理步的临时集合。处理后立即释放目标引用，弹丸回收时不保留敌人。
var _contacts: Dictionary[Node2D, float] = {}
# 只用于接触距离完全相同的目标。弹丸飞行中不追踪目标，也不持有敌人引用。
var _aim_id := 0


func _ready() -> void:
	# 强制设置碰撞参数, 防止 .tscn 被误改后失效。
	# layer = 4 (bit3 武器), mask = 2 (bit2 敌人) → 命中敌人 CharacterBody2D。
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	# 碰撞宽度沿用弹头半径，仅沿上一物理步拉长。仍由 Area2D 负责局部筛选。
	process_physics_priority = -1
	_sweep.radius = _hitbox.shape.radius
	_sweep.height = _sweep.radius * 2
	_hitbox.shape = _sweep
	_hitbox.rotation = PI / 2


func _retire() -> void:
	# 最后一击可能在伤害回调中同步清场，已排队销毁的弹丸不能进库。
	if is_queued_for_deletion():
		return
	if not recycle.is_valid() or not recycle.call(self):
		queue_free()


# 再次出膛前清掉上一发的接触和转折轨迹。穿透、反弹次数与弹速由本次发射设置。
func reset_flight() -> void:
	_hit_targets.clear()
	_aim_id = 0
	_segment = 0.0
	_sweep.height = _sweep.radius * 2
	_hitbox.position = Vector2.ZERO
	distance_traveled = 0.0
	_trail_length = 0.0
	_incoming_angle = 0.0
	_incoming_trail = 0.0
	max_range = DEFAULT_RANGE
	knockback_force = 0.0
	if _rolling:
		_rolling.rotation = 0.0


func setup(dir: Vector2, weapon_data: WeaponData, weapon_tier: int, attrs: AttributeSystem, aim_id := 0) -> void:
	var refresh_art := weapon == null or weapon != weapon_data
	_aim_id = aim_id
	weapon = weapon_data
	tier = weapon_tier
	attribute_system = attrs
	direction = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	global_rotation = direction.angle()
	# 先批绘所有尾迹，再画旋转的弹头。两层均在掉落物和预警下方。
	z_index = SHOT_Z - 1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	if refresh_art:
		_rolling = null
		_apply_sprite_for_weapon(weapon_data)

	if weapon != null:
		pierce_remaining = weapon.pierce
		bounce_remaining = weapon.bounce
		var t: int = clampi(tier, 0, max(0, weapon.range_value.size() - 1))
		if t < weapon.range_value.size():
			max_range = DamageCalculator.reach(weapon, tier, attrs)
		if t < weapon.knockback.size():
			knockback_force = weapon.knockback[t]
		crit_multiplier = weapon.crit_multiplier
		crit_chance_total = 0.0
		if t < weapon.crit_chance.size():
			crit_chance_total = weapon.crit_chance[t]

	if attribute_system != null:
		damage = DamageCalculator.calculate_damage(weapon, tier, attribute_system)
		crit_chance_total = clampf(
			crit_chance_total + attribute_system.get_attribute(GameEnums.Attribute.CRIT_CHANCE) / 100.0,
			0.0,
			1.0,
		)
	else:
		damage = 0.0


func _apply_sprite_for_weapon(weapon_data: WeaponData) -> void:
	# Pick a procedurally-generated bullet sprite that matches the weapon's
	# damage flavour. Falls back to the default round bullet.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	if weapon_data != null:
		_shot = Art.WEAPON_SHOTS.get(weapon_data.id, "bullet_normal")
		if not Art.WEAPON_SHOTS.has(weapon_data.id):
			if weapon_data.damage_scaling == WeaponData.DamageScaling.ELEMENTAL_DMG:
				_shot = "bullet_fire"
			elif weapon_data.damage_scaling == WeaponData.DamageScaling.ENGINEERING:
				_shot = "bullet_rocket"
		for tag in weapon_data.tags:
			if typeof(tag) != TYPE_STRING:
				continue
			var t: String = tag
			if t.findn("laser") >= 0:
				_shot = "bullet_laser"
			elif t.findn("rocket") >= 0 or t.findn("missile") >= 0:
				_shot = "bullet_rocket"
			elif t.findn("fire") >= 0 or t.findn("flame") >= 0:
				_shot = "bullet_fire"
	var tex: ImageTexture = SpriteGenerator.get_sprite(_shot)
	if tex != null:
		spr.z_index = 1
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.texture = tex
		if _shot in ["bullet_normal", "bullet_ball", "bullet_disc", "bullet_snow", "bullet_gear"]:
			_rolling = spr
		var small := weapon_data != null and weapon_data.id in ["shotgun", "rubber_ball"]
		spr.scale = Vector2.ONE * (1.5 if small else 2.0)


# 解 |目标偏移 + 速度 × t| = 枪管长度 + 弹速 × t。只在开火及弹跳时取样，
# 近身直接瞄准，限制瞬时击退和急转时的提前量。离膛后不会追踪修正。
static func aim_offset(target: Node2D, pivot: Vector2, barrel: float, launch_speed: float) -> Vector2:
	var offset := target.global_position - pivot
	var dist_sq := offset.length_squared()
	if not target is CharacterBody2D or launch_speed <= 0 or dist_sq <= (barrel + 12.0) ** 2:
		return offset
	var motion := (target as CharacterBody2D).velocity
	if motion.is_zero_approx():
		return offset
	# 后期飞贼鸦能横穿枪口。近距离保留真实横速，远距离限制最终提前量。
	motion = motion.limit_length(minf(330.0, launch_speed * 0.66))
	var a := launch_speed * launch_speed - motion.length_squared()
	var b := offset.dot(motion) - barrel * launch_speed
	var t := (b + sqrt(b * b + a * (dist_sq - barrel * barrel))) / a
	return offset + (motion * minf(t, 0.36)).limit_length(75.6)


func _draw() -> void:
	# 折点留在世界坐标。随新尾迹展开，收短入射段，压住两段尾迹的总开销。
	if _incoming_trail > _trail_length:
		draw_set_transform(Vector2(-_trail_length, 0), _incoming_angle)
		Art.draw_trail(self, _shot, _incoming_trail - _trail_length)
		draw_set_transform(Vector2.ZERO)
	Art.draw_trail(self, _shot, _trail_length)


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	# 物理服务器在上一帧移动之后才报告重叠。最后一段也必须结算完才能回收。
	var redirected := 0.0
	if has_overlapping_areas() or has_overlapping_bodies():
		redirected = _resolve_segment()
		if not is_inside_tree() or is_queued_for_deletion():
			return
	var remaining := max_range - distance_traveled
	if remaining <= 0.0:
		_retire()
		return
	var length := minf(remaining, speed * delta + redirected)
	if _segment != length:
		_segment = length
		_sweep.height = length + _sweep.radius * 2
		_hitbox.position.x = -0.5 * length
	global_position += direction * length
	distance_traveled += length
	if _trail_length < -Art.TRAIL_RECT.position.x:
		queue_redraw()
	_trail_length += length
	if _rolling:
		_rolling.rotation = distance_traveled * 0.08


# 同一只敌人的本体和受击区域可能一起报告命中。按弹头首次碰到圆形受击区的
# 距离排序，避免穿透和弹跳依赖物理服务器返回重叠对象的顺序。
func _resolve_segment() -> float:
	var start := global_position - direction * _segment
	var areas := get_overlapping_areas()
	var bodies := get_overlapping_bodies()
	var single := areas.size() == 1 and bounce_remaining <= 0 and bodies.size() <= 1
	for area in areas:
		var target: Node2D = area
		if not area.is_in_group(&"snack_trees") and not area.is_in_group(&"enemies"):
			var source := area.get_parent()
			if not source.is_in_group(&"enemies"):
				continue
			target = source
		var at := _contact_distance(target, area, start)
		if at < 0.0:
			continue
		# 普通直射弹最常见的是单个受击圆，实体即使同时上报也不会更早。
		if single and target is EnemyBase and (bodies.is_empty() or bodies[0] == target):
			_try_hit(target, _segment - at)
			return 0.0
		_contacts[target] = minf(_contacts.get(target, _segment), at)
	for body in bodies:
		if body is EnemyBase and _contacts.has(body):
			continue
		if body.is_in_group(&"enemies"):
			var at := _contact_distance(body, body, start)
			if at >= 0.0:
				_contacts[body] = minf(_contacts.get(body, _segment), at)
	if _contacts.is_empty():
		return 0.0
	var unused := _resolve_contacts(start)
	_contacts.clear()
	return unused


func _resolve_contacts(start: Vector2) -> float:
	var targets := _contacts.keys()
	if targets.size() > 1:
		targets.sort_custom(_closer)
	for target: Node2D in targets:
		if target.is_in_group("snack_trees"):
			_hit_tree(target, damage)
			continue
		if bounce_remaining <= 0 or pierce_remaining > 0:
			_try_hit(target, _segment - _contacts[target])
			if not is_inside_tree() or is_queued_for_deletion():
				break
			continue
		# 从实际命中点转向，未走完的距离交给新方向。旧方向后面的敌人不再受击。
		var unused := _segment - _contacts[target]
		global_position = start + direction * _contacts[target]
		distance_traveled -= unused
		var incoming := direction
		_try_hit(target)
		_incoming_angle = direction.angle_to(incoming)
		_incoming_trail = minf(-Art.TRAIL_RECT.position.x, _trail_length - unused)
		_trail_length = 0.0
		return unused
	return 0.0


func _closer(a: Node2D, b: Node2D) -> bool:
	var da := _contacts[a]
	var db := _contacts[b]
	if da != db:
		return da < db
	# 同一点先穿过空投，再由本段瞄准的敌人消耗弹数。其余并列按场景顺序。
	var parcel_a := a.is_in_group(&"snack_trees")
	var parcel_b := b.is_in_group(&"snack_trees")
	if parcel_a != parcel_b:
		return parcel_a
	if not parcel_a and _aim_id != 0:
		var aimed_a := a.get_instance_id() == _aim_id
		var aimed_b := b.get_instance_id() == _aim_id
		if aimed_a != aimed_b:
			return aimed_a
	return b.is_greater_than(a)


# 负值代表碰撞已失效。距离零是枪口贴身命中，不能跳过。
func _contact_distance(target: Node2D, collider: CollisionObject2D, start: Vector2) -> float:
	if target.is_queued_for_deletion() or _hit_targets.has(target.get_instance_id()):
		return -1.0
	var offset := collider.global_position - start
	var along := offset.dot(direction)
	if collider.get_child_count() > 0:
		var shape := collider.get_child(0) as CollisionShape2D
		var circle := shape.shape as CircleShape2D if shape else null
		if circle:
			var radius := _sweep.radius + circle.radius
			# 刚生成的碰撞体可能尚未从场景原点同步到出生位置。
			var side := offset.cross(direction)
			var chord := radius * radius - side * side
			if chord < 0.0:
				return -1.0
			var half := sqrt(chord)
			if along + half < 0.0 or along - half > _segment:
				return -1.0
			along -= half
	return clampf(along, 0.0, _segment)


# 直击和溅射共用命中记录，空投不消耗暴击、穿透或反弹次数。
func _hit_tree(tree: Area2D, amount: float) -> void:
	if is_queued_for_deletion() or tree.is_queued_for_deletion() or tree.current_hp <= 0:
		return
	var id := tree.get_instance_id()
	if not _hit_targets.has(id):
		_hit_targets[id] = true
		tree.take_damage(amount)


func _try_hit(node: Node, unused_travel := 0.0) -> void:
	if is_queued_for_deletion() or node == null or not is_instance_valid(node):
		return
	if node.is_queued_for_deletion() or not node.is_in_group("enemies"):
		return
	var id: int = node.get_instance_id()
	if _hit_targets.has(id):
		return
	_hit_targets[id] = true

	var is_crit: bool = attribute_system.combat_rng.randf() < crit_chance_total
	var dealt: float = damage
	if is_crit:
		dealt *= crit_multiplier

	if node is EnemyBase:
		# 桶甲能扛击退，远程直击克制桶甲。溅射仍用原始伤害。
		var direct := dealt
		if attribute_system.crew_id == &"hunter" and dealt > 0.0:
			# 到达实际接触点才计数。同一颗穿透弹可命中多个目标，溅射与空投不计。
			attribute_system.direct_hits += 1
			if distance_traveled - unused_travel >= CharacterSystem.SNIPER_RANGE:
				direct *= 1.0 + CharacterSystem.SNIPER_BONUS / 100.0
				attribute_system.sniper_hits += 1
		if node.enemy_data and node.enemy_data.enemy_type == EnemyData.EnemyType.TANK \
				and weapon.damage_scaling == WeaponData.DamageScaling.RANGED_DMG:
			direct *= 1.5
		node.take_weapon_hit(direct, direction, knockback_force, is_crit, weapon.id)
	elif node.has_method("take_damage"):
		if knockback_force != 0.0:
			node.call("take_damage", dealt, direction, knockback_force)
		else:
			node.call("take_damage", dealt)

	if weapon.attack_pattern == WeaponData.AttackPattern.AREA:
		_splash(node, dealt, is_crit)
	pierce_remaining -= 1
	if pierce_remaining < 0:
		if bounce_remaining > 0:
			if _redirect_to_next_enemy(node):
				bounce_remaining -= 1
				pierce_remaining = 0
				return
		_retire()


func _splash(target: Node2D, dealt: float, critical: bool) -> void:
	var rocket := weapon.id == "rocket_launcher"
	var radius := 76.0 if rocket else 42.0
	# 一次爆炸只取一次中心。先筛掉半径外的远处目标，再做状态查询和伤害回调。
	var center := target.global_position
	var radius_sq := radius * radius
	var scene := get_tree()
	var chill := attribute_system.crew_id == &"samoyed"
	for other: Node2D in scene.get_nodes_in_group("enemies"):
		var at := other.global_position
		if at.distance_squared_to(center) > radius_sq or other == target or other.is_queued_for_deletion():
			continue
		if other is EnemyBase:
			var outward := center.direction_to(at)
			other.take_weapon_hit(dealt * 0.5, direction if outward == Vector2.ZERO else outward, 0.0, critical, weapon.id)
			if chill:
				other.apply_frost()
		else:
			other.take_damage(dealt * 0.5)
	for tree: Area2D in scene.get_nodes_in_group("snack_trees"):
		if tree.global_position.distance_squared_to(center) <= radius_sq:
			_hit_tree(tree, damage * 0.5)
	var burst := Burst.new()
	burst.z_index = SHOT_Z
	burst.radius = radius
	burst.kind = weapon.id
	get_parent().add_child(burst)
	burst.global_position = center


# 独立于弹丸寿命的扩散弧。爆炸使用亮金，喷火使用橘黄，保留空心区域。
class Burst extends Node2D:
	# 重复的线段只建一次。变换端点，保留原画布线宽、抗锯齿与尖端圆点的尺寸。
	static var _snow := _repeat(6, [Vector2(0.4, 0), Vector2.RIGHT])
	static var _forks := _repeat(6, [
		Vector2(0.68, 0), Vector2(0.68, 0) + Vector2.from_angle(-0.65) * 0.25,
		Vector2(0.68, 0), Vector2(0.68, 0) + Vector2.from_angle(0.65) * 0.25])
	static var _teeth := _repeat(8, [Vector2(0.7, 0.14), Vector2(0.7, -0.14)])
	static var _gear := _repeat(8, [Vector2(0.7, 0), Vector2.RIGHT])
	static var _fire := _repeat(5, [Vector2(0.66, 0), Vector2(0.86, 0)])
	static var _rocket := _repeat(8, [Vector2(0.66, 0), Vector2(0.86, 0)])

	var radius: float
	var kind: String
	# 一个线性进度同时驱动尺寸、旋转和淡出，避免每次爆炸创建 Tween 及回调。
	var progress := 0.0

	func _process(delta: float) -> void:
		progress += delta / 0.18
		if progress >= 1.0:
			queue_free()
		else:
			queue_redraw()

	static func _repeat(count: int, outline: Array[Vector2]) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in count:
			for point in outline:
				points.append(point.rotated(TAU * i / count))
		return points

	func _draw() -> void:
		var alpha := 1.0 - progress
		var r := radius * (1.0 - 0.67 * alpha * alpha)
		if kind == "snowball":
			var snow := Transform2D(progress * 0.27, Vector2.ZERO).scaled(Vector2.ONE * r)
			var lines := snow * _snow
			draw_multiline(lines, Color("a4ebff", alpha), 2.6, true)
			draw_multiline(snow * _forks, Color(Color.WHITE, alpha), 2.0, true)
			var tip := Color("ffccd6", alpha)
			for i in 6:
				draw_circle(lines[2 * i + 1], 3.0 * alpha, tip, true, -1, true)
			return
		if kind == "gear_hound":
			var gear := Transform2D(progress * 0.45, Vector2.ZERO).scaled(Vector2.ONE * r)
			draw_multiline(gear * _teeth, Color("ffb441", alpha), 3.0)
			draw_multiline(gear * _gear, Color("ffef8c", alpha), 3.4)
			return
		var rocket := kind == "rocket_launcher"
		var color := Color("ffdf78" if rocket else "ffb441", alpha)
		var count := 8 if rocket else 5
		var sector := TAU / count
		for i in count:
			var a := i * sector + 0.25 * progress
			draw_arc(Vector2.ZERO, r, a, a + sector * 0.68, 12, color, 1.0 + alpha * 3.0, true)
		var spoke := Transform2D(progress * 0.25, Vector2.ZERO).scaled(Vector2.ONE * r)
		draw_multiline(spoke * (_rocket if rocket else _fire), Color(Color.WHITE, alpha), 2, true)


func _redirect_to_next_enemy(exclude: Node) -> bool:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var origin := global_position
	var best: Node2D = null
	var best_dist_sq: float = INF
	for e in enemies:
		if e == exclude:
			continue
		if not (e is Node2D):
			continue
		var n: Node2D = e
		var d := origin.distance_squared_to(n.global_position)
		if d < best_dist_sq and not n.is_queued_for_deletion() and not _hit_targets.has(n.get_instance_id()):
			best_dist_sq = d
			best = n
	if best == null:
		return false
	_aim_id = best.get_instance_id()
	# 只换方向，保留累计路程。敌人重叠时保持原方向，避免零向量让球永久停在原地。
	var offset := aim_offset(best, origin, 0.0, speed)
	if not offset.is_zero_approx():
		direction = offset.normalized()
	global_rotation = direction.angle()
	return true

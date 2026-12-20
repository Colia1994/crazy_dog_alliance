class_name Projectile
extends Area2D

# Generic ranged-weapon projectile.
# Configured at spawn time via setup(); travels along `direction` at
# `speed` px/s, dealing damage to enemies it overlaps. Pierce decrements
# on each hit; when it reaches zero the projectile is freed. Bounce
# allows the projectile to be redirected toward the next-closest enemy.

const Art = preload("res://scripts/utils/shot_art.gd")

@export var speed: float = 600.0
var _shot := "bullet_normal"
var _rolling: Sprite2D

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
var max_range: float = 600.0
var distance_traveled: float = 0.0

# Track which enemies this projectile already hit so it doesn't re-hit
# the same target while it lingers inside the area.
var _hit_targets: Dictionary = {}


func _ready() -> void:
	# 强制设置碰撞参数, 防止 .tscn 被误改后失效。
	# layer = 4 (bit3 武器), mask = 2 (bit2 敌人) → 命中敌人 CharacterBody2D。
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


func setup(dir: Vector2, weapon_data: WeaponData, weapon_tier: int, attrs: AttributeSystem) -> void:
	weapon = weapon_data
	tier = weapon_tier
	attribute_system = attrs
	direction = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	rotation = direction.angle()
	# 保证地面熔印、冲锋和施法提示位于我方攻击上方。
	z_index = -2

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
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.texture = tex
		if _shot in ["bullet_normal", "bullet_ball", "bullet_disc", "bullet_snow"]:
			_rolling = spr
		var small := weapon_data != null and weapon_data.id in ["shotgun", "rubber_ball"]
		spr.scale = Vector2.ONE * (1.5 if small else 2.0)


func _draw() -> void:
	# 静态短尾迹随弹体转向，不保留额外粒子节点。
	var tint := Color("ffcf62")
	var tail := 23.0
	match _shot:
		"bullet_ball":
			draw_circle(Vector2(-12, 0), 3.4, Color("51fddebd"), true, -1, true)
			draw_circle(Vector2(-19, 0), 2.3, Color("ffcd5799"), true, -1, true)
			draw_circle(Vector2(-25, 0), 1.3, Color("77eedc66"), true, -1, true)
			return
		"bullet_normal":
			tint = Color("dfef57")
		"bullet_disc":
			tint = Color("c5fc61")
			draw_arc(Vector2.ZERO, 14, PI * 0.69, PI * 1.29, 10, Color("d7ff78dc"), 1.5, true)
		"bullet_snow":
			tint = Color("b0eaff")
			for i in 3:
				draw_circle(Vector2(-14-5*i, 4 if i % 2 else -4), 2.1-i*0.45, Color("eefaffcf"), true, -1, true)
		"bullet_laser":
			tint = Color("67eaff")
			tail = 36.0
		"bullet_arrow":
			tint = Color("aeff93")
			tail = 30.0
		"bullet_rivet":
			tint = Color("a8baff")
		"bullet_fire", "bullet_rocket":
			tint = Color("ffb843")
			tail = 28.0
			for side in [-1, 1]:
				draw_circle(Vector2(-16, side * 4), 1.6, Color("fff7a3bf"), true, -1, true)
		"bullet_pellet":
			tail = 14.0
		"bullet_slug":
			tail = 29.0
	# 叠两条渐隐楔形，尾端透明，近端高光和弹头相接。
	_streak(tail, 3.8, Color(tint, 0.5))
	_streak(tail * 0.89, 1.6, tint.lightened(0.52))


func _streak(length: float, width: float, color: Color) -> void:
	var path := PackedVector2Array([Vector2(-length, 0), Vector2(0, -width), Vector2(0, width)])
	draw_polygon(path, PackedColorArray([Color(color, 0.0), color, color]))


func _physics_process(delta: float) -> void:
	var step: Vector2 = direction * speed * delta
	position += step
	distance_traveled += step.length()
	if _rolling:
		_rolling.rotation = distance_traveled * 0.08
	if distance_traveled >= max_range:
		queue_free()


func _on_body_entered(body: Node) -> void:
	_try_hit(body)


func _on_area_entered(area: Area2D) -> void:
	# Enemies may use Area2D-based hurtboxes. Fall back to their owner.
	var owner_node: Node = area.get_parent()
	if owner_node != null and owner_node.is_in_group("enemies"):
		_try_hit(owner_node)
	elif area.is_in_group("enemies"):
		_try_hit(area)


func _try_hit(node: Node) -> void:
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
		node.take_weapon_hit(dealt, direction, knockback_force, is_crit, weapon.id)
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
		queue_free()


func _splash(target: Node2D, dealt: float, critical: bool) -> void:
	var rocket := weapon.id == "rocket_launcher"
	var radius := 76.0 if rocket else 42.0
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != target and other.global_position.distance_squared_to(target.global_position) <= radius * radius:
			if other is EnemyBase:
				var outward := target.global_position.direction_to(other.global_position)
				other.take_weapon_hit(dealt * 0.5, direction if outward == Vector2.ZERO else outward, 0.0, critical, weapon.id)
			else:
				other.take_damage(dealt * 0.5)
	var burst := Burst.new()
	burst.z_index = z_index
	burst.radius = radius
	burst.rocket = rocket
	burst.snow = weapon.id == "snowball"
	get_parent().add_child(burst)
	burst.global_position = target.global_position
	var tw := burst.create_tween()
	tw.tween_property(burst, "progress", 1.0, 0.18)
	tw.tween_callback(burst.queue_free)


# 独立于弹丸寿命的扩散弧。爆炸使用亮金，喷火使用橘黄，保留空心区域。
class Burst extends Node2D:
	var radius: float
	var rocket: bool
	var snow: bool
	var progress := 0.0:
		set(value):
			progress = value
			queue_redraw()

	func _draw() -> void:
		var alpha := 1.0 - progress
		var r := radius * (1.0 - 0.67 * alpha * alpha)
		var color := Color("ffdf78" if rocket else "ffb441", alpha)
		if snow:
			for i in 6:
				var axis := Vector2.from_angle(TAU * i / 6.0 + progress * 0.27)
				draw_line(axis * r * 0.4, axis * r, Color("a4ebff", alpha), 2.6, true)
				for tilt in [-0.65, 0.65]:
					draw_line(axis * r * 0.68, (axis * 0.68 + axis.rotated(tilt) * 0.25) * r,
							Color("ffffff", alpha), 2.0, true)
				draw_circle(axis * r, 3.0 * alpha, Color("ffccd6", alpha), true, -1, true)
			return
		var count := 8 if rocket else 5
		var sector := TAU / count
		for i in count:
			var a := i * sector + 0.25 * progress
			draw_arc(Vector2.ZERO, r, a, a + sector * 0.68, 12, color, 1.0 + alpha * 3.0, true)
			var dir := Vector2.from_angle(a)
			draw_line(dir * (r * 0.66), dir * (r * 0.86), Color(Color.WHITE, alpha), 2, true)


func _redirect_to_next_enemy(exclude: Node) -> bool:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var best: Node2D = null
	var best_dist_sq: float = INF
	for e in enemies:
		if e == exclude:
			continue
		if not (e is Node2D):
			continue
		var n: Node2D = e
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if _hit_targets.has(n.get_instance_id()):
			continue
		var d: float = global_position.distance_squared_to(n.global_position)
		if d < best_dist_sq:
			best_dist_sq = d
			best = n
	if best == null:
		return false
	# 只换方向，保留累计路程。敌人重叠时保持原方向，避免零向量让球永久停在原地。
	var offset := best.global_position - global_position
	if not offset.is_zero_approx():
		direction = offset.normalized()
	rotation = direction.angle()
	return true

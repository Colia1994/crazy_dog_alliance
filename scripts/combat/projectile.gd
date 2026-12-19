class_name Projectile
extends Area2D

# Generic ranged-weapon projectile.
# Configured at spawn time via setup(); travels along `direction` at
# `speed` px/s, dealing damage to enemies it overlaps. Pierce decrements
# on each hit; when it reaches zero the projectile is freed. Bounce
# allows the projectile to be redirected toward the next-closest enemy.

@export var speed: float = 600.0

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
	var key: String = "bullet_normal"
	if weapon_data != null:
		match weapon_data.damage_scaling:
			WeaponData.DamageScaling.ELEMENTAL_DMG:
				key = "bullet_fire"
			WeaponData.DamageScaling.ENGINEERING:
				key = "bullet_rocket"
			WeaponData.DamageScaling.RANGED_DMG:
				key = "bullet_normal"
			_:
				key = "bullet_normal"
		if weapon_data.id == "laser_gun": key = "bullet_laser"
		if weapon_data.id == "rocket_launcher": key = "bullet_rocket"
		if weapon_data.id == "rubber_ball": key = "bullet_ball"
		for tag in weapon_data.tags:
			if typeof(tag) != TYPE_STRING:
				continue
			var t: String = tag
			if t.findn("laser") >= 0:
				key = "bullet_laser"
			elif t.findn("rocket") >= 0 or t.findn("missile") >= 0:
				key = "bullet_rocket"
			elif t.findn("fire") >= 0 or t.findn("flame") >= 0:
				key = "bullet_fire"
	var tex: ImageTexture = SpriteGenerator.get_sprite(key)
	if tex != null:
		spr.texture = tex
		var small := weapon_data != null and weapon_data.id in ["shotgun", "rubber_ball"]
		spr.scale = Vector2.ONE * (1.5 if small else 2.0)


func _draw() -> void:
	if weapon != null and weapon.id == "rubber_ball":
		# 双色点状拖尾随反弹方向旋转。
		draw_circle(Vector2(-14, 0), 4, Color("61e3ccaa"))
		draw_circle(Vector2(-23, 0), 3, Color("ffc97088"))
		draw_circle(Vector2(-30, 0), 2, Color("61e3cc55"))
		return
	if weapon != null and weapon.id == "shotgun":
		draw_line(Vector2(-16, 0), Vector2.ZERO, Color("ff975188"), 3)
		return
	var tint := Color("ffd36d")
	if weapon != null and weapon.damage_scaling == WeaponData.DamageScaling.ELEMENTAL_DMG:
		tint = Color("ff715d")
	draw_line(Vector2(-22, 0), Vector2(-9, 0), Color(tint, 0.34), 2)
	draw_line(Vector2(-11, 0), Vector2.ZERO, Color(tint, 0.68), 4)


func _physics_process(delta: float) -> void:
	var step: Vector2 = direction * speed * delta
	position += step
	distance_traveled += step.length()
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


	if node.has_method("take_damage"):
		if knockback_force != 0.0:
			node.call("take_damage", dealt, direction, knockback_force)
		else:
			node.call("take_damage", dealt)

	if weapon.attack_pattern == WeaponData.AttackPattern.AREA:
		_splash(node, dealt)
	pierce_remaining -= 1
	if pierce_remaining < 0:
		if bounce_remaining > 0:
			if _redirect_to_next_enemy(node):
				bounce_remaining -= 1
				pierce_remaining = 0
				return
		queue_free()


func _splash(target: Node2D, dealt: float) -> void:
	var radius := 76.0 if weapon.id == "rocket_launcher" else 42.0
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != target and other.global_position.distance_squared_to(target.global_position) <= radius * radius:
			other.take_damage(dealt * 0.5)
	var ring := Line2D.new()
	ring.width = 3.0
	ring.default_color = Color("ffad54")
	for i in 25:
		ring.add_point(Vector2.from_angle(i * TAU / 24.0) * radius)
	get_parent().add_child(ring)
	ring.global_position = target.global_position
	ring.scale = Vector2.ONE * 0.4
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2.ONE, 0.16)
	tw.tween_property(ring, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(ring.queue_free)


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

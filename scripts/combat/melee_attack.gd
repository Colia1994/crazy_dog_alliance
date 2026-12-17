class_name MeleeAttack
extends Area2D

# Short-lived hit volume produced by a melee weapon swing. Two flavours:
#   THRUST — long, narrow rectangle pointing at the target.
#   SWEEP  — circle around the player covering a 360° arc.
# The volume snapshots overlapping enemies on spawn, deals damage to
# every one of them, then frees itself after `lifetime` seconds.

const DEFAULT_LIFETIME: float = 0.2
const SWEEP_BASE_RADIUS: float = 40.0
const THRUST_BASE_LENGTH: float = 60.0
const THRUST_BASE_WIDTH: float = 28.0

enum AttackMode { THRUST, SWEEP }

var attack_mode: int = AttackMode.SWEEP
var lifetime: float = DEFAULT_LIFETIME
var elapsed: float = 0.0

var direction: Vector2 = Vector2.RIGHT
var weapon: WeaponData = null
var tier: int = 0
var attribute_system: AttributeSystem = null

var damage: float = 0.0
var crit_multiplier: float = 2.0
var crit_chance_total: float = 0.0
var knockback_force: float = 0.0

var _resolved: bool = false


func _ready() -> void:
	# 强制设置碰撞参数 (layer 4 = 武器, mask 2 = 敌人)。
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true

	# 关键修复: setup() 在 _ready() 之后同帧被调用并重新配置 CollisionShape2D。
	# Godot 物理引擎需要至少 1-2 个物理帧才能刷新 overlapping bodies。
	# 所以 _ready 里 await 两个 physics_frame, 期间 setup 已被调用并设好 shape,
	# 然后才调用 _resolve_hits()。
	set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_resolve_hits()
	_resolved = true
	set_physics_process(true)


func setup(dir: Vector2, weapon_data: WeaponData, weapon_tier: int, attrs: AttributeSystem) -> void:
	weapon = weapon_data
	tier = weapon_tier
	attribute_system = attrs
	direction = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	rotation = direction.angle()

	if weapon != null:
		match weapon.attack_pattern:
			WeaponData.AttackPattern.THRUST:
				attack_mode = AttackMode.THRUST
			WeaponData.AttackPattern.SWEEP, WeaponData.AttackPattern.AREA:
				attack_mode = AttackMode.SWEEP
			_:
				attack_mode = AttackMode.SWEEP

		var t: int = clampi(tier, 0, max(0, weapon.knockback.size() - 1))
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

	_apply_sprite()
	_configure_shape()


func _apply_sprite() -> void:
	# Show the slash effect sprite scaled to roughly match the collision
	# shape so the visual lines up with the actual hit volume.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	var tex: ImageTexture = SpriteGenerator.get_sprite("melee_slash")
	if tex == null:
		return
	spr.texture = tex
	spr.modulate.a = 0.25
	var range_pct: float = 0.0
	if attribute_system != null:
		range_pct = attribute_system.get_attribute(GameEnums.Attribute.RANGE)
	var range_mul: float = 1.0 + range_pct / 100.0
	var weapon_range: float = 1.0
	if weapon != null and not weapon.range_value.is_empty():
		var t: int = clampi(tier, 0, weapon.range_value.size() - 1)
		weapon_range = float(weapon.range_value[t]) / 50.0
	if attack_mode == AttackMode.THRUST:
		var length: float = THRUST_BASE_LENGTH * weapon_range * range_mul
		spr.scale = Vector2(length / 24.0, THRUST_BASE_WIDTH / 24.0)
		spr.position = Vector2(length * 0.5, 0.0)
	else:
		var radius: float = SWEEP_BASE_RADIUS * weapon_range * range_mul
		spr.scale = Vector2(radius / 12.0, radius / 12.0)
		spr.position = Vector2.ZERO


func _configure_shape() -> void:
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col == null:
		return
	var range_pct: float = 0.0
	if attribute_system != null:
		range_pct = attribute_system.get_attribute(GameEnums.Attribute.RANGE)
	var range_mul: float = 1.0 + range_pct / 100.0
	var weapon_range: float = 1.0
	if weapon != null and not weapon.range_value.is_empty():
		var t: int = clampi(tier, 0, weapon.range_value.size() - 1)
		weapon_range = float(weapon.range_value[t]) / 50.0  # baseline ~50px

	if attack_mode == AttackMode.THRUST:
		var rect := RectangleShape2D.new()
		var length: float = THRUST_BASE_LENGTH * weapon_range * range_mul
		var width: float = THRUST_BASE_WIDTH
		rect.size = Vector2(length, width)
		col.shape = rect
		# Offset forward so the volume starts at the player's edge rather
		# than centring on the player.
		col.position = Vector2(length * 0.5, 0.0)
	else:
		var circ := CircleShape2D.new()
		circ.radius = SWEEP_BASE_RADIUS * weapon_range * range_mul
		col.shape = circ
		col.position = Vector2.ZERO


func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()


func _resolve_hits() -> void:
	# Collect every enemy whose body or hurtbox overlaps this volume.
	var hit: Dictionary = {}
	for body in get_overlapping_bodies():
		if body != null and body.is_in_group("enemies"):
			hit[body.get_instance_id()] = body
	for area in get_overlapping_areas():
		if area == null:
			continue
		if area.is_in_group("enemies"):
			hit[area.get_instance_id()] = area
		else:
			var owner_node: Node = area.get_parent()
			if owner_node != null and owner_node.is_in_group("enemies"):
				hit[owner_node.get_instance_id()] = owner_node

	print("[MELEE] Resolve hits at ", global_position, " mode=", attack_mode, " overlapping=", hit.size())

	for id in hit.keys():
		var node: Node = hit[id]
		if node == null or not is_instance_valid(node):
			continue
		_apply_damage(node)


func _apply_damage(node: Node) -> void:
	var is_crit: bool = randf() < crit_chance_total
	var dealt: float = damage
	if is_crit:
		dealt *= crit_multiplier
	print("[MELEE] Hit enemy: ", node.name, " damage=", dealt, " crit=", is_crit)
	if node.has_method("take_damage"):
		var kb_dir: Vector2 = Vector2.ZERO
		if knockback_force != 0.0 and node is Node2D:
			kb_dir = ((node as Node2D).global_position - global_position)
			if kb_dir.length_squared() < 0.0001:
				kb_dir = direction
			else:
				kb_dir = kb_dir.normalized()
		if knockback_force != 0.0:
			node.call("take_damage", dealt, kb_dir, knockback_force)
		else:
			node.call("take_damage", dealt)

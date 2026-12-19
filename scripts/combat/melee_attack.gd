class_name MeleeAttack
extends Area2D

# Short-lived hit volume produced by a melee weapon swing. Two flavours:
#   THRUST — long, narrow rectangle pointing at the target.
#   SWEEP  — circle around the player covering a 360° arc.
# The volume snapshots overlapping enemies on spawn, deals damage to
# every one of them, then frees itself after `lifetime` seconds.

const DEFAULT_LIFETIME: float = 0.2
const THRUST_BASE_WIDTH: float = 40.0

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

	# Resolve only in pausable physics ticks. SceneTree.physics_frame also fires behind modals.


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

	var reach := DamageCalculator.reach(weapon, tier, attrs)
	var col: CollisionShape2D = $CollisionShape2D
	var spr: Sprite2D = $Sprite2D
	spr.texture = SpriteGenerator.get_sprite("melee_slash")
	spr.modulate = Color("ffdb9077")
	if attack_mode == AttackMode.THRUST:
		var rect := RectangleShape2D.new()
		rect.size = Vector2(reach, THRUST_BASE_WIDTH)
		col.shape = rect
		col.position = Vector2(reach * 0.5, 0)
		spr.position = col.position
		spr.scale = rect.size / spr.texture.get_size()
	else:
		var circ := CircleShape2D.new()
		circ.radius = reach
		col.shape = circ
		spr.scale = Vector2.ONE * reach * 2.0 / spr.texture.get_width()
		spr.modulate.a = 0.2
	create_tween().tween_property(spr, "modulate:a", 0.0, lifetime)


func _physics_process(delta: float) -> void:
	if not _resolved:
		_resolve_hits()
		_resolved = true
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


	for id in hit.keys():
		var node: Node = hit[id]
		if node == null or not is_instance_valid(node):
			continue
		_apply_damage(node)


func _apply_damage(node: Node) -> void:
	var is_crit: bool = attribute_system.combat_rng.randf() < crit_chance_total
	var dealt: float = damage
	if is_crit:
		dealt *= crit_multiplier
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

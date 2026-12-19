class_name MeleeAttack
extends Area2D

# Short-lived hit volume produced by a melee weapon swing. Two flavours:
#   THRUST — long, narrow rectangle pointing at the target.
#   SWEEP  — circle around the player covering a 360° arc.
# Each swing resolves once. The coil only discharges to the four nearest enemies.

const DEFAULT_LIFETIME: float = 0.2
const THRUST_BASE_WIDTH: float = 40.0
const COIL_TARGETS := 4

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
var _effect_reach := 0.0
var _bolt_ends := PackedVector2Array()


func _ready() -> void:
	# 强制设置碰撞参数 (layer 4 = 武器, mask 2 = 敌人)。
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = true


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
		# 双刃共用一个贯穿中心的判定框，贴身的敌人也只结算一次。
		var two_sided := weapon.id == "twin_fang"
		rect.size = Vector2(reach * 2 if two_sided else reach, THRUST_BASE_WIDTH)
		col.shape = rect
		col.position = Vector2.ZERO if two_sided else Vector2(reach * 0.5, 0)
		spr.position = col.position
		spr.scale = rect.size / spr.texture.get_size()
	else:
		var circ := CircleShape2D.new()
		circ.radius = reach
		col.shape = circ
		spr.scale = Vector2.ONE * reach * 2.0 / spr.texture.get_width()
		spr.modulate.a = 0.2
	if weapon.id in ["twin_fang", "riot_shield", "frost_bell", "tesla_coil"]:
		spr.hide()
		_effect_reach = reach
		queue_redraw()
	else:
		create_tween().tween_property(spr, "modulate:a", 0.0, lifetime)


func _physics_process(delta: float) -> void:
	# SceneTree.physics_frame also fires behind modals, so resolve on a pausable tick.
	if not _resolved:
		_resolve_hits()
		_resolved = true
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
	elif _effect_reach > 0.0:
		queue_redraw()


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

	var targets := hit.values()
	if weapon.id == "tesla_coil":
		targets.sort_custom(_closer)
		targets = targets.slice(0, COIL_TARGETS)
	for node in targets:
		if node == null or not is_instance_valid(node):
			continue
		if weapon.id == "tesla_coil":
			# 固定命中点，目标死亡或被击退后仍能看到这一击。
			_bolt_ends.append(to_local(node.global_position))
		_apply_damage(node)
		if weapon.id == "frost_bell" and node is EnemyBase:
			node.apply_frost()


func _closer(a: Node2D, b: Node2D) -> bool:
	var da := global_position.distance_squared_to(a.global_position)
	var db := global_position.distance_squared_to(b.global_position)
	# 等距时依照场景顺序，避免碰撞回调顺序左右选敌。
	return b.is_greater_than(a) if da == db else da < db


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


func _draw() -> void:
	if _effect_reach <= 0.0:
		return
	var progress := clampf(elapsed / lifetime, 0, 1)
	var alpha := 1.0 - progress * progress
	var radius := _effect_reach * lerpf(0.55, 1.0, minf(1, progress * 3))
	match weapon.id:
		"twin_fang":
			for side in [-1, 1]:
				var tip := Vector2(side * radius, 0)
				var wing := Vector2(0, side * 11)
				var blade := PackedVector2Array([tip * 0.16, tip * 0.54 + wing,
					tip, tip * 0.66 - wing * 0.5])
				draw_colored_polygon(blade, Color(Color("#ff7979"), alpha * 0.75))
				draw_line(tip * 0.3, tip, Color(Color("#ffefd1"), alpha), 3)
		"riot_shield":
			var gold := Color(Color("#ffcb58"), alpha)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, gold, 4)
			for i in 8:
				var n := Vector2.from_angle(i * PI / 4)
				var side := n.orthogonal() * 8
				var edge := n * (radius - 9)
				draw_polyline(PackedVector2Array([edge - side, n * radius, edge + side]), gold, 3)
		"frost_bell":
			var ice := Color(Color("#80efff"), alpha)
			draw_circle(Vector2.ZERO, radius, Color(ice, alpha * 0.10))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, ice, 2)
			for i in 6:
				var n := Vector2.from_angle(i * PI / 3)
				var side := n.orthogonal() * 4
				var edge := n * radius
				draw_colored_polygon(PackedVector2Array([edge - side, edge + n * 8,
					edge + side, edge - n * 10]), ice)
		"tesla_coil":
			for tip in _bolt_ends:
				var side := tip.normalized().orthogonal() * (7 if progress < 0.4 else -5)
				var bolt := PackedVector2Array([Vector2.ZERO, tip * 0.32 + side,
					tip * 0.54 - side, tip * 0.78 + side, tip])
				draw_polyline(bolt, Color(Color("#925bff"), alpha * 0.75), 6)
				draw_polyline(bolt, Color(Color("#fff4ff"), alpha), 2)
				draw_circle(tip, 4, Color(Color("#d2afff"), alpha))

class_name MeleeAttack
extends Area2D

# Short-lived hit volume produced by a melee weapon swing. Two flavours:
#   THRUST — long, narrow rectangle pointing at the target.
#   SWEEP  — circle around the player covering a 360° arc.
# Each swing resolves once. The coil only discharges to the four nearest enemies.

const DEFAULT_LIFETIME: float = 0.2
const THRUST_BASE_WIDTH: float = 40.0
const COIL_TARGETS := 4
const DogRunner = preload("res://scripts/ui/dog_runner.gd")
const PAWS := ["fist", "snow_claw"]
const EXTENSIONS := ["fist", "snow_claw", "spring_bone"]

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
var _contact_time := 0.0
var striker: DogRunner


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
	# 瞄准向量和射程均以世界坐标传入。即使挂在会移动、旋转的后备父节点上，
	# 此次判定与残影也应留在挥击点，不继承它随后产生的位移、角度或缩放。
	var origin := global_position
	top_level = true
	global_transform = Transform2D(direction.angle(), origin)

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
	# 高攻速时让所有近战残影在下一次出手前收尽，不改变攻击冷却与命中帧。
	lifetime = minf(lifetime, DamageCalculator.cooldown(weapon, tier, attrs))
	var col: CollisionShape2D = $CollisionShape2D
	var spr: Sprite2D = $Sprite2D
	z_index = -2 # 位于熔印和敌方施法提示之下。
	spr.texture = SpriteGenerator.get_sprite("melee_slash")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.hide()
	if attack_mode == AttackMode.THRUST:
		var rect := RectangleShape2D.new()
		if weapon.id in EXTENSIONS:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# 双刃共用一个贯穿中心的判定框，贴身的敌人也只结算一次。
		var two_sided := weapon.id == "twin_fang"
		rect.size = Vector2(reach * 2 if two_sided else reach, THRUST_BASE_WIDTH)
		col.shape = rect
		col.position = Vector2.ZERO if two_sided else Vector2(reach * 0.5, 0)
	else:
		var circ := CircleShape2D.new()
		circ.radius = reach
		col.shape = circ
		if weapon.id == "sword" or weapon.id == "circular_saw":
			spr.scale = Vector2.ONE * reach * 2.0 / spr.texture.get_width()
	_effect_reach = reach
	queue_redraw()


func _physics_process(delta: float) -> void:
	# SceneTree.physics_frame also fires behind modals, so resolve on a pausable tick.
	if not _resolved:
		_resolve_hits()
		# 命中只结算一次，后续残影不再维护物理重叠。
		$CollisionShape2D.disabled = true
		_resolved = true
		_contact_time = delta
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
	elif _effect_reach > 0.0:
		if weapon.id == "sword" or weapon.id == "circular_saw":
			# 刀光与环扫共用物理相位，命中时正对目标，随后只保留扫过的余光。
			var phase := _strike_phase()
			var slash: Sprite2D = $Sprite2D
			slash.show()
			slash.rotation = 1.85 * phase * (2.0 - phase)
			slash.modulate = Color(Color.WHITE, 0.75 * (1.0 - phase))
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
		# 树单独结算，不占电磁线圈的四个敌人名额，也不触发暴击和吸血。
		if area.is_in_group("snack_trees"):
			if not area.is_queued_for_deletion() and area.current_hp > 0:
				if weapon.id in ["tesla_coil", "storm_lantern"]:
					_bolt_ends.append(to_local(area.global_position))
				area.take_damage(damage)
		elif area.is_in_group("enemies"):
			hit[area.get_instance_id()] = area
		else:
			var owner_node: Node = area.get_parent()
			if owner_node != null and owner_node.is_in_group("enemies"):
				hit[owner_node.get_instance_id()] = owner_node

	var targets := hit.values()
	if weapon.id in ["tesla_coil", "storm_lantern"]:
		targets.sort_custom(_closer)
		targets = targets.slice(0, 6 if weapon.id == "storm_lantern" else COIL_TARGETS)
	for node in targets:
		if node == null or not is_instance_valid(node):
			continue
		if weapon.id in ["tesla_coil", "storm_lantern"]:
			# 固定命中点，目标死亡或被击退后仍能看到这一击。
			_bolt_ends.append(to_local(node.global_position))
		_apply_damage(node)
		if weapon.id in ["frost_bell", "snow_claw", "storm_lantern"] and node is EnemyBase:
			node.apply_frost()


func _closer(a: Node2D, b: Node2D) -> bool:
	var da := global_position.distance_squared_to(a.global_position)
	var db := global_position.distance_squared_to(b.global_position)
	# 等距时依照场景顺序，避免碰撞回调顺序左右选敌。
	return b.is_greater_than(a) if da == db else da < db


func _apply_damage(node: Node) -> void:
	var is_crit: bool = attribute_system.combat_rng.randf() < crit_chance_total
	var dealt: float = damage
	if weapon.id == "moon_fang" and node is EnemyBase and node.current_hp * 2 <= node.max_hp:
		dealt *= 1.5
	elif weapon.id == "coil_hook" and to_local(node.global_position).x >= _effect_reach * 0.7:
		dealt *= 1.35
	if is_crit:
		dealt *= crit_multiplier
	if not node.has_method("take_damage"):
		return
	var kb_dir := Vector2.ZERO
	if node is Node2D:
		kb_dir = node.global_position - global_position
		kb_dir = direction if kb_dir.length_squared() < 0.0001 else kb_dir.normalized()
	if node is EnemyBase:
		node.take_weapon_hit(dealt, kb_dir, knockback_force, is_crit, weapon.id)
	elif knockback_force != 0.0:
		node.call("take_damage", dealt, kb_dir, knockback_force)
	else:
		node.call("take_damage", dealt)


func _draw() -> void:
	if _effect_reach <= 0.0:
		return
	if weapon.id in EXTENSIONS:
		# 爪痕留在实际命中线上，只有收爪的腕部和弹簧根部跟着狗狗走。
		var center := Vector2.ZERO
		var wrist := Vector2.ZERO
		if is_instance_valid(striker):
			if weapon.id == "spring_bone":
				center = to_local(striker.global_position)
			else:
				wrist = to_local(striker.to_global(striker.paws[3]))
		draw_extension(self, weapon.id, center, wrist, Vector2(_effect_reach, 0), _strike_phase())
		return
	# 突刺、环扫和元素波都是单次全范围判定。第一拍就绘至判定边界，
	# 避免出现远端敌人先受伤、光效慢半拍才赶到的“飞行”假象。
	if not _resolved:
		return
	var progress := _strike_phase()
	var alpha := 1.0 - smoothstep(0.2, 1.0, progress)
	var radius := _effect_reach
	if attack_mode == AttackMode.THRUST:
		_thrust(radius, progress, alpha)
		if weapon.id == "twin_fang":
			draw_set_transform(Vector2.ZERO, PI)
			_thrust(radius, progress, alpha)
	elif weapon.id in ["tesla_coil", "storm_lantern"]:
		_bolts(progress, alpha)
	elif weapon.id in ["frost_bell", "torch"]:
		_wave(radius, progress, alpha)
	else:
		_sweep(radius, progress, alpha)


func _strike_phase() -> float:
	# 物理判定前抬爪，首次判定时正好触及目标，之后做跟随与回收动作。
	return inverse_lerp(_contact_time, lifetime, elapsed) if _resolved else -0.5


# 选武器时放慢同一组关节动作。phase < 0 为抬爪，0 为命中，1 为收回。
static func draw_extension(canvas: CanvasItem, id: String, center: Vector2, wrist: Vector2, end: Vector2, phase: float) -> void:
	if phase <= -1.0 or phase >= 1.0:
		return
	var extend := smoothstep(-1, 0, phase) * (1.0 - smoothstep(0.18, 0.96, phase))
	var fade := smoothstep(-1, -0.6, phase) * (1.0 - smoothstep(0.68, 1, phase))
	if id == "spring_bone":
		_spring(canvas, center, end, extend, fade)
		return
	var snow := id == "snow_claw"
	if phase >= 0:
		_scratches(canvas, center, end, snow, phase)
	# 爪痕延伸到突刺判定末端，前肢只伸到肩前，射程升级不会把腿拉长。
	var pad := wrist.lerp(center + Vector2(39, 0), extend) + Vector2(0, 15 * sin(phase * PI))
	var bend := wrist.lerp(pad, 0.54) + Vector2(-3, 7 - 5 * extend)
	var arm := PackedVector2Array([wrist, bend, pad])
	canvas.draw_polyline(arm, Color("251b34",fade), 10, true)
	canvas.draw_polyline(arm, Color("cdefff" if snow else "ffca83",fade), 7, true)
	var palm := SpriteGenerator.get_sprite("icon_" + id)
	canvas.draw_set_transform(pad, PI * 0.5 + 0.8 * sin(phase * PI))
	canvas.draw_texture_rect(palm, Rect2(-16,-16,32,32), false, Color(Color.WHITE, fade))
	canvas.draw_set_transform(Vector2.ZERO)


static func _scratches(canvas: CanvasItem, shoulder: Vector2, end: Vector2, snow: bool, phase: float) -> void:
	var alpha := 1.0 - smoothstep(0.08, 0.90, phase)
	var glow := Color("64dfff" if snow else "ff9a3d", 0.84 * alpha)
	for i in [-1, 0, 1]:
		var tip := end + Vector2(-absf(i) * 6, i * 10 + phase * 8)
		var from := shoulder + Vector2(27 + absf(i) * 6, i * 10 - 11)
		var mid := from.lerp(tip, 0.56) + Vector2(0, -7)
		var path := PackedVector2Array()
		for j in 9:
			var t := lerpf(phase * 0.84, 1.0, j / 8.0)
			path.append(from.lerp(mid, t).lerp(mid.lerp(tip, t), t))
		canvas.draw_polyline(path, glow, 5, true)
		canvas.draw_polyline(path, Color(Color.WHITE,alpha), 2, true)
		if snow:
			var p := tip + Vector2(-8, i * (3 + 10 * phase))
			var ice := PackedVector2Array([p + Vector2.UP * 6, p + Vector2.RIGHT * 3, p + Vector2.DOWN * 6, p + Vector2.LEFT * 3])
			canvas.draw_colored_polygon(ice, Color("d5ffff",alpha))


static func _spring(canvas: CanvasItem, origin: Vector2, end: Vector2, extend: float, fade: float) -> void:
	var tip := (origin + Vector2(20,0)).lerp(end - Vector2(11,0), extend)
	var coil := PackedVector2Array([origin])
	for i in 10:
		coil.append(origin.lerp(tip, (i+1)/11.0) + Vector2(0, 6 if i%2 else -6))
	coil.append(tip)
	canvas.draw_polyline(coil, Color("251b34",fade), 6, true)
	canvas.draw_polyline(coil, Color("aacfe7",fade), 3, true)
	for outline in [true,false]:
		var tint := Color("251b34" if outline else "ffedc6",fade)
		canvas.draw_line(tip + Vector2(0,-11), tip + Vector2(0,11), tint, 14 if outline else 10, true)
		for dx in [-4,4]:
			for dy in [-11,11]:
				canvas.draw_circle(tip + Vector2(dx,dy), 7 if outline else 5, tint, true, -1, true)


func _thrust(radius: float, t: float, alpha: float) -> void:
	var color := Color("8eeaff")
	match weapon.id:
		"twin_fang": color = Color("c9a4ff")
		"wrench", "impact_drill": color = Color("ffe58d")
	var tip := Vector2(radius, 0)
	var start := tip * (0.17 + 0.45 * t)
	if weapon.id == "impact_drill":
		for i in 4:
			var p := tip * (0.49 + i * 0.14)
			var offset := Vector2(4, (11 - 2 * i) * cos(t * 14.0 + i * 0.9))
			draw_line(p - offset, p + offset, Color(color, 0.8 * alpha), 4, true)
	elif weapon.id == "coil_hook":
		draw_line(tip * 0.70, tip, Color("58ffee", alpha), 8, true)
		for sign_y in [-1, 1]:
			draw_polyline(PackedVector2Array([tip - Vector2(16, 0), tip + Vector2(-6, sign_y * 9),
					tip + Vector2(0, sign_y * 5)]), Color("ff706e" if sign_y == 1 else "65d6ff", alpha), 5, true)
	elif weapon.id == "wrench":
		# 扳手是前送的开口钳头，区别于短匕首的尖刃和冲击钻的螺纹。
		for sign_y in [-1, 1]:
			draw_polyline(PackedVector2Array([tip - Vector2(18, 0),
					tip + Vector2(-11, sign_y * 10), tip + Vector2(-2, sign_y * 10)]),
					Color(color, alpha), 5, true)
		tip -= Vector2(18, 0)
	else:
		var wing := Vector2(0, 10 if weapon.id != "knife" else 6)
		draw_colored_polygon(PackedVector2Array([start, tip * 0.74 - wing, tip,
				tip * 0.66 + wing * 0.7]), Color(color, alpha * 0.62))
		draw_line(tip * 0.36 - wing, tip * 0.70 - wing, Color(color, 0.7 * alpha), 2, true)
	draw_line(start, tip, Color(color, 0.35 * alpha), 8, true)
	draw_line(start, tip, Color(Color.WHITE, 0.93 * alpha), 2.6, true)


func _sweep(radius: float, t: float, alpha: float) -> void:
	var heavy := weapon.id == "hammer" or weapon.id == "riot_shield"
	var saw := weapon.id == "circular_saw"
	var rim := Color("ffda77" if heavy else "9dfcff", 0.82 * alpha)
	var count := 12 if saw else 8
	var sector := TAU / count
	for i in count:
		var a := sector * i + (t * 1.9 if not heavy else 0.0)
		var n := Vector2.from_angle(a)
		var p := n * radius
		var side := n.orthogonal()
		draw_arc(Vector2.ZERO, radius, a, a + sector * 0.77, 12, rim, 3 if heavy else 1.5, true)
		if weapon.id == "moon_fang" and i % 2 == 0:
			draw_arc(Vector2.ZERO, radius - 5, a, a + sector * 0.94, 14, Color("fff1ac", alpha), 5, true)
			draw_line(p, p * 0.87 - side * 7, Color("b29bff", alpha), 3, true)
		elif weapon.id == "chain_leash" and i == 0:
			draw_line(Vector2.ZERO, p, Color("9fc7e6", alpha), 3, true)
			draw_circle(p, 7, Color("ffbc63", alpha), true, -1, true)
		elif weapon.id == "riot_shield":
			var edge := p - n * 9
			draw_polyline(PackedVector2Array([edge - side * 7, p, edge + side * 7]), rim, 3, true)
		elif weapon.id == "hammer":
			draw_line(p * 0.57, p * 0.92, rim, 4 if i % 2 == 0 else 2, true)
		elif saw:
			draw_colored_polygon(PackedVector2Array([p, p - n * 9, p - n * 10 + side * 12]), rim)


func _wave(radius: float, t: float, alpha: float) -> void:
	var frost := weapon.id == "frost_bell"
	var rim := Color("76ecff" if frost else "ffbb52", 0.83 * alpha)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 80, rim, 1.6, true)
	for i in 8:
		var a := i * PI * 0.25 + (0.14 if frost else 0.82) * t
		var n := Vector2.from_angle(a)
		var side := n.orthogonal()
		var p := n * (radius - 7)
		draw_arc(Vector2.ZERO, radius - 8, a, a + 0.48, 16, Color(rim, alpha * 0.28), 6, true)
		if frost:
			for sign_y in [-1, 1]:
				draw_colored_polygon(PackedVector2Array([p + n * 7, p + side * 7 * sign_y - n * 2, p - n * 19]),
						rim if sign_y < 0 else Color(Color.WHITE, alpha))
		else:
			draw_circle(p, 5.5, rim, true, -1, true)
			draw_colored_polygon(PackedVector2Array([p - n * 6, p + n * 5, p - side * 17 - n * 13]), rim)
			draw_circle(p, 2.6, Color(Color.WHITE, alpha), true, -1, true)


func _bolts(t: float, alpha: float) -> void:
	# 只画真实命中的目标。闪烁取自时间，不从战斗随机序列抽样。
	for tip in _bolt_ends:
		var side := tip.normalized().orthogonal() * minf(8, tip.length() * 0.15)
		var bend := side * cos(t * TAU + tip.angle())
		var arc := PackedVector2Array([Vector2.ZERO, tip * 0.28 + bend, tip * 0.42 - side,
				tip * 0.59 + side, tip * 0.77 - bend, tip])
		draw_polyline(arc, Color("845bff", alpha * 0.37), 9, true)
		draw_polyline(arc, Color("af87ff", alpha * 0.83), 4, true)
		draw_polyline(arc, Color(Color.WHITE, alpha), 1.6, true)
		draw_circle(tip, 4, Color("eddfff", alpha), true, -1, true)

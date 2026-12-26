class_name MeleeAttack
extends Area2D

# 突刺和环扫都在第一物理帧一次结算。后续的回腕、反弹和旋转不再造成伤害。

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
var _swipe_side := 1.0
var _paw := 3
var _hammer_hit := Vector2.INF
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
		if attribute_system.crew_id == &"dachshund" and weapon.damage_scaling == WeaponData.DamageScaling.ENGINEERING:
			knockback_force *= 1.0 + CharacterSystem.SPRING_PUSH / 100.0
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
		# 左右交错挥，同帧两把爪也能分开读。不消耗暴击或掉落的随机序列。
		if weapon.id in PAWS and is_instance_valid(striker):
			_paw = striker.striking_paw
			_swipe_side = striker.get_meta(&"next_swipe_side", 1.0)
			striker.set_meta(&"next_swipe_side", -_swipe_side)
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
			slash.rotation = _sweep_angle(phase)
			slash.modulate = Color(Color.WHITE, 0.75 * (1.0 - phase))
		queue_redraw()


func _resolve_hits() -> void:
	# Collect every enemy whose body or hurtbox overlaps this volume.
	var hit: Dictionary[Node2D, bool] = {}
	var lightning := weapon.id in ["tesla_coil", "storm_lantern"]
	for body in get_overlapping_bodies():
		if body != null and body.is_in_group("enemies") and not body.is_queued_for_deletion():
			hit[body] = true
	for area in get_overlapping_areas():
		if area == null or area.is_queued_for_deletion():
			continue
		# 空投单独结算，不占电磁线圈的四个敌人名额，也不触发暴击和吸血。
		if area.is_in_group("snack_trees"):
			if area.current_hp > 0:
				if lightning:
					_bolt_ends.append(to_local(area.global_position))
				elif weapon.id == "hammer":
					_mark_slam(area.global_position)
				area.take_damage(damage)
			continue
		# 本体与子受击区同帧重叠时只占一个名额。已经排队移除的本体不能截断电弧。
		var owner_node := area.get_parent() as Node2D
		if owner_node and owner_node.is_in_group("enemies"):
			if not owner_node.is_queued_for_deletion():
				hit[owner_node] = true
		elif area.is_in_group("enemies"):
			hit[area] = true

	var chill := weapon.id in ["frost_bell", "snow_claw", "storm_lantern"]
	var targets := _bolt_targets(hit) if lightning else _swing_targets(hit)
	for node: Node2D in targets:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if lightning:
			# 固定命中点，目标死亡或被击退后仍能看到这一击。
			_bolt_ends.append(to_local(node.global_position))
		elif weapon.id == "hammer":
			_mark_slam(node.global_position)
		_apply_damage(node)
		if chill and node is EnemyBase:
			node.apply_frost()


# 物理重叠的返回顺序会变。普通挥击按场景顺序分配暴击，63 怪实测从 14 个目标起遍历敌人组更快。
func _swing_targets(hit: Dictionary[Node2D, bool]) -> Array[Node2D]:
	if hit.size() >= 14:
		var ordered: Array[Node2D] = []
		for node in get_tree().get_nodes_in_group("enemies"):
			if hit.has(node):
				ordered.append(node)
		return ordered
	var targets := hit.keys()
	if targets.size() == 2:
		if targets[0].is_greater_than(targets[1]):
			targets.reverse()
	elif targets.size() > 2:
		targets.sort_custom(func(a: Node2D, b: Node2D) -> bool: return b.is_greater_than(a))
	return targets


func _mark_slam(world_pos: Vector2) -> void:
	# 锤头朝着最近的目标砸下。只保留一个落点，围攻时不叠加多重击地效果。
	var point := to_local(world_pos)
	if point.length_squared() < _hammer_hit.length_squared():
		_hammer_hit = point.limit_length(_effect_reach)


# 电弧最多命中六只，只保留有名额的目标。每只取一次距离，等距仍按场景顺序。
func _bolt_targets(hit: Dictionary[Node2D, bool]) -> Array[Node2D]:
	if hit.size() <= 1:
		return hit.keys()
	var limit := 6 if weapon.id == "storm_lantern" else COIL_TARGETS
	var targets: Array[Node2D] = []
	var distances: Array[float] = []
	var origin := global_position
	for node: Node2D in hit:
		var d := origin.distance_squared_to(node.global_position)
		var at := targets.size()
		while at > 0:
			var prev := distances[at - 1]
			if d > prev or (d == prev and not targets[at - 1].is_greater_than(node)):
				break
			at -= 1
		if at == limit:
			continue
		if targets.size() == limit:
			targets.pop_back()
			distances.pop_back()
		targets.insert(at, node)
		distances.insert(at, d)
	return targets


func _apply_damage(node: Node) -> void:
	var is_crit: bool = attribute_system.combat_rng.randf() < crit_chance_total
	var dealt: float = damage
	if weapon.id == "moon_fang" and node is EnemyBase and node.current_hp * 2 <= node.max_hp:
		dealt *= 1.5
	elif weapon.id == "coil_hook" and to_local(node.global_position).x >= _effect_reach * 0.7:
		dealt *= 1.35
	if is_crit:
		dealt *= crit_multiplier
	if not node is EnemyBase and not node.has_method("take_damage"):
		return
	var kb_dir := Vector2.ZERO
	if node is Node2D:
		kb_dir = node.global_position - global_position
		kb_dir = direction if kb_dir.length_squared() < 0.0001 else kb_dir.normalized()
	if node is EnemyBase:
		# 减速在本次伤害结算后施加，开场第一爪不会提前吃到追击加成。
		if attribute_system.crew_id == &"xiaoxue" and node.is_chilled() and weapon.damage_scaling == WeaponData.DamageScaling.MELEE_DMG:
			dealt *= 1.0 + CharacterSystem.CHASE_BONUS / 100.0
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
				wrist = to_local(striker.to_global(striker.paws[_paw]))
		_extension(self, weapon.id, center, wrist, Vector2(_effect_reach, 0), _strike_phase(), _swipe_side)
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
	_extension(canvas, id, center, wrist, end, phase, 1.0)


static func _extension(canvas: CanvasItem, id: String, center: Vector2, wrist: Vector2, end: Vector2, phase: float, side: float) -> void:
	if phase <= -1.0 or phase >= 1.0:
		return
	var fade := smoothstep(-1, -0.6, phase) * (1.0 - smoothstep(0.68, 1, phase))
	if id == "spring_bone":
		# 先压缩，回程末尾弹起一次，骨头只在接触帧到达最远端。
		var extend := smoothstep(-1, 0, phase) * (1.0 - smoothstep(0.08, 0.66, phase))
		extend += 0.10 * sin(PI * smoothstep(0.66, 1, phase))
		_spring(canvas, center, end, extend, fade)
		return
	var snow := id == "snow_claw"
	if phase >= 0:
		_scratches(canvas, center, end, snow, phase, side)
	# 腕部随角色，爪痕留在原地。高速转身时限制臂长，避免从旧判定点拉出长腿。
	var extend := smoothstep(-1, 0, phase) * (1.0 - smoothstep(0.10, 0.86, phase))
	var twist := side * sin(phase * PI) * fade
	var push := center + Vector2(41, 16 * twist) - wrist
	var pad := wrist + push.limit_length(38.0) * extend
	var bend := wrist.lerp(pad, 0.54) + Vector2(-3, side * (7 - 5 * extend))
	var arm := PackedVector2Array([wrist, bend, pad])
	canvas.draw_polyline(arm, Color("251b34",fade), 10, true)
	canvas.draw_polyline(arm, Color("cdefff" if snow else "ffca83",fade), 7, true)
	var palm := SpriteGenerator.get_sprite("icon_" + id)
	var squash := 0.16 * (1.0 - smoothstep(0, 0.26, absf(phase)))
	canvas.draw_set_transform(pad, PI * 0.5 + twist, Vector2(1.0 + squash, 1.0 - squash))
	canvas.draw_texture_rect(palm, Rect2(-16,-16,32,32), false, Color(Color.WHITE, fade))
	canvas.draw_set_transform(Vector2.ZERO)


static func _scratches(canvas: CanvasItem, shoulder: Vector2, end: Vector2, snow: bool, phase: float, side: float) -> void:
	var alpha := 1.0 - smoothstep(0.08, 0.90, phase)
	if alpha <= 0:
		return
	var glow := Color("64dfff" if snow else "ff9a3d", 0.84 * alpha)
	var wave := side * smoothstep(0.0, 0.57, phase)
	for i in [-1, 0, 1]:
		# 外侧两道略短。三道曲线的控制点都留在 40px 宽的突刺带内。
		var tip := end + Vector2(-absf(i) * 7, i * 10 + wave * 7)
		var from := shoulder + Vector2(24 + absf(i) * 6, i * 9 - 6 * side + 8 * wave)
		var mid := from.lerp(tip, 0.56) + Vector2(0, -6 * side + 6 * wave)
		var path := PackedVector2Array()
		for j in 6:
			var t := lerpf(phase * 0.9, 1.0, j / 5.0)
			path.append(from.lerp(mid, t).lerp(mid.lerp(tip, t), t))
		canvas.draw_polyline(path, glow, 6 - 3 * phase, true)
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


func _thrust_extension(t: float) -> float:
	# 冲击钻短振，磁力钩在增伤区短暂停住，匕首收得最快。
	match weapon.id:
		"impact_drill":
			return (1.0 - 0.06 * absf(sin(t * TAU * 3))) * (1.0 - smoothstep(0.44, 0.94, t))
		"coil_hook":
			return 1.0 - smoothstep(0.22, 0.94, t)
		"knife":
			return 1.0 - smoothstep(0.08, 0.60, t)
		_:
			return 1.0 - smoothstep(0.12, 0.83, t)


func _thrust(radius: float, t: float, alpha: float) -> void:
	var extend := _thrust_extension(t)
	if extend <= 0.0:
		return
	alpha *= smoothstep(0, 0.4, extend)
	var color := Color("8eeaff")
	match weapon.id:
		"twin_fang": color = Color("c9a4ff")
		"wrench", "impact_drill": color = Color("ffe58d")
	var tip := Vector2(lerpf(30, radius, extend), 0)
	var start := tip * 0.17
	if weapon.id == "impact_drill":
		for i in 4:
			var p := tip * (0.49 + i * 0.14)
			var offset := Vector2(4, (11 - 2 * i) * cos(t * 18.0 + i * 0.9))
			draw_line(p - offset, p + offset, Color(color, 0.8 * alpha), 4, true)
	elif weapon.id == "coil_hook":
		# 高亮停在真正触发增伤的末段，钩子收回时不暗示近身也有增伤。
		if t < 0.36:
			draw_line(Vector2(radius * 0.70, 0), Vector2(radius, 0),
					Color("58ffee", alpha * (1 - smoothstep(0.14, 0.36, t))), 8, true)
		var opening := lerpf(3, 10, extend)
		for sign_y in [-1, 1]:
			draw_polyline(PackedVector2Array([tip - Vector2(16, 0), tip + Vector2(-6, sign_y * opening),
					tip + Vector2(0, sign_y * opening * 0.58)]), Color("ff706e" if sign_y == 1 else "65d6ff", alpha), 5, true)
	elif weapon.id == "wrench":
		# 扳手是前送的开口钳头，区别于短匕首的尖刃和冲击钻的螺纹。
		for sign_y in [-1, 1]:
			draw_polyline(PackedVector2Array([tip - Vector2(18, 0),
					tip + Vector2(-11, sign_y * 10), tip + Vector2(-2, sign_y * 10)]),
					Color(color, alpha), 5, true)
		tip -= Vector2(18, 0)
	else:
		var wing := Vector2(0, 10 if weapon.id != "knife" else 6)
		var edge := tip - Vector2(minf(32.0, tip.x * 0.31), 0)
		var heel := tip.lerp(edge, 1.6) if weapon.id == "spear" else start
		draw_colored_polygon(PackedVector2Array([heel, edge - wing, tip,
				edge + wing * 0.7]), Color(color, alpha * 0.70))
		draw_line(tip * 0.36 - wing, edge - wing, Color(color, 0.7 * alpha), 2, true)
	draw_line(start, tip, Color(color, 0.35 * alpha), 8, true)
	draw_line(start, tip, Color(Color.WHITE, 0.93 * alpha), 2.6, true)


func _sweep_angle(t: float) -> float:
	if weapon.id == "circular_saw":
		return TAU * t * (1.04 - 0.3 * t)
	# 普通横扫对齐环绕图标的 106° 转腕，末段转为收势。
	var turn := minf(1.0, t / 0.70)
	return deg_to_rad(106) * turn * (2.0 - turn)


func _sweep(radius: float, t: float, alpha: float) -> void:
	if weapon.id == "hammer" or weapon.id == "riot_shield":
		_slam(radius, t, alpha)
		return
	var angle := _sweep_angle(t)
	var moon := weapon.id == "moon_fang"
	var saw := weapon.id == "circular_saw"
	var rim := Color("b29bff" if moon else "9dfcff", 0.76 * alpha)
	# 外边界表示本次全圆判定，内侧半月与锯齿表示运动方向。
	draw_arc(Vector2.ZERO, radius, 0, TAU, 52, Color(rim, alpha * 0.42), 1.6, true)
	if saw:
		# 齿尖本身是三角形。复用三点，直接提交，省去逐齿分配和多边形剖分。
		var tooth := PackedVector2Array()
		tooth.resize(3)
		var ink := PackedColorArray([rim, rim, rim])
		var uv := PackedVector2Array()
		for i in 10:
			var n := Vector2.from_angle(angle + i * TAU / 10)
			var edge := n * (radius - 10)
			tooth[0] = n * radius
			tooth[1] = edge
			tooth[2] = edge + n.orthogonal() * 13
			draw_primitive(tooth, ink, uv)
	elif weapon.id == "chain_leash":
		var n := Vector2.from_angle(angle)
		var p := n * (radius - 8)
		draw_dashed_line(Vector2.ZERO, p, Color("b7ddec", alpha), 4, 7)
		draw_arc(Vector2.ZERO, radius - 8, angle - 1.35, angle, 16, Color("ffbc63", alpha * 0.52), 6, true)
		draw_circle(p, 8, Color("ffbc63", alpha), true, -1, true)
		draw_circle(p - n * 3, 3, Color("fff7da", alpha), true, -1, true)
	else:
		for i in (3 if moon else 2):
			var a := angle + i * (TAU / 3 if moon else PI)
			draw_arc(Vector2.ZERO, radius - 5, a - 1.68, a, 14, rim, 4, true)
			draw_arc(Vector2.ZERO, radius - 8, a - 0.9, a, 10, Color("fff1ac" if moon else "eeffff", alpha), 2, true)


func _slam(radius: float, t: float, alpha: float) -> void:
	var shield := weapon.id == "riot_shield"
	var rim := Color("a1dfff" if shield else "ffcc64", 0.88 * alpha)
	var spread := 1 - (1 - t) * (1 - t)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 52, rim, 3.4 - 2 * spread, true)
	for i in 8:
		var n := Vector2.from_angle(i * TAU / 8)
		var side := n.orthogonal()
		if shield:
			var p := n * (radius - 27 * (1 - spread))
			var edge := p - n * 10
			draw_polyline(PackedVector2Array([edge - side * 8, p, edge + side * 8]), rim, 3, true)
		else:
			var p := n * radius
			var start := p * (0.53 + spread * 0.3)
			draw_polyline(PackedVector2Array([start, start.lerp(p, 0.5) + side * 4, p]), rim, 3 if i % 2 == 0 else 1.5, true)
	if shield or not _hammer_hit.is_finite():
		return
	# 落锤时先压扁再散开，沿地面方向画。锁住受击点，不随敌人的击退飘移。
	draw_set_transform(_hammer_hit, -rotation, Vector2(1, 0.48 + 0.2 * spread))
	draw_arc(Vector2.ZERO, 13 + 20 * spread, 0, TAU, 24, Color("fff0c1", alpha), 6 - spread * 4, true)
	draw_set_transform(Vector2.ZERO)


func _wave(radius: float, t: float, alpha: float) -> void:
	var frost := weapon.id == "frost_bell"
	var rim := Color("76ecff" if frost else "ffbb52", 0.83 * alpha)
	var release := t * (2.0 - t)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 60, rim, 1.6, true)
	# 每瓣照旧先画内弧，再按原顺序叠三角形与高光。两片冰晶只更换侧顶点。
	var triangle := PackedVector2Array()
	triangle.resize(3)
	var white := Color(Color.WHITE, alpha)
	var ink := PackedColorArray([rim, rim, rim])
	var shine := PackedColorArray([white, white, white]) if frost else PackedColorArray()
	var uv := PackedVector2Array()
	var inner := Color(rim, alpha * 0.28)
	for i in 8:
		var a := i * PI * 0.25 + (0.10 if frost else 0.82) * release
		var n := Vector2.from_angle(a)
		var side := n.orthogonal()
		var p := n * (radius - 7 - 9 * release)
		draw_arc(Vector2.ZERO, radius - 8, a, a + 0.48, 9, inner, 6, true)
		if frost:
			var depth := (23 if i % 2 == 0 else 15) * (1 - 0.78 * release)
			triangle[0] = p + n * 7
			triangle[1] = p - side * 7 - n * 2
			triangle[2] = p - n * depth
			draw_primitive(triangle, ink, uv)
			triangle[1] = p + side * 7 - n * 2
			draw_primitive(triangle, shine, uv)
		else:
			triangle[0] = p - n * 7
			triangle[1] = p + n * 7
			triangle[2] = p - side * (25 - 18 * release) - n * (13 + 6 * sin(i * 3 + t * 8))
			draw_primitive(triangle, ink, uv)
			draw_circle(p, 2.6, white, true, -1, true)


func _bolts(t: float, alpha: float) -> void:
	# 只画真实命中的目标。闪烁取自时间，不从战斗随机序列抽样。
	var frost := weapon.id == "storm_lantern"
	var glow := Color("5ad8ff" if frost else "af87ff", alpha * 0.83)
	for tip in _bolt_ends:
		var side := tip.normalized().orthogonal() * minf(8, tip.length() * 0.15)
		var bend := side * cos(t * TAU + tip.angle())
		var arc := PackedVector2Array([Vector2.ZERO, tip * 0.28 + bend, tip * 0.42 - side,
				tip * 0.59 + side, tip * 0.77 - bend, tip])
		draw_polyline(arc, Color("845bff", alpha * 0.37), 9, true)
		draw_polyline(arc, glow, 4, true)
		draw_polyline(arc, Color(Color.WHITE, alpha), 1.6, true)
		if frost:
			var ice := Vector2(0, 9 - 5 * t)
			var edge := Vector2(4, 0)
			draw_colored_polygon(PackedVector2Array([tip + ice, tip + edge, tip - ice, tip - edge]), Color("d5ffff", alpha))
		else:
			draw_circle(tip, 4, Color("eddfff", alpha), true, -1, true)

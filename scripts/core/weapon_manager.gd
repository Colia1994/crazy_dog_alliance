class_name WeaponManager
extends Node2D

# Manages the player's weapon loadout (up to max_weapons slots).
# Each frame:
#   1. Refresh auto-aim on the first shot or aiming request of the physics step.
#   2. Tick each slot's cooldown.
#   3. When a slot is ready, fire and reset its cooldown.
# Effective cooldown = base_cooldown / (1 + ATTACK_SPEED% / 100).

signal weapon_fired(weapon_index: int)
signal weapon_added(weapon_data: WeaponData)
signal weapon_removed(index: int)
signal weapon_merged(index: int, new_tier: int)


# Internal weapon slot — kept as a nested class per spec to avoid an
# extra source file. Stores the weapon definition, its current tier and
# its private cooldown timer.
class WeaponSlot:
	var data: WeaponData
	var tier: int
	var cooldown_remaining: float = 0.0
	var kick_left := 0.0
	var kick_axis := Vector2.ZERO
	var kick_distance := 0.0

	func _init(weapon_data: WeaponData, weapon_tier: int = 0) -> void:
		data = weapon_data
		tier = weapon_tier


const TREE_AIM_DISTANCE_SQ := 135.0 * 135.0
var weapons: Array[WeaponSlot] = []
var max_weapons: int = 6
var attribute_system: AttributeSystem
# 只在本物理步需要瞄准或出手时找一次目标。下一步重新选取，不能沿用上一步的敌人。
var _aim_due := false
var target_enemy: Node2D:
	get:
		if _aim_due:
			_update_target()
		return target_enemy
	set(value):
		_aim_due = false
		target_enemy = value

# Optional auto-aim radius cap. 0 means "no cap" — pick the globally
# closest enemy regardless of distance.
@export var auto_aim_max_distance: float = 0.0

# 两轮六把霰弹枪。只复用默认的直射弹，特效弹与自定义场景自行管理寿命。
const DEFAULT_SHOT := preload("res://scenes/weapons/projectile.tscn")
const MAX_RESERVE := 36
var _reserve: Array[Projectile] = []
var projectile_scene: PackedScene = DEFAULT_SHOT
var melee_attack_scene: PackedScene = preload("res://scenes/weapons/melee_attack.tscn")

# ---------- 武器图标环绕显示 ----------
const IDLE_SCALE := 1.2

# 收纳和出手分开。利器只在换装时准备一个共用贴图的出手姿态，
# 避免从角色另一侧穿脸或绕过半圈才命中。
class OrbitIcon extends Sprite2D:
	var rest_scale := IDLE_SCALE
	var rest_alpha := 1.0
	var alignment := Vector2.ZERO
	var blade: Sprite2D
	var tilt := PI / 4
	var strike_angle := 0.0
	var strike_radius := 0.0
	var duration := 0.0
	var phase := 1.0
	var weight := 0.0

var weapon_sprites: Array[OrbitIcon] = []
const WEAPON_ORBIT_RADIUS: float = 30.0
# 武器图的 96×96 原稿中，发射轴在枪口中心。球、盘和雪球直接从投掷点离手。
const MUZZLES := {
	"whistle_dart":Vector2(88, 48), "star_bow":Vector2(88, 48), "gear_hound":Vector2(88, 48),
	"pistol":Vector2(87, 35), "revolver":Vector2(84, 31), "smg":Vector2(87, 40),
	"laser_gun":Vector2(85, 41), "rocket_launcher":Vector2(88, 40), "flamethrower":Vector2(81, 47),
	"crossbow":Vector2(88, 48), "shotgun":Vector2(85, 26.5), "rivet_gun":Vector2(85, 42),
}
const SHOTGUN_TILT := deg_to_rad(21.8)
# 弩与激光离膛更快，手抛物保留可跟随的飞行节奏。射程、穿透与冷却独立结算。
const LAUNCH_SPEED := {
	"pistol":680.0, "revolver":860.0, "smg":790.0, "shotgun":730.0, "laser_gun":1050.0,
	"rocket_launcher":570.0, "flamethrower":510.0, "crossbow":900.0, "rivet_gun":840.0,
	"whistle_dart":740.0, "star_bow":960.0, "gear_hound":650.0,
	"rubber_ball":600.0, "fetch_disc":640.0, "snowball":550.0, "ember_kite":580.0,
}
const RECOIL := {
	"smg":2.8, "laser_gun":2.0, "shotgun":8.0, "revolver":6.0,
	"rocket_launcher":9.0, "gear_hound":7.0, "rivet_gun":5.0,
}
const WEAPON_FIRE_RETURN_TIME: float = 0.1
const FLASH_TIME := 0.06
const ShotArt := preload("res://scripts/utils/shot_art.gd")
const SHOTGUN_SPREAD := deg_to_rad(14.0)
# 冷却中最暗亮度 (0=全黑, 1=全亮)。冷却刚重置时亮度 = COOLDOWN_MIN_BRIGHTNESS,
# 完全准备好时 = 1.0。
const COOLDOWN_MIN_BRIGHTNESS: float = 0.45


func _ready() -> void:
	# 进入场景后补建一次图标布局 —— 角色初始武器可能在 _ready 之前就被
	# add_weapon 进去了，那时候 add_child 会被静默忽略。
	_update_weapon_display()


# 改用 _physics_process: 与碰撞检测保持同帧节奏，避免渲染帧抖动导致冷却失常。
func _physics_process(delta: float) -> void:
	_aim_due = true
	_tick_weapons(delta)
	_update_sprite_states()


# ---------- Slot management ----------

func add_weapon(weapon_data: WeaponData, tier: int = 0) -> bool:
	if weapon_data == null:
		return false
	if weapons.size() >= max_weapons:
		return false
	var slot := WeaponSlot.new(weapon_data, tier)
	weapons.append(slot)
	weapon_added.emit(weapon_data)
	_update_weapon_display()
	return true


func remove_weapon(index: int) -> WeaponData:
	if index < 0 or index >= weapons.size():
		return null
	var removed_data: WeaponData = weapons[index].data
	weapons.remove_at(index)
	weapon_removed.emit(index)
	_update_weapon_display()
	return removed_data


# Upgrade the weapon at the given index by one tier (capped at 3 / Tier 4).
# Used by the shop's auto-merge-on-purchase flow.
func merge_weapon_at(index: int) -> bool:
	if index < 0 or index >= weapons.size() or weapons[index] == null:
		return false
	return upgrade_weapon_to(index, weapons[index].tier + 1)


# 宝箱直升与商店合成都只发布一次最终阶级，保留原槽位和套装件数。
func upgrade_weapon_to(index: int, tier: int) -> bool:
	if index < 0 or index >= weapons.size():
		return false
	var slot := weapons[index]
	if slot == null or slot.data == null:
		return false
	if tier <= slot.tier or tier > 3:
		return false
	slot.tier = tier
	slot.cooldown_remaining = 0.0
	weapon_merged.emit(index, slot.tier)
	return true


func get_weapon_count() -> int:
	return weapons.size()


func merge_partner(index: int) -> int:
	if index < 0 or index >= weapons.size():
		return -1
	var selected := weapons[index]
	if selected.data == null or selected.tier >= 3:
		return -1
	for i in weapons.size():
		var other := weapons[i]
		if i != index and other.data != null and other.data.id == selected.data.id and other.tier == selected.tier:
			return i
	return -1


# Combine two slots holding the same weapon at the same tier into a
# single slot one tier higher. Tier is capped at 3 (Tier 4).
func merge_weapons(index_a: int, index_b: int) -> bool:
	if index_a == index_b:
		return false
	if index_a < 0 or index_b < 0:
		return false
	if index_a >= weapons.size() or index_b >= weapons.size():
		return false
	var a := weapons[index_a]
	var b := weapons[index_b]
	if a.data == null or b.data == null:
		return false
	if a.data.id != b.data.id or a.tier != b.tier:
		return false
	if a.tier >= 3:
		return false
	a.tier += 1
	a.cooldown_remaining = 0.0
	# Remove the higher index first so the lower index stays valid.
	var hi: int = max(index_a, index_b)
	var lo: int = min(index_a, index_b)
	weapons.remove_at(hi)
	# index_a may have been the removed one — recompute the surviving slot's index.
	if hi == index_a:
		# We kept b (now at lo). Move the merged data onto it.
		weapons[lo] = a
	# Listeners must see the surviving weapon at its final tier in either order.
	weapon_removed.emit(hi)
	_update_weapon_display()
	return true


# ---------- Targeting ----------

func _update_target() -> void:
	target_enemy = null
	var scene := get_tree()
	var origin: Vector2 = global_position
	var closest: Node2D = null
	var closest_dist_sq: float = INF
	for e in scene.get_nodes_in_group("enemies"):
		var n := e as Node2D
		if not n:
			continue
		# Only inspect health on candidates that can beat the current target.
		var d := origin.distance_squared_to(n.global_position)
		if d < closest_dist_sq and not n.is_queued_for_deletion() and n.current_hp > 0:
			closest_dist_sq = d
			closest = n
	# 走近后才主动打开空投。等距时优先打怪，远处的空投不抢目标。
	if scene.has_group("snack_trees"):
		for tree in scene.get_nodes_in_group("snack_trees"):
			var d := origin.distance_squared_to(tree.global_position)
			if d > TREE_AIM_DISTANCE_SQ or d >= closest_dist_sq:
				continue
			if not tree.is_queued_for_deletion() and tree.current_hp > 0:
				closest_dist_sq = d
				closest = tree
	if closest == null:
		return
	if auto_aim_max_distance > 0.0:
		var max_sq: float = auto_aim_max_distance * auto_aim_max_distance
		if closest_dist_sq > max_sq:
			return
	target_enemy = closest


# ---------- Firing ----------

func _tick_weapons(delta: float) -> void:
	var recoiling := false
	for i in weapons.size():
		var slot := weapons[i]
		if slot == null or slot.data == null:
			continue
		if slot.kick_left > 0:
			slot.kick_left = slot.kick_left - delta if slot.kick_left > delta + 1e-9 else 0.0
			if i < weapon_sprites.size():
				var sprite := weapon_sprites[i]
				var base: Vector2 = sprite.get_meta("base_pos")
				var f := slot.kick_left / WEAPON_FIRE_RETURN_TIME
				sprite.position = base - slot.kick_axis * (slot.kick_distance * f * f)
				recoiling = true
		elif i < weapon_sprites.size() and weapon_sprites[i].phase < 1.0:
			_advance_icon(weapon_sprites[i], slot.data, delta)
		# 连射时保留冷却跨过当前物理帧的余量，避免每次开火都向上取整一帧。
		var remaining := slot.cooldown_remaining - delta if slot.cooldown_remaining > 0.0 else 0.0
		if remaining > 1e-9:
			slot.cooldown_remaining = remaining
			continue
		# 无目标或超出射程时停在就绪状态，重新接敌时从完整冷却起算。
		slot.cooldown_remaining = 0.0
		if not is_instance_valid(target_enemy):
			continue
		var reach := DamageCalculator.reach(slot.data, slot.tier, attribute_system)
		if global_position.distance_squared_to(target_enemy.global_position) > reach * reach:
			continue
		_fire_weapon(i)
		var cooldown := _effective_cooldown(slot)
		slot.cooldown_remaining = cooldown + remaining if delta < cooldown else cooldown
	if recoiling:
		queue_redraw()


func _effective_cooldown(slot: WeaponSlot) -> float:
	return DamageCalculator.cooldown(slot.data, slot.tier, attribute_system)


func _fire_weapon(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	var slot := weapons[index]
	if slot == null or slot.data == null:
		return
	var target := target_enemy
	if not is_instance_valid(target):
		return

	var direction: Vector2 = target.global_position - global_position
	if direction.length_squared() < 0.0001:
		direction = Vector2.RIGHT
	direction = direction.normalized()

	match slot.data.weapon_type:
		WeaponData.WeaponType.RANGED:
			var pivot := global_position
			var barrel := 16.0  # 投掷物从前爪离手。
			var gun := slot.data.id in MUZZLES and index < weapon_sprites.size()
			var launch_speed: float = LAUNCH_SPEED.get(slot.data.id, 600.0)
			if gun:
				var sprite := weapon_sprites[index]
				pivot = to_global(sprite.get_meta("base_pos"))
				barrel = sprite.get_meta("barrel")
			# 贴身时截短出膛距离，枪口、弹丸与后坐力共用一次预瞄。
			barrel = minf(barrel, maxf(0.0, pivot.distance_to(target.global_position) - 4.0))
			var aim := Projectile.aim_offset(target, pivot, barrel, launch_speed)
			if not aim.is_zero_approx():
				direction = aim.normalized()
			if gun:
				_face_gun(weapon_sprites[index], slot.data.id, direction)
			else:
				var player := get_parent() as PlayerController
				if player and is_instance_valid(player._runner):
					player._runner.strike(direction)
			var muzzle := pivot + direction * barrel
			var aim_id := target.get_instance_id()
			_spawn_projectile(slot, direction, muzzle, launch_speed, aim_id)
			# 同一次扳机只消耗一次冷却。每枚弹丸独立判定碰撞和暴击。
			if slot.data.id == "shotgun":
				_spawn_projectile(slot, direction.rotated(-SHOTGUN_SPREAD), muzzle, launch_speed, aim_id)
				_spawn_projectile(slot, direction.rotated(SHOTGUN_SPREAD), muzzle, launch_speed, aim_id)
			_kick_weapon_sprite(index, direction, barrel)
		WeaponData.WeaponType.MELEE, WeaponData.WeaponType.SPECIAL:
			_spawn_melee(slot, direction)
			if slot.data.id not in MeleeAttack.EXTENSIONS:
				_swing_weapon_sprite(index, direction)
		_:
			_spawn_melee(slot, direction)
			_swing_weapon_sprite(index, direction)

	weapon_fired.emit(index)


func _exit_tree() -> void:
	for shot in _reserve:
		shot.free()
	_reserve.clear()


func _store_shot(shot: Projectile) -> bool:
	if _reserve.size() >= MAX_RESERVE or not is_inside_tree():
		return false
	# 脱离场景后没有物理步、重叠记录、绘制和波末清场分组。再次入场按发射顺序处理。
	shot.get_parent().remove_child(shot)
	_reserve.append(shot)
	return true


func _spawn_projectile(slot: WeaponSlot, direction: Vector2, muzzle: Vector2, launch_speed: float, aim_id: int) -> void:
	# Prefer the weapon-specific projectile scene if provided, otherwise
	# fall back to the generic one.
	var scene: PackedScene = slot.data.projectile_scene
	if scene == null:
		scene = projectile_scene
	if scene == null:
		return
	var reuse := scene == DEFAULT_SHOT and slot.data.attack_pattern == WeaponData.AttackPattern.PROJECTILE \
			and slot.data.pierce == 0 and slot.data.bounce == 0
	var inst: Node
	if reuse and not _reserve.is_empty():
		var shot: Projectile = _reserve.pop_back()
		shot.reset_flight()
		inst = shot
	else:
		inst = scene.instantiate()
		if reuse:
			inst.recycle = _store_shot
	var parent := get_tree().current_scene
	if parent == null:
		parent = self
	parent.add_child(inst)
	# Node 二次进树时会重新加入既有分组。
	if not inst.is_in_group("player_attacks"):
		inst.add_to_group("player_attacks")
	if inst is Node2D:
		inst.top_level = true
		inst.global_position = muzzle
	if inst is Projectile:
		inst.setup(direction, slot.data, slot.tier, attribute_system, aim_id)
		inst.speed = launch_speed
		# 面板和索敌仍以狗为圆心。每条射线只走到同一个射程圆，弹跳共用余量。
		var offset := muzzle - global_position
		var along := offset.dot(direction)
		var perpendicular := offset.cross(direction)
		inst.max_range = maxf(0, sqrt(maxf(0, inst.max_range ** 2 - perpendicular ** 2)) - along)
	elif inst.has_method("setup"):
		inst.call("setup", direction, slot.data, slot.tier, attribute_system)


# ---------- 武器图标环绕辅助 ----------

# 重建环绕图标。武器增减 / 合并后调用。仅在 weapon_manager 进入场景后生效;
# 如果在 _ready 之前被调用, 会被静默跳过。
func _update_weapon_display() -> void:
	if not is_inside_tree():
		return
	for s in weapon_sprites:
		if is_instance_valid(s):
			if s.blade:
				s.blade.hide()
				s.blade.queue_free()
			s.hide()
			s.queue_free()
	weapon_sprites.clear()
	queue_redraw()

	var count: int = weapons.size()
	if count <= 0:
		return
	var shown := 0
	for slot in weapons:
		if slot and slot.data and slot.data.id not in MeleeAttack.EXTENSIONS:
			shown += 1
	var density := clampf((shown - 2) * 0.25, 0.0, 1.0)
	for i in range(count):
		var slot := weapons[i]
		if slot:
			slot.kick_left = 0.0
		var sprite := OrbitIcon.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.texture = _get_weapon_icon(slot.data if slot != null else null)
		# 动作本身已经绘制了爪子、弹簧和骨头，不再额外挂一个图标。
		sprite.visible = slot != null and slot.data != null and slot.data.id not in MeleeAttack.EXTENSIONS
		var gun := sprite.visible and slot.data.id in MUZZLES
		if density > 0.0:
			sprite.rest_alpha = 0.92 - 0.17 * density if gun else 0.88 - 0.25 * density
			if not gun:
				sprite.rest_scale = IDLE_SCALE * (0.90 - 0.14 * density)
		sprite.scale = Vector2.ONE * sprite.rest_scale
		sprite.modulate.a = sprite.rest_alpha
		if slot and slot.data and slot.data.weapon_type == WeaponData.WeaponType.RANGED:
			var mouth: Vector2 = MUZZLES.get(slot.data.id, Vector2(48, 48))
			mouth = (mouth - Vector2(48, 48)) * sprite.texture.get_size() / 96.0
			var correction := SHOTGUN_TILT if slot.data.id == "shotgun" else 0.0
			var length := mouth.rotated(correction).x
			sprite.set_meta("barrel", length * IDLE_SCALE)
			sprite.alignment = Vector2.from_angle(-correction) * length - mouth
			sprite.offset = sprite.alignment
			_face_gun(sprite, slot.data.id, Vector2.RIGHT)
		elif sprite.visible and slot.data.attack_pattern != WeaponData.AttackPattern.AREA and slot.data.id != "riot_shield":
			sprite.blade = Sprite2D.new()
			sprite.blade.texture = sprite.texture
			sprite.blade.texture_filter = sprite.texture_filter
			sprite.blade.z_index = 1
			sprite.blade.hide()
			add_child(sprite.blade)
			match slot.data.id:
				"impact_drill", "circular_saw", "coil_hook": sprite.tilt = 0
				"twin_fang": sprite.tilt = PI / 2
				"hammer": sprite.tilt = deg_to_rad(70)
		# 枪口始终使用原槽位和半径，不能因隐藏的爪击或收纳变化改变弹道。
		var angle: float = (TAU * float(i)) / float(count) - PI / 2.0
		var orbit := Vector2.ONE * WEAPON_ORBIT_RADIUS
		if not gun and density > 0.0:
			orbit = Vector2(39, 37) + Vector2.ONE * (2 * density)
		var base_pos := Vector2(cos(angle), sin(angle)) * orbit
		sprite.position = base_pos
		sprite.set_meta("base_pos", base_pos)
		# 武器环位于脚下光圈与角色之间。
		sprite.z_index = 1
		add_child(sprite)
		weapon_sprites.append(sprite)


# 根据冷却状态调整图标亮度: 刚开火时最暗，冷却越接近结束越接近全亮。
func _update_sprite_states() -> void:
	# 只在这次显示更新内复用相邻同款同阶的冷却，攻速变化下一帧可见。
	var previous: WeaponData
	var tier := -1
	var cooldown := 0.0
	var aiming := false
	var aim_point := Vector2.INF
	var n := mini(weapon_sprites.size(), weapons.size())
	for i in range(n):
		var sprite := weapon_sprites[i]
		var slot := weapons[i]
		if not is_instance_valid(sprite) or not sprite.visible or slot == null:
			continue
		var brightness: float = 1.0
		if slot.cooldown_remaining > 0.0:
			if slot.data != previous or slot.tier != tier:
				cooldown = _effective_cooldown(slot)
				previous = slot.data
				tier = slot.tier
			var ratio := clampf(slot.cooldown_remaining / cooldown, 0.0, 1.0)
			brightness = 1.0 - (1.0 - COOLDOWN_MIN_BRIGHTNESS) * ratio
		var alpha := sprite.rest_alpha
		if slot.kick_left > 0.0:
			alpha = lerpf(alpha, 1.0, smoothstep(0, WEAPON_FIRE_RETURN_TIME - FLASH_TIME, slot.kick_left))
		elif sprite.phase < 1.0:
			var weight := sprite.weight
			if sprite.blade or slot.data.weapon_type == WeaponData.WeaponType.RANGED:
				alpha *= 1.0 - weight
			else:
				alpha = lerpf(alpha, 1.0, weight)
				brightness = lerpf(brightness, 1.0, weight)
		sprite.modulate = Color(brightness, brightness, brightness, alpha)
		# 开火后锁枪口一瞬，防止同一帧又转回目标旧位置或另一只敌人。
		if slot.kick_left == 0.0 and slot.data != null and slot.data.id in MUZZLES:
			if not aiming:
				var target := target_enemy
				if is_instance_valid(target):
					aim_point = target.global_position
				aiming = true
			var aim := Vector2.RIGHT
			if aim_point != Vector2.INF:
				aim = aim_point - to_global(sprite.get_meta("base_pos"))
			_face_gun(sprite, slot.data.id, aim)


func _face_gun(sprite: OrbitIcon, id: String, aim: Vector2) -> void:
	var flipped := aim.x < 0.0
	var mirror := -1.0 if flipped else 1.0
	if flipped != sprite.flip_v:
		sprite.flip_v = flipped
		sprite.offset = Vector2(sprite.alignment.x, sprite.alignment.y * mirror)
	sprite.rotation = aim.angle() + (SHOTGUN_TILT * mirror if id == "shotgun" else 0.0)


func _kick_weapon_sprite(index: int, direction: Vector2, barrel: float) -> void:
	if index >= weapon_sprites.size():
		return
	var sprite := weapon_sprites[index]
	var base: Vector2 = sprite.get_meta("base_pos")
	var id := weapons[index].data.id
	if id not in MUZZLES:
		# 投掷物已由前爪离手，原槽位淡出再回填，不从零尺寸弹起。
		_begin_motion(sprite, weapons[index])
		return
	var slot := weapons[index]
	slot.kick_axis = direction
	slot.kick_left = WEAPON_FIRE_RETURN_TIME
	var retract: float = sprite.get_meta("barrel") - barrel
	slot.kick_distance = RECOIL.get(id, 4.0) + retract
	sprite.position = base - direction * slot.kick_distance
	queue_redraw()


func _draw() -> void:
	# 所有枪口短焰共用一个绘制节点，不为每次齐射创建粒子或计时器。
	for i in mini(weapon_sprites.size(), weapons.size()):
		var slot := weapons[i]
		if slot == null or slot.kick_left <= WEAPON_FIRE_RETURN_TIME - FLASH_TIME:
			continue
		var alpha := 1.0 - (WEAPON_FIRE_RETURN_TIME - slot.kick_left) / FLASH_TIME
		var sprite := weapon_sprites[i]
		var tip := sprite.position + slot.kick_axis * float(sprite.get_meta("barrel"))
		draw_set_transform(tip, slot.kick_axis.angle())
		ShotArt.draw_flash(self, slot.data.id, alpha)


func _swing_weapon_sprite(index: int, direction: Vector2) -> void:
	if index >= weapon_sprites.size():
		return
	var sprite := weapon_sprites[index]
	var slot := weapons[index]
	if sprite.blade:
		var reach := DamageCalculator.reach(slot.data, slot.tier, attribute_system)
		sprite.strike_radius = clampf(reach * 0.60, WEAPON_ORBIT_RADIUS, 64.0)
		sprite.strike_angle = direction.angle()
	_begin_motion(sprite, slot)


func _begin_motion(sprite: OrbitIcon, slot: WeaponSlot) -> void:
	sprite.duration = minf(MeleeAttack.DEFAULT_LIFETIME, _effective_cooldown(slot))
	sprite.phase = -1.0
	_advance_icon(sprite, slot.data, 0.0)


# 与 MeleeAttack 同一时钟。出手时已对准，下一物理步命中，之后才转腕。
func _advance_icon(sprite: OrbitIcon, data: WeaponData, delta: float) -> void:
	if delta > 0.0:
		if sprite.phase < 0.0:
			sprite.duration -= delta
			sprite.phase = 0.0 if sprite.duration > 0.00001 else 1.0
		else:
			sprite.phase = minf(1.0, sprite.phase + delta / sprite.duration)
	var t := sprite.phase
	var weight := 0.36 if t < 0.0 else 1.0 - smoothstep(0.28, 1.0, t)
	sprite.weight = weight
	if not sprite.blade:
		var peak := sprite.rest_scale * 0.78 if data.weapon_type == WeaponData.WeaponType.RANGED else 1.55
		sprite.scale = Vector2.ONE * lerpf(sprite.rest_scale, peak, weight)
		return
	var blade := sprite.blade
	blade.visible = weight > 0.0
	if not blade.visible:
		return
	var angle := sprite.strike_angle
	var radius := sprite.strike_radius
	var turn := clampf(t / 0.70, 0.0, 1.0)
	turn *= 2.0 - turn
	if data.attack_pattern == WeaponData.AttackPattern.SWEEP:
		angle += deg_to_rad(106) * turn
	else:
		radius = lerpf(radius, minf(radius, sprite.position.length()), turn)
	blade.position = Vector2.from_angle(angle) * radius
	blade.rotation = angle + sprite.tilt
	blade.scale = Vector2.ONE * lerpf(sprite.rest_scale, 1.55, weight)
	blade.modulate.a = weight


# 按武器 id 查找图标; 找不到时按类型退到通用图标。
func _get_weapon_icon(data: WeaponData) -> Texture2D:
	if data == null:
		return null
	var tex: Texture2D = SpriteGenerator.get_sprite("icon_" + data.id)
	if tex != null:
		return tex
	match data.weapon_type:
		WeaponData.WeaponType.MELEE:
			return SpriteGenerator.get_sprite("icon_fist")
		WeaponData.WeaponType.RANGED:
			return SpriteGenerator.get_sprite("icon_pistol")
		_:
			return SpriteGenerator.get_sprite("icon_wrench")

func _spawn_melee(slot: WeaponSlot, direction: Vector2) -> void:
	if melee_attack_scene == null:
		return
	var inst: Node = melee_attack_scene.instantiate()
	# 挂到当前场景根, 而不是 weapon_manager 自己。这样:
	# 1) 不会跟着玩家位移; 短暂 lifetime 内位置稳定, 物理 overlap 计算可靠。
	# 2) 父节点变换不会再额外影响 Area2D 的 global_position。
	var parent := get_tree().current_scene
	if parent == null:
		parent = self
	parent.add_child(inst)
	inst.add_to_group("player_attacks")
	if inst is Node2D:
		(inst as Node2D).global_position = global_position
	if inst is MeleeAttack and slot.data.id in MeleeAttack.EXTENSIONS:
		var player := get_parent() as PlayerController
		if player and is_instance_valid(player._runner):
			inst.striker = player._runner
			if slot.data.id in MeleeAttack.PAWS:
				inst.striker.strike(direction)
	if inst.has_method("setup"):
		inst.call("setup", direction, slot.data, slot.tier, attribute_system)

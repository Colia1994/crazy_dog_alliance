class_name WeaponManager
extends Node2D

# Manages the player's weapon loadout (up to max_weapons slots).
# Each frame:
#   1. Refresh the auto-aim target (closest enemy or a nearer snack tree).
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

	func _init(weapon_data: WeaponData, weapon_tier: int = 0) -> void:
		data = weapon_data
		tier = weapon_tier


const TREE_AIM_DISTANCE_SQ := 135.0 * 135.0
var weapons: Array[WeaponSlot] = []
var max_weapons: int = 6
var attribute_system: AttributeSystem
var target_enemy: Node2D = null

# Optional auto-aim radius cap. 0 means "no cap" — pick the globally
# closest enemy regardless of distance.
@export var auto_aim_max_distance: float = 0.0

var projectile_scene: PackedScene = preload("res://scenes/weapons/projectile.tscn")
var melee_attack_scene: PackedScene = preload("res://scenes/weapons/melee_attack.tscn")

# ---------- 武器图标环绕显示 ----------
# 已装备的武器以图标形式均匀环绕玩家，冷却中变暗，
# 开火瞬间朝目标方向跳动后迅速复位。
var weapon_sprites: Array[Sprite2D] = []
const WEAPON_ORBIT_RADIUS: float = 30.0
const WEAPON_FIRE_KICK: float = 14.0
const WEAPON_FIRE_RETURN_TIME: float = 0.1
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
	_update_target()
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
		if not (e is Node2D):
			continue
		var n: Node2D = e
		# Only inspect health on candidates that can beat the current target.
		var d := origin.distance_squared_to(n.global_position)
		if d < closest_dist_sq and not n.is_queued_for_deletion() and n.current_hp > 0:
			closest_dist_sq = d
			closest = n
	# 只有走近零食树才主动收割。等距时优先打怪，远处的树不抢目标。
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
	for i in range(weapons.size()):
		var slot := weapons[i]
		if slot == null or slot.data == null:
			continue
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


func _effective_cooldown(slot: WeaponSlot) -> float:
	return DamageCalculator.cooldown(slot.data, slot.tier, attribute_system)


func _fire_weapon(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	var slot := weapons[index]
	if slot == null or slot.data == null:
		return
	if target_enemy == null or not is_instance_valid(target_enemy):
		return

	var direction: Vector2 = (target_enemy.global_position - global_position)
	if direction.length_squared() < 0.0001:
		direction = Vector2.RIGHT
	direction = direction.normalized()

	match slot.data.weapon_type:
		WeaponData.WeaponType.RANGED:
			_spawn_projectile(slot, direction)
			# 同一次扳机只消耗一次冷却。每枚弹丸独立判定碰撞和暴击。
			if slot.data.id == "shotgun":
				_spawn_projectile(slot, direction.rotated(-SHOTGUN_SPREAD))
				_spawn_projectile(slot, direction.rotated(SHOTGUN_SPREAD))
			_kick_weapon_sprite(index, direction)
		WeaponData.WeaponType.MELEE, WeaponData.WeaponType.SPECIAL:
			_spawn_melee(slot, direction)
			if slot.data.id not in MeleeAttack.EXTENSIONS:
				_swing_weapon_sprite(index, direction)
		_:
			_spawn_melee(slot, direction)
			_swing_weapon_sprite(index, direction)

	weapon_fired.emit(index)


func _spawn_projectile(slot: WeaponSlot, direction: Vector2) -> void:
	# Prefer the weapon-specific projectile scene if provided, otherwise
	# fall back to the generic one.
	var scene: PackedScene = slot.data.projectile_scene
	if scene == null:
		scene = projectile_scene
	if scene == null:
		return
	var inst: Node = scene.instantiate()
	# Add to the current scene root so projectiles are not transformed by
	# the player's movement after spawn.
	var parent := get_tree().current_scene
	if parent == null:
		parent = self
	parent.add_child(inst)
	inst.add_to_group("player_attacks")
	if inst is Node2D:
		(inst as Node2D).global_position = global_position
	if inst.has_method("setup"):
		inst.call("setup", direction, slot.data, slot.tier, attribute_system)


# ---------- 武器图标环绕辅助 ----------

# 重建环绕图标。武器增减 / 合并后调用。仅在 weapon_manager 进入场景后生效;
# 如果在 _ready 之前被调用, 会被静默跳过。
func _update_weapon_display() -> void:
	if not is_inside_tree():
		return
	for s in weapon_sprites:
		if is_instance_valid(s):
			s.queue_free()
	weapon_sprites.clear()

	var count: int = weapons.size()
	if count <= 0:
		return
	for i in range(count):
		var slot := weapons[i]
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.texture = _get_weapon_icon(slot.data if slot != null else null)
		# 动作本身已经绘制了爪子、弹簧和骨头，不再额外挂一个图标。
		sprite.visible = slot != null and slot.data != null and slot.data.id not in MeleeAttack.EXTENSIONS
		sprite.scale = Vector2(1.2, 1.2)
		# 以 -PI/2 为起点, 让第一把武器出现在玩家正上方, 视觉上最舒服。
		var angle: float = (TAU * float(i)) / float(count) - PI / 2.0
		var base_pos: Vector2 = Vector2(cos(angle), sin(angle)) * WEAPON_ORBIT_RADIUS
		sprite.position = base_pos
		sprite.set_meta("base_pos", base_pos)
		# 武器环位于脚下光圈与角色之间。
		sprite.z_index = 1
		add_child(sprite)
		weapon_sprites.append(sprite)


# 根据冷却状态调整图标亮度: 刚开火时最暗，冷却越接近结束越接近全亮。
func _update_sprite_states() -> void:
	var n: int = min(weapon_sprites.size(), weapons.size())
	for i in range(n):
		var sprite: Sprite2D = weapon_sprites[i]
		var slot := weapons[i]
		if not is_instance_valid(sprite) or not sprite.visible or slot == null:
			continue
		var eff_cd: float = _effective_cooldown(slot)
		var brightness: float = 1.0
		if eff_cd > 0.0001 and slot.cooldown_remaining > 0.0:
			var ratio: float = clampf(slot.cooldown_remaining / eff_cd, 0.0, 1.0)
			brightness = 1.0 - (1.0 - COOLDOWN_MIN_BRIGHTNESS) * ratio
		sprite.modulate = Color(brightness, brightness, brightness, 1.0)
		if slot.data != null and slot.data.weapon_type == WeaponData.WeaponType.RANGED:
			if target_enemy != null and is_instance_valid(target_enemy):
				var aim_dir: Vector2 = (target_enemy.global_position - global_position)
				if aim_dir.length_squared() > 0.0001:
					sprite.rotation = aim_dir.angle()
				else:
					sprite.rotation = 0.0
			else:
				sprite.rotation = 0.0


# 开火瞬间让对应图标朝目标方向跳动 WEAPON_FIRE_KICK 像素, 随后 WEAPON_FIRE_RETURN_TIME
# 秒内补间返回环绕基位, 提供简洁的开火反馈。
func _kick_weapon_sprite(index: int, direction: Vector2) -> void:
	if index < 0 or index >= weapon_sprites.size():
		return
	var sprite: Sprite2D = weapon_sprites[index]
	if not is_instance_valid(sprite):
		return
	var base_pos: Vector2 = sprite.get_meta("base_pos", sprite.position)
	# 取消上一次未完成的跳动动画, 避免与新动画叠加。
	if sprite.has_meta("kick_tween"):
		var prev: Variant = sprite.get_meta("kick_tween")
		if prev is Tween and (prev as Tween).is_valid():
			(prev as Tween).kill()
	var slot_data: WeaponData = null
	if index < weapons.size() and weapons[index] != null:
		slot_data = weapons[index].data
	var is_ranged: bool = slot_data != null and slot_data.weapon_type == WeaponData.WeaponType.RANGED
	var kick_dist: float = 5.0 if is_ranged else WEAPON_FIRE_KICK
	if is_ranged and slot_data.id == "shotgun":
		kick_dist = -8.0
	sprite.position = base_pos + direction * kick_dist
	var tw: Tween = sprite.create_tween()
	tw.tween_property(sprite, "position", base_pos, WEAPON_FIRE_RETURN_TIME)
	sprite.set_meta("kick_tween", tw)
	if is_ranged:
		var scale_tw: Tween = sprite.create_tween()
		scale_tw.tween_property(sprite, "scale", Vector2(1.35, 1.35), 0.04)
		scale_tw.tween_property(sprite, "scale", Vector2(1.2, 1.2), 0.04)


func _swing_weapon_sprite(index: int, direction: Vector2) -> void:
	if index < 0 or index >= weapon_sprites.size():
		return
	var sprite: Sprite2D = weapon_sprites[index]
	if not is_instance_valid(sprite):
		return
	var base_pos: Vector2 = sprite.get_meta("base_pos", sprite.position)
	if sprite.has_meta("kick_tween"):
		var prev: Variant = sprite.get_meta("kick_tween")
		if prev is Tween and (prev as Tween).is_valid():
			(prev as Tween).kill()
	var swing_dist: float = WEAPON_ORBIT_RADIUS + 10.0
	var dir_angle: float = direction.angle()
	var start_angle: float = dir_angle - deg_to_rad(60.0)
	var end_angle: float = dir_angle + deg_to_rad(60.0)
	# 沿圆弧扫过目标，避免直线插值令武器从狗狗脸上穿过。
	var swing := func(angle: float) -> void:
		sprite.position = Vector2.from_angle(angle) * swing_dist
		sprite.rotation = angle + PI / 2
	swing.call(start_angle)
	sprite.scale = Vector2(1.6, 1.6)
	var tw: Tween = sprite.create_tween()
	tw.tween_method(swing, start_angle, end_angle, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "position", base_pos, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "rotation", 0.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sprite, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sprite.set_meta("kick_tween", tw)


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

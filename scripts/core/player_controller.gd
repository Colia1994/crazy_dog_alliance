class_name PlayerController
extends CharacterBody2D

# Player root node script. Expects the following scene structure:
#   PlayerController (CharacterBody2D)
#     ├── CollisionShape2D
#     ├── Sprite2D
#     ├── AttributeSystem (Node)
#     ├── WeaponManager (Node2D)
#     └── HurtboxArea (Area2D) → CollisionShape2D

signal player_damaged(damage: float)
signal boss_guard_triggered()
signal player_healed(amount: float)
signal player_died()
# Re-broadcast loot pickup so game_scene can route into the right manager
# without DropItem needing direct references.
signal materials_collected(amount: int)
signal xp_collected(amount: int)

const Art = preload("res://scripts/utils/dog_portraits.gd")
const DogRunner = preload("res://scripts/ui/dog_runner.gd")
const BASE_MOVE_SPEED: float = 200.0
const ARENA_HALF_WIDTH := ArenaBorder.ARENA_HALF_WIDTH
const ARENA_HALF_HEIGHT := ArenaBorder.ARENA_HALF_HEIGHT
# Brief invulnerability window after taking a hit to prevent multi-hit
# stacking from overlapping enemies.
const INVULNERABILITY_DURATION: float = 0.38
# 保命后给一次撤离时间，覆盖 0.6 秒的第一跳灼烧，不覆盖第二跳。
const GUARD_DURATION := 0.8
# Default pickup radius for materials/xp drops, queried by DropItem.
const DEFAULT_PICKUP_RADIUS: float = 60.0

var field := ArenaBorder.FIELD
var current_hp: float = 10.0
var max_hp: float = 10.0
var attribute_system: AttributeSystem
var weapon_manager: WeaponManager
var is_invulnerable: bool = false
var invulnerability_timer: float = 0.0
var pickup_radius: float = DEFAULT_PICKUP_RADIUS
var _regen := 0.0
var patrol_distance := 0.0
var scent_materials := 0
var _running_bonus := false
var _leech_cd := 0.0
var _boss_guard_spent := false
var last_blow: StringName = &""

@onready var _sprite: Sprite2D = $Sprite2D
var _dog_id := "well_rounded"
var _runner := DogRunner.new()
var _stick := preload("res://scripts/ui/movement_stick.gd").new()
var _hurt_left := 0.0
var _accent: Color
var _pace := 0.0
# 只在后爪着地时留下脚印，坐标相对于天台，不随角色滑动。
var _prints: Array[Vector4] = []
var _ripples: Array[Vector3] = []
@onready var _paw: Texture2D = get_node("/root/SpriteGenerator").battle.paw
const PRINT_LIFETIME := 0.41
const SOLE_OFFSET := Vector2(0, 4)
const MAX_PRINTS := 5
const MAX_RIPPLES := 3
const RIPPLE := Color("a3e5ff")
const DROPLET := Color("ccfaff")


func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var controls := CanvasLayer.new()
	add_child(controls)
	controls.add_child(_stick)
	if not is_in_group("player"):
		add_to_group("player")

	# === 强制碰撞设置 ===
	# 玩家 layer=1 (供敌人 HitboxArea mask=1 检测)
	# mask=0 → 玩家物理上不被任何东西阻挡, 可以从敌人中间走过,
	# 从根本上消除"敌人粘在身上"。伤害仍由敌人 HitboxArea 负责。
	collision_layer = 1
	collision_mask = 0

	var hurtbox: Area2D = get_node_or_null("HurtboxArea")
	if hurtbox != null:
		hurtbox.collision_layer = 1
		hurtbox.collision_mask = 0

	_apply_sprite()
	attribute_system = $AttributeSystem
	weapon_manager = $WeaponManager
	# Wire the weapon manager to the same attribute system so weapons can
	# read attack speed, damage scaling, etc.
	if weapon_manager != null:
		weapon_manager.attribute_system = attribute_system
	# Initialize HP from the (possibly modified) MAX_HP attribute.
	refresh_stats()
	current_hp = max_hp


func _physics_process(delta: float) -> void:
	_handle_movement(delta)
	_leech_cd = maxf(0.0, _leech_cd - delta)
	if current_hp < max_hp:
		_regen += delta * maxf(0.0, attribute_system.get_attribute(GameEnums.Attribute.HP_REGEN)) / 5.0
		if _regen >= 1.0:
			heal(floorf(_regen))
			_regen = fmod(_regen, 1.0)
	var start := global_position
	move_and_slide()
	# 身体中心可以到达球场边线和四角，场外只作刷怪缓冲区。
	global_position = global_position.clamp(field.position, field.end)
	var moved := global_position - start
	if _dog_id == "collie" or _dog_id == "ranger":
		_set_running_bonus(not moved.is_zero_approx())
	elif _dog_id == "chunky" and current_hp < max_hp and current_hp > 0:
		# 实际路程在场地限位后统计，顶墙、站桩和满血时都不能攒治疗。
		patrol_distance += moved.length()
		if patrol_distance >= CharacterSystem.PATROL_STEP:
			patrol_distance -= CharacterSystem.PATROL_STEP
			heal(1.0)
	_animate(delta, moved / delta)
	_update_invulnerability(delta)


# ---------- Movement ----------

func _handle_movement(_delta: float) -> void:
	var input_dir: Vector2 = Vector2.ZERO
	input_dir.x = Input.get_axis("move_left", "move_right")
	input_dir.y = Input.get_axis("move_up", "move_down")
	input_dir = _stick.direction if input_dir.is_zero_approx() else input_dir.normalized()

	var speed_pct: float = 0.0
	if attribute_system != null:
		speed_pct = attribute_system.get_attribute(GameEnums.Attribute.SPEED)
	var speed: float = BASE_MOVE_SPEED * (1.0 + speed_pct / 100.0)
	velocity = input_dir * speed


# ---------- Health ----------

func can_guard_boss_hit() -> bool:
	return not _boss_guard_spent and max_hp > 1.0 and current_hp == max_hp


func damage_after_armor(damage: float) -> float:
	var armor := attribute_system.get_attribute(GameEnums.Attribute.ARMOR) if attribute_system != null else 0.0
	return DamageCalculator.apply_armor(damage, armor)


func take_boss_hit(damage: float) -> void:
	take_enemy_hit(damage, &"", true)


func take_damage(damage: float) -> void:
	take_enemy_hit(damage, &"")


func take_enemy_hit(damage: float, move: StringName, boss_skill := false) -> void:
	if damage <= 0.0 or current_hp <= 0.0:
		return
	if is_invulnerable:
		return
	# Defender dodge first — successful dodge bypasses everything.
	if attribute_system != null and DamageCalculator.roll_dodge(attribute_system):
		return

	var final_damage := damage_after_armor(damage)
	# 每波只有一次，须满血且首领蓄力技在减伤后仍足以致命。
	var guarded := boss_skill and final_damage >= current_hp and can_guard_boss_hit()
	if guarded:
		_boss_guard_spent = true
		final_damage = current_hp - 1.0

	_hurt_left = 0.15
	current_hp -= final_damage
	player_damaged.emit(final_damage)

	is_invulnerable = true
	invulnerability_timer = GUARD_DURATION if guarded else INVULNERABILITY_DURATION
	if guarded:
		boss_guard_triggered.emit()

	if current_hp <= 0.0:
		current_hp = 0.0
		last_blow = move
		player_died.emit()


# 只在跑停切换时重算，贴着边界原地推摇杆不触发。
func _set_running_bonus(active: bool) -> void:
	if active == _running_bonus:
		return
	_running_bonus = active
	var attr := GameEnums.Attribute.ARMOR if _dog_id == "ranger" else GameEnums.Attribute.ATTACK_SPEED
	if active:
		attribute_system.add_modifier("character:run", attr, running_bonus())
	else:
		attribute_system.remove_modifier("character:run", attr)


func running_bonus() -> int:
	if not _running_bonus:
		return 0
	return CharacterSystem.RUN_ARMOR if _dog_id == "ranger" else CharacterSystem.RUN_ATTACK_SPEED


func end_wave() -> void:
	_set_running_bonus(false)


func begin_wave() -> void:
	last_blow = &""
	attribute_system.reset_shot_counts()
	patrol_distance = 0.0
	scent_materials = 0
	_set_running_bonus(false)
	refresh_stats()
	current_hp = max_hp
	_hurt_left = 0.0
	_boss_guard_spent = false
	_regen = 0.0
	_leech_cd = 0.0
	is_invulnerable = false
	invulnerability_timer = 0.0


func on_hit_enemy() -> void:
	if _leech_cd <= 0.0 and current_hp < max_hp and DamageCalculator.roll_life_steal(attribute_system):
		heal(1.0)
		_leech_cd = 0.2


func heal(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0 or current_hp >= max_hp:
		return
	var before := current_hp
	current_hp = minf(current_hp + amount, max_hp)
	if current_hp == max_hp:
		patrol_distance = 0.0
	player_healed.emit(current_hp - before)


func wear_items(items: Array) -> void:
	_runner.wear(items)


# Pull the latest MAX_HP from the attribute system. Called whenever items,
# upgrades or character bonuses are applied so the HP cap stays in sync.
func refresh_stats() -> void:
	if attribute_system == null:
		return
	max_hp = attribute_system.get_attribute(GameEnums.Attribute.MAX_HP)
	if current_hp > max_hp:
		current_hp = max_hp


func _draw() -> void:
	for splash in _ripples:
		var remaining := splash.z / PRINT_LIFETIME
		var point := Vector2(splash.x, splash.y) - position
		draw_set_transform(point, -0.06, Vector2(1, 0.39))
		# 水纹先扩开再放缓，水珠先于水纹落下。
		draw_arc(Vector2.ZERO, 24 - 20 * remaining * remaining, 0, TAU, 20, Color(RIPPLE, 0.62 * remaining), 2, true)
		if remaining > 0.5:
			draw_set_transform(point)
			var t := 2.0 * (1.0 - remaining)
			for side: int in [-1, 1]:
				var p := Vector2((4 + 12 * t) * side, -4 * t * (1 - t) * (6 + side * 2))
				draw_circle(p, 2.5 * (1 - t), Color(DROPLET, 0.8 * (1 - t)))
	for mark in _prints:
		var tint := Color(_accent, 0.56 * mark.w / PRINT_LIFETIME)
		draw_set_transform(Vector2(mark.x, mark.y) - position, mark.z)
		draw_texture_rect(_paw, Rect2(-5.3, -5.3, 10.6, 10.6), false, tint)
	# 狗的投影随步态收放。两侧短弧只标记落点，脚下不铺第二层底色。
	var marker := Color(_accent, 0.84)
	draw_set_transform(Vector2(0, 20), 0, Vector2(1, 0.34))
	draw_arc(Vector2.ZERO, 24, -0.44, 0.70, 10, marker, 2.6, true)
	draw_arc(Vector2.ZERO, 24, PI - 0.70, PI + 0.44, 10, marker, 2.6, true)
	draw_set_transform(Vector2.ZERO)


func _apply_sprite() -> void:
	if GameManager.current_character and GameManager.current_character.id in Art.COATS:
		_dog_id = GameManager.current_character.id
	_runner.setup(_dog_id, _sprite)
	add_child(_runner)
	_accent = Art.accent(_dog_id)
	# 武器收回时可能经过角色中心，始终给眼睛和口鼻留出空间。
	_sprite.z_index = 2
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_animate(0.0)


func _animate(delta: float, motion := velocity) -> void:
	# 小幅推杆只迈碎步。仅调节动作幅度，不改变移速、碰撞或攻击朝向。
	var effort := clampf(motion.length() / 165.0, 0.22, 1.0) if not motion.is_zero_approx() else 0.0
	_pace = move_toward(_pace, effort, delta * 10.0)
	_hurt_left = maxf(0.0, _hurt_left - delta)
	_runner.modulate = Color("ff879b") if invulnerability_timer > 0.2 and not get_tree().paused else Color.WHITE
	_runner.advance(delta, motion, _pace, pow(_hurt_left / 0.15, 2))
	var landed := _runner.landed_paw
	if _prints.is_empty() and _ripples.is_empty() and landed < 0:
		return
	for i in _ripples.size():
		_ripples[i].z -= delta
	while not _ripples.is_empty() and _ripples[0].z <= 0:
		_ripples.pop_front()
	for i in _prints.size():
		_prints[i].w -= delta
	while not _prints.is_empty() and _prints[0].w <= 0:
		_prints.pop_front()
	if landed >= 0:
		# paws 记录掌心。按掌垫底缘判断是否踩进水洼，印记和水纹共用落点。
		var paw := position + _runner.paws[landed] + SOLE_OFFSET
		if ArenaBorder.on_water(paw, field):
			if _ripples.size() == MAX_RIPPLES:
				_ripples.pop_front()
			_ripples.append(Vector3(paw.x, paw.y, PRINT_LIFETIME))
		elif _pace > 0.7 and field.has_point(paw):
			if _prints.size() == MAX_PRINTS:
				_prints.pop_front()
			_prints.append(Vector4(paw.x, paw.y, motion.angle() + PI * 0.5, PRINT_LIFETIME))
	queue_redraw()


func _update_invulnerability(delta: float) -> void:
	if not is_invulnerable:
		return
	invulnerability_timer -= delta
	if invulnerability_timer <= 0.0:
		is_invulnerable = false
		invulnerability_timer = 0.0


# ---------- Pickup helpers ----------

# Routed by DropItem when a material gem is collected. Re-emits the
# `materials_collected` signal so the scene controller can credit the
# EconomyManager (and apply Harvesting bonuses, etc.).
func add_materials(amount: int) -> void:
	if amount <= 0:
		return
	if _dog_id == "schnauzer" and not get_tree().paused:
		scent_materials += amount
		if scent_materials >= CharacterSystem.SCENT_STEP:
			if current_hp < max_hp:
				heal(floorf(float(scent_materials) / CharacterSystem.SCENT_STEP))
			scent_materials %= CharacterSystem.SCENT_STEP
	materials_collected.emit(amount)


# Routed by DropItem when an XP gem is collected. Re-emits the
# `xp_collected` signal so the scene controller can forward it to
# LevelUpManager.
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp_collected.emit(amount)


func get_pickup_radius() -> float:
	return pickup_radius


func set_pickup_radius(radius: float) -> void:
	pickup_radius = max(0.0, radius)

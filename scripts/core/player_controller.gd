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

const BASE_MOVE_SPEED: float = 200.0
# 竞技场固定为 1200x640，中心 (0,0)。玩家位置每帧 clamp 在该范围内。
const ARENA_HALF_WIDTH: float = 600.0
const ARENA_HALF_HEIGHT: float = 320.0
# Brief invulnerability window after taking a hit to prevent multi-hit
# stacking from overlapping enemies.
const INVULNERABILITY_DURATION: float = 0.38
# 保命后给一次撤离时间，覆盖 0.6 秒的第一跳灼烧，不覆盖第二跳。
const GUARD_DURATION := 0.8
# Default pickup radius for materials/xp drops, queried by DropItem.
const DEFAULT_PICKUP_RADIUS: float = 60.0

var current_hp: float = 10.0
var max_hp: float = 10.0
var attribute_system: AttributeSystem
var weapon_manager: WeaponManager
var is_invulnerable: bool = false
var invulnerability_timer: float = 0.0
var pickup_radius: float = DEFAULT_PICKUP_RADIUS
var _regen := 0.0
var _stride := 0.0
var _leech_cd := 0.0
var _boss_guard_spent := false


func _ready() -> void:
	z_index = 2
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
	var sprite: Sprite2D = $Sprite2D
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x < 0.0
	_stride += delta * (15.0 if velocity != Vector2.ZERO else 3.0)
	sprite.position.y = -3.0 - absf(sin(_stride)) * (3.0 if velocity != Vector2.ZERO else 1.0)
	sprite.rotation = sin(_stride) * 0.075 if velocity != Vector2.ZERO else 0.0
	sprite.modulate = Color("ff879b") if invulnerability_timer > 0.2 else Color.WHITE
	_update_invulnerability(delta)
	move_and_slide()
	# 移动后将玩家限制在竞技场矩形内。
	global_position.x = clampf(global_position.x, -ARENA_HALF_WIDTH + 15, ARENA_HALF_WIDTH - 15)
	global_position.y = clampf(global_position.y, -ARENA_HALF_HEIGHT + 15, ARENA_HALF_HEIGHT - 15)


# ---------- Movement ----------

func _handle_movement(_delta: float) -> void:
	var input_dir: Vector2 = Vector2.ZERO
	input_dir.x = Input.get_axis("move_left", "move_right")
	input_dir.y = Input.get_axis("move_up", "move_down")
	input_dir = input_dir.normalized()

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
	_apply_damage(damage, true)


func take_damage(damage: float) -> void:
	_apply_damage(damage, false)


func _apply_damage(damage: float, boss_skill: bool) -> void:
	if damage <= 0.0:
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

	current_hp -= final_damage
	player_damaged.emit(final_damage)

	is_invulnerable = true
	invulnerability_timer = GUARD_DURATION if guarded else INVULNERABILITY_DURATION
	if guarded:
		boss_guard_triggered.emit()

	if current_hp <= 0.0:
		current_hp = 0.0
		player_died.emit()


func begin_wave() -> void:
	refresh_stats()
	current_hp = max_hp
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
	if amount <= 0.0 or current_hp <= 0.0:
		return
	current_hp = min(current_hp + amount, max_hp)
	player_healed.emit(amount)


# Pull the latest MAX_HP from the attribute system. Called whenever items,
# upgrades or character bonuses are applied so the HP cap stays in sync.
func refresh_stats() -> void:
	if attribute_system == null:
		return
	max_hp = attribute_system.get_attribute(GameEnums.Attribute.MAX_HP)
	if current_hp > max_hp:
		current_hp = max_hp


func _draw() -> void:
	draw_set_transform(Vector2(0, 14), 0, Vector2(1, 0.38))
	draw_circle(Vector2.ZERO, 22.0, Color("100e2299"))
	draw_arc(Vector2.ZERO, 21, 0, TAU, 32, Color("65f5d4"), 3.0)
	draw_set_transform(Vector2.ZERO)


func _apply_sprite() -> void:
	# Replace the placeholder texture with the procedurally generated
	# player sprite as soon as the player enters the tree.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	var tex: ImageTexture = SpriteGenerator.get_sprite("dog_" + GameManager.current_character.id if GameManager.current_character else "player")
	if tex != null:
		spr.texture = tex
		spr.scale = Vector2(1.65, 1.65)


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

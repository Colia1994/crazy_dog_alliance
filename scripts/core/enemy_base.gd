class_name EnemyBase
extends CharacterBody2D

# 所有敌人的基类。
# - 加入 "enemies" group 供武器系统寻敌
# - 简单 AI: 持续朝玩家位置直线追踪
# - 通过 HitboxArea 对玩家造成碰撞伤害(带冷却)
# - 通过 take_damage 接收武器伤害与击退
# - 死亡时掉落材料/经验(DropItem)，发出 died 信号
# - HP / 伤害根据 DangerLevel 倍率缩放


signal died(enemy: EnemyBase, position: Vector2)
signal damaged(amount: float)


const DROP_ITEM_SCENE: PackedScene = preload("res://scenes/items/drop_item.tscn")

# 击退衰减系数(每秒衰减比例的指数项)。
const KNOCKBACK_DECAY: float = 10.0

# 玩家被同一敌人连续命中的最小间隔，避免每帧都触发 take_damage。
const HIT_COOLDOWN: float = 0.5

# 难度倍率: 影响 HP 与碰撞伤害。
const DANGER_SCALING: Dictionary = {
	GameEnums.DangerLevel.D0: {"hp": 1.0, "damage": 1.0},
	GameEnums.DangerLevel.D1: {"hp": 1.0, "damage": 1.0},
	GameEnums.DangerLevel.D2: {"hp": 1.12, "damage": 1.12},
	GameEnums.DangerLevel.D3: {"hp": 1.24, "damage": 1.24},
	GameEnums.DangerLevel.D4: {"hp": 1.50, "damage": 1.50},
	GameEnums.DangerLevel.D5: {"hp": 1.90, "damage": 1.90},
}


var enemy_data: EnemyData = null
var current_hp: float = 10.0
var max_hp: float = 10.0
var speed: float = 60.0
var damage: int = 1
var material_drop_min: int = 1
var material_drop_max: int = 3
var xp_value: int = 1

var target: Node2D = null  # 玩家引用
var knockback_velocity: Vector2 = Vector2.ZERO

var _is_dead: bool = false
var _hit_cooldown: float = 0.0


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1) -> void:
	enemy_data = data
	if data == null:
		return
	var scaling: Dictionary = DANGER_SCALING.get(
		danger_level, {"hp": 1.0, "damage": 1.0}
	)
	var hp_mul: float = float(scaling.get("hp", 1.0))
	var dmg_mul: float = float(scaling.get("damage", 1.0))

	var wave_hp_mul: float = 1.0 + (wave_number - 1) * 0.08
	var wave_dmg_mul: float = 1.0 + (wave_number - 1) * 0.05
	var wave_spd_mul: float = minf(1.0 + (wave_number - 1) * 0.01, 1.3)

	max_hp = float(data.base_hp) * hp_mul * wave_hp_mul
	current_hp = max_hp
	speed = data.base_speed * wave_spd_mul
	damage = int(round(float(data.contact_damage) * dmg_mul * wave_dmg_mul))
	material_drop_min = data.material_drop_min
	material_drop_max = data.material_drop_max + wave_number / 5
	xp_value = data.xp_value

	if data.sprite != null:
		var spr: Sprite2D = get_node_or_null("Sprite2D")
		if spr != null:
			spr.texture = data.sprite
	else:
		_apply_generated_sprite(data.enemy_type)


func _apply_generated_sprite(enemy_type: int) -> void:
	# Fallback: when EnemyData provides no sprite resource, fetch a
	# procedurally generated one from SpriteGenerator keyed by enemy type.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	var key: String = "enemy_basic"
	var scale_factor: float = 1.5
	match enemy_type:
		EnemyData.EnemyType.BASIC:
			key = "enemy_basic"
		EnemyData.EnemyType.FAST:
			key = "enemy_fast"
			scale_factor = 1.4
		EnemyData.EnemyType.TANK:
			key = "enemy_tank"
			scale_factor = 1.6
		EnemyData.EnemyType.RANGED:
			key = "enemy_ranged"
		EnemyData.EnemyType.ELITE:
			key = "enemy_elite"
			scale_factor = 1.6
		EnemyData.EnemyType.BOSS:
			key = "enemy_boss"
			scale_factor = 2.0
	var tex: ImageTexture = SpriteGenerator.get_sprite(key)
	if tex != null:
		spr.texture = tex
		spr.scale = Vector2(scale_factor, scale_factor)


func _ready() -> void:
	if not is_in_group("enemies"):
		add_to_group("enemies")

	# === 强制碰撞设置 (不依赖 .tscn) ===
	# 敌人本体 layer=2 (武器 mask=2 能检测到)
	# mask=2 表示仅与其他敌人 (同 layer 2) 物理分离;
	# 不包含 layer 1 (玩家) → 敌人不会被玩家物理阻挡, 从根本上消除"粘在玩家身上"问题。
	collision_layer = 2
	collision_mask = 2

	var hitbox: Area2D = get_node_or_null("HitboxArea")
	if hitbox != null:
		hitbox.collision_layer = 2  # 可供存在于 layer 2
		hitbox.collision_mask = 1   # 检测玩家 (layer 1) → 接触伤害
		hitbox.monitoring = true
		hitbox.monitorable = true

	var hurtbox: Area2D = get_node_or_null("HurtboxArea")
	if hurtbox != null:
		hurtbox.collision_layer = 2  # 供武器 mask=2 检测
		hurtbox.collision_mask = 4   # 检测武器 (layer 4)
		hurtbox.monitoring = true
		hurtbox.monitorable = true

	# If setup() has not run yet (or did not provide a sprite) install a
	# default "basic" sprite so the enemy never appears as a placeholder.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr != null and (spr.texture == null or spr.texture is PlaceholderTexture2D):
		_apply_generated_sprite(EnemyData.EnemyType.BASIC)

	_acquire_target()

	if hitbox != null:
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _hit_cooldown > 0.0:
		_hit_cooldown -= delta

	if target == null or not is_instance_valid(target):
		_acquire_target()

	var move_dir: Vector2 = Vector2.ZERO
	var dist: float = INF
	if target != null and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		dist = to_target.length()
		if to_target.length_squared() > 0.0001:
			move_dir = to_target.normalized()

	# 指数衰减式击退: 每秒乘以 (1 - KNOCKBACK_DECAY*delta)
	if knockback_velocity.length_squared() > 0.01:
		var decay: float = clampf(KNOCKBACK_DECAY * delta, 0.0, 1.0)
		knockback_velocity *= (1.0 - decay)
	else:
		knockback_velocity = Vector2.ZERO

	# 到达玩家附近时减速, 进一步防止抱团"抖动"。
	var speed_mul: float = 1.0
	if dist < 12.0:
		speed_mul = 0.0  # 完全贴身时停止, 只靠 HitboxArea 造伤
	elif dist < 28.0:
		speed_mul = 0.4

	velocity = move_dir * speed * speed_mul + knockback_velocity
	move_and_slide()


func take_damage(
		amount: float,
		knockback_dir: Vector2 = Vector2.ZERO,
		knockback_force: float = 0.0
) -> void:
	if _is_dead or amount <= 0.0:
		return
	current_hp -= amount
	damaged.emit(amount)
	print("[HIT] Enemy ", name, " took ", amount, " damage, hp=", current_hp, "/", max_hp)

	if knockback_force > 0.0 and knockback_dir.length_squared() > 0.0001:
		knockback_velocity += knockback_dir.normalized() * knockback_force

	_flash_hit()

	if current_hp <= 0.0:
		die()


func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	var death_pos: Vector2 = global_position
	print("[DEATH] Enemy ", name, " died at ", death_pos)
	_drop_loot(death_pos)
	died.emit(self, death_pos)
	queue_free()


func _flash_hit() -> void:
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr == null:
		return
	spr.modulate = Color(1.6, 0.4, 0.4, 1.0)
	var tw: Tween = create_tween()
	tw.tween_property(spr, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.12)


func _acquire_target() -> void:
	if target != null and is_instance_valid(target):
		return
	var players: Array = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		target = players[0]


func _drop_loot(spawn_pos: Vector2) -> void:
	if DROP_ITEM_SCENE == null:
		return
	var parent: Node = get_parent()
	if parent == null:
		return

	var amount: int = randi_range(material_drop_min, material_drop_max)
	for i in range(amount):
		var mat_item: Node = DROP_ITEM_SCENE.instantiate()
		parent.add_child(mat_item)
		mat_item.global_position = spawn_pos
		if mat_item.has_method("setup"):
			mat_item.setup(0, 1)  # DropType.MATERIAL = 0

	if xp_value > 0:
		var xp_item: Node = DROP_ITEM_SCENE.instantiate()
		parent.add_child(xp_item)
		xp_item.global_position = spawn_pos
		if xp_item.has_method("setup"):
			xp_item.setup(1, xp_value)  # DropType.XP = 1


func _on_hitbox_body_entered(body: Node) -> void:
	if _is_dead or _hit_cooldown > 0.0:
		return
	if body == null or not body.is_in_group("player"):
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
		_hit_cooldown = HIT_COOLDOWN

class_name EnemyBase
extends CharacterBody2D

# 所有敌人的基类。
# - 加入 "enemies" group 供武器系统寻敌
# - 普通敌人追踪玩家，首领周期性锁定直线冲锋
# - 通过 HitboxArea 对玩家造成碰撞伤害(带冷却)
# - 通过 take_damage 接收武器伤害与击退
# - 死亡时掉落材料/经验(DropItem)，发出 died 信号
# - HP / 伤害根据 DangerLevel 倍率缩放


signal died(enemy: EnemyBase, position: Vector2)
signal damaged(amount: float)


const DROP_ITEM_SCENE: PackedScene = preload("res://scenes/items/drop_item.tscn")

# 击退衰减系数(每秒衰减比例的指数项)。
const KNOCKBACK_DECAY: float = 10.0
const FROST_DURATION := 1.2

# 玩家被同一敌人连续命中的最小间隔，避免每帧都触发 take_damage。
const HIT_COOLDOWN: float = 0.8
const RANGED_LIMIT := Vector2(580, 300)
const CAST_DISTANCE := 320.0
const CAST_DURATION := 1.0
const STRIKE_RADIUS := 45.0
const IMPACT_DURATION := 0.15
const BOSS_LIMIT := Vector2(576, 296)
const WINDUP_TIME := 0.8
const DASH_SPEED := 560.0
const RECOVERY_TIME := 1.0
enum BossPhase { PURSUE, WINDUP, DASH, RECOVER }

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
var _frost_left := 0.0
var speed: float = 60.0:
	get:
		# 保留波次基础速度，冰霜只影响移动，不改变击退和施法计时。
		return speed * 0.70 if _frost_left > 0.0 else speed
var damage: int = 1
var material_drop_min: int = 1
var material_drop_max: int = 3
var xp_value: int = 1

var target: Node2D = null  # 玩家引用
var knockback_velocity: Vector2 = Vector2.ZERO

var _is_dead: bool = false
var _hit_cooldown: float = 0.0
var _material_yield: int = 1
var lead_strike := false
var _can_cast: bool = false
var _cast_time: float = 0.0
var _impact_time: float = 0.0
var _strike_position := Vector2.ZERO
var _is_boss: bool = false
var _phase: BossPhase = BossPhase.PURSUE
var _phase_time: float = 1.6
var _dash_end := Vector2.ZERO
@onready var _hitbox: Area2D = $HitboxArea


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	enemy_data = data
	if data == null:
		return
	var scaling: Dictionary = DANGER_SCALING.get(
		danger_level, {"hp": 1.0, "damage": 1.0}
	)
	var hp_mul: float = float(scaling.get("hp", 1.0))
	var dmg_mul: float = float(scaling.get("damage", 1.0))

	var step := wave_number - 1
	# Beginning at wave 6, health catches up with merged weapons and attribute growth.
	var wave_hp_mul := 1.0 + step * 0.10 + maxf(0, step - 4) * 0.30 + maxf(0, step - 10) * 0.42
	var wave_dmg_mul := 1.0 + step * 0.115
	var wave_spd_mul := 1.0 + step * 0.028

	max_hp = roundf(float(data.base_hp) * hp_mul * wave_hp_mul)
	current_hp = max_hp
	speed = data.base_speed * wave_spd_mul
	damage = int(round(float(data.contact_damage) * dmg_mul * wave_dmg_mul))
	material_drop_min = data.material_drop_min
	material_drop_max = data.material_drop_max
	# 用出场顺序确定掉落，交换击杀顺序不影响每个敌人的收益。
	if loot_rng == null:
		loot_rng = RandomNumberGenerator.new()
	_material_yield = loot_rng.randi_range(material_drop_min, material_drop_max)
	xp_value = data.xp_value
	_can_cast = data.enemy_type == EnemyData.EnemyType.RANGED
	_is_boss = data.enemy_type == EnemyData.EnemyType.BOSS
	if _is_boss or data.enemy_type == EnemyData.EnemyType.TANK:
		var radius := 26.0 if _is_boss else 13.0
		for shape_path in ["CollisionShape2D", "HitboxArea/CollisionShape2D", "HurtboxArea/CollisionShape2D"]:
			var circle := CircleShape2D.new()
			circle.radius = radius
			get_node(shape_path).shape = circle
	if _is_boss:
		# 冲锋不被小怪阻挡，实际路线要和预警一致。
		collision_mask = 0
		z_index = 1
		queue_redraw()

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
	var scale_factor: float = 1.7
	match enemy_type:
		EnemyData.EnemyType.BASIC:
			key = "enemy_basic"
		EnemyData.EnemyType.FAST:
			key = "enemy_fast"
			scale_factor = 1.6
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

	_hitbox.collision_layer = 2
	_hitbox.collision_mask = 1
	_hitbox.monitoring = true
	_hitbox.monitorable = true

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


func apply_frost() -> void:
	if _is_dead or _is_boss:
		return
	_frost_left = FROST_DURATION
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _frost_left > 0.0:
		_frost_left = maxf(0.0, _frost_left - delta)
		if _frost_left == 0.0:
			queue_redraw()

	if _hit_cooldown > 0.0:
		_hit_cooldown -= delta

	if target == null or not is_instance_valid(target):
		_acquire_target()
	if not is_instance_valid(target):
		return
	if _can_cast and _tick_cast(delta):
		return
	if _impact_time > 0.0:
		_impact_time = maxf(0.0, _impact_time - delta)
		queue_redraw()
	# 仅监听 body_entered 会让持续贴身的敌人只造成一次伤害。
	if _hit_cooldown <= 0.0 and _phase != BossPhase.RECOVER and _hitbox.overlaps_body(target):
		if target.has_method("take_damage"):
			target.take_damage(damage + 2 if _phase == BossPhase.DASH else damage)
			_hit_cooldown = HIT_COOLDOWN
	if _is_boss:
		_tick_boss(delta)
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	# Fast enemies cut across a predictable running line. Turning still breaks the intercept.
	if enemy_data != null and enemy_data.enemy_type == EnemyData.EnemyType.FAST and target is CharacterBody2D:
		var lead := minf(0.42, dist / maxf(1.0,speed) * 0.65)
		to_target += (target as CharacterBody2D).velocity * lead
	var move_dir := to_target.normalized()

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


# 施法期间站定。只保留一个落点预警，其他焰术师继续追击。
func _tick_cast(delta: float) -> bool:
	if _cast_time <= 0.0:
		if global_position != global_position.clamp(-RANGED_LIMIT, RANGED_LIMIT):
			# 即使玩家贴墙，也先从场外进入可见区域。
			var entry := target.global_position.clamp(-RANGED_LIMIT, RANGED_LIMIT)
			global_position = global_position.move_toward(entry, speed * delta)
			return true
		if global_position.distance_to(target.global_position) > CAST_DISTANCE or get_tree().has_group("ranged_warning"):
			return false
		add_to_group("ranged_warning")
		velocity = Vector2.ZERO
		_strike_position = target.global_position
		# 落点只在蓄力开始时计算一次，侧移、转向或停步都可以避开。
		if lead_strike and target is CharacterBody2D:
			_strike_position += (target as CharacterBody2D).velocity.limit_length(210.0) * CAST_DURATION
			_strike_position = _strike_position.clamp(-RANGED_LIMIT, RANGED_LIMIT)
		_cast_time = CAST_DURATION
		z_index = 1
	else:
		_cast_time = maxf(0.0, _cast_time - delta)
		if _cast_time <= 0.0:
			remove_from_group("ranged_warning")
			_can_cast = false
			_impact_time = IMPACT_DURATION
			z_index = 0
			if _strike_position.distance_to(target.global_position) <= STRIKE_RADIUS and target.has_method("take_damage"):
				target.take_damage(damage + 1)
	queue_redraw()
	return true


func _draw_strike() -> void:
	var point := _strike_position - global_position
	if _impact_time > 0.0:
		var fade := _impact_time / IMPACT_DURATION
		draw_circle(point, STRIKE_RADIUS, Color(1.0, 0.6, 0.14, 0.46 * fade))
		draw_arc(point, STRIKE_RADIUS, 0, TAU, 40, Color(1.0, 0.9, 0.5, fade), 4)
		return
	var progress := 1.0 - _cast_time / CAST_DURATION
	var tint := Color("#ffbe49").lerp(Color("#ff4359"), progress)
	if point.length() > 1:
		draw_dashed_line(Vector2.ZERO, point, Color(tint, 0.8), 2, 8)
	draw_circle(point, STRIKE_RADIUS, Color(tint, 0.12 + 0.14 * progress))
	draw_arc(point, STRIKE_RADIUS, 0, TAU, 40, tint, 3)
	draw_arc(point, maxf(1, STRIKE_RADIUS * (1.0 - progress)), 0, TAU, 40, Color("#fff3bc"), 2)
	# 施法者身上的环同步计时，目标贴角时依旧可见。
	draw_arc(Vector2.ZERO, 18, -PI / 2, TAU * progress - PI / 2, 24, tint, 3)


func _tick_boss(delta: float) -> void:
	# 从场外进入后才开始追击计时，不在屏幕外蓄力。
	var entrance := global_position.clamp(-BOSS_LIMIT, BOSS_LIMIT)
	if entrance != global_position:
		global_position = global_position.move_toward(entrance, speed * delta)
		return
	_phase_time -= delta
	match _phase:
		BossPhase.PURSUE:
			var chase_point := target.global_position.clamp(-BOSS_LIMIT, BOSS_LIMIT)
			global_position = global_position.move_toward(chase_point, speed * delta)
			if _phase_time <= 0.0:
				var offset := target.global_position - global_position
				_dash_end = (global_position + offset.normalized() * 420.0).clamp(-BOSS_LIMIT, BOSS_LIMIT)
				# 避免玩家贴墙或与首领重合时出现零长度的冲刺和预警。
				if global_position.distance_to(_dash_end) < 32.0:
					var inward := -global_position.normalized() if global_position != Vector2.ZERO else Vector2.RIGHT
					_dash_end = (global_position + inward * 260.0).clamp(-BOSS_LIMIT, BOSS_LIMIT)
				_phase = BossPhase.WINDUP
				_phase_time = WINDUP_TIME
		BossPhase.WINDUP:
			if _phase_time <= 0.0:
				_phase = BossPhase.DASH
		BossPhase.DASH:
			global_position = global_position.move_toward(_dash_end, DASH_SPEED * delta)
			if global_position == _dash_end:
				_phase = BossPhase.RECOVER
				_phase_time = RECOVERY_TIME
		BossPhase.RECOVER:
			if _phase_time <= 0.0:
				_phase = BossPhase.PURSUE
				_phase_time = 1.6
	queue_redraw()


func _draw() -> void:
	var radius := 28.0 if _is_boss else 13.0
	draw_set_transform(Vector2(0, radius * 0.75), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, radius, Color("100d20a0"))
	draw_set_transform(Vector2.ZERO)
	if _frost_left > 0.0:
		var crystal := Vector2(12, -12)
		for i in 3:
			var arm := Vector2.from_angle(i * PI / 3) * 6
			draw_line(crystal - arm, crystal + arm, Color("#84eeff"), 2)
	if _cast_time > 0.0 or _impact_time > 0.0:
		_draw_strike()
	if not _is_boss:
		return
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		var end := _dash_end - global_position
		var side := end.normalized().orthogonal() * 26.0
		var progress := clampf(1.0 - _phase_time / WINDUP_TIME, 0.0, 1.0)
		var tint := Color("#ffca58").lerp(Color("#ff425f"), progress)
		draw_line(Vector2.ZERO, end, Color(tint, 0.25), 52)
		draw_line(side, end + side, tint, 2)
		draw_line(-side, end - side, tint, 2)
		draw_dashed_line(Vector2.ZERO, end, tint, 3, 10)
		draw_arc(Vector2.ZERO, 35.0, -PI / 2, TAU * progress - PI / 2, 32, tint, 4)
	elif _phase == BossPhase.RECOVER:
		draw_arc(Vector2.ZERO, 35.0, 0, TAU * _phase_time / RECOVERY_TIME, 32, Color("#55dcc1"), 3)
	# 贴边时将血条往场内收，以免超出镜头。
	var origin := Vector2(clampf(global_position.x, -540, 540) - global_position.x - 54,
		40 if global_position.y < -258 else -47)
	draw_rect(Rect2(origin - Vector2(2, 2), Vector2(112, 12)), Color("#201727"))
	draw_rect(Rect2(origin, Vector2(108 * maxf(0, current_hp) / max_hp, 8)), Color("#ff526e"))
	for i in range(1, 6):
		draw_rect(Rect2(origin + Vector2(18 * i, 0), Vector2(2, 8)), Color("#201727"))


func take_damage(
		amount: float,
		knockback_dir: Vector2 = Vector2.ZERO,
		knockback_force: float = 0.0
) -> void:
	if _is_dead or amount <= 0.0:
		return
	current_hp -= amount
	damaged.emit(amount)

	if not _is_boss and knockback_force > 0.0 and knockback_dir.length_squared() > 0.0001:
		knockback_velocity += knockback_dir.normalized() * knockback_force

	_flash_hit()

	if current_hp <= 0.0:
		die()


func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	remove_from_group("enemies")
	# 子弹命中可能正在物理查询回调中，掉落物和死亡信号须在同一安全阶段处理。
	_finish_death.call_deferred(global_position)


func _finish_death(death_pos: Vector2) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_drop_loot(death_pos)
	died.emit(self, death_pos)
	queue_free()


func retire() -> void:
	_is_dead = true
	if is_in_group("enemies"):
		remove_from_group("enemies")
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
	if _material_yield > 0:
		_spawn_drop(spawn_pos, DropItem.DropType.MATERIAL, _material_yield)
	if xp_value > 0:
		_spawn_drop(spawn_pos, DropItem.DropType.XP, xp_value)


func _spawn_drop(spawn_pos: Vector2, type: int, value: int) -> void:
	var drop := DROP_ITEM_SCENE.instantiate() as DropItem
	drop.auto_setup_on_ready = true
	drop.initial_type = type
	drop.initial_value = value
	get_parent().add_child(drop)
	drop.global_position = spawn_pos

class_name EnemyBase
extends CharacterBody2D

# 所有敌人的基类。
# - 加入 "enemies" group 供武器系统寻敌
# - 普通敌人追踪玩家，首领使用熔印、冲锋、环震和两段地裂
# - 通过 HitboxArea 对玩家造成碰撞伤害(带冷却)
# - 通过 take_damage 接收武器伤害与击退
# - 死亡时掉落材料/经验(DropItem)，发出 died 信号
# - HP / 伤害根据 DangerLevel 倍率缩放


signal died(enemy: EnemyBase, position: Vector2)
signal damaged(amount: float)


static var _drop_item_scene: PackedScene
const Art := preload("res://scripts/utils/enemy_art.gd")
const ImpactStyle := preload("res://scripts/combat/impact_style.gd")
const Incoming := preload("res://scripts/combat/incoming_hit.gd")
const HURT_RELEASE := 0.12
const HURT_HOLD_STEP := 0.010
const HURT_FLASH_FADE := 0.028
const HURT_FLASH := Color(2.55, 2.4, 2.25)

# 击退衰减系数(每秒衰减比例的指数项)。
const KNOCKBACK_DECAY: float = 10.0
const FROST_DURATION := 1.2
const FROST_SPEED := 0.70

# 玩家被同一敌人连续命中的最小间隔，避免每帧都触发 take_damage。
const HIT_COOLDOWN: float = 0.8
const CONTACT_WAKE := 72.0
const CONTACT_SLEEP := 108.0
const RANGED_LIMIT := Vector2(580, 300)
const CAST_DISTANCE := 320.0
const CAST_DURATION := 1.0
const STRIKE_RADIUS := 45.0
const IMPACT_DURATION := 0.15
const EmberSealScene = preload("res://scripts/core/ember_seal.gd")
const BOSS_LIMIT := Vector2(576, 296)
const WINDUP_TIME := 0.8
const DASH_SPEED := 760.0
const DASH_RADIUS := 46.0
const SEAL_LOCK_DISTANCE := 145.0
const HEAVY_HIT_BONUS := 10
const CROSS_HIT_BONUS := 8
const RECOVERY_TIME := 1.0
const RETREAT_WARNING := 0.4
const CONTACT_GRACE := 0.25
const BLAST_TIME := 1.05
const RING_INNER := 100.0
const RING_OUTER := 246.0
const CROSS_HALF_WIDTH := 48.0
const ECHO_HALF_WIDTH := 42.0
enum BossPhase { PURSUE, WINDUP, DASH, RECOVER, RING, CROSS, AFTERSHOCK }

# 难度倍率: 影响 HP 与碰撞伤害。
const DANGER_SCALING: Dictionary = {
	GameEnums.DangerLevel.D0: {"hp": 1.0, "damage": 1.0},
	GameEnums.DangerLevel.D1: {"hp": 1.0, "damage": 1.0},
	GameEnums.DangerLevel.D2: {"hp": 1.12, "damage": 1.12},
	GameEnums.DangerLevel.D3: {"hp": 1.24, "damage": 1.24},
	GameEnums.DangerLevel.D4: {"hp": 1.50, "damage": 1.50},
	GameEnums.DangerLevel.D5: {"hp": 1.90, "damage": 1.90},
}


var field := ArenaBorder.FIELD
var camera: Camera2D
var ranged_limit := RANGED_LIMIT
var boss_limit := BOSS_LIMIT
var enemy_data: EnemyData = null
var current_hp: float = 10.0
var max_hp: float = 10.0
var _frost_left := 0.0
var _base_speed := 60.0
var speed: float:
	get:
		# 保留波次基础速度，冰霜只影响移动，不改变击退和施法计时。
		return _base_speed * FROST_SPEED if _frost_left > 0.0 else _base_speed
	set(value):
		_base_speed = value
var damage: float = 1.0
var material_drop_min: int = 1
var material_drop_max: int = 3
var xp_value: int = 1

var target: Node2D = null  # 玩家引用
var knockback_velocity: Vector2 = Vector2.ZERO

var _is_dead: bool = false
var _hit_cooldown: float = 0.0
var _material_yield: int = 1
var lead_strike := false
var cut_off := false
var _can_cast: bool = false
var _cast_time: float = 0.0
var _impact_time: float = 0.0
var _strike_position := Vector2.ZERO
var _is_fast := false
var _is_boss: bool = false
var _phase: BossPhase = BossPhase.PURSUE
var _phase_time: float = 2.35
var _dash_end := Vector2.ZERO
var _dash_hit := false
var _second_phase_started := false
var _next_attack := BossPhase.WINDUP
var _cross_center := Vector2.ZERO
var seal: EmberSealScene
@onready var _hitbox: Area2D = $HitboxArea
@onready var _contact_shape: CollisionShape2D = $HitboxArea/CollisionShape2D
@onready var _art: Sprite2D = $Sprite2D
var impact_direction := Vector2.ZERO
var impact_critical := false
var impact_source := ""
var _hurt_left := 0.0
var _hurt_pending := false
var _hurt_grade := 0
var _hurt_power := 0.0
var _hurt_rest := Transform2D.IDENTITY
var _hurt_pose := Transform2D.IDENTITY
var _action_time := 0.0
var _rest_scale := Vector2.ZERO
var _shadow_radius := 13.0


func setup(data: EnemyData, danger_level: GameEnums.DangerLevel, wave_number: int = 1,
		loot_rng: RandomNumberGenerator = null) -> void:
	enemy_data = data
	ranged_limit = field.end - Vector2(20, 20)
	boss_limit = field.end - Vector2(24, 24)
	if data == null:
		return
	var scaling: Dictionary = DANGER_SCALING.get(
		danger_level, {"hp": 1.0, "damage": 1.0}
	)
	var hp_mul: float = float(scaling.get("hp", 1.0))
	var dmg_mul: float = float(scaling.get("damage", 1.0))

	# 无尽沿用主线末段的速度与技能节奏，避免成长公式把敌人加速到无法躲避。
	var step := mini(wave_number, WaveData.CAMPAIGN_WAVES) - 1
	var growth := maxf(0, step - 4)
	var wave_hp_mul := 1.0 + step * 0.10 + growth * 0.30 + maxf(0, step - 10) * 0.42
	var wave_dmg_mul := 1.0 + step * 0.115
	var wave_spd_mul := 1.0 + step * 0.028
	# 第六波起跟上武器合成和攻速成长。首领技能独立定标，保留原有躲避时间和单击上限。
	if data.enemy_type != EnemyData.EnemyType.BOSS:
		wave_hp_mul *= 1.0 + growth * 0.08
		wave_dmg_mul += growth * 0.12
		wave_spd_mul += growth * 0.030
	# 第九波开始，鼠群提速、桶甲扛线，飞贼有机会在被打掉前发起一次俯冲。
	if wave_number >= 9 and data.enemy_type < EnemyData.EnemyType.ELITE:
		var late := minf(1.0, (wave_number - 9) / 10.0)
		wave_hp_mul *= lerpf(1.55, 2.20, late)
		wave_spd_mul *= lerpf(1.15, 1.36, late)
		# 慢速前排逐步追平基础移速。转向甩开包抄，飞贼和投手保留反应时间。
		if not WaveData.has_boss(wave_number) and data.enemy_type in [EnemyData.EnemyType.BASIC, EnemyData.EnemyType.TANK]:
			wave_spd_mul *= lerpf(1.16, 1.28, late)
		if data.enemy_type == EnemyData.EnemyType.TANK:
			wave_hp_mul *= 1.35
		elif data.enemy_type == EnemyData.EnemyType.FAST:
			wave_hp_mul *= 1.25

	# 以第 20 波为基准。跟上高阶装备和攻速、伤害的叠加，耐久在第 25/30/35 波为 1.4/2.1/3.1 倍。
	if wave_number > WaveData.CAMPAIGN_WAVES:
		var depth := wave_number - WaveData.CAMPAIGN_WAVES
		wave_hp_mul *= 1.0 + 0.05 * depth + 0.006 * depth * depth
		wave_dmg_mul *= minf(2.0, 1.0 + depth * 0.02)

	max_hp = roundf(float(data.base_hp) * hp_mul * wave_hp_mul)
	current_hp = max_hp
	speed = data.base_speed * wave_spd_mul
	# 普通攻击保留小数到护甲结算，避免 1 点基础伤害连续多波取整成同一档。
	damage = data.contact_damage * dmg_mul * wave_dmg_mul
	if data.enemy_type in [EnemyData.EnemyType.ELITE, EnemyData.EnemyType.BOSS]:
		damage = roundf(damage)
	material_drop_min = data.material_drop_min
	material_drop_max = data.material_drop_max
	# 用出场顺序确定掉落，交换击杀顺序不影响每个敌人的收益。
	if loot_rng == null:
		loot_rng = RandomNumberGenerator.new()
	_material_yield = loot_rng.randi_range(material_drop_min, material_drop_max)
	xp_value = data.xp_value
	_can_cast = data.enemy_type == EnemyData.EnemyType.RANGED
	_is_fast = data.enemy_type == EnemyData.EnemyType.FAST
	_is_boss = data.enemy_type == EnemyData.EnemyType.BOSS
	if _is_boss or data.enemy_type == EnemyData.EnemyType.TANK:
		var radius := 26.0 if _is_boss else 13.0
		for shape_path in ["CollisionShape2D", "HitboxArea/CollisionShape2D", "HurtboxArea/CollisionShape2D"]:
			var circle := CircleShape2D.new()
			circle.radius = radius
			get_node(shape_path).shape = circle
	if _is_boss or data.enemy_type == EnemyData.EnemyType.ELITE:
		# 精英与首领绘制在施法怪上方、玩家脸部下方，地面预警仍留在原层。
		_art.z_index = 1
	if _is_boss:
		seal = EmberSealScene.new()
		add_child(seal)
		# 冲锋不被小怪阻挡，实际路线要和预警一致。
		collision_mask = 0
		z_index = 1
		queue_redraw()

	_rest_scale = Vector2.ZERO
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
	match enemy_type:
		EnemyData.EnemyType.BASIC:
			key = "enemy_basic"
		EnemyData.EnemyType.FAST:
			key = "enemy_fast"
		EnemyData.EnemyType.TANK:
			key = "enemy_tank"
		EnemyData.EnemyType.RANGED:
			key = "enemy_ranged"
		EnemyData.EnemyType.ELITE:
			key = "enemy_elite"
			if enemy_data != null and enemy_data.id in ["elite_ram", "elite_oracle"]:
				key = "enemy_" + enemy_data.id
		EnemyData.EnemyType.BOSS:
			key = "enemy_boss"
	var id := key.trim_prefix("enemy_")
	var size := Vector2(Art.logical_size(id)) * float(Art.BATTLE_SCALE[id])
	# 保留普通怪与影子的共享图集，独立贴图和图集都按同一套场内尺寸显示。
	spr.texture = SpriteGenerator.battle[key] if SpriteGenerator.battle.has(key) else SpriteGenerator.get_sprite(key)
	spr.scale = size / spr.texture.get_size()
	_shadow_radius = size.y * 0.4


func _ready() -> void:
	if not is_in_group("enemies"):
		add_to_group("enemies")

	# 武器检测层 2。怪群只和层 8 的实体互相挤开，避免为身边每个受击区建立碰撞对。
	const SOLID := 8
	collision_layer = 2 | SOLID
	collision_mask = SOLID

	# 接触区只主动检查玩家。武器仍能命中敌人本体和独立的受击区。
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 1
	_hitbox.monitoring = true
	_hitbox.monitorable = false

	var hurtbox: Area2D = get_node_or_null("HurtboxArea")
	if hurtbox != null:
		hurtbox.collision_layer = 2  # 供武器 mask=2 检测
		# 武器的 mask=2 已经主动检查受击区，无需每个敌人再反向监测全部武器。
		hurtbox.collision_mask = 0
		hurtbox.monitoring = false
		hurtbox.monitorable = true

	# If setup() has not run yet (or did not provide a sprite) install a
	# default "basic" sprite so the enemy never appears as a placeholder.
	var spr: Sprite2D = get_node_or_null("Sprite2D")
	if spr != null and (spr.texture == null or spr.texture is PlaceholderTexture2D):
		_apply_generated_sprite(EnemyData.EnemyType.BASIC)

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_acquire_target()


func is_chilled() -> bool:
	return _frost_left > 0.0


func apply_frost() -> void:
	if _is_dead or _is_boss:
		return
	# 续时不改变雪花外观。预警动画和解冻各自触发重绘。
	if _frost_left <= 0.0:
		queue_redraw()
	_frost_left = FROST_DURATION


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _frost_left > 0.0:
		_frost_left = maxf(0.0, _frost_left - delta)
		if _frost_left == 0.0:
			queue_redraw()

	if _hit_cooldown > 0.0:
		_hit_cooldown -= delta

	if not is_instance_valid(target):
		_acquire_target()
		if not is_instance_valid(target):
			return
	if _can_cast and _tick_cast(delta):
		return
	if _impact_time > 0.0:
		_impact_time = maxf(0.0, _impact_time - delta)
		queue_redraw()
	# 仅监听 body_entered 会让持续贴身的敌人只造成一次伤害。
	# 首领静止蓄力、震荡内圈和硬直阶段均可安全贴身。
	var contact_disabled := _contact_shape.disabled
	if _hit_cooldown <= 0.0 and _phase == BossPhase.PURSUE and not contact_disabled and _hitbox.overlaps_body(target):
		if target.has_method("take_damage"):
			Incoming.apply(target, damage, enemy_data.id if enemy_data else "")
			_hit_cooldown = HIT_COOLDOWN
	if _is_boss:
		_tick_boss(delta)
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	# 贴身伤害仅在相距 22～25px 内发生。让普通追兵在更远处提前恢复检测，
	# 两条距离线避免边缘反复开关。能冲锋或施法的怪物始终保留接触区。
	if not _can_cast:
		if contact_disabled:
			if dist < CONTACT_WAKE:
				_contact_shape.disabled = false
		elif dist > CONTACT_SLEEP:
			_contact_shape.disabled = true
	# 一部分偷粮鼠向前包抄，其余继续跟随。靠近后收短提前量，急转能甩开。
	# 未减速时直接读取基础移速。包抄和移动共用本步速度，不跨帧缓存霜冻状态。
	var chase_speed := speed if _frost_left > 0.0 else _base_speed
	if (_is_fast or cut_off) and target is CharacterBody2D:
		var lead := minf(0.95 if cut_off else 0.42, dist / maxf(1.0, chase_speed) * 0.65)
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

	velocity = move_dir * chase_speed * speed_mul + knockback_velocity
	move_and_slide()


# 屏幕外只能追赶。起手后落点固定在世界坐标，避免镜头移动改变判定。
func _in_view() -> bool:
	return not camera or camera.play_area().grow(-20).has_point(global_position)


# 施法期间站定。同一时间只有一只辣椒鸽能投掷，其余继续追击。
func _tick_cast(delta: float) -> bool:
	if _cast_time <= 0.0:
		var here := global_position
		if here != here.clamp(-ranged_limit, ranged_limit):
			# 即使玩家贴墙，也先从场外进入可见区域。
			var entry := target.global_position.clamp(-ranged_limit, ranged_limit)
			global_position = here.move_toward(entry, speed * delta)
			return true
		# 预判型可在更远处起手，仍须进场、独占预警并完整蓄力一秒。
		var cast_range := CAST_DISTANCE + (90.0 if lead_strike else 0.0)
		if get_tree().has_group(&"ranged_warning") or here.distance_to(target.global_position) > cast_range \
				or not _in_view():
			return false
		add_to_group("ranged_warning")
		velocity = Vector2.ZERO
		_strike_position = target.global_position
		# 落点只在蓄力开始时计算一次，侧移、转向或停步都可以避开。
		if lead_strike and target is CharacterBody2D:
			_strike_position += (target as CharacterBody2D).velocity.limit_length(210.0) * CAST_DURATION
			_strike_position = _strike_position.clamp(-ranged_limit, ranged_limit)
		_cast_time = CAST_DURATION
		z_index = 1
	else:
		_cast_time = maxf(0.0, _cast_time - delta)
		if _cast_time <= 0.0:
			remove_from_group("ranged_warning")
			_can_cast = false
			_impact_time = IMPACT_DURATION
			z_index = 0
			if _pepper_hits(target.global_position) and target.has_method("take_damage"):
				Incoming.apply(target, damage + 1, _pepper_move())
	queue_redraw()
	return true


func _pepper_move() -> StringName:
	return &"pepper_lead" if lead_strike else &"pepper"


func _pepper_hits(point: Vector2) -> bool:
	return _strike_position.distance_to(point) <= STRIKE_RADIUS


func _draw_strike() -> void:
	_draw_pepper(_strike_position - global_position)
	if _cast_time > 0:
		# 施法者身上的环同步计时，目标贴角时依旧可见。
		var progress := 1.0 - _cast_time / CAST_DURATION
		var tint := Color("#ffbe49").lerp(Color("#ff4359"), progress)
		draw_arc(Vector2.ZERO, Art.RANGED_ARC, -PI / 2, TAU * progress - PI / 2, 24, tint, 3, true)


func _draw_pepper(point: Vector2) -> void:
	if _impact_time > 0.0:
		var fade := _impact_time / IMPACT_DURATION
		draw_circle(point, STRIKE_RADIUS, Color(1.0, 0.6, 0.14, 0.46 * fade), true, -1.0, true)
		draw_arc(point, STRIKE_RADIUS, 0, TAU, 40, Color(1.0, 0.9, 0.5, fade), 4, true)
		return
	var progress := 1.0 - _cast_time / CAST_DURATION
	var tint := Color("#ffbe49").lerp(Color("#ff4359"), progress)
	if point.length() > 1:
		draw_dashed_line(Vector2.ZERO, point, Color(tint, 0.8), 2, 8)
	draw_circle(point, STRIKE_RADIUS, Color(tint, 0.12 + 0.14 * progress), true, -1.0, true)
	draw_arc(point, STRIKE_RADIUS, 0, TAU, 40, tint, 3, true)
	draw_arc(point, maxf(1, STRIKE_RADIUS * (1.0 - progress)), 0, TAU, 40, Color("#fff3bc"), 2, true)


func encounter_hint() -> String:
	if not _is_boss or _is_dead:
		return ""
	if seal.is_warning():
		# 只预估护甲减伤，闪避和无敌帧留到命中时结算。
		var player := target as PlayerController
		if player != null and seal.contains_point(player.global_position):
			if player.damage_after_armor(damage * seal.IGNITION_MULTIPLIER) >= player.current_hp:
				if player.can_guard_boss_hit():
					return "熔印破防 · 快出圈"
				return "熔印致命 · 快出圈"
		return "熔印 · 爆发前出圈"
	if seal.heat > 0 and _phase in [BossPhase.WINDUP, BossPhase.DASH]:
		return "灼烧 · 侧移避冲锋"
	if seal.is_lingering():
		return "灼烧持续 · 出圈"
	if seal.heat > 0:
		return "灼烧×%d · 出圈" % seal.heat
	match _phase:
		BossPhase.AFTERSHOCK: return "斜裂 · 回到十字"
		BossPhase.WINDUP, BossPhase.DASH: return "冲锋 · 侧移闪避"
		BossPhase.RING: return "环震 · 贴近或远离"
		BossPhase.CROSS: return "地裂 · 斜向闪避"
		BossPhase.RECOVER: return "起身 · 准备拉开" if _phase_time <= RETREAT_WARNING else "硬直 · 趁机反击"
	return "追击 · 保持距离"


func _tick_boss(delta: float) -> void:
	# 从场外进入后才开始追击计时，不在屏幕外蓄力。
	var entrance := global_position.clamp(-boss_limit, boss_limit)
	if entrance != global_position:
		global_position = global_position.move_toward(entrance, speed * delta)
		return
	if _phase == BossPhase.PURSUE and not _in_view():
		global_position = global_position.move_toward(target.global_position.clamp(-boss_limit, boss_limit), speed * 2.5 * delta)
		seal.tick(delta, target, int(damage))
		return
	# 先追近再锁定脚下。远程保持距离时，在能放完整段预警的最后时段锁定。
	if _phase == BossPhase.PURSUE and not is_in_group("ranged_warning"):
		var ready := _phase_time <= seal.WARNING + 0.05 or global_position.distance_to(target.global_position) <= SEAL_LOCK_DISTANCE
		if _next_attack != BossPhase.WINDUP or ready:
			if _next_attack == BossPhase.WINDUP and _phase_time >= seal.WARNING and not seal.is_active() \
					and not get_tree().has_group("ranged_warning"):
				seal.ignite(target.global_position)
			add_to_group("ranged_warning")
	seal.tick(delta, target, int(damage))
	_phase_time -= delta
	match _phase:
		BossPhase.PURSUE:
			var chase_point := target.global_position.clamp(-boss_limit, boss_limit)
			global_position = global_position.move_toward(chase_point, speed * delta)
			if _phase_time <= 0.0:
				_begin_attack()
		BossPhase.WINDUP:
			if _phase_time <= 0.0:
				_phase = BossPhase.DASH
		BossPhase.DASH:
			if _advance_dash(delta, DASH_SPEED, DASH_RADIUS):
				_recover()
		BossPhase.RING, BossPhase.CROSS, BossPhase.AFTERSHOCK:
			if _phase_time <= 0.0:
				# 在读条结束的这一帧只判一次，十字交点也不叠加。
				if _in_blast(target.global_position) and target.has_method("take_damage"):
					var bonus := CROSS_HIT_BONUS if _phase == BossPhase.CROSS else HEAVY_HIT_BONUS
					_deal_skill_damage(damage + bonus)
				if _phase == BossPhase.CROSS:
					# 第二段始终使用相同的中心；旋转后重新读条。
					_next_attack = BossPhase.AFTERSHOCK
					_phase = BossPhase.AFTERSHOCK
					_phase_time = BLAST_TIME
				else:
					_recover()
		BossPhase.RECOVER:
			if _phase_time <= 0.0:
				var enraged := current_hp <= max_hp * 0.5
				match _next_attack:
					BossPhase.WINDUP: _next_attack = BossPhase.RING
					BossPhase.RING: _next_attack = BossPhase.CROSS if enraged else BossPhase.WINDUP
					BossPhase.AFTERSHOCK: _next_attack = BossPhase.WINDUP
				# 反击后留出撤步时间。只延迟首领贴身判定，地面技能照常结算。
				_hit_cooldown = maxf(_hit_cooldown, CONTACT_GRACE)
				_phase = BossPhase.PURSUE
				_phase_time = 1.1 if enraged else 1.35
	queue_redraw()


func _begin_attack() -> void:
	# 不打断正在显示的预警。半血后下一次起手优先地裂，强势流派也能遇到二阶段。
	if not _second_phase_started and current_hp <= max_hp * 0.5:
		_second_phase_started = true
		_next_attack = BossPhase.CROSS
	_phase = _next_attack
	_phase_time = WINDUP_TIME if _phase == BossPhase.WINDUP else BLAST_TIME
	if _phase == BossPhase.CROSS:
		_cross_center = target.global_position
	elif _phase == BossPhase.WINDUP:
		_dash_hit = false
		var offset := target.global_position - global_position
		_dash_end = (global_position + offset.normalized() * 420.0).clamp(-boss_limit, boss_limit)
		# 避免玩家贴墙或与首领重合时出现零长度的冲刺和预警。
		if global_position.distance_to(_dash_end) < 32.0:
			var inward := -global_position.normalized() if global_position != Vector2.ZERO else Vector2.RIGHT
			_dash_end = (global_position + inward * 260.0).clamp(-boss_limit, boss_limit)


# 铁卫与首领共用胶囊形预警和扫掠判定，包括终点，冲锋只造成一次伤害。
func _advance_dash(delta: float, dash_speed: float, radius: float) -> bool:
	var start := global_position
	global_position = start.move_toward(_dash_end, dash_speed * delta)
	if not _dash_hit and target.has_method("take_damage"):
		var closest := Geometry2D.get_closest_point_to_segment(target.global_position, start, global_position)
		if target.global_position.distance_to(closest) <= radius:
			_dash_hit = true
			_deal_skill_damage(damage + (HEAVY_HIT_BONUS if _is_boss else 2))
	return global_position == _dash_end


func _deal_skill_damage(amount: float) -> void:
	# 非首领的飞贼和滚桶自己标记出招。铁卫冲锋不触发首领保命。
	var move := &"ram_rush"
	if _is_boss:
		match _phase:
			BossPhase.RING: move = &"shock_ring"
			BossPhase.CROSS: move = &"fissure"
			BossPhase.AFTERSHOCK: move = &"aftershock"
			_: move = &"boss_dash"
	Incoming.apply(target, amount, move, _is_boss)


func _in_blast(point: Vector2) -> bool:
	if _phase == BossPhase.RING:
		var radius := point.distance_to(global_position)
		return radius >= RING_INNER and radius <= RING_OUTER
	var offset := (point - _cross_center).abs()
	if _phase == BossPhase.AFTERSHOCK:
		return absf(offset.x - offset.y) <= ECHO_HALF_WIDTH * sqrt(2.0)
	return minf(offset.x, offset.y) <= CROSS_HALF_WIDTH


func _recover() -> void:
	_phase = BossPhase.RECOVER
	_phase_time = RECOVERY_TIME
	remove_from_group("ranged_warning")


func _draw() -> void:
	var radius := _shadow_radius
	var half := Vector2(1, 0.4) * radius * (12.0 / 11.0)
	var shadow := Rect2(Vector2(0, radius * 0.75) - half, half * 2)
	draw_texture_rect(SpriteGenerator.battle.disc, shadow, false, Color("100d20a0"))
	if _frost_left > 0.0:
		var crystal := Vector2(radius, -radius)
		for i in 3:
			var arm := Vector2.from_angle(i * PI / 3) * 6
			draw_line(crystal - arm, crystal + arm, Color("#84eeff"), 2, true)
	if _cast_time > 0.0 or _impact_time > 0.0:
		_draw_strike()
	if not _is_boss:
		return
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		var progress := clampf(1.0 - _phase_time / WINDUP_TIME, 0.0, 1.0)
		var tint := Color("#ffca58").lerp(Color("#ff425f"), progress)
		_draw_lane(tint, progress, DASH_RADIUS)
		draw_arc(Vector2.ZERO, Art.BOSS_ARC, -PI / 2, TAU * progress - PI / 2, 32, tint, 4, true)
	elif _phase in [BossPhase.RING, BossPhase.CROSS, BossPhase.AFTERSHOCK]:
		_draw_blast(1.0 - _phase_time / BLAST_TIME)
	elif _phase == BossPhase.RECOVER:
		# 落地闪光仅用于反馈，伤害已在读条结束时结算。
		var elapsed := RECOVERY_TIME - _phase_time
		if _next_attack != BossPhase.WINDUP and elapsed < IMPACT_DURATION:
			_draw_blast(1.0, 1.0 - elapsed / IMPACT_DURATION)
		var retreat := _phase_time <= RETREAT_WARNING
		var color := Color("#ffce69") if retreat else Color("#55dcc1")
		draw_arc(Vector2.ZERO, Art.BOSS_ARC, 0, TAU * _phase_time / RECOVERY_TIME, 32, color, 3, true)
		if retreat:
			draw_arc(Vector2.ZERO, Art.BOSS_ARC + 9.0 - 20.0 * _phase_time, 0, TAU, 40, color, 2, true)


func _draw_lane(tint: Color, progress: float, radius: float) -> void:
	var end := _dash_end - global_position
	var along := end.normalized()
	var side := along.orthogonal()
	var fill := Color(tint, 0.18 + progress * 0.12)
	draw_line(Vector2.ZERO, end, fill, radius * 2, true)
	draw_circle(Vector2.ZERO, radius, fill, true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, along.angle() + PI / 2, along.angle() + PI * 1.5, 24, tint, 3, true)
	draw_circle(end, radius, fill, true, -1.0, true)
	draw_arc(end, radius, along.angle() - PI / 2, along.angle() + PI / 2, 24, tint, 3, true)
	for sign_side in [-1.0, 1.0]:
		var edge: Vector2 = side * radius * sign_side
		draw_line(edge, end + edge, tint, 3, true)
	for i in range(36, int(end.length()), 54):
		var tip := along * (i + 12 * progress)
		draw_polyline(PackedVector2Array([tip - along * 12 + side * 10, tip, tip - along * 12 - side * 10]),
			Color("#fff2b4"), 3, true)


func _draw_blast(progress: float, flash := 0.0) -> void:
	var tint := Color("#ffbc4e").lerp(Color("#ff415f"), progress)
	var fill := Color(tint, 0.13 + progress * 0.15)
	if flash > 0:
		tint = Color(1.0, 0.95, 0.7, flash)
		fill = Color(1.0, 0.58, 0.20, flash * 0.62)
	var center := Vector2.ZERO
	if _next_attack == BossPhase.RING:
		draw_arc(center, (RING_INNER + RING_OUTER) * 0.5, 0, TAU, 96, fill, RING_OUTER - RING_INNER, true)
		draw_arc(center, RING_OUTER, 0, TAU, 96, tint, 3, true)
		draw_arc(center, RING_INNER, 0, TAU, 64, tint, 3, true)
		if flash == 0:
			draw_arc(center, RING_INNER - 6.0, 0, TAU, 64, Color("#61e3cc"), 2, true)
		for i in 16:
			var dir := Vector2.from_angle(i * TAU / 16)
			draw_line(dir * (RING_OUTER - 14.0), dir * RING_OUTER, tint, 4, true)
	elif _next_attack == BossPhase.AFTERSHOCK:
		center = _cross_center - global_position
		_draw_aftershock(center, tint, fill)
	else:
		center = _cross_center - global_position
		var local_bounds := field
		local_bounds.position -= global_position
		var lanes := [
			Rect2(local_bounds.position.x, center.y - CROSS_HALF_WIDTH, local_bounds.size.x, CROSS_HALF_WIDTH * 2),
			Rect2(center.x - CROSS_HALF_WIDTH, local_bounds.position.y, CROSS_HALF_WIDTH * 2, local_bounds.size.y)
		]
		for lane: Rect2 in lanes:
			draw_rect(lane.intersection(local_bounds), fill)
			draw_rect(lane.intersection(local_bounds), tint, false, 3)
		draw_dashed_line(Vector2(local_bounds.position.x, center.y), Vector2(local_bounds.end.x, center.y), tint, 2, 10)
		draw_dashed_line(Vector2(center.x, local_bounds.position.y), Vector2(center.x, local_bounds.end.y), tint, 2, 10)
	if flash == 0:
		var timer_radius := RING_INNER - 14.0
		if _next_attack != BossPhase.RING:
			_draw_escape_arrows(center)
			timer_radius = 35.0
			# 贴身地裂的倒计时会被首领盖住，只挪读条，裂缝与躲避箭头仍指向落点。
			if center.length() < Art.BOSS_ARC + timer_radius:
				center = Vector2.ZERO
				timer_radius = Art.BOSS_ARC
		draw_arc(center, timer_radius, 0, TAU, 64, Color("#23172d"), 6, true)
		draw_arc(center, timer_radius, -PI / 2, TAU * progress - PI / 2, 64, Color("#fff4bb"), 4, true)


func _draw_aftershock(center: Vector2, tint: Color, fill: Color) -> void:
	var local_bounds := field
	local_bounds.position -= global_position
	var bounds := PackedVector2Array([local_bounds.position, Vector2(local_bounds.end.x, local_bounds.position.y),
		local_bounds.end, Vector2(local_bounds.position.x, local_bounds.end.y)])
	for direction in [Vector2(1,1), Vector2(1,-1)]:
		var axis: Vector2 = direction.normalized()
		var side := axis.orthogonal() * ECHO_HALF_WIDTH
		var start := center - axis * local_bounds.size.length()
		var end := center + axis * local_bounds.size.length()
		var strip := PackedVector2Array([start + side, end + side, end - side, start - side])
		for polygon in Geometry2D.intersect_polygons(strip, bounds):
			draw_colored_polygon(polygon, fill)
			polygon.append(polygon[0])
			draw_polyline(polygon, tint, 3, true)


# 两段预警分别指向斜角、原十字线。墙外、贴墙和熔印内不标安全点。
func _draw_escape_arrows(center: Vector2) -> void:
	var angle := PI / 4 if _next_attack == BossPhase.CROSS else 0.0
	for i in 4:
		var dir := Vector2.from_angle(angle + PI / 2 * i)
		var tip := center + dir * 106
		var point := global_position + tip
		if not field.grow(-15).has_point(point):
			continue
		if seal.is_active() and point.distance_to(seal.global_position) <= seal.RADIUS + 16:
			continue
		var tail := tip - dir * 12
		var side := dir.orthogonal() * 9
		var arrow := PackedVector2Array([tail + side, tip, tail - side])
		draw_polyline(arrow, Color("#172237"), 7, true)
		draw_polyline(arrow, Color("#60f5cf"), 4, true)


func take_damage(
		amount: float,
		knockback_dir: Vector2 = Vector2.ZERO,
		knockback_force: float = 0.0
) -> void:
	take_weapon_hit(amount, knockback_dir, knockback_force, false, "")


func take_weapon_hit(amount: float, knockback_dir: Vector2, knockback_force: float,
		critical: bool, source_id: String) -> void:
	if _is_dead or amount <= 0.0:
		return
	impact_direction = knockback_dir.normalized()
	impact_critical = critical
	impact_source = source_id
	current_hp -= amount
	damaged.emit(amount)

	if not _is_boss and knockback_force > 0.0 and knockback_dir.length_squared() > 0.0001:
		var resistance := 0.35 if enemy_data and enemy_data.enemy_type == EnemyData.EnemyType.TANK else 1.0
		knockback_velocity += knockback_dir.normalized() * knockback_force * resistance

	if current_hp <= 0.0:
		die()
	# 连击只在定格阶段允许更强的一击替换姿势，释放阶段连射不重复闪白。
	elif _hurt_left == 0.0 or (_hurt_left > HURT_RELEASE and _hurt_grade < 2):
		_start_hurt()


func _start_hurt() -> void:
	if not _art or not enemy_data:
		return
	var grade := int(impact_critical) + int(ImpactStyle.is_heavy(impact_source))
	if _hurt_left > 0.0:
		if grade <= _hurt_grade:
			return
		_hurt_left += HURT_HOLD_STEP * (grade - _hurt_grade)
	else:
		_hurt_left = HURT_RELEASE + 0.024 + HURT_HOLD_STEP * grade
		_hurt_rest = _art.transform
	_hurt_grade = grade
	_hurt_pending = true
	var power := 1.0 + 0.32 * grade
	if _is_boss:
		power *= 0.38
	elif enemy_data.enemy_type == EnemyData.EnemyType.ELITE:
		power *= 0.60
	_hurt_power = power
	_art.modulate = Color.WHITE.lerp(HURT_FLASH, power)

	# 沿来力方向压短，垂直方向略微撑开。用原姿势的基向量投影，斜击同样成立。
	var axis := impact_direction if impact_direction != Vector2.ZERO else Vector2.DOWN
	var wide := 1.0 + 0.08 * power
	var squeeze := axis * (0.20 * power)
	_hurt_pose.x = _hurt_rest.x * wide - squeeze * axis.dot(_hurt_rest.x)
	_hurt_pose.y = _hurt_rest.y * wide - squeeze * axis.dot(_hurt_rest.y)
	_hurt_pose.origin = _hurt_rest.origin + impact_direction * (3.2 * power)


func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	if seal != null:
		seal.cancel()
	if is_in_group("ranged_warning"):
		remove_from_group("ranged_warning")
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
	if seal != null:
		seal.cancel()
	if is_in_group("ranged_warning"):
		remove_from_group("ranged_warning")
	if is_in_group("enemies"):
		remove_from_group("enemies")
	queue_free()


# 只改变美术子节点。判定、施法中心和掉落始终以角色本体为准。
func _process(delta: float) -> void:
	if not enemy_data or _is_dead:
		return
	if _rest_scale == Vector2.ZERO:
		_rest_scale = _art.scale
		_action_time = fposmod(global_position.x * 0.027 + global_position.y * 0.041, TAU)
	if _hurt_left > 0.0:
		# 只停当前精灵的动作时钟。跨过定格末尾时把剩余时间交还给原动画。
		var before := _hurt_left
		if _hurt_pending:
			# 长帧的时间主要发生在命中前。保留一次压扁与闪光，不暂停逻辑和移动。
			delta = minf(delta, before - HURT_RELEASE)
			_hurt_pending = false
		_hurt_left = maxf(0.0, before - delta)
		if _hurt_left >= HURT_RELEASE:
			_art.transform = _hurt_pose
			return
		delta -= maxf(0.0, before - HURT_RELEASE)
		if before > HURT_RELEASE - HURT_FLASH_FADE:
			var flash := 1.0 - smoothstep(0.0, HURT_FLASH_FADE, HURT_RELEASE - _hurt_left)
			_art.modulate = Color.WHITE.lerp(HURT_FLASH, flash * _hurt_power)
	_action_time += delta * (0.52 if _frost_left > 0.0 else 1.0)
	var lift := 0.0
	var tilt := 0.0
	var stretch := 0.0
	# 目标在背后超过 6 像素才转身，贴身时保留朝向，只在转身时写入精灵。
	var aim_x := _facing_offset()
	var facing := 1.0 if _art.flip_h else -1.0
	if aim_x * facing < -6.0:
		facing = -facing
		_art.flip_h = facing > 0.0
	# 每帧每只怪都走这里，直接比较枚举值，避免逐项匹配类型。
	var kind := enemy_data.enemy_type
	if kind == EnemyData.EnemyType.FAST:
		# 俯冲前收翅上提，沿预警方向压低掠过，落地缓冲。
		if _phase == BossPhase.WINDUP:
			lift = -5.5
			tilt = -0.19 * facing
		elif _phase == BossPhase.DASH:
			tilt = 0.22 * facing
			stretch = -0.12
		elif _phase == BossPhase.RECOVER:
			stretch = -0.08
		else:
			var beat := sin(_action_time * 13.0)
			lift = -3.0 + 3.0 * beat
			tilt = facing * (0.08 - beat * 0.085)
			stretch = -0.046 * beat
	elif kind == EnemyData.EnemyType.TANK:
		var step := sin(_action_time * 5.2)
		tilt = 0.095 * step
		stretch = -0.065 * pow(absf(step), 4)
		lift = -1.7 * (1.0 - absf(step))
	elif kind == EnemyData.EnemyType.RANGED:
		var windup := _cast_time / CAST_DURATION
		lift = -2.3 + 2.3 * sin(_action_time * 6.5)
		tilt = facing * (-0.17 * windup + 0.19 * _impact_time / IMPACT_DURATION)
		stretch = 0.08 * windup
	elif kind == EnemyData.EnemyType.BOSS or kind == EnemyData.EnemyType.ELITE:
		var swing := sin(_action_time * 4.0)
		lift = -1.8 + 1.8 * swing
		stretch = 0.028 * swing
		if _phase == BossPhase.WINDUP:
			stretch = -0.10 * (1.0 - _phase_time / WINDUP_TIME)
			tilt = -0.11 * facing
		elif _phase == BossPhase.DASH:
			tilt = 0.19 * facing
			stretch = -0.08
		elif _phase == BossPhase.RECOVER:
			stretch = -0.07
		elif _phase != BossPhase.PURSUE:
			lift -= 3.0
			stretch = 0.07
	else:
		var step := sin(_action_time * 9.0)
		lift = -2.6 * absf(step)
		tilt = 0.096 * step + facing * 0.055
	var art_scale := _rest_scale * Vector2(1.0 - stretch * 0.8, 1.0 + stretch)
	var pose := Transform2D(tilt, art_scale, 0, Vector2(0, lift))
	if _hurt_left > 0.0:
		# 先越过自然姿势约两成，再回稳。基向量逐项插值保留斜向挤压。
		var t := 1.0 - _hurt_left / HURT_RELEASE
		var kick := 1.0 - 1.2 * smoothstep(0.0, 0.56, t) + 0.2 * smoothstep(0.56, 1.0, t)
		pose.x = pose.x.lerp(_hurt_pose.x, kick)
		pose.y = pose.y.lerp(_hurt_pose.y, kick)
		pose.origin = pose.origin.lerp(_hurt_pose.origin, kick)
	_art.transform = pose


func _facing_offset() -> float:
	if _phase == BossPhase.WINDUP or _phase == BossPhase.DASH:
		return _dash_end.x - global_position.x
	if _cast_time > 0:
		return _strike_position.x - global_position.x
	return target.global_position.x - global_position.x if is_instance_valid(target) else velocity.x


func _acquire_target() -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D


func _drop_loot(spawn_pos: Vector2) -> void:
	if _material_yield > 0:
		_spawn_drop(spawn_pos, DropItem.DropType.MATERIAL, _material_yield)
	if xp_value > 0:
		_spawn_drop(spawn_pos, DropItem.DropType.XP, xp_value)


# 敌人和掉落在冷启动时会间接引用彼此。只在脚本加载完成后才取场景。
static func create_drop() -> DropItem:
	if _drop_item_scene == null:
		_drop_item_scene = load("res://scenes/items/drop_item.tscn")
	return _drop_item_scene.instantiate() as DropItem


func _spawn_drop(spawn_pos: Vector2, type: int, value: int) -> void:
	var drop := create_drop()
	drop.field = field
	drop.auto_setup_on_ready = true
	drop.initial_type = type
	drop.initial_value = value
	# 先传入死亡位置，掉落物在进入场景时就能修正场外落点。
	var parent := get_parent()
	drop.position = parent.to_local(spawn_pos) if parent is Node2D else spawn_pos
	parent.add_child(drop)

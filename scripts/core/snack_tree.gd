extends Area2D

# 不阻挡走位，不计入刷怪、击杀、吸血或清场条件。
signal struck(at: Vector2, loss: float, broken: bool)
signal dropped(item: DropItem)

enum Kind { PAW, HEART, GOLD }
const Art := preload("res://scripts/utils/snack_tree_art.gd")
const HINTS := ["靠近打树拿材料", "打树捡果回血", "金树掉骨头饼干"]
const COLORS := [Color("78f5b3"), Color("ff8995"), Color("ffcd5c")]
const INSET := Vector2(68, 68)
const LIMIT := ArenaBorder.FIELD.end - INSET

var field := ArenaBorder.FIELD
var kind: int
var current_hp: float
var _max_hp: float
var _value: int
var _bonus_xp: int
var _bounce_rng := RandomNumberGenerator.new()
var _art := Sprite2D.new()
var _motion: Tween


# 首波给一次教学。其后每六个普通波打乱两棵爪币、两棵爱心、一棵金骨和一次空档。
# 分别从局种子和组号/波号派生，漏打一棵不会影响下波、刷怪或商店。
static func plan(run_seed: int, wave: int, duration: float) -> Dictionary:
	if wave < 1 or WaveManager.is_boss_wave(wave):
		return {}
	var rng := RandomNumberGenerator.new()
	var variant := Kind.PAW
	if wave > 1:
		# 首领波不消耗树种名额。
		var index := wave - 2
		if wave > WaveManager.MAX_WAVE:
			@warning_ignore("integer_division")
			index -= 1 + (wave - WaveManager.MAX_WAVE) / WaveManager.ENDLESS_INTERVAL
		var bag := [Kind.PAW, Kind.PAW, Kind.HEART, Kind.HEART, Kind.GOLD, -1]
		@warning_ignore("integer_division")
		rng.seed = hash([run_seed, "tree_kinds", index / bag.size()])
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap: int = bag[i]
			bag[i] = bag[j]
			bag[j] = swap
		variant = bag[index % bag.size()]
		if variant < 0:
			return {}
	rng.seed = hash([run_seed, "tree", wave])
	var spot := Vector2(rng.randf_range(-LIMIT.x, LIMIT.x), rng.randf_range(-LIMIT.y, LIMIT.y))
	if spot.length_squared() < 180.0 * 180.0:
		spot.x += 185.0 if spot.x > 0 else -185.0
	var value := 0
	var bonus_xp := 0
	match variant:
		Kind.PAW:
			value = rng.randi_range(4, 7)
		Kind.HEART:
			value = rng.randi_range(3, 5)
		Kind.GOLD:
			value = rng.randi_range(9, 13)
			bonus_xp = rng.randi_range(2, 4)
	var step := mini(wave, WaveManager.MAX_WAVE) - 1
	return {"kind":variant, "spot":spot.round(), "value":value, "bonus_xp":bonus_xp,
			"remaining":duration * rng.randf_range(0.35, 0.75), "bounce":rng.randi(),
			"hp":12.0 + 1.5 * step * step}


func setup(roll: Dictionary, player_position: Vector2) -> void:
	kind = roll.kind
	var spot: Vector2 = roll.spot
	if field == ArenaBorder.FIELD:
		# 小场地沿用固定的种子坐标，玩家已走到落点时换到对面。
		position = -spot if spot.distance_squared_to(player_position) < 170.0 * 170.0 else spot
	else:
		# 大场地在当前视野内出树。近墙时向内翻转，保留距离和独立随机序列。
		var limit := field.end - INSET
		if absf(player_position.x + spot.x) > limit.x:
			spot.x = -signf(player_position.x) * absf(spot.x)
		if absf(player_position.y + spot.y) > limit.y:
			spot.y = -signf(player_position.y) * absf(spot.y)
		position = (player_position + spot).clamp(-limit, limit)
	_max_hp = roll.hp
	current_hp = _max_hp
	_value = roll.value
	_bonus_xp = roll.bonus_xp
	_bounce_rng.seed = roll.bounce


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	z_index = -2
	add_to_group("snack_trees")
	var hitbox := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	hitbox.shape = circle
	add_child(hitbox)
	_art.texture = Art.texture(kind)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_art)
	_art.scale = Vector2.ONE * 0.35
	_motion = create_tween()
	_motion.tween_property(_art, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take_damage(amount: float) -> void:
	if current_hp <= 0 or amount <= 0 or is_queued_for_deletion():
		return
	var loss := minf(amount, current_hp)
	current_hp -= loss
	struck.emit(global_position, loss, current_hp <= 0)
	if current_hp <= 0:
		# 弹丸可能在物理查询中击碎树。退出索敌后，在本帧查询结束时才添加掉落。
		remove_from_group("snack_trees")
		hide()
		_scatter.call_deferred()
		return
	_motion.kill()
	_art.scale = Vector2(1.14, 0.83)
	_art.modulate = Color(1.8, 1.8, 1.6)
	_motion = create_tween().set_parallel()
	_motion.tween_property(_art, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_art, "modulate", Color.WHITE, 0.12)
	queue_redraw()


func _scatter() -> void:
	if is_queued_for_deletion():
		return
	# 敌人会预载同一场景。运行时取缓存，避免冷启动时经玩家、武器循环预载掉落。
	var scene: PackedScene = load("res://scenes/items/drop_item.tscn")
	var drop := scene.instantiate() as DropItem
	drop.field = field
	drop.auto_setup_on_ready = true
	drop.initial_type = [DropItem.DropType.MATERIAL, DropItem.DropType.TREAT, DropItem.DropType.BISCUIT][kind]
	drop.initial_value = _value
	drop.bonus_xp = _bonus_xp
	drop.bounce_rng = _bounce_rng
	drop.position = position
	get_parent().add_child(drop)
	dropped.emit(drop)
	queue_free()


func retire() -> void:
	if is_in_group("snack_trees"):
		remove_from_group("snack_trees")
	queue_free()


func _draw() -> void:
	draw_circle(Vector2(0, 21), 16, Color("120f2566"))
	if current_hp < _max_hp:
		draw_rect(Rect2(-22, -42, 44, 7), Color("211631"))
		draw_rect(Rect2(-21, -41, 42 * current_hp / _max_hp, 5), COLORS[kind])

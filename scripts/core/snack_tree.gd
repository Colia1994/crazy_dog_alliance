extends Area2D

# 不阻挡走位，不计入刷怪、击杀、吸血或清场条件。
signal struck(at: Vector2, loss: float, broken: bool)
signal dropped(item: DropItem)

enum Kind { PAW, HEART, GOLD }
const Art := preload("res://scripts/utils/snack_tree_art.gd")
const Descent := preload("res://scripts/ui/parcel_descent.gd")
const FLIGHT := 1.45
const UNZIP_TIME := 0.55
const UNZIP_RANGE := 68.0
const HINTS := ["贴近或打破", "爱心包·回血", "金骨包·双奖"]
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
var _hitbox: CollisionShape2D
var _art: Sprite2D
var _motion: Tween
var paired := false
var landed := false
var _wind := 0.0
var extra_value := 0
var _marker: Sprite2D
var _flight: Descent
var _second: Descent
var _unzip := 0.0
var _opened := false
var _pop := 0.0
const POP_TIME := 0.24


# 首波给一次教学。其后每六个普通波打乱两个材料包、两个爱心包、一个金骨包和一次空档。
# 分别从局种子和组号/波号派生，漏掉一包不会影响下波、刷怪或商店。
static func plan(run_seed: int, wave: int, duration: float) -> Dictionary:
	if wave < 1 or WaveData.has_boss(wave):
		return {}
	var rng := RandomNumberGenerator.new()
	var variant := Kind.PAW
	var twin := false
	if wave > 1:
		# 首领波不消耗空投名额。
		var index := wave - 2
		if wave > WaveData.CAMPAIGN_WAVES:
			@warning_ignore("integer_division")
			index -= 1 + (wave - WaveData.CAMPAIGN_WAVES) / WaveData.BOSS_INTERVAL
		# 每组有一份双包。标记某个袋位，保留原来的洗牌顺序与主奖分布。
		@warning_ignore("integer_division")
		var dual := hash([run_seed, "double", index / 6]) % 4
		var bag := [Kind.PAW, Kind.PAW, Kind.HEART, Kind.HEART, Kind.GOLD, -1]
		bag[dual] += 3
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
		twin = variant >= 3
		if twin:
			variant -= 3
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
	var step := mini(wave, WaveData.CAMPAIGN_WAVES) - 1
	return {"kind":variant, "spot":spot.round(), "value":value, "bonus_xp":bonus_xp,
			"remaining":duration * rng.randf_range(0.35, 0.75), "bounce":rng.randi(),
			"hp":12.0 + 1.5 * step * step, "paired":twin,
			"extra":2 if variant == Kind.PAW else 3, "wind":rng.randf_range(-1.0, 1.0)}


func setup(roll: Dictionary, player_position: Vector2) -> void:
	kind = roll.kind
	paired = roll.paired
	extra_value = roll.extra if paired else 0
	_wind = roll.wind
	var spot: Vector2 = roll.spot
	if field == ArenaBorder.FIELD:
		# 小场地沿用固定的种子坐标，玩家已走到落点时换到对面。
		position = -spot if spot.distance_squared_to(player_position) < 170.0 * 170.0 else spot
	else:
		# 大场地在当前视野内空投。近墙时向内翻转，保留距离和独立随机序列。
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
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	z_index = -2
	set_process(false)
	_flight = Descent.new()
	add_child(_flight)
	_flight.setup(kind, -absf(_wind) if paired else _wind)
	if paired:
		_second = Descent.new()
		add_child(_second)
		_second.setup(companion(), absf(_wind))
		_second.scale = Vector2.ONE * 0.82
	approach(0.0)


func companion() -> int:
	return Kind.HEART if kind == Kind.PAW else Kind.PAW


# 只用波次时钟。切后台或暂停不会提前落地，低帧率跨过落地时间也只落一次。
func approach(progress: float) -> void:
	if landed or is_queued_for_deletion():
		return
	var t := clampf(progress, 0.0, 1.0)
	_flight.sample(t)
	if paired:
		var split := 50.0 * (1.0 - smoothstep(0.48, 0.87, t))
		_flight.position.x = -split
		_second.position = Vector2(split, -split * 0.28)
		_second.sample(t)
		_second.modulate.a = 1.0 - smoothstep(0.77, 0.92, t)
	if t < 1.0:
		return
	landed = true
	_flight.hide()
	_flight.queue_free()
	if paired:
		_second.hide()
		_second.queue_free()
	collision_layer = 2
	add_to_group("snack_trees")
	_hitbox = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	_hitbox.shape = circle
	add_child(_hitbox)
	# 弹丸从首个子节点读受击圆。飞行指示牌可能先于落地出现。
	move_child(_hitbox, 0)
	_art = Sprite2D.new()
	_art.texture = Art.texture(kind)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_art)
	if paired:
		var tag := Sprite2D.new()
		tag.texture = Art.texture(companion())
		tag.position = Vector2(20, -18)
		tag.rotation = 0.21
		tag.scale = Vector2.ONE * 0.54
		_art.add_child(tag)
	queue_redraw()


# 大天台跑出落点视野时，仅在可玩区域边缘显示小包裹与指向。
func guide(view: Rect2) -> void:
	if view.has_point(global_position):
		if _marker:
			_marker.hide()
		return
	if not _marker:
		_marker = Sprite2D.new()
		_marker.texture = Art.texture(kind)
		_marker.scale = Vector2.ONE * 0.55
		_marker.z_index = 5
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(33,-12), Vector2(51,0), Vector2(33,12)])
		arrow.color = COLORS[kind]
		_marker.add_child(arrow)
		add_child(_marker)
	var dir := global_position - view.get_center()
	var half := view.size * 0.5 - Vector2(45, 55)
	_marker.global_position = view.get_center() + dir / maxf(absf(dir.x / half.x), absf(dir.y / half.y))
	_marker.get_child(0).rotation = dir.angle()
	_marker.show()


func try_unzip(distance_sq: float, delta: float) -> void:
	if not landed or _opened or is_queued_for_deletion():
		return
	if distance_sq <= UNZIP_RANGE * UNZIP_RANGE:
		_unzip = minf(UNZIP_TIME, _unzip + delta)
		queue_redraw()
		if _unzip >= UNZIP_TIME:
			_open(true)
	elif _unzip > 0.0:
		_unzip = maxf(0, _unzip - delta * 2)
		queue_redraw()


func take_damage(amount: float) -> void:
	if not landed or _opened or amount <= 0 or is_queued_for_deletion():
		return
	var loss := minf(amount, current_hp)
	current_hp -= loss
	struck.emit(global_position, loss, current_hp <= 0)
	if current_hp <= 0:
		_open()
		return
	if _motion:
		_motion.kill()
	_art.scale = Vector2(1.14, 0.83)
	_art.modulate = Color(1.8, 1.8, 1.6)
	_motion = create_tween().set_parallel()
	_motion.tween_property(_art, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.tween_property(_art, "modulate", Color.WHITE, 0.12)
	queue_redraw()


func _open(unzipped := false) -> void:
	_opened = true
	current_hp = 0
	remove_from_group("snack_trees")
	_art.hide()
	if _marker:
		_marker.hide()
	# 物理回调中不能修改碰撞区域。退出索敌后本帧发放，箱体余下的彩带动画不延迟奖励。
	set_deferred("collision_layer", 0)
	# 拆封当步移走受击圆。不能等按渲染帧播放的彩带结束再移除，
	# 留在物理空间的空包裹仍会影响密集碰撞的查询顺序。
	_hitbox.queue_free()
	if unzipped:
		# 靠近拆封在游戏帧内执行，即便倒计时此帧归零，也要赶上回收。
		_scatter()
	else:
		_scatter.call_deferred()


func _scatter() -> void:
	if is_queued_for_deletion():
		return
	var main := _drop(kind, _value, _bonus_xp)
	if paired:
		_drop(companion(), extra_value, 0, 18.0 if position.x < 0.0 else -18.0)
	dropped.emit(main)
	set_process(true)
	queue_redraw()


func _drop(type: int, amount: int, xp: int, offset := 0.0) -> DropItem:
	var drop := EnemyBase.create_drop()
	drop.field = field
	drop.auto_setup_on_ready = true
	drop.initial_type = [DropItem.DropType.MATERIAL, DropItem.DropType.TREAT, DropItem.DropType.BISCUIT][type]
	drop.initial_value = amount
	drop.bonus_xp = xp
	drop.bounce_rng = _bounce_rng
	drop.position = position + Vector2(offset, 0)
	get_parent().add_child(drop)
	return drop


func _process(delta: float) -> void:
	_pop += delta / POP_TIME
	if _pop >= 1.0:
		queue_free()
	else:
		queue_redraw()


func retire() -> void:
	if is_in_group("snack_trees"):
		remove_from_group("snack_trees")
	queue_free()


func _draw() -> void:
	if not landed:
		return
	if _opened:
		for i in 8:
			var dir := Vector2.from_angle(i * TAU / 8.0 + 0.28)
			var pos := dir * (14.0 + 38.0 * _pop) + Vector2.DOWN * _pop * (_pop * 44 - 35)
			var color: Color = COLORS[companion() if paired and i % 2 else kind]
			draw_line(pos, pos + dir.rotated(_pop * 4.0) * 8, Color(color, 1.0 - _pop), 3.2)
		return
	draw_circle(Vector2(0, 21), 21, Color("120f2566"))
	if _unzip > 0.0:
		draw_arc(Vector2.ZERO, 39, 0, TAU, 36, Color("1e1439bb"), 6)
		draw_arc(Vector2.ZERO, 39, -PI/2, TAU * _unzip / UNZIP_TIME - PI/2, 36, Color("fff7c1"), 4)
	if current_hp < _max_hp:
		draw_rect(Rect2(-22, -46, 44, 7), Color("211631"))
		draw_rect(Rect2(-21, -45, 42 * current_hp / _max_hp, 5), COLORS[kind])

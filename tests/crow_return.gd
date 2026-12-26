# godot --headless --fixed-fps 60 --script res://tests/crow_return.gd
extends SceneTree

# 不提供无敌时间，验证飞贼自己的判伤次数。
class Target extends CharacterBody2D:
	var hits: Array[float] = []
	func take_damage(amount: float) -> void:
		hits.append(amount)


class Lens extends Camera2D:
	var view := Rect2(-320, -180, 640, 360)
	func play_area() -> Rect2:
		return Rect2(view.position + global_position, view.size)


const START := Vector2(-220, 0)
const Feedback := preload("res://scripts/ui/hit_feedback.gd")
var player := Target.new()
var lens := Lens.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(message)


func _run() -> void:
	root.add_child(lens)
	root.add_child(player)
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 12
	player.add_child(shape)
	_default_dive()
	await _return_and_dodge()
	_fly_past()
	_turn_legibility()
	for fps in [30, 60, 120]:
		_sweep(fps)
	_interruption()
	_visibility()
	_corner()
	print("Crow return checks failed: ", failures)
	quit(int(failures > 0))


func _spawn(start := START):
	var data := EnemyData.new()
	data.id = "fast"
	data.enemy_type = EnemyData.EnemyType.FAST
	data.material_drop_min = 2
	data.material_drop_max = 2
	data.xp_value = 3
	var bird = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	bird.set_script(load("res://scripts/core/rooftop_crow.gd"))
	root.add_child(bird)
	bird.position = start
	bird.target = player
	bird.camera = lens
	bird.setup(data, GameEnums.DangerLevel.D0, 13)
	bird.set_physics_process(false)
	return bird


func _first_leg(bird) -> void:
	_check(bird._tick_cast(0.0) and bird._phase_time == 0.64, "first warning unchanged")
	_check(bird.z_index == 1, "telegraph clears later ground enemies")
	bird._tick_cast(0.65)
	bird._tick_cast(1.0)


func _default_dive() -> void:
	var bird = _spawn()
	_check(not bird.returns_once, "return is opt-in")
	_first_leg(bird)
	_check(player.hits == [bird.damage + 2] and not has_group("ranged_warning"), "ordinary dive hits once")
	_check(bird._phase == bird.BossPhase.RECOVER and bird._phase_time == 0.48 and bird.z_index == 0, "usual landing")
	bird._tick_cast(0.5)
	_check(not bird._can_cast and bird._phase == bird.BossPhase.PURSUE, "no extra attacks")
	bird.free()


func _return_and_dodge() -> void:
	player.hits.clear()
	var bird = _spawn()
	var other = _spawn(Vector2(145, 0))
	bird.returns_once = true
	_first_leg(bird)
	_check(bird.position == Vector2.ZERO and bird._dash_end == START, "reverse the same lane")
	_check(bird._phase == bird.BossPhase.WINDUP and bird._phase_time >= 0.78, "fresh warning after long frame")
	_check(not other._tick_cast(0) and get_node_count_in_group("ranged_warning") == 1, "reserve both legs")
	await physics_frame
	await physics_frame
	_check(bird._hitbox.overlaps_body(player), "return starts in real contact")
	bird._physics_process(0.10)
	_check(player.hits.size() == 1, "overlap does not deal contact damage during windup")
	bird._process(0)
	_check(bird._art.scale.x < bird._rest_scale.x * 0.8 and bird._art.flip_h, "fold before changing direction")
	bird._tick_cast(0.15)
	await process_frame
	bird._process(0)
	_check(not bird._art.flip_h and bird._art.scale == bird._rest_scale, "turn toward origin")
	player.position = Vector2(-80, bird.RADIUS + 1)
	bird.take_damage(1, Vector2.UP, 400)
	bird._tick_cast(0.52)
	_check(bird.position == Vector2.ZERO and bird._phase == bird.BossPhase.WINDUP, "wait through 770 ms")
	_check(bird._dash_end == START and player.hits.size() == 1, "no re-aim, knockback drift or contact damage")
	bird._tick_cast(0.2)
	bird._tick_cast(1)
	_check(bird.position == START and player.hits.size() == 1, "return can be dodged")
	_check(not has_group("ranged_warning") and other._tick_cast(0), "release on arrival")
	_check(bird.max_hp == other.max_hp and bird.speed == other.speed and bird.damage == other.damage
			and bird._material_yield == 2 and bird.xp_value == 3, "unchanged stats and loot")
	bird._tick_cast(0.5)
	_check(not bird._can_cast and bird.knockback_velocity == Vector2.ZERO, "recover and resume pursuit")
	bird.free()
	other.free()


func _fly_past() -> void:
	lens.position = Vector2.ZERO
	player.position = Vector2(155, 0)
	player.velocity = Vector2.LEFT * 80
	var normal = _spawn()
	var bird = _spawn()
	bird.returns_once = true
	_check(not normal._tick_cast(0.0) and bird._tick_cast(0.0), "only marked birds have a longer approach")
	var aim: Vector2 = player.position + player.velocity * (bird.WINDUP + START.distance_to(player.position) / bird.FLIGHT)
	var end: Vector2 = bird._dash_end
	_check(end.is_equal_approx(aim + Vector2.RIGHT * bird.FLY_PAST), "both the intercept and exit are visible")
	player.position = Vector2(0, 50)
	player.velocity = Vector2.ZERO
	bird._tick_cast(0.65)
	bird._tick_cast(1.2)
	_check(bird.position == end and bird._returning and bird._dash_end == START and bird.z_index == 1, "locked path back")
	bird._tick_cast(0.90)
	bird._tick_cast(1.2)
	_check(bird.position == START and bird.z_index == 0, "touch down under player")
	bird.free()
	normal.free()


func _sweep(fps: int) -> void:
	var bird = _spawn()
	bird.returns_once = true
	player.hits.clear()
	player.position = Vector2.ZERO
	bird._physics_process(0)
	player.position = Vector2(-110, bird.RADIUS)
	for i in 3 * fps:
		bird._physics_process(1.0 / fps)
		if not bird._can_cast:
			break
	_check(player.hits == [bird.damage + 2, bird.damage + 2], "one hit per pass at boundary @%d" % fps)
	_check(not bird._can_cast and bird.position == START and not has_group("ranged_warning"), "no third pass")
	bird.free()


func _turn_legibility() -> void:
	var bird = _spawn()
	bird.returns_once = true
	player.position = Vector2.ZERO
	_check(not bird.turn_marker().is_finite(), "no reserved space during ordinary flight")
	_first_leg(bird)
	var marker: Vector2 = bird.turn_marker()
	_check(marker == Vector2.LEFT * 42, "marker on locked lane")
	var fx := Feedback.new()
	root.add_child(fx)
	var bounds := Rect2(-320, -220, 640, 440)
	for x in [-310, -42, 310]:
		var hit := Feedback.Impact.new()
		hit.critical = true
		hit.origin = Vector2(x, marker.y + 30)
		hit.add_amount(326)
		hit.start_spark(Color.WHITE, Vector2.RIGHT)
		fx._reserved = Rect2(Vector2(x, marker.y), Vector2.ZERO).expand(Vector2(x + 42, 0)).grow(26)
		fx._layout_number(hit, ThemeDB.fallback_font, bounds)
		_check(hit.pos.x >= x + 67 or hit.pos.x + hit.width <= x - 25, "arrow and crow clear of outlined number")
		_check(hit.pos.x >= -315 and hit.pos.x + hit.width <= 315, "shift within view")
		var prior := hit.pos
		fx._reserved = Rect2()
		fx._layout_number(hit, ThemeDB.fallback_font, bounds)
		_check(hit.pos == prior, "numbers stay in place when marker disappears")
	bird._tick_cast(1.0)
	_check(not bird.turn_marker().is_finite(), "restore free space at launch")
	bird.free()
	fx.free()


func _interruption() -> void:
	for kill in [true, false]:
		player.position = Vector2.ZERO
		var bird = _spawn()
		bird.returns_once = true
		_first_leg(bird)
		player.hits.clear()
		if kill:
			bird.take_damage(bird.max_hp)
		else:
			bird._tick_cast(1)
			bird.retire()
		bird._physics_process(1.0)
		bird._physics_process(1.0)
		_check(not has_group("ranged_warning") and player.hits.is_empty(), "death or cleanup cancels return")
		bird.free()
	var queued = _spawn()
	queued.returns_once = true
	queued._tick_cast(0.0)
	player.add_to_group("ranged_warning")
	queued._tick_cast(1)
	queued._tick_cast(1)
	_check(get_nodes_in_group("ranged_warning") == [player], "yield to queued elite")
	player.remove_from_group("ranged_warning")
	queued.free()


func _visibility() -> void:
	for stage in 3:
		player.position = Vector2.ZERO
		var bird = _spawn()
		bird.returns_once = true
		lens.position = Vector2(500, 0)
		_check(not bird._tick_cast(0) and not has_group("ranged_warning"), "wait until on screen")
		lens.position = Vector2.ZERO
		bird._tick_cast(0)
		bird._tick_cast(1)
		player.position = Vector2(-100, 60)
		for i in stage:
			bird._tick_cast(1)
		# 镜头在第一程落地、返程预警或返程飞行时移开。
		lens.position = Vector2(-400, 0)
		bird._tick_cast(1)
		_check(bird._phase == bird.BossPhase.RECOVER and not has_group("ranged_warning"), "cancel off-screen")
		lens.position = Vector2.ZERO
		bird._tick_cast(1)
		_check(not bird._can_cast and bird.position == Vector2.ZERO, "no delayed surprise")
		bird.free()


func _corner() -> void:
	var bird = _spawn()
	bird.returns_once = true
	player.position = bird.field.end
	lens.position = player.position
	var start := player.position - Vector2(200, 50)
	bird.position = start
	_first_leg(bird)
	_check(bird.field.has_point(bird.position) and bird.position.distance_to(player.position) <= bird.RADIUS, "clamped landing")
	bird._tick_cast(1)
	bird._tick_cast(1)
	_check(bird.position == start and not has_group("ranged_warning"), "exact diagonal return")
	bird.free()

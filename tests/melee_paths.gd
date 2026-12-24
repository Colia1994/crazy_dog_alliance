# godot --headless --fixed-fps 60 --script res://tests/melee_paths.gd
extends SceneTree

const SWING := "res://scenes/weapons/melee_attack.tscn"
const BASE := Vector2(148, -119)
var failures := 0
var cases := 0
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()


class Target extends StaticBody2D:
	var hits := 0

	func take_damage(_amount: float, _dir := Vector2.ZERO, _force := 0.0) -> void:
		hits += 1


class Launcher extends Node2D:
	var fire: Callable

	func _physics_process(_delta: float) -> void:
		if fire.is_valid():
			fire.call()
			fire = Callable()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(label)


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	for fast in [false, true]:
		if fast:
			attrs.add_modifier("speed", GameEnums.Attribute.ATTACK_SPEED, 600)
			attrs.add_modifier("reach", GameEnums.Attribute.RANGE, 80)
		for w in db.get_all_weapons():
			if w.weapon_type != WeaponData.WeaponType.RANGED:
				await _fire(w, fast)
	_check(cases == 38, "all nineteen melee and special weapons at two tiers")
	print("Melee path cases: ", cases, ", failures: ", failures)
	quit(int(failures != 0))


func _target(arena: Node2D, pos: Vector2) -> Target:
	var body := Target.new()
	body.position = pos
	body.collision_layer = 2
	body.add_to_group("enemies")
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 2
	body.add_child(col)
	arena.add_child(body)
	return body


func _fire(w: WeaponData, fast: bool) -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	var launcher := Launcher.new()
	stage.add_child(launcher)
	launcher.position = BASE
	if fast:
		launcher.rotation = PI / 3
		launcher.scale = Vector2(0.8, 0.8)
	var tier := 3 if fast else 0
	var axis := Vector2(-4, 3).normalized() if fast else Vector2(3, -4).normalized()
	var distance := DamageCalculator.reach(w, tier, attrs)
	var forward := _target(stage, BASE + axis * (distance - 1))
	var beyond := _target(stage, BASE + axis * (distance + 7))
	var behind := _target(stage, BASE - axis * (distance - 2))
	var side := _target(stage, BASE + axis.orthogonal() * (distance - 1))
	var swing = load(SWING).instantiate()
	launcher.fire = func():
		launcher.add_child(swing)
		swing.setup(axis, w, tier, attrs)
	for i in 4:
		await physics_frame
		if swing.is_inside_tree():
			break
	_check(not swing._resolved and forward.hits == 0, w.id + " holds before contact")
	_check(swing.lifetime <= DamageCalculator.cooldown(w, tier, attrs), w.id + " retract by next swing")
	await physics_frame
	_check(swing._resolved and is_zero_approx(swing._strike_phase()), w.id + " first tick reaches contact")
	_check(forward.hits == 1 and beyond.hits == 0, w.id + " actual hits match reach")
	var slash: Sprite2D = swing.get_node("Sprite2D")
	if w.id in ["sword", "circular_saw"]:
		_check(slash.visible and is_zero_approx(slash.rotation)
				and is_equal_approx(slash.scale.x * slash.texture.get_width(), 2 * distance),
				w.id + " slash matches aim and full diameter at contact")
	var area := w.attack_pattern != WeaponData.AttackPattern.THRUST
	_check(side.hits == int(area) and behind.hits == int(area or w.id == "twin_fang"),
			w.id + " side and reverse coverage")
	if w.id == "tesla_coil":
		_check(swing._bolt_ends.size() == 3, "three arcs for three hits")
		for target in [forward, behind, side]:
			_check(swing._bolt_ends.has(swing.to_local(target.position)), "coil locks real contact")
	launcher.position += Vector2(24, 35)
	launcher.rotation += 0.5
	await physics_frame
	var offset: float = swing.to_global(Vector2.RIGHT * swing._effect_reach).distance_to(BASE + axis * distance)
	_check(offset < 0.001,
			w.id + " swing stays where it struck when the launcher moves")
	_check(forward.hits == 1, w.id + " no second damage during fade")
	stage.queue_free()
	await process_frame
	cases += 1

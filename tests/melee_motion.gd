# godot --headless --fixed-fps 60 --script res://tests/melee_motion.gd
extends SceneTree

const SWING := "res://scenes/weapons/melee_attack.tscn"
const DOG := "res://scripts/ui/dog_runner.gd"
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var arena := Arena.new()
var failures := 0


# 复刻实际出手顺序，武器先在物理帧创建，下一帧才结算。
class Arena extends Node2D:
	var pending: Callable

	func _physics_process(_delta: float) -> void:
		if pending.is_valid():
			pending.call()
			pending = Callable()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		failures += 1


func _run() -> void:
	root.add_child(db)
	root.add_child(attrs)
	root.add_child(arena)
	_motion()
	await _hammer()
	await _coil()
	print("Melee motion failures: ", failures)
	quit(int(failures != 0))


func _swing(id: String, dog = null):
	var swing = load(SWING).instantiate()
	arena.add_child(swing)
	swing.striker = dog
	swing.setup(Vector2.UP, db.get_weapon_by_id(id), 0, attrs)
	swing.crit_chance_total = 0.0
	return swing


func _motion() -> void:
	var rng_before := attrs.combat_rng.state
	var dog = load(DOG).new()
	var other = load(DOG).new()
	for i in 4:
		var swipe = _swing("fist" if i < 2 else "snow_claw", dog)
		_check(swipe._swipe_side == (1.0 if i % 2 == 0 else -1.0), "alternate on the same dog")
		if i == 0:
			var independent = _swing("fist", other)
			_check(independent._swipe_side == 1.0, "independent first swipe")
			independent.free()
		swipe.free()
	dog.free()
	other.free()
	var mid := {}
	for id in ["knife", "spear", "twin_fang", "wrench", "impact_drill", "coil_hook"]:
		var swing = _swing(id)
		_check(swing._thrust_extension(0) == 1 and swing._thrust_extension(1) == 0,
				id + " reaches the hitbox end then recovers")
		for i in 21:
			var extension: float = swing._thrust_extension(i / 20.0)
			_check(extension >= 0 and extension <= 1, id + " stays within reach")
		mid[id] = swing._thrust_extension(0.44)
		swing.free()
	_check(mid.knife < mid.spear and mid.spear < mid.coil_hook, "knife returns first, hook holds")
	var sword = _swing("sword")
	var saw = _swing("circular_saw")
	_check(sword._sweep_angle(0) == 0 and saw._sweep_angle(0) == 0, "contact on aim axis")
	_check(sword._sweep_angle(0.7) == sword._sweep_angle(0.9)
			and saw._sweep_angle(0.7) < saw._sweep_angle(0.9), "saw spins through sword recovery")
	sword.free()
	saw.free()
	_check(attrs.combat_rng.state == rng_before, "motion never consumes crit rolls")


func _target(at: Vector2):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	arena.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = at
	enemy.current_hp = 300
	return enemy


func _hammer() -> void:
	var side = _target(Vector2(65, 0))
	var victim = _target(Vector2(0, -43))
	var contact: Vector2 = victim.global_position
	await physics_frame
	arena.pending = func(): _swing("hammer")
	await physics_frame
	await physics_frame
	var hammer = arena.get_child(-1)
	_check(side.current_hp == 282 and victim.current_hp == 282, "one full-circle hit per body")
	victim.position = Vector2(70, 30)
	await physics_frame
	_check(hammer.to_global(hammer._hammer_hit).is_equal_approx(contact), "slam locked to first contact")
	for child in arena.get_children():
		child.free()


func _coil() -> void:
	var stale = _target(Vector2(0, -14))
	var live = []
	for i in 4:
		live.append(_target(Vector2(0, -40 - i * 24)))
	# 标记回收发生在碰撞结果已到、线圈结算之前，子受击区仍在树里。
	await physics_frame
	arena.pending = func(): _swing("tesla_coil")
	await physics_frame
	arena.pending = func(): stale.queue_free()
	await physics_frame
	var coil = arena.get_child(-1)
	for enemy in live:
		_check(enemy.current_hp == 290 and coil._bolt_ends.has(coil.to_local(enemy.global_position)),
				"queued victim cannot take a live target's arc")
	_check(coil._bolt_ends.size() == 4, "coil has four actual endpoints")

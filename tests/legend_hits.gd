# godot --headless --fixed-fps 60 --script res://tests/legend_hits.gd
extends SceneTree

# 同正式武器管理器一样在物理帧里出手，下一帧读取碰撞结果。
class Stage extends Node2D:
	var launch: Callable

	func _physics_process(_delta: float) -> void:
		if launch.is_valid():
			launch.call()
			launch = Callable()


var stage := Stage.new()
var db := ItemDatabase.new()
var attrs := AttributeSystem.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(stage)
	root.add_child(db)
	root.add_child(attrs)
	await _moon()
	await _storm()
	await _bow()
	await _cannon()
	await _hook()
	print("Legend hit failures: ", failures)
	quit(int(failures != 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _target(x: float, y := 0.0, hp := 500.0) -> Node2D:
	var e: Node2D = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	e.position = Vector2(x, y)
	stage.add_child(e)
	e.set_physics_process(false)
	e.max_hp = 500
	e.current_hp = hp
	return e


func _fire(id: String) -> void:
	var w := db.get_weapon_by_id(id)
	var ranged := w.weapon_type == WeaponData.WeaponType.RANGED
	var attack = load("res://scenes/weapons/%s.tscn" % ("projectile" if ranged else "melee_attack")).instantiate()
	stage.launch = func():
		stage.add_child(attack)
		attack.setup(Vector2.RIGHT, w, 3, attrs)
		attack.crit_chance_total = 0
	# 等攻击与残影完全退场，确保没有对同一目标再结算一轮伤害。
	for i in 42:
		await physics_frame


func _clear() -> void:
	for child in stage.get_children():
		child.queue_free()
	await process_frame


func _moon() -> void:
	var above := _target(35, 0, 251)
	var half := _target(-35, 0, 250)
	var below := _target(0, 35, 249)
	await _fire("moon_fang")
	_check(above.current_hp == 205 and half.current_hp == 181 and below.current_hp == 180,
			"moon damage uses the enemy's health immediately before impact")
	await _clear()


func _storm() -> void:
	var last := _target(112)
	var others: Array[Node2D] = []
	for i in 6:
		others.append(_target(18 + i * 15))
	await _fire("storm_lantern")
	for e in others:
		_check(e.current_hp == 458 and e._frost_left > 0, "storm hits and slows each of the nearest six")
	_check(last.current_hp == 500 and last._frost_left == 0, "no arc left for the seventh target")
	await _clear()


func _bow() -> void:
	var past_turn := _target(240)
	var hits := [_target(45), _target(98), _target(151), _target(135, 60)]
	await _fire("star_bow")
	for e in hits:
		_check(e.current_hp == 450, "two penetrations then a single ricochet")
	_check(past_turn.current_hp == 500, "star shot must leave the incoming line")
	await _clear()


func _cannon() -> void:
	# 两个相邻目标各挨一次直击和一次爆炸溅射，隔壁目标仅在第二次爆炸半径内。
	var first := _target(75)
	var next := _target(75, 40)
	var splash := _target(75, 80)
	await _fire("gear_hound")
	_check(first.current_hp == 431 and next.current_hp == 431 and splash.current_hp == 477,
			"one explosion on contact and one on the bounce")
	await _clear()


func _hook() -> void:
	var near := _target(130)
	var tip := _target(131)
	await _fire("coil_hook")
	_check(near.current_hp == 465 and is_equal_approx(tip.current_hp, 452.75),
			"hook bonus applies to final 30 percent of reach")
	await _clear()

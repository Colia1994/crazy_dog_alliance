extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/ember_seal.gd
const Seal := preload("res://scripts/core/ember_seal.gd")
const CENTER := Vector2(420, -130)
var failures := 0
var seal := Seal.new()
var target := Dummy.new()
var caster := Node2D.new()


class Dummy extends Node2D:
	var hits: Array[int] = []

	func take_damage(amount: int) -> void:
		hits.append(amount)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	root.add_child(target)
	root.add_child(caster)
	caster.position = Vector2(128, 25)
	caster.add_child(seal)
	_check(not seal.is_active() and not seal.contains_point(Vector2.ZERO), "starts dormant")
	seal.ignite(CENTER)
	target.position = CENTER
	caster.position = Vector2(-150, 95)
	caster.rotation = 1.0
	# 即使场景运行，首领不推进计时就不会结算。
	for i in 3: await process_frame
	_check(seal.is_warning() and seal.global_position == CENTER, "locked to world")
	_check(seal.contains_point(CENTER + Vector2(88, 0)), "edge is included")
	_check(not seal.contains_point(CENTER + Vector2(0, -88.01)), "outside edge is safe")
	_check_timing()
	_check_exit_and_return()
	_check_cancel()
	_check_player_defenses()
	print("Ember seal checks failed: ", failures)
	quit(1 if failures else 0)


func _check_timing() -> void:
	var frames: Array[int] = []
	for frame in range(1, 361):
		var before := target.hits.size()
		seal.tick(1.0 / 60.0, target, 6)
		if target.hits.size() != before:
			frames.append(frame)
		_check(seal.is_warning() == (frame < 66), "1.1s warning")
		_check(seal.is_active() == (frame < 318), "5.3s total")
	_check(frames == [66, 102, 138, 174, 210, 246, 282, 318], "eight pulses at 0.6s intervals")
	_check(target.hits == [6,12,18,24,30,30,30,30], "damage capped at five stacks")
	_check(not seal.visible and seal.heat == 0 and not seal.contains_point(CENTER), "expires cleanly")


func _check_exit_and_return() -> void:
	target.hits.clear()
	seal.ignite(CENTER)
	target.position = CENTER + Vector2(50, 0)
	seal.tick(1.1, target, 5)
	target.position = CENTER + Vector2(-88, 0)
	seal.tick(0.6, target, 5)
	_check(seal.heat == 2, "moving within the circle does not clear heat")
	target.position.x -= 1.0
	seal.tick(0.1, target, 5)
	_check(seal.heat == 0, "exit resets heat even between pulses")
	target.position = CENTER
	seal.tick(0.5, target, 5)
	_check(target.hits == [5,10,5], "return starts at base damage")
	target.position = Vector2.ZERO
	seal.tick(4.0, target, 5)
	_check(target.hits.size() == 3 and not seal.is_active(), "outside for remaining pulses")


func _check_cancel() -> void:
	target.position = CENTER
	for elapsed in [0.8, 1.75]:
		target.hits.clear()
		seal.ignite(CENTER)
		seal.tick(elapsed, target, 4)
		var before := target.hits.size()
		seal.cancel()
		seal.tick(6.0, target, 4)
		_check(not seal.is_active() and not seal.visible and seal.heat == 0, "cancel clears seal")
		_check(target.hits.size() == before, "no damage after cancel")


func _check_player_defenses() -> void:
	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = CENTER
	player.attribute_system.add_modifier("armor_fixture", GameEnums.Attribute.ARMOR, 10)
	var hp: float = player.current_hp
	seal.ignite(CENTER)
	seal.tick(1.1, player, 8)
	_check(player.current_hp == hp - 5.0 and player.is_invulnerable, "normal player armor and invulnerability")
	seal.tick(0.6, player, 8)
	_check(player.current_hp == hp - 5.0, "invulnerability still respected")
	seal.cancel()

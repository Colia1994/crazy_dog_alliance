extends "res://tests/playthrough.gd"

# Exercise the actual steering decisions as well as independent cast sampling.
var failures := 0


func _check(ok: bool, reason: String) -> void:
	if not ok:
		if failures < 5:
			push_error(reason)
		failures += 1


func _initialize() -> void:
	_test_sampling()
	_test_movement.call_deferred()


func _test_sampling() -> void:
	var a := ReactionInput.new(731, "miss")
	var b := ReactionInput.new(731, "miss")
	var control := ReactionInput.new(731, "slip")
	var events := []
	a.cue_observed.connect(func(event): events.append(event))
	seed(39)
	var expected := randi()
	seed(39)
	for i in 100:
		var lost := a.misses("seal")
		_check(b.misses("seal") == lost, "other warning types changed this roll")
		for frame in 66:
			_check(a.misses("seal") == lost, "rerolled while warning was visible")
			var keys := Vector2.RIGHT if frame < 30 else Vector2.UP
			_check(a.tick(keys) == control.tick(keys), "noticing a cue consumed timing or error RNG")
		_check(not a.misses("") and not b.misses(""), "impact was masked")
		b.misses("ring")
		_check(not control.misses("seal"), "slip should always notice")
	_check(events.size() == 100 and events[99].index == 100 and a.stats.cues == 100, "single event per cast")
	_check(a.stats.missed > 0 and a.stats.missed < 100, "seen and missed trials")
	_check(randi() == expected, "global RNG changed")


func _test_movement() -> void:
	var boss = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	root.add_child(boss)
	var data := EnemyData.new()
	data.id = "boss"
	data.enemy_type = EnemyData.EnemyType.BOSS
	boss.setup(data, GameEnums.DangerLevel.D0, 20)
	boss.set_physics_process(false)
	boss.position = Vector2(140, 0)
	boss._dash_end = Vector2(-280, 0)
	var pos := Vector2.ZERO
	var phase = boss.BossPhase
	var normal := Vector2(-85, 0) # Keep the ranger's usual 225 px spacing.
	for kind in ["seal","dash","ring","cross","echo"]:
		boss.seal.cancel()
		boss._phase = {"seal":phase.PURSUE, "dash":phase.WINDUP, "ring":phase.RING,
			"cross":phase.CROSS, "echo":phase.AFTERSHOCK}[kind]
		if kind == "seal":
			boss.seal.ignite(pos)
		_check(_boss_cue(boss) == kind, "missing cue " + kind)
		reaction = ReactionInput.new(1, "slip")
		var avoid := _duel_move(boss, pos)
		_check(avoid != normal, "visible warning should change direction " + kind)
		var skipped := 0
		for n in range(1, 65):
			reaction = ReactionInput.new(n, "miss")
			var motion := _duel_move(boss, pos)
			skipped += reaction.stats.missed
			_check(motion == (normal if reaction.stats.missed else avoid), "incorrect movement " + kind)
		_check(skipped > 0 and skipped < 64, "no spread for " + kind)
	boss.seal.ignite(pos)
	boss.seal.tick(1.1, null, 6)
	boss._phase = phase.WINDUP
	for n in range(1, 65):
		reaction = ReactionInput.new(n, "miss")
		_check(_duel_move(boss, pos) == _leave_marker(pos, pos), "missed dash hid active fire")
	boss._phase = phase.DASH
	_check(_boss_cue(boss) == "", "active dash is visible")
	boss.free()
	print("Warning checks failed: ", failures)
	quit(1 if failures else 0)

extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/boss_guard.gd
var failures := 0
var player
var guards := 0
var deaths := 0
var hits: Array[float] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.boss_guard_triggered.connect(func(): guards += 1)
	player.player_died.connect(func(): deaths += 1)
	player.player_damaged.connect(func(amount): hits.append(amount))
	_check_guard()
	_check_defenses()
	_check_skills()
	await _check_contacts()
	print("boss guard completed with %d failures" % failures)
	quit(1 if failures else 0)


func _check_guard() -> void:
	player.begin_wave()
	_check(player.can_guard_boss_hit(), "ready at full health")
	player.take_boss_hit(player.max_hp)
	_check(player.current_hp == 1 and guards == 1 and deaths == 0, "exact lethal hit leaves one HP")
	_check(hits == [player.max_hp - 1] and player.is_invulnerable, "report actual loss and allow retreat")
	player.heal(player.max_hp)
	_check(not player.can_guard_boss_hit(), "healing cannot restore a spent guard")
	player._update_invulnerability(1)
	player.take_boss_hit(99)
	_check(player.current_hp == 0 and guards == 1 and deaths == 1, "second lethal hit kills at full HP")
	player.begin_wave()
	_check(player.can_guard_boss_hit(), "wave start restores guard")
	player.current_hp -= 0.01
	player.take_boss_hit(99)
	_check(player.current_hp == 0 and guards == 1, "even fractional chip damage disables protection")
	player.begin_wave()
	player.max_hp = 1
	player.current_hp = 1
	player.take_boss_hit(1)
	_check(player.current_hp == 0 and guards == 1, "no guard for a one-HP build")


func _check_defenses() -> void:
	player.begin_wave()
	var attrs = player.attribute_system
	attrs.add_modifier("test", GameEnums.Attribute.DODGE, 60)
	attrs.combat_rng.seed = 42  # First roll 0.118, guaranteed dodge.
	var before: int = attrs.combat_rng.state
	player.is_invulnerable = true
	player.take_boss_hit(99)
	_check(attrs.combat_rng.state == before and player.can_guard_boss_hit(), "invulnerability precedes rolls")
	player.is_invulnerable = false
	player.take_boss_hit(99)
	_check(attrs.combat_rng.state != before and player.can_guard_boss_hit(), "dodge preserves guard")
	attrs.remove_all_from_source("test")
	attrs.add_modifier("test", GameEnums.Attribute.ARMOR, 10)
	player.take_boss_hit(18)
	_check(player.current_hp == player.max_hp - 11.25, "apply armor before checking for lethal damage")
	player._update_invulnerability(0.4)
	_check(not player.is_invulnerable, "ordinary boss hits retain the original invulnerability window")
	player.heal(player.max_hp)
	_check(player.can_guard_boss_hit(), "healing after nonlethal damage restores eligibility")
	player.take_boss_hit(30)
	_check(player.current_hp == 1 and guards == 2, "lethal after mitigation consumes guard")
	attrs.remove_all_from_source("test")


func _spawn(kind: EnemyData.EnemyType):
	var data := EnemyData.new()
	data.enemy_type = kind
	data.contact_damage = 20
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	if kind == EnemyData.EnemyType.ELITE:
		data.id = "elite_ram"
		enemy.set_script(load("res://scripts/core/elite_enemy.gd"))
	root.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0)
	enemy.set_physics_process(false)
	enemy.target = player
	return enemy


func _check_skills() -> void:
	var boss = _spawn(EnemyData.EnemyType.BOSS)
	var phase = boss.BossPhase
	player.position = Vector2(150, 0)
	for skill in [phase.WINDUP, phase.RING, phase.CROSS, phase.AFTERSHOCK]:
		player.begin_wave()
		boss.position = Vector2.ZERO
		boss._next_attack = skill
		boss._begin_attack()
		boss._tick_boss(boss._phase_time)
		if skill == phase.WINDUP:
			boss._tick_boss(1.0)
		_check(player.current_hp == 1, "boss skill %s is guardable" % phase.find_key(skill))
	player.begin_wave()
	boss.seal.ignite(player.position)
	boss.seal.tick(boss.seal.WARNING, player, 6)
	_check(player.current_hp == 1, "only the opening blast can trigger guard")
	player._update_invulnerability(boss.seal.INTERVAL)
	boss.seal.tick(boss.seal.INTERVAL, player, 6)
	_check(player.current_hp == 1 and boss.seal.heat == 2, "guard allows one pulse to escape without cooling the fire")
	player._update_invulnerability(boss.seal.INTERVAL)
	boss.seal.tick(boss.seal.INTERVAL, player, 6)
	_check(player.current_hp == 0, "standing in the seal still kills on the next pulse")
	# Fresh, unused guard and full health when entering fire after the blast.
	player.begin_wave()
	boss.seal.ignite(Vector2.ZERO)
	boss.seal.tick(boss.seal.WARNING, player, 40)
	player.position = Vector2.ZERO
	boss.seal.tick(boss.seal.INTERVAL, player, 40)
	_check(player.current_hp == 0, "later pulses bypass guard")
	boss.free()
	player.begin_wave()
	var elite = _spawn(EnemyData.EnemyType.ELITE)
	elite.position = Vector2(-150, 0)
	elite._lock_attack()
	elite._tick_cast(elite.RUSH_WINDUP)
	elite._tick_cast(1.0)
	_check(player.current_hp == 0, "elite rush shares dash geometry but cannot trigger guard")
	elite.free()


func _check_contacts() -> void:
	for kind in [EnemyData.EnemyType.BASIC, EnemyData.EnemyType.BOSS]:
		player.begin_wave()
		var enemy = _spawn(kind)
		enemy.position = player.position
		for i in 3: await physics_frame
		enemy._physics_process(1.0 / 60.0)
		_check(player.current_hp == 0, "contact is never guarded, type %d" % kind)
		enemy.free()

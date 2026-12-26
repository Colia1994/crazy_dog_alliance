extends SceneTree

const A := GameEnums.Attribute
const Progress := preload("res://scripts/core/crew_progress.gd")
var failures := 0
var roster := CharacterSystem.new()
var gm


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	gm = root.get_node("GameManager")
	gm.progress = Progress.new("")
	gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	root.add_child(roster)
	var roles := {}
	var starters := {}
	for dog in roster.get_all_characters():
		_check(gm.start_new_game(dog, GameEnums.DangerLevel.D0, 218), dog.id + " unlocked")
		change_scene_to_file("res://scenes/main/game.tscn")
		await scene_changed
		var game = current_scene
		var player = game.player
		var wm = player.weapon_manager
		var attrs: AttributeSystem = player.attribute_system
		var weapon: WeaponData = wm.weapons[0].data
		_check(wm.weapons.size() == 1 and weapon.id == dog.default_weapon_id() and
				dog.allows_weapon(weapon) and not weapon.legendary, dog.id + " legal starter")
		_check(not dog.role.is_empty() and not dog.tactic.is_empty(), dog.id + " gameplay identity")
		starters[weapon.id] = true
		roles[dog.role] = true
		var status: String = game._build_pause_data().crew_status
		_check(not status.is_empty(), dog.id + " pause role")
		if dog.id == "ranger":
			_check("护甲 +3" in dog.passive_description and status == "跑动护甲 +0", "running armor advertised, idle starts unarmored")
			Input.action_press("move_right")
			for tick in 4:
				await physics_frame
			_check(attrs.get_attribute(A.ARMOR) == 3 and attrs.get_attribute(A.ATTACK_SPEED) == 0 and
					game._build_pause_data().crew_status == "跑动护甲 +3", "moving ranger has armor, not collie attack speed")
			player.position.x = player.field.end.x
			await physics_frame
			_check(attrs.get_attribute(A.ARMOR) == 0, "no armor from pushing into wall")
			player.position = Vector2.ZERO
			await physics_frame
			Input.action_release("move_right")
			_check(attrs.get_attribute(A.ARMOR) == 3, "moving again restores armor")
			await physics_frame
			_check(attrs.get_attribute(A.ARMOR) == 0, "release removes armor")
			Input.action_press("move_right")
			await physics_frame
			Input.action_release("move_right")
			player.end_wave()
			_check(attrs.get_attribute(A.ARMOR) == 0, "no armor bonus during shopping")
		match dog.id:
			"brawler":
				_check(weapon.id == "riot_shield" and dog.compact_arena and attrs.get_attribute(A.SPEED) == -10 and
						attrs.get_attribute(A.ARMOR) == 3, "heavy shield trades speed for armor")
			"chunky":
				_check(attrs.get_attribute(A.HP_REGEN) == 0 and attrs.get_attribute(A.LIFE_STEAL) == -100,
						"no passive regeneration or leech")
				Input.action_press("move_right")
				for tick in 8:
					await physics_frame
				_check(player.patrol_distance == 0, "no charge while at full health")
				player.current_hp = 5
				player.position.x = player.field.end.x
				for tick in 52:
					await physics_frame
				_check(player.current_hp == 5 and player.patrol_distance == 0, "leaning into wall cannot heal")
				player.position = Vector2.ZERO
				for tick in 51:
					await physics_frame
				Input.action_release("move_right")
				_check(player.current_hp == 6 and player.patrol_distance < 15, "heal once per 160 pixels")
				player.begin_wave()
				_check(player.patrol_distance == 0, "patrol distance resets between waves")
			"apprentice":
				var hp: float = player.max_hp
				for level in range(2, 33):
					game._offered_level = level
					game._on_upgrade_selected(null)
				_check(player.max_hp == hp - 8 and attrs.get_attribute(A.MELEE_DAMAGE) == 31 and
						attrs.get_attribute(A.ELEMENTAL_DAMAGE) == 16, "stat growth continues after HP cost ends")
			"one_armed":
				_check(not wm.add_weapon(game.item_database.get_weapon_by_id("fist")), "one slot only")
				for wave in [4, 5, 5, 20, 40]:
					game._start_wave(wave)
					var expected := 50 + 12 * clampi(wave - 4, 0, 16)
					_check(attrs.get_attribute(A.DAMAGE) == expected, "solo curve, no stacking, wave %d" % wave)
			"gladiator":
				wm.add_weapon(weapon)
				_check(attrs.get_attribute(A.ATTACK_SPEED) == -10, "duplicates do not grant attack speed")
				wm.add_weapon(game.item_database.get_weapon_by_id("sword"))
				_check(attrs.get_attribute(A.ATTACK_SPEED) == 5, "different weapons grant speed")
			"engineer":
				wm.add_weapon(game.item_database.get_weapon_by_id("hammer"))
				_check(attrs.get_attribute(A.ENGINEERING) == 3, "exclude off-family weapons")
				wm.add_weapon(weapon)
				game._recompute_dynamic_passives()
				_check(attrs.get_attribute(A.ENGINEERING) == 5, "second tool adds one plus set bonus")
				wm.remove_weapon(2)
				_check(attrs.get_attribute(A.ENGINEERING) == 3, "selling removes both bonuses")
			"collie":
				Input.action_press("move_right")
				await physics_frame
				await physics_frame
				await physics_frame
				_check(attrs.get_attribute(A.ATTACK_SPEED) == 20, "run speed bonus applied once")
				player.position.x = player.field.end.x
				await physics_frame
				_check(attrs.get_attribute(A.ATTACK_SPEED) == 0, "pushing into wall is not running")
				Input.action_release("move_right")
				player.position = Vector2.ZERO
				Input.action_press("move_left")
				await physics_frame
				Input.action_release("move_left")
				game._on_wave_cleared([] as Array[Node])
				_check(attrs.get_attribute(A.ATTACK_SPEED) == 0, "no bonus leaks to shop")
				paused = false
			"schnauzer":
				player.current_hp = 3
				player.add_materials(24)
				_check(player.current_hp == 3, "no early healing")
				_check("再捡 1 材料" in game._build_pause_data().crew_status, "pause shows exact progress")
				player.add_materials(50)
				_check(player.current_hp == 5 and game.economy_manager.get_materials() == 74,
						"bulk pickup does not spend collected materials")
				player.add_materials(1)
				_check(player.current_hp == 6, "remainder kept")
				player.add_materials(24)
				player.begin_wave()
				player.current_hp = 3
				player.add_materials(1)
				_check(player.current_hp == 3, "collection resets per wave")
			"xiaoxue", "dachshund":
				var target = _dummy(game)
				var swing = load("res://scenes/weapons/melee_attack.tscn").instantiate()
				game.add_child(swing)
				swing.setup(Vector2.RIGHT, weapon, 0, attrs)
				swing.crit_chance_total = 0
				swing._apply_damage(target)
				_check(is_equal_approx(100 - target.current_hp, swing.damage), "base strike before chill")
				if dog.id == "dachshund":
					_check(is_equal_approx(target.knockback_velocity.length(), 220.0 * 1.35), "engineering push")
					swing.setup(Vector2.RIGHT, game.item_database.get_weapon_by_id("hammer"), 0, attrs)
					_check(swing.knockback_force == 220, "hammer unaffected")
				else:
					target.apply_frost()
					var before: float = target.current_hp
					swing._apply_damage(target)
					_check(is_equal_approx(before - target.current_hp, swing.damage * 1.2), "chilled follow-up")
			"samoyed":
				var first = _dummy(game)
				var other = _dummy(game)
				other.position = Vector2(30, 0)
				var far = _dummy(game)
				far.position = Vector2(60, 0)
				var shot = load("res://scenes/weapons/projectile.tscn").instantiate()
				game.add_child(shot)
				shot.setup(Vector2.RIGHT, weapon, 0, attrs)
				shot._try_hit(first)
				_check(other.is_chilled() and not first.is_chilled() and not far.is_chilled(), "chill only splash victims")
			"hunter", "ranger":
				if dog.id == "hunter":
					_check("200 像素" in status, "explain the range threshold before first hit")
				for overshoot in [1.0, 2.0]:
					var target = _dummy(game)
					var shot = load("res://scenes/weapons/projectile.tscn").instantiate()
					game.add_child(shot)
					shot.setup(Vector2.RIGHT, weapon, 0, attrs)
					shot.crit_chance_total = 0
					shot.distance_traveled = 201.0
					var factor := 1.2 if dog.id == "hunter" and overshoot == 1.0 else 1.0
					var expected: float = 100.0 - shot.damage * factor
					shot._try_hit(target, overshoot)
					_check(is_equal_approx(target.current_hp, expected), "long shot uses true contact distance")
					shot._try_hit(target)
				if dog.id == "hunter":
					_check(game._build_pause_data().crew_status == "本波直击 2 次，远射增伤 1 次",
							"one in-range hit, one short hit and no repeated target")
					var splash = load("res://scenes/weapons/projectile.tscn").instantiate()
					game.add_child(splash)
					splash.setup(Vector2.RIGHT, game.item_database.get_weapon_by_id("flamethrower"), 0, attrs)
					splash.distance_traveled = 210.0
					var near = _dummy(game)
					splash._try_hit(_dummy(game))
					_check(near.current_hp < 100 and attrs.direct_hits == 3 and attrs.sniper_hits == 2,
							"splash never inflates direct hit counts")
					player.end_wave()
					_check(attrs.sniper_hits == 2, "shop retains the previous wave counts")
					attrs.direct_hits = 12345
					attrs.sniper_hits = 10342
					game._pause_game()
					for i in 3:
						await process_frame
					var ui = game.pause_menu
					var label: Label = ui._crew_status
					_check("10342" in label.text and label.get_line_count() == 1 and
							label.get_global_rect().end.x <= ui._sound_button.get_global_rect().position.x and
							root.get_visible_rect().encloses(ui._center_panel.get_global_rect()),
							"long shot counter leaves settings and resume inside pause panel")
					game._resume_game()
					player.begin_wave()
					_check(game._build_pause_data().crew_status == status, "new wave clears long shots")
				_check(attrs.direct_hits == 0 and attrs.sniper_hits == 0, "no counters on other dogs or new waves")
				attrs.reset()
				_check(attrs.crew_id.is_empty(), "new run resets sniper bonus")
	_check(roles.size() == 16 and starters.size() == 16, "16 distinct roles and starters")
	print("Crew trait checks failed: ", failures)
	quit(1 if failures else 0)


func _dummy(game: Node):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	game.add_child(enemy)
	enemy.current_hp = 100
	return enemy

# godot --headless --fixed-fps 60 --script res://tests/weapon_readability.gd
extends SceneTree

var db := ItemDatabase.new()
var stats := AttributeSystem.new()
var manager
var target := Node2D.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	arena.add_child(db)
	arena.add_child(stats)
	arena.add_child(target)
	manager = load("res://scripts/core/weapon_manager.gd").new()
	arena.add_child(manager)
	manager.set_physics_process(false)
	manager.attribute_system = stats
	for id in ["snow_claw", "spring_bone", "fist", "knife", "riot_shield"]:
		manager.add_weapon(db.get_weapon_by_id(id))
	_check(not manager.weapon_sprites[0].visible, "no extra claw icon")
	for i in [3, 4]:
		var icon: Sprite2D = manager.weapon_sprites[i]
		_check(is_equal_approx(icon.position.length(), 30) and is_equal_approx(icon.scale.x, 1.2)
				and icon.modulate == Color.WHITE, "only visible weapons count")
	manager.add_weapon(db.get_weapon_by_id("pistol"))
	_check(manager.weapon_sprites[4].position.length() > 37, "three icons need foot clearance")
	while manager.get_weapon_count():
		manager.remove_weapon(0)
	for id in ["sword", "knife", "riot_shield", "rubber_ball", "pistol", "shotgun"]:
		manager.add_weapon(db.get_weapon_by_id(id))
	await process_frame
	for fps in [30, 60, 120]:
		_mixed_volley(fps)
	print("Weapon readability failures: ", failures)
	quit(int(failures > 0))


func _mixed_volley(fps: int) -> void:
	var dt := 1.0 / fps
	var icons: Array = manager.weapon_sprites
	var tweens := get_processed_tweens().size()
	var nodes: int = manager.get_child_count()
	for i in 6:
		var icon: Sprite2D = icons[i]
		if i < 4:
			_check(icon.position.length() >= 37 and icon.position.length() <= 42
					and icon.scale.x >= 0.75 * 1.2 and icon.scale.x <= 0.8 * 1.2
					and icon.modulate.a < 0.8, "compact stow outside body")
		else:
			var pivot := Vector2.from_angle(TAU * i / 6 - PI / 2) * 30
			_check(icon.position.is_equal_approx(pivot) and is_equal_approx(icon.scale.x, 1.2)
					and icon.modulate.a < 1.0, "unaltered gun geometry")
	var blade: Sprite2D = icons[0].blade
	var stored: Vector2 = icons[0].position
	var alpha: float = icons[0].modulate.a
	# 剑收在正上方，敌人在正下方。出手和收回都不能从头上穿过。
	target.position = Vector2.DOWN * 50
	manager.target_enemy = target
	var rng := stats.combat_rng.state
	manager._tick_weapons(dt)
	manager._update_sprite_states()
	manager.target_enemy = null
	var attacks := get_nodes_in_group("player_attacks")
	_check(attacks.size() == 8 and stats.combat_rng.state == rng, "six triggers and three pellets")
	_check(blade.visible and blade.position.normalized().is_equal_approx(Vector2.DOWN)
			and blade.modulate.a < 1, "windup already on hit axis")
	_check(attacks[3].position.is_equal_approx(Vector2.DOWN * 16), "throw still leaves paw")
	for i in [4, 5]:
		var gun: Sprite2D = icons[i]
		var pivot: Vector2 = gun.get_meta("base_pos")
		var muzzle := pivot + pivot.direction_to(target.position) * float(gun.get_meta("barrel"))
		_check(attacks[i].position.is_equal_approx(muzzle) and gun.modulate.a == 1.0, "clear muzzle flash")
	var size := 1.55
	for frame in range(1, int(fps * 0.2) + 2):
		manager._tick_weapons(dt)
		manager._update_sprite_states()
		_check(icons[0].position == stored and icons[3].scale.x > 0.65, "stationary stow, no zero scale")
		if frame == 1:
			_check(is_equal_approx(blade.scale.x, 1.55) and blade.modulate.a == 1.0
					and icons[0].modulate.a == 0.0 and is_equal_approx(icons[2].scale.x, 1.55), "full at contact")
		if blade.visible:
			var phase := (frame * dt - dt) / (0.20 - dt)
			var aim := Vector2.DOWN.rotated(attacks[0]._sweep_angle(phase))
			_check(blade.position.normalized().is_equal_approx(aim) and blade.position.length() >= 37
					and blade.scale.x <= size + 0.0001, "follow sweep, never cross face")
			size = blade.scale.x
	_check(not blade.visible and icons[0].modulate.a == alpha and icons[0].modulate.r < 1,
			"back in slot while cooling")
	manager._tick_weapons(1.0)
	manager._update_sprite_states()
	_check(icons[0].modulate.r == 1 and tweens == get_processed_tweens().size()
			and nodes == manager.get_child_count(), "ready, no per-strike animation allocation")
	for attack in attacks:
		attack.free()

# godot --headless --fixed-fps 60 --script res://tests/arena_motion.gd
extends SceneTree

const Art = preload("res://scripts/utils/dog_portraits.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/characters/player.tscn")
	var manager := root.get_node("GameManager")
	var sprites := root.get_node("SpriteGenerator")
	var roster := CharacterSystem.new()
	var db := ItemDatabase.new()
	var demo = load("res://scripts/ui/weapon_demo.gd").new()
	for node in [roster, db, demo]:
		root.add_child(node)
	var colors := []
	for dog in roster.get_all_characters():
		manager.current_character = dog
		var player = scene.instantiate()
		root.add_child(player)
		var sprite: Sprite2D = player.get_node("Sprite2D")
		demo.preview(dog.id, db.get_weapon_by_id(dog.default_weapon_id()))
		_check(demo._dog_id == dog.id and sprite.texture == sprites.get_sprite("dog_" + dog.id), dog.id + " previews")
		_check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				and demo.texture_filter == sprite.texture_filter, dog.id + " smooth sampling")
		demo._process(1.65)
		_check(is_equal_approx(demo._elapsed, 0.2) and is_equal_approx(demo._pose_clock, 1.65),
				dog.id + " attack loops without interrupting character animation")
		demo.preview(dog.id, db.get_weapon_by_id("sword"))
		_check(is_equal_approx(demo._pose_clock, 1.65), dog.id + " weapon switch keeps pose")
		_check(player._accent == Art.accent(dog.id) and player._accent not in colors, dog.id + " accent")
		colors.append(player._accent)
		var rng_state: int = player.attribute_system.combat_rng.state
		var blinked := false
		for frame in 90:
			player.velocity = Vector2.RIGHT * 200 if frame >= 45 else Vector2.ZERO
			player._animate(1.0 / 30.0)
			blinked = blinked or sprite.texture == sprites.get_sprite("blink_" + dog.id)
			var width := sprite.texture.get_width() * sprite.scale.x
			_check(width > 49 and width < 61, dog.id + " display size")
			if frame == 45:
				_check(player._pace > 0.0 and player._pace < 1.0, dog.id + " gradual acceleration")
			if frame in [21, 65]:
				var pose := Motion.pose(dog.id, (frame + 1) / 30.0, frame >= 45)
				_check(sprite.position.is_equal_approx(Vector2(0, -3) + pose.origin * 55.0), dog.id + " pose")
		_check(blinked and player.attribute_system.combat_rng.state == rng_state, dog.id + " blink, independent of combat")
		_check(player.transform == Transform2D.IDENTITY and player.weapon_manager.transform == Transform2D.IDENTITY,
				dog.id + " motion leaves physics and weapons anchored")
		player.free()
	manager.current_character = roster.get_character_by_id("one_armed")
	var runner = scene.instantiate()
	root.add_child(runner)
	await _check_contact(runner)
	print("Arena motion checks failed: ", failures)
	quit(1 if failures else 0)


func _check_contact(player) -> void:
	await physics_frame
	Input.action_press("move_left")
	for i in 12: await physics_frame
	Input.action_release("move_left")
	var distance: float = 12.0 * player.BASE_MOVE_SPEED / Engine.physics_ticks_per_second
	_check(player.position.is_equal_approx(Vector2.LEFT * distance) and player.get_node("Sprite2D").flip_h,
			"running animation preserves movement speed and faces left")
	# Contact threshold is body radius 12 plus enemy hitbox radius 10.
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	enemy.speed = 0
	enemy.damage = 2
	enemy.position = player.position + Vector2(23, 0)
	root.add_child(enemy)
	for i in 15: await physics_frame
	_check(player.current_hp == player.max_hp and is_zero_approx(player._pace), "no hit outside physics shape")
	enemy.position.x -= 2
	for i in 5: await physics_frame
	_check(player.current_hp == player.max_hp - 2 and player.get_node("Sprite2D").modulate == Color("ff879b"),
			"contact still hits and flashes")

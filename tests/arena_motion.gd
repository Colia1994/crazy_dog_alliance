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
		_check(demo._dog_id == dog.id and player._runner._id == dog.id and sprite.texture == player._runner._parts.side, dog.id + " previews")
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
			blinked = blinked or sprite.texture == player._runner._parts.side_blink
			var width := sprite.texture.get_width() * sprite.scale.x
			_check(width > 35 and width < 44, dog.id + " display size")
			if frame == 45:
				_check(player._pace > 0.0 and player._pace < 1.0, dog.id + " gradual acceleration")
			if frame == 21:
				_check(is_zero_approx(player._runner.cycle), dog.id + " idle paws stay planted")
			if frame == 65:
				var rig = player._runner
				var phase: float = fposmod(21.0 * 200 / (30 * rig._shape.z),1.0)
				_check(is_equal_approx(rig.cycle,phase), dog.id + " trot follows distance")
				_check(sprite.position.x > rig._chest.x and rig._chest.x > rig._hip.x, dog.id + " faces right")
				_check(rig.paws.size() == 4 and not rig.paws[0].is_equal_approx(rig.paws[1]), dog.id + " four legs")
		_check(blinked and player.attribute_system.combat_rng.state == rng_state, dog.id + " blink, independent of combat")
		_check(player.transform == Transform2D.IDENTITY and player.weapon_manager.transform == Transform2D.IDENTITY,
				dog.id + " motion leaves physics and weapons anchored")
		_check_steps(player, dog.id)
		player.free()
	manager.current_character = roster.get_character_by_id("one_armed")
	var runner = scene.instantiate()
	root.add_child(runner)
	await _check_contact(runner)
	print("Arena motion checks failed: ", failures)
	quit(1 if failures else 0)


func _check_steps(player, id: String) -> void:
	var rig = player._runner
	var positions: Array = []
	for fps in [30,60,120]:
		rig.cycle = 0.0
		for frame in fps:
			player._animate(1.0/fps, Vector2.RIGHT*193)
		positions.append(rig.paws.duplicate())
	for leg in 4:
		_check(positions[0][leg].distance_to(positions[1][leg]) < 0.01 and positions[0][leg].distance_to(positions[2][leg]) < 0.01,
				id + " frame independent travel")
	rig.cycle = 0
	player._animate(0.01,Vector2.RIGHT*200)
	var back: Vector2 = rig.paws[0]
	var across: Vector2 = rig.paws[3]
	player._animate(0.02,Vector2.RIGHT*200)
	_check(is_equal_approx(back.x-rig.paws[0].x,4.0) and is_equal_approx(across.x-rig.paws[3].x,4.0), id + " diagonal paws plant")
	for frame in 14:
		player._animate(1.0/60.0, Vector2.UP*200)
	_check(rig._head.texture == rig._parts.back and rig._chest.y < rig._hip.y, id + " rear view")
	for frame in 14:
		player._animate(1.0/60.0, Vector2.DOWN*200)
	_check(rig._head.texture != rig._parts.back and rig._chest.y > rig._hip.y, id + " front view")
	var stop: float = rig.cycle
	for frame in 14:
		player._animate(1.0/60.0, Vector2.ZERO)
	_check(stop == rig.cycle and is_zero_approx(player._pace), id + " stop feet while tail wags")


func _check_contact(player) -> void:
	await physics_frame
	Input.action_press("move_left")
	for i in 12: await physics_frame
	Input.action_release("move_left")
	_check(player._prints.size() == 1, "first hind paw landing leaves one print")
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

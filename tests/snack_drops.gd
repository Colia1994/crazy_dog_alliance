extends SceneTree

var failures := 0
var scene: PackedScene
var collected: Array[int] = []
var healed: Array[float] = []
var resources := Vector2i.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _spawn(kind: int, amount: int, rng: RandomNumberGenerator = null, bonus_xp := 0):
	var drop = scene.instantiate()
	drop.position = Vector2(300, 0)
	drop.auto_setup_on_ready = true
	drop.initial_type = kind
	drop.initial_value = amount
	drop.bounce_rng = rng
	drop.bonus_xp = bonus_xp
	drop.collected.connect(func(type, _amount): collected.append(type))
	root.add_child(drop)
	return drop


func _run() -> void:
	scene = load("res://scenes/items/drop_item.tscn")
	var kinds = load("res://scripts/core/drop_item.gd").DropType
	var gm := root.get_node("GameManager")
	var waves = load("res://scripts/core/wave_manager.gd").new()
	root.add_child(waves)
	var fruit_rng := RandomNumberGenerator.new()
	fruit_rng.seed = 810
	var expected := RandomNumberGenerator.new()
	expected.state = fruit_rng.state
	var velocity := Vector2.from_angle(expected.randf() * TAU) * expected.randf_range(60.0, 120.0)
	var ordinary_state: int = gm.loot_motion.state
	var fruit = _spawn(kinds.TREAT, 3, fruit_rng)
	_check(fruit._bounce_velocity.is_equal_approx(velocity) and fruit_rng.state == expected.state, "one seeded bounce")
	_check(gm.loot_motion.state == ordinary_state, "fruit never advances ordinary loot RNG")
	var sprite: Sprite2D = fruit.get_node("Sprite2D")
	_check(sprite.texture == load("res://scripts/utils/snack_tree_art.gd").treat(), "use red heart artwork")
	_check(is_equal_approx(sprite.texture.get_width() * sprite.scale.x, 24.0), "fruit is 24px across")
	var biscuit = _spawn(kinds.BISCUIT, 6, fruit_rng, 2)
	sprite = biscuit.get_node("Sprite2D")
	_check(sprite.texture == load("res://scripts/utils/snack_tree_art.gd").biscuit(), "use golden biscuit artwork")
	_check(is_equal_approx(sprite.texture.get_width() * sprite.scale.x, 32.0), "biscuit is 32px across")
	waves._collect_remaining_drops()
	_check(fruit.is_queued_for_deletion() and collected.is_empty(), "unclaimed fruit expires without a pickup")
	_check(biscuit.is_queued_for_deletion(), "unclaimed biscuit expires even with no player")
	_check(gm.current_xp == 0 and gm.current_materials == 0, "no snack payout with no player")
	_spawn(kinds.MATERIAL, 4)
	_spawn(kinds.XP, 2)
	waves._collect_remaining_drops()
	_check(gm.current_xp == 2 and gm.current_materials == 4, "missing player keeps ordinary loot")
	collected.clear()
	ordinary_state = gm.loot_motion.state

	var player = load("res://scenes/characters/player.tscn").instantiate()
	root.add_child(player)
	player.player_healed.connect(func(amount): healed.append(amount))
	player.materials_collected.connect(func(amount): resources.x += amount)
	player.xp_collected.connect(func(amount): resources.y += amount)
	player.current_hp = player.max_hp - 4.0
	fruit = _spawn(kinds.TREAT, 3, fruit_rng)
	fruit._bounce_time = fruit.BOUNCE_DURATION
	fruit.position = Vector2(42, 0)
	for i in 8:
		fruit._physics_process(1.0 / 60)
	fruit._on_body_entered(player)
	_check(fruit.is_queued_for_deletion() and healed == [3.0] and collected == [kinds.TREAT], "magnet pickup heals once")
	_check(player.current_hp == player.max_hp - 1.0, "heal by the configured value")
	_spawn(kinds.TREAT, 3, fruit_rng)._on_body_entered(player)
	_check(player.current_hp == player.max_hp and healed == [3.0, 1.0], "cap healing at missing HP")
	fruit = _spawn(kinds.TREAT, 3, fruit_rng)
	fruit._on_body_entered(player)
	_check(fruit.is_queued_for_deletion() and healed.size() == 2, "full HP consumes without false healing")
	player.current_hp = 0.0
	_spawn(kinds.TREAT, 3, fruit_rng)._on_body_entered(player)
	_check(player.current_hp == 0.0 and healed.size() == 2, "fruit cannot revive a dead player")

	player.current_hp = 1.0
	collected.clear()
	biscuit = _spawn(kinds.BISCUIT, 9, fruit_rng, 3)
	biscuit._physics_process(0.01)
	_check(resources == Vector2i.ZERO, "biscuit must be picked up before payout")
	biscuit._on_body_entered(player)
	biscuit._on_body_entered(player)
	biscuit.force_collect()
	_check(biscuit.is_queued_for_deletion() and collected == [kinds.BISCUIT], "one pickup for a double reward")
	_check(resources == Vector2i(9, 3) and player.current_hp == 1.0, "biscuit grants materials and bonus XP once")
	resources = Vector2i.ZERO
	fruit = _spawn(kinds.TREAT, 3, fruit_rng)
	biscuit = _spawn(kinds.BISCUIT, 8, fruit_rng, 4)
	_check(gm.loot_motion.state == ordinary_state, "pickup and expiry leave normal drops deterministic")
	var material = _spawn(kinds.MATERIAL, 7)
	_spawn(kinds.XP, 5)
	sprite = material.get_node("Sprite2D")
	_check(is_equal_approx(sprite.texture.get_width() * sprite.scale.x, 18.0), "ordinary icon size unchanged")
	_check(gm.loot_motion.state != ordinary_state, "ordinary drops keep using loot RNG")
	collected.clear()
	waves._collect_remaining_drops()
	waves._collect_remaining_drops()
	fruit._on_body_entered(player)
	biscuit._on_body_entered(player)
	_check(biscuit.is_queued_for_deletion(), "no biscuit payout on or after wave end")
	_check(player.current_hp == 1.0 and fruit.is_queued_for_deletion(), "no free healing at wave end")
	_check(resources == Vector2i(7, 5) and collected == [kinds.MATERIAL, kinds.XP], "credit only material and XP once")
	await process_frame
	_check(get_node_count_in_group("drops") == 0, "no drops left for the next wave")
	print("Snack drop failures: ", failures)
	quit(int(failures > 0))

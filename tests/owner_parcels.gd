# godot --headless --fixed-fps 60 --script res://tests/owner_parcels.gd
extends SceneTree

const SEEDS := 512
var failures := 0
var parcel_script
var small
var game
var run_id := 0
var heal_wave := 0
var coin_wave := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(reason)


func _run() -> void:
	parcel_script = load("res://scripts/core/snack_tree.gd")
	small = load("res://scripts/economy/small_chest.gd")
	_check_schedule()
	_check(run_id > 0, "find both double-parcel variants with and without a chest in one campaign")
	if run_id:
		root.size = Vector2i(844, 390)
		var gm = root.get_node("GameManager")
		gm.progress = gm.Progress.new()
		gm.start_new_game(null, 0, run_id, "fist")
		gm.go_to_game()
		await scene_changed
		game = current_scene
		game.set_physics_process(false)
		game.player.weapon_manager.set_physics_process(false)
		await _check_pair(heal_wave, false)
		await _check_pair(coin_wave, true)
		await _retire_mid_flight()
	print("Owner parcel failures: ", failures)
	quit(int(failures > 0))


# 第 2~50 波共 42 个普通波。按实际时间推进，跨首领波时不能丢掉或重置合投名额。
func _check_schedule() -> void:
	var positions := {}
	var pairs := 0
	var chests := 0
	for id in range(1, SEEDS + 1):
		_check(not parcel_script.plan(id, 1, 24.0).paired, "single introductory parcel")
		var heal := 0
		var coin := 0
		var count := 0
		var slot := 0
		for wave in range(2, 51):
			var roll: Dictionary = parcel_script.plan(id, wave, 60.0)
			if wave >= 20 and wave % 5 == 0:
				_check(roll.is_empty(), "no owner drop on boss wave %d" % wave)
				continue
			if roll.get("paired", false):
				count += 1
				pairs += 1
				positions[slot] = true
				var bonus: bool = small.from_tree(id, wave)
				chests += int(bonus)
				_check(roll.kind in [parcel_script.Kind.PAW, parcel_script.Kind.HEART], "never double the gold reward")
				if wave < 20:
					if roll.kind == parcel_script.Kind.HEART and not bonus:
						heal = wave
					if roll.kind == parcel_script.Kind.PAW and bonus:
						coin = wave
			_check(roll == parcel_script.plan(id, wave, 60.0), "same seed replays timing, position and cargo")
			slot = (slot + 1) % 6
			if slot == 0:
				_check(count == 1, "seed %d through wave %d has %d pairs" % [id, wave, count])
				count = 0
		if not run_id and heal and coin:
			run_id = id
			heal_wave = heal
			coin_wave = coin
	_check(pairs == SEEDS * 7 and positions.size() == 6, "one shuffled pair in all seven bags")
	print("Seeds: ", SEEDS, "  double parcels: ", pairs, "  chest rolls won: ", chests,
			"  replay seed: ", run_id, "  waves: ", heal_wave, ", ", coin_wave)


func _in_flight(wave: int):
	game._start_wave(wave)
	game.spawner.set_physics_process(false)
	game.wave_manager.set_clock_enabled(false)
	var eta: float = game._tree_roll.remaining
	game._on_wave_timer_updated(eta + parcel_script.FLIGHT + 0.1)
	_check(not is_instance_valid(game._snack_tree), "no premature preview")
	game._on_wave_timer_updated(eta + parcel_script.FLIGHT * 0.5)
	var parcel = game._snack_tree
	var hp: float = parcel.current_hp
	parcel.take_damage(hp * 2.0)
	parcel.try_unzip(0, 1.0)
	_check(not parcel.landed and not has_group("snack_trees") and parcel.collision_layer == 0, "flight cannot be targeted")
	_check(parcel.current_hp == hp and not has_group("drops"), "cannot hit or unzip before touchdown")
	return parcel


func _check_indicator(parcel) -> void:
	var size: Vector2 = game.camera.play_area().size
	for side in [Vector2.RIGHT, Vector2(-1, -1), Vector2.DOWN]:
		var center: Vector2 = parcel.global_position - side * size
		var view := Rect2(center - size / 2, size)
		parcel.guide(view)
		var marker: Sprite2D = parcel._marker
		_check(marker.visible and view.has_point(marker.global_position), "offscreen parcel points from inside the view")
		var direction := center.direction_to(parcel.global_position)
		_check(direction.dot(center.direction_to(marker.global_position)) > 0.99, "correct direction to offscreen parcel")
	parcel.guide(Rect2(parcel.global_position - size / 2, size))
	_check(not parcel._marker.visible, "hide the indicator upon returning")


func _check_pair(wave: int, bonus: bool) -> void:
	var parcel = _in_flight(wave)
	var roll: Dictionary = game._tree_roll
	_check_indicator(parcel)
	game._on_wave_timer_updated(roll.remaining - 0.1)
	_check(parcel.landed and parcel.paired and get_node_count_in_group("snack_trees") == 1, "two deliveries merge into one target")
	_check(parcel.get_child(0) is CollisionShape2D and parcel.get_child(0).shape.radius == 26.0,
			"landing keeps the contact circle ahead of the offscreen marker")
	var player = game.player
	var start: Vector2 = player.position
	player.current_hp = player.max_hp - 6
	var hp: float = player.current_hp
	var wallet: int = game.economy_manager.get_materials()
	if bonus:
		parcel.take_damage(parcel.current_hp)
	else:
		# 通过真实场景的距离检测拆封。走出范围一格，原进度消退后回到边缘。
		player.position = parcel.position
		game._physics_process(0.45)
		player.position = parcel.position + Vector2.RIGHT * 69
		game._physics_process(0.3)
		player.position = parcel.position + Vector2.RIGHT * 68
		game._physics_process(0.54)
		_check(parcel.current_hp > 0.0, "leaving the parcel interrupts progress")
		game._physics_process(0.01)
		player.position = start
	_check(not has_group("snack_trees") and parcel.current_hp == 0, "open immediately at 0.55 seconds or on lethal hit")
	parcel.try_unzip(0, 1.0)
	parcel.take_damage(99999)
	await physics_frame
	_check(is_instance_valid(parcel) and parcel.get_shape_owners().is_empty() and parcel.is_processing(),
			"opening removes the hitbox before the next physics step while ribbons still animate")
	await process_frame
	var drops := get_nodes_in_group("drops")
	_check(drops.size() == 2 + int(bonus), "both prizes and at most one extra chest")
	var kinds := {}
	for drop in drops:
		kinds[drop.drop_type] = drop.value
		drop._on_body_entered(player)
		drop.force_collect()
	var coins: int = roll.value if roll.kind == parcel_script.Kind.PAW else 3
	var heal: int = roll.value if roll.kind == parcel_script.Kind.HEART else 2
	var drop_data = load("res://scripts/core/drop_item.gd")
	_check(kinds.get(drop_data.DropType.MATERIAL) == coins and kinds.get(drop_data.DropType.TREAT) == heal, "correct pairing and amounts")
	_check(game.economy_manager.get_materials() == wallet + coins and player.current_hp == hp + heal, "each reward credits once")
	_check(game._small_chests == ([small.TREE] if bonus else []), "one chest chance per merged delivery")
	parcel._process(parcel.POP_TIME + 0.01)
	await process_frame
	_check(not is_instance_valid(parcel) and not has_group("drops"), "burst and collected drops retire")


func _retire_mid_flight() -> void:
	var parcel = _in_flight(coin_wave)
	_check_indicator(parcel)
	game._start_wave(20)
	parcel.approach(1.0)
	parcel.take_damage(99999)
	await process_frame
	_check(not is_instance_valid(parcel) and not has_group("snack_trees") and not has_group("drops"),
			"wave change cancels the flight and marker without a late reward")

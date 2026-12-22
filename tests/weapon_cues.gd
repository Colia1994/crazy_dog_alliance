# godot --headless --fixed-fps 60 --script res://tests/weapon_cues.gd
extends SceneTree


# Record requests before the mixer combines simultaneous voices or drops duplicate sounds.
class Recorder extends "res://scripts/audio/weapon_mixer.gd":
	var cues := []

	func play(weapon_id: String, preview := false) -> void:
		cues.append([weapon_id, preview])


var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(5.0, true, false, true).timeout.connect(func(): quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.position = point
	event.pressed = down
	root.push_input(event, true)


func _run() -> void:
	var mixer := Recorder.new()
	var music = root.get_node("Soundtrack")
	music.add_child(mixer)
	music._attacks = mixer
	var gm = root.get_node("GameManager")
	gm.go_to_character_select()
	await scene_changed
	current_scene._open_armory()
	await process_frame
	var armory = current_scene._armory
	var center: Vector2 = armory._tiles.shotgun.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = center
	root.push_input(move, true)
	_check(armory._shown.id == "shotgun" and mixer.cues.is_empty(), "silent opening and hover")
	_button(center, true)
	move.position = Vector2(30, 90)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	_button(move.position, false)
	_check(mixer.cues.is_empty() and armory._selected.id != "shotgun", "silent cancel")
	for i in 2:
		_button(center, true)
		_button(center, false)
	for frame in 95:
		await process_frame
	_check(mixer.cues == [["shotgun", true]], "only one preview on change, none for repeats or animation")

	mixer.cues.clear()
	armory.launch_pressed.emit()
	await scene_changed
	var wm = current_scene.player.weapon_manager
	wm._tick_weapons(0)
	_check(mixer.cues.is_empty(), "no sound without a target")
	var target = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	current_scene.add_child(target)
	target.position = Vector2(450, 0)
	target.current_hp = 100
	target.set_physics_process(false)
	wm._update_target()
	wm._tick_weapons(0)
	_check(mixer.cues.is_empty(), "no sound beyond reach")
	target.position = Vector2(24, 0)
	wm._tick_weapons(0)
	_check(get_nodes_in_group("player_attacks").size() == 3 and mixer.cues == [["shotgun", false]],
			"three pellets, one fire sound")
	for i in 8:
		await physics_frame
	_check(target.current_hp < 100 and mixer.cues.size() == 1, "pellet impacts do not retrigger")
	var expected := [["shotgun", false]]
	for id in ["fist", "tesla_coil", "laser_gun", "impact_drill", "shotgun"]:
		wm.add_weapon(current_scene.item_database.get_weapon_by_id(id))
		expected.append([id, false])
	mixer.cues.clear()
	wm._tick_weapons(2.0)
	wm._tick_weapons(0)
	_check(mixer.cues == expected, "one request per firing slot, none while cooling down")

	# Check every weapon ID, including the four exclusive starting weapons.
	while wm.weapons.size() > 0:
		wm.remove_weapon(0)
	var weapons: Array = current_scene.item_database.get_all_weapons()
	for weapon in weapons:
		mixer.cues.clear()
		wm.add_weapon(weapon)
		wm._tick_weapons(0.0)
		_check(mixer.cues == [[weapon.id, false]], "one cue for " + weapon.id)
		wm.remove_weapon(0)
	print("Weapon cue checks: ", weapons.size())
	print("Weapon cue failures: ", failures)
	quit(int(failures > 0))

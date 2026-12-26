# godot --headless --fixed-fps 60 --script res://tests/canine_preview.gd
extends SceneTree

const Runner := preload("res://scripts/ui/dog_runner.gd")
var roster
var trial
var gm
var failures := 0
var starts := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(reason)


func _touch(point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	_touch(point, true)
	_touch(point, false)


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)


func _state() -> Array:
	return [roster._selected_character, roster._picked, roster._starters.duplicate(), roster._roll.state,
			roster._seed.text, gm.current_character, gm.starting_weapon_id, gm.run_seed, gm.progress.wins.duplicate()]


func _idle(reason: String) -> void:
	_check(not trial._armed and not trial.waiting and not trial._runner and not trial.is_processing()
			and roster._portrait.visible and trial._badge.text == "试跑", reason)


func _wait_for_run() -> void:
	var id: String = roster._shown.id
	for frame in 45:
		if trial._runner:
			break
		var parts: int = Runner._recent_parts.get(id, {}).size()
		await process_frame
		_check(Runner._recent_parts.get(id, {}).size() <= parts + 1, id + " one texture per frame")
	_check(trial._runner != null and trial._runner._id == id and not roster._portrait.visible,
			id + " actual runner replaces portrait")


func _run() -> void:
	root.size = Vector2i(667, 375)
	gm = root.get_node("GameManager")
	gm.progress = gm.Progress.new("")
	gm.go_to_character_select()
	await scene_changed
	roster = current_scene
	trial = roster._trial
	roster.character_selected.connect(func(_dog): starts += 1)
	roster.set_run_seed(572)
	var initial := _state()
	_idle("no autoplay or runner allocation")
	_check(trial.focus_mode == Control.FOCUS_NONE, "no extra keyboard stop")
	var point: Vector2 = trial.get_global_rect().get_center()
	_touch(point, true)
	_check(trial.is_pressed() and not trial.waiting and not trial._runner, "feedback on down")
	_touch(point, false)
	_check(trial.waiting and not trial._runner and Runner._recent_parts.is_empty(), "no cold work on tap")
	await _wait_for_run()
	if trial._runner:
		var right := false
		var left := false
		var turned := false
		var landed := false
		var stopped := false
		for frame in 165:
			if not trial._runner:
				break
			var dog: Runner = trial._runner
			right = right or dog.heading.x > 0.95
			left = left or dog.heading.x < -0.95
			turned = turned or dog.heading.y > 0.95
			landed = landed or dog.landed_paw != -1
			stopped = stopped or (left and not dog._moving and dog._settle == 1.0)
			await process_frame
		_check(right and left and turned and landed and stopped, "run, turn and settle")
	_idle("returns to portrait")
	_check(_state() == initial and roster._buttons_by_id.well_rounded.has_focus(), "preserve loadout and keyboard")
	_touch(point, true)
	_touch(point, false, true)
	_idle("cancelled touch")
	_touch(point, true)
	var drag := InputEventScreenDrag.new()
	var launch: Vector2 = roster._confirm_button.get_global_rect().get_center()
	drag.position = root.get_final_transform() * launch
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	_touch(launch, false)
	_idle("drag off cancels")
	_check(starts == 0 and not roster._leaving, "no touch through to launch")

	_tap(roster._buttons_by_id.schnauzer)
	roster._equip(roster._weapons.get_weapon_by_id("knife"))
	var kit := _state()
	_tap(roster._buttons_by_id.xiaoxue)
	_check(roster._inspecting.id == "xiaoxue" and roster._confirm_button.disabled, "locked preview")
	_tap(trial)
	await _wait_for_run()
	_tap(roster._confirm_button)
	_key(KEY_ENTER)
	_check(_state() == kit and starts == 0 and not roster._armory.visible, "locked cannot deploy")
	_key(KEY_ESCAPE)
	_idle("keyboard returns to chosen dog")
	_check(_state() == kit and roster._shown.id == "schnauzer", "custom starter retained")
	_touch(point, true)
	_key(KEY_LEFT)
	var switched: String = roster._shown.id
	_touch(point, false)
	_idle("release after switching dog")
	_check(switched != "schnauzer" and roster._shown.id == switched, "old release cannot reset keyboard choice")
	_tap(trial)
	await _wait_for_run()
	_key(KEY_ENTER)
	_idle("opening armory stops playback")
	_check(roster._armory.visible, "keyboard opens armory")
	_key(KEY_ESCAPE)
	await process_frame
	_tap(trial)
	root.size = Vector2i(844, 390)
	await process_frame
	_idle("resize cancels pending preview")
	_tap(trial)
	await _wait_for_run()
	_tap(trial)
	_idle("tap again to close")
	for dog in roster._character_system.get_all_characters():
		_tap(roster._buttons_by_id[dog.id])
		_idle("switch stops last preview")
		var state := _state()
		_tap(trial)
		await _wait_for_run()
		if not trial._runner:
			continue
		for step in 43:
			trial._process(0.05)
			_check(trial._runner._head.texture != null and trial._runner._id == dog.id, dog.id + " pose")
		_check(state == _state() and roster._choose_weapon.disabled != gm.is_unlocked(dog), dog.id + " inspect only")
	_check(starts == 0, "no game started")
	gm.go_to_main_menu()
	await scene_changed
	_check(not is_instance_valid(trial), "no runner across scenes")
	print("Canine preview failures: ", failures)
	quit(int(failures > 0))

# godot --headless --fixed-fps 60 --script res://tests/pick_response.gd
extends SceneTree

const Runner = preload("res://scripts/ui/dog_runner.gd")
var failures := 0
var changes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _touch(point: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = down
	root.push_input(touch, true)
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(mouse, true)


func _drag_off() -> void:
	var move := InputEventMouseMotion.new()
	move.position = Vector2(30, 90)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(move, true)
	_touch(move.position, false)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var music := root.get_node("Soundtrack")
	gm.go_to_character_select()
	await scene_changed
	await process_frame
	var roster = current_scene
	var armory = roster._armory
	var dogs: Dictionary = roster._buttons_by_id
	var dog_center: Vector2 = dogs.schnauzer.get_global_rect().get_center()
	_check(armory._pool.is_empty() and Runner._recent_parts.is_empty(), "no eager gear or dog runs")
	_touch(dog_center, true)
	_check(dogs.schnauzer.is_pressed() and roster._selected_character.id == "well_rounded", "hold dog")
	_drag_off()
	_check(roster._selected_character.id == "well_rounded", "cancel dog")
	_check(dogs.well_rounded.has_focus(), "restore dog focus")
	_touch(dog_center, true)
	_touch(dog_center, false)
	_check(roster._selected_character.id == "schnauzer", "release dog")
	for i in 45:
		var count: int = armory._pool.size() + Runner._recent_parts.get("schnauzer", {}).size()
		await process_frame
		_check(armory._pool.size() + Runner._recent_parts.get("schnauzer", {}).size() <= count + 1, "one asset per frame")
	var ready: Dictionary = Runner._recent_parts.schnauzer
	_check(ready.size() == Runner.RUN_PARTS.size() and ready.has_all(Runner.RUN_PARTS),
			"all schnauzer views, body atlas and tail")
	var knife: Button = armory._pool[roster._weapons.get_weapon_by_id("knife")]
	roster._open_armory()
	await process_frame
	_check(knife == armory._tiles.knife, "prepared tile reused")
	_check(knife.button_down.is_connected(music.tap) and not knife.pressed.is_connected(music.tap), "one sound on down")
	armory.loadout_changed.connect(func(_w): changes += 1)
	var center := knife.get_global_rect().get_center()
	_touch(center, true)
	_check(knife.is_pressed() and changes == 0, "hold gear")
	_drag_off()
	_check(changes == 0 and roster._picked.id == "revolver", "cancel gear")
	_check(armory._tiles.revolver.has_focus(), "restore gear focus")
	_touch(center, true)
	_touch(center, false)
	_check(changes == 1 and roster._picked.id == "knife", "one equip on release")
	var demo = armory._demo._runner
	var runner := Runner.new()
	var head := Sprite2D.new()
	runner.add_child(head)
	runner.setup("schnauzer", head)
	_check(runner._parts.side == demo._parts.side and runner._parts.front_sniff == demo._parts.front_sniff, "shared art")
	runner.free()
	roster._close_armory()
	dogs.ranger.grab_focus()
	roster._open_armory()
	_check(not knife.visible and not armory._tiles.has("knife"), "inactive tile excluded")
	roster._close_armory()
	dogs.mage.grab_focus()
	roster._open_armory()
	_check(Runner._recent_parts.size() == 2 and not Runner._recent_parts.has("schnauzer"), "bounded cache")
	_check(knife == armory._tiles.knife and knife.visible and knife.marker.text != "已选", "reused without stale badge")
	print("Pick response failures: ", failures)
	quit(int(failures > 0))

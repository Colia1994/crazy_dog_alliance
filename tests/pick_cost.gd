# godot --headless --fixed-fps 60 --script res://tests/pick_cost.gd
# Append -- dwell to leave 45 frames on the roster before each choice.
# Synchronous UI work measured in microseconds, excluding rendering and entry tweens.
extends SceneTree

var failures := 0
var times := {}


func _initialize() -> void:
	_run.call_deferred()


func _timed(label: String, action: Callable) -> void:
	var started := Time.get_ticks_usec()
	action.call()
	var elapsed := Time.get_ticks_usec() - started
	times.get_or_add(label, []).append(elapsed)


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.progress = gm.Progress.new()
	gm.progress.wins = {"schnauzer":true, "ranger":true, "mage":true, "engineer":true}
	gm.go_to_character_select()
	await scene_changed
	await process_frame
	var roster = current_scene
	var armory = roster._armory
	var player_scene: PackedScene = load("res://scenes/characters/player.tscn")
	for dog in roster._character_system.get_all_characters():
		_timed("switch dog", roster._buttons_by_id[dog.id].grab_focus)
		_check(roster._selected_character == dog, "select " + dog.id)
		if "dwell" in OS.get_cmdline_user_args():
			for i in 45:
				await process_frame
		_timed("armory new dog", roster._open_armory)
		await process_frame
		_check(armory.visible and armory._demo._dog_id == dog.id, "demo " + dog.id)
		var choice = armory._available.back()
		_timed("switch weapon", armory._tiles[choice.id].grab_focus)
		_check(roster._picked == choice and armory._demo._weapon == choice, "equip " + dog.id)
		roster._close_armory()
		await process_frame
		_timed("armory same dog", roster._open_armory)
		_check(armory._selected == choice and armory._tiles[choice.id].has_focus(), "restore " + dog.id)
		await process_frame
		gm.current_character = dog
		var player = player_scene.instantiate()
		_timed("player after demo", root.add_child.bind(player))
		_check(player._runner._id == dog.id, "runner " + dog.id)
		player.free()
		roster._close_armory()
		await process_frame
	for label in times:
		var values: Array = times[label]
		var first: int = values[0]
		values.sort()
		var middle := values.size() / 2
		var median: int = (values[middle] + values[(values.size() - 1) / 2]) / 2
		print("%s us n=%d first=%d median=%d max=%d" % [label, values.size(), first, median, values[-1]])
	print("Pick cost failures: ", failures)
	quit(int(failures > 0))

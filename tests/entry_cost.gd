# Measure a cold menu and immediate tap into the roster. No GPU or device audio.
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gm = root.get_node("GameManager")
	root.size = Vector2i(844, 390)
	var start := Time.get_ticks_usec()
	gm.go_to_main_menu()
	await scene_changed
	var menu := Time.get_ticks_usec()
	current_scene._start_btn.pressed.emit()
	await scene_changed
	var roster := Time.get_ticks_usec()
	var ui = current_scene
	var dogs: int = ui._buttons_by_id.size()
	if not ui._selected_character or not gm.is_unlocked(ui._selected_character):
		quit(1)
		return
	var times: Array[int] = []
	var last := roster
	var pick := 0
	for frame in 180:
		if frame < dogs:
			var before := Time.get_ticks_usec()
			ui._buttons_by_id.values()[frame].pressed.emit()
			pick = maxi(pick, Time.get_ticks_usec() - before)
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
	times.sort()
	print("ENTRY_COST ", JSON.stringify({"dogs":dogs, "menu":menu-start, "roster":roster-menu,
		"pick":pick, "max_step":times.back(), "p95":times[170], "ready":gm.is_arena_ready()}))
	gm.go_to_main_menu()
	await scene_changed
	current_scene._start_btn.pressed.emit()
	await scene_changed
	quit(int(not gm.is_arena_ready() or dogs != 16 or not current_scene._selected_character
			or current_scene._buttons_by_id.size() != dogs))

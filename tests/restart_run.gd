extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _press(view: Node, title: String) -> void:
	for button in view.find_children("*", "Button", true, false):
		if button.text == title and button.is_visible_in_tree():
			button.pressed.emit()
			return
	_check(false, "missing " + title)


func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game(null, 0, 12345, "fist")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	var ui = game.pause_menu
	gm.register_kill()
	for screen in [game.shop_ui, game.level_up_ui]:
		paused = true
		screen.show()
		_press(screen, "菜单")
		_check(paused and ui.visible and not screen.visible, "open menu over modal")
		_press(ui, "重选队员")
		_check(ui._cancel.has_focus(), "default cancel")
		_press(ui, "取消")
		ui._resume_button.pressed.emit()
		_check(screen.visible and paused and not ui.visible and gm.enemies_killed == 1, "preserve modal")
		screen.hide()
	paused = false
	game.hud.pause_requested.emit()
	_press(ui, "重新开局")
	_press(ui, "放弃本局")
	await scene_changed
	_check(not paused and gm.current_wave == 1 and gm.enemies_killed == 0 and gm.run_seed != 12345 and gm.starting_weapon_id == "fist", "fresh run")
	current_scene.hud.pause_requested.emit()
	_press(current_scene.pause_menu, "重选队员")
	_press(current_scene.pause_menu, "放弃本局")
	await scene_changed
	_check(not paused and current_scene.scene_file_path == gm.CHARACTER_SELECT_SCENE, "return to crew")
	print("restart failures: ", failures)
	quit(int(failures > 0))

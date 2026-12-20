extends SceneTree

var failures := 0
var changes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _key(key: Key, echo := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		event.echo = echo and down
		root.push_input(event, true)


func _hover(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	event.relative = Vector2(3, 1)
	root.push_input(event, true)


func _click(control: Control) -> void:
	_hover(control)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var manager := root.get_node("GameManager")
	manager.go_to_character_select()
	await scene_changed
	await process_frame
	var roster = current_scene
	var dogs: Dictionary = roster._buttons_by_id
	var armory = roster._armory
	armory.loadout_changed.connect(func(_w): changes += 1)
	roster.set_run_seed(218)
	_hover(dogs.schnauzer)
	_check(roster._name.text == "胡椒" and roster._picked.id == "fist", "preview leaves starter intact")
	_check(roster._selected_character.id == "well_rounded" and dogs.well_rounded.has_focus(), "hover preserves keyboard choice")
	_hover(roster._choose_weapon)
	_check(roster._name.text == "大黄" and "大黄" in roster._choose_weapon.text, "pointer leaves preview")
	_hover(dogs.schnauzer)
	_key(KEY_ENTER)
	_check(roster._selected_character.id == "schnauzer" and not armory.visible, "confirm preview before switching screens")
	_key(KEY_ENTER, true)
	_check(not armory.visible, "held return cannot open armory")
	_key(KEY_ENTER)
	await process_frame
	_check(armory.visible and armory._selected.id == "revolver", "opens on selected dog and starter")
	_key(KEY_ENTER, true)
	_check(current_scene == roster, "held return cannot launch")
	_hover(armory._tiles.impact_drill)
	_check(armory._demo._weapon.id == "impact_drill" and armory._state.text == "试用", "hover plays matching preview")
	_check(roster._picked.id == "revolver" and "左轮" in armory._launch.text and changes == 0, "hover does not emit equip")
	_hover(armory._launch)
	_check(armory._demo._weapon == roster._picked and armory._state.text == "已选", "leaving restores preview")
	_key(KEY_RIGHT)
	_check(roster._picked.id == "rivet_gun" and armory._tiles.rivet_gun.has_focus(), "keyboard picks from previous focus")
	_click(armory._tabs[1])
	await process_frame
	_check(roster._picked.id == "rivet_gun" and not armory._tiles.rivet_gun.visible, "category change does not equip")
	_click(armory._tiles.knife)
	_check(changes == 2 and roster._picked.id == "knife" and "已选" == armory._tiles.knife.marker.text, "click emits exactly one change")
	_hover(armory._tiles.fist)
	_key(KEY_ESCAPE)
	_check(roster._picked.id == "knife" and roster._seed.text == "218" and roster._choose_weapon.has_focus(), "back drops preview, keeps selection")
	_click(dogs.ranger)
	_check(roster._picked.id == "pistol", "another dog gets its own default")
	_click(dogs.schnauzer)
	_check(roster._picked.id == "knife" and "匕首" in roster._loadout.text, "returning to dog keeps custom pick")
	_key(KEY_R)
	var rolled = roster._selected_character
	_key(KEY_R, true)
	_check(rolled.id != "schnauzer" and roster._selected_character == rolled and dogs[rolled.id].has_focus(), "random changes and focuses once")
	_click(dogs.schnauzer)
	_click(roster._choose_weapon)
	await process_frame
	_hover(armory._tiles.shotgun)
	_key(KEY_ENTER)
	_check(current_scene == roster and roster._picked.id == "shotgun" and armory._tiles.shotgun.has_focus(), "first return equips preview")
	_key(KEY_ENTER)
	await scene_changed
	_check(manager.current_character.id == "schnauzer" and manager.run_seed == 218
		and current_scene.player.weapon_manager.weapons[0].data.id == "shotgun", "second return launches exact pair")
	manager.go_to_character_select()
	await scene_changed
	_check(current_scene._selected_character.id == "schnauzer" and current_scene._picked.id == "shotgun"
		and current_scene._seed.text.is_empty(), "coming back keeps the pair but resets the seed")
	manager.current_character = current_scene._character_system.get_character_by_id("ranger")
	manager.starting_weapon_id = "knife"
	manager.go_to_character_select()
	await scene_changed
	_check(current_scene._selected_character.id == "ranger" and current_scene._picked.id == "pistol", "disallowed saved starter ignored")
	print("Pick flow checks failed: ", failures)
	quit(int(failures > 0))

extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var manager := root.get_node("GameManager")
	var art := root.get_node("SpriteGenerator")
	manager.go_to_character_select()
	await scene_changed
	var roster = current_scene
	roster._buttons_by_id.schnauzer.grab_focus()
	roster.set_run_seed(218)
	_check(roster._name.text == "胡椒" and roster._breed.text == "雪纳瑞", "breed and name")
	var sniff: ImageTexture = art.get_sprite("sniff_schnauzer")
	_check(sniff.get_image().get_data() != art.get_sprite("dog_schnauzer").get_image().get_data(), "sniff artwork")
	for t in [0.43, 0.96]:
		roster._elapsed = t
		roster._update_pose()
		_check(roster._portrait.texture == sniff and roster._tiles.schnauzer.texture == sniff, "double sniff")
	_check(art.dog_frame("schnauzer", 0.69) != sniff, "relaxes between sniffs")
	_check(art.dog_frame("schnauzer", 0.137, true) == sniff, "running sniff")
	roster._confirm_button.pressed.emit()
	await scene_changed
	var game = current_scene
	var player = game.player
	_check(player._dog_id == "schnauzer" and player.max_hp == 14 and player.current_hp == 14, "starter health")
	_check(player.weapon_manager.weapons[0].data.id == "revolver", "starter weapon")
	_check(player.attribute_system.get_attribute(GameEnums.Attribute.CRIT_CHANCE) == 12, "crit bonus")
	_check(player.get_pickup_radius() == 120, "snout reaches twice as far")
	var drop = load("res://scenes/items/drop_item.tscn").instantiate()
	game.drops_root.add_child(drop)
	drop.setup(drop.DropType.MATERIAL, 7)
	drop._bounce_time = drop.BOUNCE_DURATION
	drop.position = Vector2(121, 0)
	drop._physics_process(0.01)
	_check(not drop._attracted, "outside radius")
	drop.position.x = 120
	var before: int = game.economy_manager.get_materials()
	for i in 22:
		drop._physics_process(0.01)
	_check(drop._attracted and game.economy_manager.get_materials() == before + 7, "collect once")
	game._apply_item_tags(game.item_database.get_item_by_id("little_frog"))
	game._start_wave(2)
	_check(player.get_pickup_radius() == 140, "frog stacks across waves")
	manager.go_to_character_select()
	await scene_changed
	current_scene._buttons_by_id.well_rounded.grab_focus()
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	_check(current_scene.player.get_pickup_radius() == 60, "new run resets pickup bonus")
	print("Schnauzer checks failed: ", failures)
	quit(int(failures > 0))

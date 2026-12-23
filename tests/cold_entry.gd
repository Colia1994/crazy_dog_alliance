# godot --headless --fixed-fps 60 --script res://tests/cold_entry.gd
extends SceneTree

var failures := 0
var starts := 0
var launches := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(5.0, true, false, true).timeout.connect(func(): quit(1))


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var gm := root.get_node("GameManager")
	var art := root.get_node("SpriteGenerator")
	_check(art.sprites.is_empty() and art._battle.is_empty(), "no eager sprite bank")
	gm.go_to_main_menu()
	await scene_changed
	var menu = current_scene
	_check(not gm.is_arena_ready(), "menu first")
	_check(art._battle.is_empty() and art.sprites.size() <= 6, "only the title dogs and expressions")
	for key: String in art.sprites:
		_check(key.trim_prefix("dog_").trim_prefix("blink_") in menu.LINEUP, "title dog " + key)
	menu.start_pressed.connect(func(): starts += 1)
	# 在任何预加载完成前连续点，第一下就要有反馈，松手只触发一次。
	menu._start_btn.pressed.emit()
	menu._start_btn.pressed.emit()
	_check(menu._start_btn.disabled and starts == 1, "single cold roster request")
	await scene_changed
	var roster = current_scene
	_check(not gm.is_arena_ready(), "roster opens before arena")
	_check(art.sprites.has("dog_schnauzer") and not art.sprites.has("item_coffee"), "no shop art")
	roster.set_run_seed(427)
	roster._buttons_by_id.schnauzer.pressed.emit()
	roster.character_selected.connect(func(_dog): launches += 1)
	roster._confirm_button.pressed.emit()
	roster._confirm_button.pressed.emit()
	_check(launches == 1 and roster._confirm_button.disabled, "single cold confirmation")
	await scene_changed
	var game = current_scene
	_check(gm.current_character.id == "schnauzer" and gm.starting_weapon_id == "revolver"
			and gm.run_seed == 427 and gm.current_wave == 1, "quick launch retains selection")
	_check(not gm.is_processing() and gm._warmup.is_empty() and gm._scripts.is_empty(), "no residual work")
	_check(art.get_sprite("player") == art.get_sprite("dog_well_rounded"), "portrait alias")
	_check(art.get_sprite("drop_material") == art.get_sprite("ui_material"), "material alias")
	_check(art.get_sprite("item_missing") == null and art.get_sprite("unknown") == null, "unknown keys")
	var runner: Texture2D = game.player._runner._parts.front
	_check(runner.get_size() == Vector2(256, 256) and runner.get_image().get_width() == 128, "compact run art")

	# 返回首页重开不重复排队，也不复用上局节点。
	var old_id := game.get_instance_id()
	gm.go_to_main_menu()
	await scene_changed
	_check(not gm.is_processing() and gm.is_arena_ready(), "reuse warmed resources")
	current_scene._start_btn.pressed.emit()
	await scene_changed
	_check(current_scene._selected_character.id == "schnauzer", "single returning dog")
	current_scene._confirm_button.pressed.emit()
	await scene_changed
	_check(current_scene.get_instance_id() != old_id and gm.current_wave == 1, "fresh arena")
	print("Cold entry failures: ", failures)
	quit(int(failures > 0))

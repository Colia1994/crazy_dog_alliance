# godot --headless --fixed-fps 60 --script res://tests/hud_clarity.gd
extends SceneTree

const Page := preload("res://scripts/ui/screen_page.gd")
const ParcelArt := preload("res://scripts/utils/snack_tree_art.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var gm := root.get_node("GameManager")
	gm.prepare_match()
	await gm.arena_ready
	_check(ParcelArt._pad and ParcelArt._canopy and ParcelArt._parcels.size() == 3, "first delivery art ready")
	gm.start_new_game(null, 0, 12345, "shotgun")
	gm.go_to_game()
	await scene_changed
	var game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	game.spawner.set_physics_process(false)
	game.player.weapon_manager.set_physics_process(false)
	var hud = game.hud
	_check(not game.is_processing() and not game.is_physics_processing(), "idle polling before a delivery")
	game.player.take_damage(2)
	_check(hud._previous_hp == game.player.current_hp, "damage signal")
	game.player.heal(1)
	_check(hud._previous_hp == game.player.current_hp, "healing signal")
	hud.set_materials(1)
	hud.set_materials(10)
	var tween: Tween = hud._pickup_tween
	for i in range(11, 110):
		hud.set_materials(i)
	_check(hud._materials_label.scale == Vector2.ONE and hud._materials_label.text == "109", "stable digits")
	_check(tween and tween == hud._pickup_tween and hud._coin.scale.x > 1, "one coin pulse per burst")

	var data := EnemyData.new()
	data.display_name = "赤角魔王"
	data.enemy_type = EnemyData.EnemyType.BOSS
	data.base_hp = 123456
	var boss = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	root.add_child(boss)
	boss.setup(data, GameEnums.DangerLevel.D0)
	boss.set_physics_process(false)
	hud.track_encounter(boss)
	var start: String = hud._enemy_hp.text
	for i in 120:
		boss.take_damage(600)
	_check(hud._enemy_hp.text == start and hud._enemy_stage.text == "首领 · 二阶段", "instant phase, coalesced HP text")
	_check(is_equal_approx(hud._enemy_bar.ratio, 51456.0/123456), "instant boss bar")
	await process_frame
	await process_frame
	_check(hud._enemy_hp.text == "51456 / 123456", "settled boss HP")
	for node in [hud._enemy_hp, hud._enemy_bar, hud._enemy_hint, hud._xp_label, hud._xp_bar, hud._materials_label]:
		_check(node.get_viewport() == root, "live counter in static cache")
	for dim in [Vector2i(667,375), Vector2i(844,390), Vector2i(1558,720), Vector2i(1919,887), Vector2i(2077,960)]:
		root.size = dim
		await process_frame
		var safe := Page.margins(root.get_visible_rect().size, {"windowWidth":844,"windowHeight":390,
			"safeArea":{"left":47,"right":797}}, {"left":744,"top":8,"height":32})
		hud._place_surface(safe)
		hud.set_wave(20,20)
		hud.set_level(99, 999, 1000)
		hud.set_hp(999, 999)
		await process_frame
		var pixels: Rect2 = root.get_final_transform() * hud._display.get_global_rect()
		_check(pixels.position.distance_to(pixels.position.round()) < 0.01, "fractional origin " + str(dim))
		_check(pixels.size.distance_to(Vector2(hud._surface.size)) < 0.01, "resampled cache " + str(dim))
		for label in [hud._enemy_hp,hud._enemy_name,hud._enemy_stage,hud._enemy_hint,hud._xp_label,
				hud._hp_label,hud._level_label,hud._timer_label,hud._wave_label]:
			_check(label.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "nearest glyphs")
			_check(label.get_theme_font_size("font_size") >= 19, "small caption " + label.text)
			_check(label.position.y + label.size.y <= 78, "bottom overflow " + label.text)
		for pair in [[hud._enemy_name,hud._enemy_stage],[hud._enemy_stage,hud._enemy_hp],
				[hud._wave_label,hud._timer_label],[hud._level_label,hud._xp_bar]]:
			_check(not pair[0].get_global_rect().intersects(pair[1].get_global_rect()), "overlap " + pair[0].text)
		_check(hud._enemy_hp.size.x <= 164, "boss HP overflow")
	hud.clear_encounter()
	boss.free()
	print("HUD clarity failures: ", failures)
	quit(int(failures > 0))

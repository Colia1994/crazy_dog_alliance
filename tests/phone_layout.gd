extends SceneTree

const Page := preload("res://scripts/ui/screen_page.gd")
const WINDOWS := [Vector2i(844, 390), Vector2i(667, 375), Vector2i(960, 432),
		Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1558, 720), Vector2i(2077, 960)]
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(6.0, true, false, true).timeout.connect(func(): quit(1))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(str(root.size) + " " + label)


func _safe() -> Vector2:
	var notch := 47 if root.size.x > 800 else 0
	var info := {"windowWidth":root.size.x, "windowHeight":root.size.y,
			"safeArea":{"left":notch, "right":root.size.x - notch}}
	var capsule := {"left":root.size.x - 100, "top":8, "height":32}
	return Page.margins(root.get_visible_rect().size, info, capsule)


func _tap(button: Button) -> void:
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, false)


func _check_page(page: Control) -> void:
	var view := root.get_visible_rect()
	var pad := _safe()
	_check(pad.y * root.size.x / view.size.x >= 143, "more games icon next to capsule")
	page._place_page(pad)
	var bounds := page.get_global_transform() * Rect2(24, 0, 1232, 720)
	_check(bounds.position.x >= pad.x - 1 and bounds.end.x <= view.end.x - pad.y + 1, "notch / capsule")
	_check((page.get_global_transform() * page._screen_rect).encloses(view), "full page")
	for cover in page._covers:
		_check(cover.get_global_rect().encloses(view), "full backdrop")


func _run() -> void:
	_check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND, "expand viewport")
	_check(Page.margins(Page.DESIGN, {}, {}) == Vector2.ZERO, "desktop fallback")
	var gm := root.get_node("GameManager")
	root.size = WINDOWS[0]
	gm.go_to_main_menu()
	await scene_changed
	await process_frame
	_check_page(current_scene)
	_tap(current_scene._start_btn)
	await scene_changed
	root.size = WINDOWS[1]
	await process_frame
	_check_page(current_scene)
	_tap(current_scene._confirm_button)
	await scene_changed
	var game = current_scene
	root.focus_exited.disconnect(game._on_focus_lost)
	var arena := game.get_node("Arena")
	var border := arena.get_node("ArenaBorder") as ArenaBorder
	arena.remove_child(border)
	var floor_sprite := border.cached_floor()
	arena.add_child(floor_sprite)
	for dim in WINDOWS:
		root.size = dim
		for i in 3: await process_frame
		var view := root.get_visible_rect()
		var safe := _safe()
		game.hud._place_surface(safe)
		var display: TextureRect = game.hud._display
		var pixels := root.get_final_transform() * display.get_global_rect()
		var surface: SubViewport = game.hud._surface
		_check(absf(surface.size.x - pixels.size.x) <= 1 and absf(surface.size.y - pixels.size.y) <= 1,
				"one cached HUD pixel per screen pixel")
		_check(surface.size_2d_override == Vector2i(display.size), "HUD keeps logical anchors")
		if ResourceLoader.exists("res://font.ttf"):
			_check(game.hud._hp_label.get_theme_font("font").get_font_weight() == 500, "exported Chinese Medium font")
		_check(absf(view.size.aspect() - Vector2(dim).aspect()) < 0.004, "no black bars")
		_check(game.hud._pause.get_global_rect().position.x >= safe.x, "pause clears sensor")
		_check(game.hud._counters.get_global_rect().end.x <= view.end.x - safe.y + 1, "kills clear capsule")
		var play := view.grow_side(SIDE_TOP, -78)
		var camera_view: Rect2 = root.canvas_transform * game.camera.play_area()
		_check(play.position.distance_to(camera_view.position) < 0.01 and play.end.distance_to(camera_view.end) < 0.01,
				"camera excludes HUD")
		_check(not game.camera.play_area().encloses(game.player.field), "larger court than viewport")
		var background := floor_sprite.get_global_transform_with_canvas() * floor_sprite.get_rect()
		_check(background.encloses(play.grow(3)), "cached floor covers camera movement")
		_check(floor_sprite.texture.get_width() <= view.size.x + 12, "bounded cache")
		_check(floor_sprite.surface.size.x * floor_sprite.surface.size.y <= (play.size.x + 12) * (play.size.y + 12),
				"large floor stays within one screen of cache pixels")
		for page in [game.shop_ui, game.level_up_ui, game.game_over_ui]:
			_check_page(page)
		_tap(game.hud._pause)
		await process_frame
		_check(paused and game.pause_menu.visible, "pause button at screen coordinates")
		game._resume_game()
	print("Phone layout checks failed: ", failures)
	quit(int(failures != 0))

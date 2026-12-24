extends SceneTree

const ShopSky := preload("res://scripts/ui/shop_sky.gd")
const Page := preload("res://scripts/ui/screen_page.gd")
var failures := 0
var draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var page := Page.new()
	var sky := ShopSky.new()
	root.add_child(page)
	page.add_child(sky)
	sky.draw.connect(func(): draws += 1)
	page._fit_screen([sky])
	_check(sky.mouse_filter == Control.MOUSE_FILTER_IGNORE and sky.focus_mode == Control.FOCUS_NONE,
			"scenery must not capture input")
	for screen in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(1024, 768), Vector2i(667, 375)]:
		root.size = screen
		await process_frame
		var view := root.get_visible_rect()
		page._place_page(Page.margins(view.size, {"windowWidth":screen.x, "windowHeight":screen.y,
				"safeArea":{"left":47, "right":screen.x - 47}}, {"left":screen.x - 100, "top":8, "height":32}))
		await process_frame
		_check(sky.get_global_rect().encloses(view), "background coverage %s" % screen)
	_check(draws > 0, "draw sky")
	var settled := draws
	for i in 4:
		await process_frame
	_check(draws == settled and not sky.is_processing(), "static between resizes")
	print("Shop sky failures: ", failures)
	quit(int(failures != 0))

# godot --headless --fixed-fps 60 --script res://tests/visuals.gd
extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _test() -> void:
	var hud = load("res://scripts/ui/hud.gd").new()
	var board = load("res://scripts/core/arena_border.gd").new()
	var feedback = load("res://scripts/ui/hit_feedback.gd").new()
	root.add_child(hud)
	root.add_child(board)
	root.add_child(feedback)
	await process_frame
	_expect(board.z_index < 0 and feedback.z_index > 0, "layer order")
	var icons: Array = hud._counters.find_children("*","TextureRect",false,false)
	_expect(icons.size() == 2, "material and kill counters")
	for icon in icons:
		_expect(icon.texture != null and icon.texture.get_width() == 96 and
			icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtered HUD icons")
	hud.set_hp(16, 16)
	hud.set_hp(4, 16)
	hud.set_level(19, 63, 90)
	hud.set_wave(20, 20)
	hud.set_wave_timer(60.01)
	hud.set_materials(10)
	hud.set_materials(12000)
	var pulse: Tween = hud._pickup_tween
	for i in range(12001, 12346):
		hud.set_materials(i)
	_expect(hud._pickup_tween == pulse, "one animation for mass collection")
	hud.set_kills(1234)
	hud.show_wave_banner(1)
	hud.show_wave_banner(20)
	await process_frame
	_expect(hud._timer_label.text == "01:01", "ceil timer")
	_expect(hud._hp_bar.ratio == 0.25 and hud._hp_bar.trail == 1.0, "immediate HP + damage trail")
	var afterglow: Tween = hud._hp_bar._afterglow
	hud.set_hp(4, 16)
	_expect(hud._hp_bar._afterglow == afterglow, "sync should not restart trail")
	hud.set_hp(2, 16)
	_expect(is_equal_approx(hud._xp_bar.ratio, 0.7), "experience progress")
	_expect(hud._wave_banner.visible and hud._wave_banner.text == "首领来袭", "boss signal")
	_expect(hud._materials_label.text == "12345" and hud._kills_label.text == "1234", "counters")
	hud.set_wave_timer(-1.0)
	_expect(hud._timer_label.text == "00:00", "clamp overtime")
	_expect(hud._timer_label.get_theme_color("font_color") == hud.CORAL, "last seconds warning")
	var strip := Rect2(0, 0, 1280, 78)
	_expect(strip.encloses(hud._hp_bar.get_global_rect()), "HP bar overflow")
	var sections: Array = hud._strip.get_children()
	sections.append(hud._counters)
	for area in sections:
		for node in area.get_children():
			_expect(strip.encloses(node.get_global_rect()), "HUD overflow %s" % node.get_global_rect())
			_expect(node.mouse_filter == Control.MOUSE_FILTER_IGNORE, "gameplay input blocked")

	seed(1721)
	var expected := randi()
	seed(1721)
	feedback.hit(Vector2.ZERO, 4, false, false)
	feedback.hit(Vector2.ZERO, 6, true, false)
	_expect(feedback._impacts.size() == 1 and feedback._impacts[0].amount == 10, "merge hits")
	feedback.hit(Vector2.ZERO, 2, false, true)
	for i in 100:
		feedback.hit(Vector2(i * 20 - 1200, 100), 1, i % 2 == 0, false)
	_expect(feedback._impacts.size() == feedback.LIMIT, "bounded impact count")
	_expect(feedback._impacts[0].kind == feedback.Kind.PLAYER, "player hit kept")
	_expect(randi() == expected, "cosmetics consumed simulation RNG")
	await create_timer(1.3).timeout
	_expect(feedback._impacts.is_empty() and not feedback.is_processing(), "impact cleanup")
	_expect(not hud._wave_banner.visible, "banner cleanup")
	_expect(hud._hp_bar.trail == 0.125, "HP trail catch-up")
	_expect(hud._materials_label.scale.is_equal_approx(Vector2.ONE), "pickup settles")
	print("Visual checks: %d failure(s)" % _failures)
	quit(int(_failures > 0))

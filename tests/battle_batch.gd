# godot --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tests/battle_batch.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _calls() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func _run() -> void:
	var sprites = root.get_node("SpriteGenerator")
	var sheet: Texture2D = sprites.battle.disc.atlas
	var pixels := sheet.get_image()
	_check(pixels.has_mipmaps(), "missing atlas mipmaps")
	for key: String in sprites.battle:
		var part: AtlasTexture = sprites.battle[key]
		_check(part.atlas == sheet, "broken batch " + key)
		var cut := pixels.get_region(Rect2i(part.region))
		_check(cut.get_used_rect().has_area(), "empty " + key)
		if key.begins_with("enemy_") or key.begins_with("drop_"):
			var original: Image = sprites.get_sprite(key).get_image()
			original.clear_mipmaps()
			cut.clear_mipmaps()
			_check(cut.get_data() == original.get_data(), "atlas changed original artwork " + key)
	var arena := Node2D.new()
	root.add_child(arena)
	var mobs: PackedScene = load("res://scenes/enemies/enemy_base.tscn")
	for i in 63:
		var mob = mobs.instantiate()
		arena.add_child(mob)
		mob.set_physics_process(false)
		mob.position = Vector2(80 + (i % 9) * 105, 100 + (i / 9) * 80)
		mob._apply_generated_sprite([EnemyData.EnemyType.BASIC, EnemyData.EnemyType.FAST,
			EnemyData.EnemyType.TANK, EnemyData.EnemyType.RANGED][i % 4])
		var art := mob.get_node("Sprite2D") as Sprite2D
		var width: float = [36.0, 34.2, 44.0, 37.8][i % 4]
		_check((art.texture.get_size() * art.scale).is_equal_approx(Vector2.ONE * width), "mob footprint")
	var drops: PackedScene = load("res://scenes/items/drop_item.tscn")
	for i in 256:
		var drop = drops.instantiate()
		drop.auto_setup_on_ready = true
		drop.initial_type = i % 2
		arena.add_child(drop)
		drop.position = Vector2(50 + (i % 32) * 16, 40 + (i / 32) * 22)
		drop.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		for i in 8:
			await RenderingServer.frame_post_draw
		print("63 mobs and 256 alternating pickups draw calls: ", _calls())
		_check(_calls() > 0 and _calls() <= 4, "mob or pickup batches split")
		arena.hide()
		await _check_hud()
	print("Battle batch failures: ", failures)
	quit(int(failures > 0))


func _check_hud() -> void:
	var hud = load("res://scripts/ui/hud.gd").new()
	root.add_child(hud)
	hud.set_wave(1, 20)
	hud.set_wave_timer(29.5)
	hud.set_hp(10, 10)
	hud.set_level(1, 0, 8)
	for i in 5:
		await RenderingServer.frame_post_draw
	var steady := _calls()
	var first: Image = hud._surface.get_texture().get_image()
	_check(first.get_size() == Vector2i(1280,78), "cache dimensions")
	_check(hud._pause.get_viewport() == root and hud._wave_banner.get_viewport() == root, "uncached input and banner")
	hud.set_wave_timer(4.5)
	await RenderingServer.frame_post_draw
	var dirty := _calls()
	var second: Image = hud._surface.get_texture().get_image()
	_check(first.get_data() != second.get_data(), "stale countdown")
	hud.set_hp(3, 10)
	await RenderingServer.frame_post_draw
	var third: Image = hud._surface.get_texture().get_image()
	_check(second.get_data() != third.get_data(), "stale health label")
	for i in 10:
		await RenderingServer.frame_post_draw
	print("HUD calls steady=", steady, " dirty=", dirty, " loss trail=", _calls())
	_check(steady < dirty and _calls() < dirty, "idle HUD or animated trail refreshing the cache")

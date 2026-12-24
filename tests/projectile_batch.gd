# godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --script res://tests/projectile_batch.gd
extends SceneTree

const Art := preload("res://scripts/utils/shot_art.gd")
var scene: PackedScene
var attrs := AttributeSystem.new()
var db := ItemDatabase.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	root.add_child(attrs)
	root.add_child(db)
	scene = load("res://scenes/weapons/projectile.tscn")
	# 直接进战场没有经过菜单预热时，第一发子弹也要有完整的尾迹图集。
	var art := root.get_node("SpriteGenerator")
	_check(art.get_sprite("bullet_normal") != null and Art._trail_sheet != null, "first shot builds trails")
	var sheet := Art._trail_sheet.get_image()
	_check(sheet.has_mipmaps(), "mipmaps for scaled trails")
	for key in Art.WEAPON_SHOTS.values():
		var tile := sheet.get_region(Rect2i(Art._regions[key]))
		var ink := tile.get_used_rect()
		_check(ink.has_area() and Rect2i(Vector2i.ZERO, tile.get_size()).grow(-2).encloses(ink),
				"visible trail with a transparent gutter " + key)
	var laser := sheet.get_region(Rect2i(Art._regions["bullet_laser"]))
	_check(laser.get_pixel(66, 32).a > laser.get_pixel(24, 32).a, "laser fades away from the head")
	var graphical := DisplayServer.get_name() != "headless"
	for mixed in [false, true]:
		var arena := Node2D.new()
		root.add_child(arena)
		var ids := Art.WEAPON_SHOTS.keys()
		for i in 18:
			var id: String = ids[i % ids.size()] if mixed else "shotgun"
			var shot := scene.instantiate()
			arena.add_child(shot)
			var dir := Vector2.from_angle(i * PI / 9.0)
			shot.setup(dir, db.get_weapon_by_id(id), 0, attrs)
			shot.position = Vector2(i % 6 * 170 + 140, floori(i / 6.0) * 170 + 180)
			shot.set_physics_process(false)
			var sprite := shot.get_node("Sprite2D") as Sprite2D
			_check(shot.z_index == -3 and sprite.z_index + shot.z_index == -2, "head above trail " + id)
			shot._physics_process(1.0 / 60)
			var rolls: bool = id in ["pistol", "rubber_ball", "fetch_disc", "snowball", "gear_hound"]
			_check(is_equal_approx(sprite.rotation, 0.8 if rolls else 0.0), "roll " + id)
			_check(Vector2.from_angle(shot.rotation).is_equal_approx(dir), "heading " + id)
		if graphical:
			for frame in 12:
				await RenderingServer.frame_post_draw
			var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var primitives := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			print("18 projectiles mixed=", mixed, " draw calls=", calls, " primitives=", primitives)
			_check(calls > 0 and calls <= (19 if mixed else 2), "one trail batch per volley")
		arena.free()
	print("Projectile batch checks failed: ", failures)
	quit(int(failures > 0))

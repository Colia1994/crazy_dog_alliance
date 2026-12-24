# godot --headless --script res://tests/roof_weapon_art.gd
extends SceneTree

const Art := preload("res://scripts/utils/weapon_art.gd")
const Shots := preload("res://scripts/utils/shot_art.gd")
const NEW := ["chain_leash", "whistle_dart", "ember_kite", "coil_hook",
		"moon_fang", "star_bow", "storm_lantern", "gear_hound"]
const FIRED := ["whistle_dart", "star_bow", "gear_hound"]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	var marks := {}
	var trails := {}
	for id in NEW:
		var icon: ImageTexture = sprites.get_sprite("icon_" + id)
		_check(id in Art.IDS and icon != null, id + " registered")
		if icon == null:
			continue
		_check(icon == sprites.get_sprite("icon_" + id), id + " cached")
		var image := icon.get_image()
		var bounds := image.get_used_rect()
		_check(icon.get_size() == Vector2(20, 20) and image.has_mipmaps(), id + " battle scale")
		_check(Rect2i(4, 4, 88, 88).encloses(bounds) and bounds.size.x >= 58 and bounds.size.y >= 48,
				id + " readable and padded " + str(bounds))
		if id in FIRED:
			var section := image.get_region(Rect2i(88, 0, 1, 96)).get_used_rect()
			_check(image.get_pixel(88, 48).a > 0.9 and absf(Rect2(section).get_center().y - 48) <= 1,
					id + " right-facing muzzle at (88, 48)")
		if id not in FIRED and id != "ember_kite":
			continue
		var key: String = Shots.WEAPON_SHOTS.get(id, "")
		var bullet: ImageTexture = sprites.get_sprite(key)
		_check(bullet != null and key in Shots.IDS, id + " registered shot")
		if bullet == null:
			continue
		var raster := bullet.get_image()
		_check(raster.has_mipmaps() and Rect2i(Vector2i.ZERO, raster.get_size()).grow(-2).encloses(raster.get_used_rect()),
				id + " padded shot")
		marks[hash(raster.get_data())] = true
		var strip := Shots._trail_sheet.get_image().get_region(Rect2i(Shots._regions[key]))
		var ink := strip.get_used_rect()
		var head := -Shots.TRAIL_RECT.position * Shots.TRAIL_SCALE
		_check(ink.has_area() and ink.position.y >= 4 and ink.end.y <= strip.get_height() - 4
				and ink.end.x <= head.x and ink.position.x < head.x - 30, id + " trail sits behind tip with no bleed")
		trails[hash(strip.get_data())] = true
	_check(marks.size() == 4 and trails.size() == 4, "four distinct heads and four distinct trails")
	print("Roof weapon art failures: ", failures)
	quit(int(failures != 0))

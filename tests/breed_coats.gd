# godot --headless --script res://tests/breed_coats.gd
extends SceneTree

const Body := preload("res://scripts/utils/canine_body.gd")
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	for id: String in Body.Art.COATS:
		var parts := Body.make(id)
		_check(parts.has_all(Body.REGIONS.keys()), id + " complete body")
		if not parts.has_all(Body.REGIONS.keys()):
			continue
		var atlas: Image = parts.body.atlas.get_image()
		_check(atlas.get_size() == Vector2i(384, 216) and atlas.has_mipmaps(), id + " atlas budget")
		var tiles := {}
		for key: String in Body.REGIONS:
			var tile := atlas.get_region(Rect2i(parts[key].region))
			var ink := tile.get_used_rect()
			var frame := Rect2i(Vector2i.ONE, tile.get_size() - Vector2i(2, 2))
			_check(ink.has_area() and frame.encloses(ink), "%s %s ink %s" % [id, key, ink])
			var size: Vector2 = Body.REGIONS[key].size
			tile.resize(int(size.x), int(size.y), Image.INTERPOLATE_BILINEAR)
			tiles[key] = tile
		_check_marks(id, tiles)
	print("Breed coat checks: %d dogs, %d failures" % [Body.Art.COATS.size(), failures])
	quit(int(failures > 0))


# 取战场大小的像素，避免高分辨率图集里看得见的花色在缩小时丢失。
func _check_marks(id: String, tiles: Dictionary) -> void:
	var side: Image = tiles.body
	var back := side.get_pixel(21, 11)
	var belly := side.get_pixel(21, 20)
	var chest := side.get_pixel(35, 19)
	var foot: Color = tiles.paw.get_pixel(7, 6)
	_check(back.a > 0.9 and chest.a > 0.9 and foot.a > 0.9, id + " solid back, chest and paw")
	match id:
		"xiaoxue":
			_check(belly.v < 0.36 and tiles.rump.get_pixel(18, 23).v < 0.36, "Xiaoxue dark belly and rump")
			_check(chest.v > 0.75 and foot.v > 0.75 and tiles.leg.get_pixel(8, 9).v > 0.75, "Xiaoxue bib and socks")
		"schnauzer":
			_check(belly.v > 0.75 and belly.v > back.v + 0.23, "Pepper silver skirt")
		"apprentice":
			_check(belly.v > back.v + 0.38, "husky dark mantle and light belly")
		"chunky":
			_check(back.v < 0.28 and belly.r > belly.b + 0.23 and foot.r > foot.b + 0.23, "shepherd saddle and tan legs")
		"engineer":
			_check(belly.v < 0.4 and chest.r > chest.b + 0.3 and foot.r > foot.b + 0.3, "rottweiler black and rust")
		"collie":
			_check(side.get_pixel(26, 15).v > back.v + 0.35, "collie white collar")
		"one_armed":
			_check(side.get_pixel(18, 21).a < 0.15 and side.get_pixel(32, 24).a > 0.85, "greyhound tucked waist")
		"brawler":
			_check(side.get_pixel(32, 26).a > 0.9 and tiles.arm.get_pixel(5, 9).a > 0.9, "bulldog broad forequarters")
		"well_rounded", "ranger":
			_check(back.r > back.b + 0.3 and foot.r > foot.b + 0.25, id + " golden coat")
		"mage":
			_check(chest.b > back.b + 0.4 and foot.b > back.b + 0.4, "corgi white bib")
		"samoyed", "entrepreneur":
			_check(back.v > 0.85 and tiles.rump.get_used_rect().size.x >= 32, id + " full white coat")
		"dachshund":
			_check(back.v < 0.6 and side.get_used_rect().size.x >= 41 and foot.r > foot.b + 0.3, "long dachshund")
		"gladiator":
			_check(tiles.paw.get_used_rect().size.x < 13 and tiles.pad.get_used_rect().size.x < 13, "chihuahua small paws")
		"hunter":
			_check(tiles.leg.get_used_rect().size.x >= 13 and foot.v < 0.75, "poodle cuffs")

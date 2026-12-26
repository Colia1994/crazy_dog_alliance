# godot --headless --script res://tests/snack_tree_art.gd
extends SceneTree

const Art := preload("res://scripts/utils/snack_tree_art.gd")
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	var frames: Array[Image] = []
	for kind in 3:
		var parcel := Art.texture(kind)
		_check(Art.texture(kind) == parcel, "parcel cache %d" % kind)
		frames.append(_check_art(parcel, 68))
	_check(Art.treat() == Art.treat(), "heart fruit cache")
	frames.append(_check_art(Art.treat(), 24))
	_check(Art.biscuit() == Art.biscuit(), "gold biscuit cache")
	frames.append(_check_art(Art.biscuit(), 32))
	_check(Art.canopy() == Art.canopy() and Art.pad() == Art.pad(), "shared flight textures")
	frames.append(_check_art(Art.canopy(), 96))
	frames.append(_check_art(Art.pad(), 106))
	var lid := Vector2i(31, 18)
	_check(frames[0].get_pixelv(lid).g > 0.7 and frames[0].get_pixelv(lid).r < 0.5, "mint wrapping")
	_check(frames[1].get_pixelv(lid).r > 0.8 and frames[1].get_pixelv(lid).b > 0.4, "rose wrapping")
	_check(frames[2].get_pixelv(lid).g > 0.65 and frames[2].get_pixelv(lid).b < 0.35, "gold wrapping")
	for kind in 3:
		var seal := frames[kind].get_pixel(54, 14)
		_check(seal.r > 0.7 and seal.g < 0.5, "envelope with heart seal")
	_check(frames[0].get_pixel(34, 40).r < 0.5, "paw pad visible")
	_check(frames[1].get_pixel(34, 40).g < 0.4, "heart fruit visible")
	_check(frames[2].get_pixel(34, 40).b > 0.7, "biscuit visible")
	_check(frames[3].get_pixel(12, 12).g < 0.4, "red heart drop")
	var gold := frames[4].get_pixel(16, 7)
	_check(gold.r > 0.9 and gold.g > 0.6 and gold.b < 0.5, "gold badge behind bone")
	var white := 0
	for y in range(8, 24):
		for x in range(4, 28):
			var pixel := frames[4].get_pixel(x, y)
			if pixel.a > 0.8 and pixel.b > 0.7:
				white += 1
	_check(white >= 60, "white biscuit visible over gold badge")
	if "--preview" in OS.get_cmdline_user_args():
		_preview(frames)
	print("Parcel art checks failed: ", failures)
	quit(int(failures > 0))


func _check_art(texture: Texture2D, size: int) -> Image:
	var pixels := texture.get_image().duplicate() as Image
	_check(texture.get_size() == Vector2.ONE * size, "logical dimensions")
	_check(pixels.has_mipmaps() and pixels.get_width() >= size * 2, "high resolution mipmaps")
	var frame := Rect2i(Vector2i.ZERO, pixels.get_size())
	_check(frame.grow(-2).encloses(pixels.get_used_rect()), "outline clipped")
	pixels.resize(size, size, Image.INTERPOLATE_LANCZOS)
	_check(pixels.get_used_rect().size.x >= size * 0.85, "icon underfills frame")
	return pixels


func _preview(frames: Array[Image]) -> void:
	var result := Image.create(frames.size() * 256, 384, false, Image.FORMAT_RGBA8)
	result.fill(Color("#302745"))
	var textures := [Art.texture(0), Art.texture(1), Art.texture(2), Art.treat(), Art.biscuit(), Art.canopy(), Art.pad()]
	for i in frames.size():
		var tex: Texture2D = textures[i]
		for row in 3:
			var image := tex.get_image() if row == 0 else frames[i].duplicate() as Image
			if row == 2:
				image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			var center := Vector2i(i * 256 + 128, [128, 294, 357][row])
			result.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), center - image.get_size() / 2)
	var path := ProjectSettings.globalize_path("res://.wx-build/clarity-enemies/parcel.png")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_check(result.save_png(path) == OK, "save preview")

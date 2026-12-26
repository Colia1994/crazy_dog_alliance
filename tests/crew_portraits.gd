# godot --headless --script res://tests/crew_portraits.gd [-- /path/to/portraits.png]
extends SceneTree

const Art := preload("res://scripts/utils/dog_portraits.gd")
const VIEWS := ["portrait", "bare", "front", "quarter", "side", "away", "back"]
const EDGE := 32
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


# 静止时两只耳朵镜像、锚点与 DogRunner 一致。实战纹理为 128px，选角立绘为 256px。
func _image(id: String, view: String, ears: Image) -> Image:
	# 去掉衣服、帽子、眼镜和发饰，单看犬种头型、耳廓与口鼻。
	if view == "bare":
		var coat: Array = Art.COATS[id]
		var svg := Art._canvas(id) + Art._head(id, coat, "portrait")
		svg += Art._features(id, coat, "portrait", false, false) + "</g></svg>"
		var bare := Image.new()
		if bare.load_svg_from_string(svg) != OK:
			push_error(id + " invalid unadorned portrait")
			failures += 1
			return Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
		return bare
	var face := Art.create(id, false, false, view).get_image()
	face.clear_mipmaps()
	if view == "portrait":
		return face
	if view == "side":
		# 不含耳朵的口鼻区域必须有向前凸出的轮廓，防止重新退化成平移的正脸。
		var muzzle := face.get_region(Rect2i(116, 59, 12, 12))
		if muzzle.get_used_rect().get_area() < 24:
			push_error(id + " lacks a profile muzzle")
			failures += 1
	var combined := ears.duplicate() as Image
	combined.blend_rect(face, Rect2i(Vector2i.ZERO, face.get_size()), Vector2i.ZERO)
	return combined


# 只比较轮廓，即使改成相同配色，也不允许战场转身后变成同一只狗。
func _check(id: String, view: String, source: Image, masks: Dictionary) -> void:
	var small := source.duplicate() as Image
	small.resize(EDGE, EDGE, Image.INTERPOLATE_LANCZOS)
	var mask := BitMap.new()
	mask.create_from_image_alpha(small)
	for other in masks:
		var changed := 0
		for y in EDGE:
			for x in EDGE:
				if mask.get_bit(x, y) != masks[other].get_bit(x, y):
					changed += 1
		if changed < 32:
			push_error("%s / %s %s differ in only %d pixels" % [id, other, view, changed])
			failures += 1
	masks[id] = mask


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var width := 107 + (VIEWS.size() - 1) * 56
	var sheet := Image.create_empty(16 + 4 * (width + 12), 496, false, Image.FORMAT_RGBA8) if args else null
	if sheet:
		sheet.fill(Color("151126"))
	var masks := {}
	for view in VIEWS:
		masks[view] = {}
	for i in Art.COATS.size():
		var id: String = Art.COATS.keys()[i]
		var pt := Vector2i(14 + (i % 4) * (width + 12), 14 + (i / 4) * 118)
		if sheet:
			sheet.fill_rect(Rect2i(pt, Vector2i(width, 106)), Color("2a2344"))
			sheet.fill_rect(Rect2i(pt + Vector2i(0, 104), Vector2i(width, 2)), Art.accent(id))
		var ear := Art.create(id, false, false, "ear").get_image()
		ear.clear_mipmaps()
		var ears := ear.duplicate() as Image
		ear.flip_x()
		ears.blend_rect(ear, Rect2i(Vector2i.ZERO, ear.get_size()), Vector2i.ZERO)
		for j in VIEWS.size():
			var image := _image(id, VIEWS[j], ears)
			_check(id, VIEWS[j], image, masks[VIEWS[j]])
			if sheet:
				var edge := 102 if j == 0 else 56
				image.resize(edge, edge, Image.INTERPOLATE_LANCZOS)
				var offset := Vector2i(2, 2) if j == 0 else Vector2i(104 + 56 * (j - 1), 31)
				sheet.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), pt + offset)
	if sheet and sheet.save_png(args[0]) != OK:
		push_error("Cannot write portrait sheet")
		failures += 1
	print("Crew silhouettes: ", masks.portrait.size(), " dogs, ", masks.size(), " views, ", failures, " failures")
	quit(int(failures > 0))

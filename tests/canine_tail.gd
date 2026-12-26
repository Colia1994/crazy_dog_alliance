# godot --headless --script res://tests/canine_tail.gd [-- /path/to/tails.png]
extends SceneTree

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Tail := preload("res://scripts/ui/canine_tail.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, id: String, reason: String) -> void:
	if not ok:
		push_error(id + " " + reason)
		failures += 1


# 在原生跑姿尺寸检查尾尖、尾背和轮廓，避免换毛色后小雪又出现白色尾尖。
func _check_markings(id: String, tail: Image) -> void:
	if id not in ["xiaoxue", "chunky", "collie", "schnauzer"]:
		return
	var white := 0
	var dark := 0
	var bounds := Rect2i()
	for y in Tail.SIZE:
		for x in Tail.SIZE:
			var c := tail.get_pixel(x, y)
			if c.a < 0.8:
				continue
			bounds = bounds.merge(Rect2i(x, y, 1, 1)) if bounds.has_area() else Rect2i(x, y, 1, 1)
			white += int(c.get_luminance() > 0.76)
			dark += int(c.get_luminance() < 0.39)
	match id:
		"xiaoxue":
			_check(white == 0 and dark > 50, id, "dark fur through the tip")
			_check(bounds.size.x <= 15 and bounds.position.y <= 11, id, "short, upright tuft")
		"schnauzer":
			_check(white > 6 and bounds.size.x > 15, id, "longer silver tuft")
		"chunky":
			_check(bounds.position.y >= 16 and dark > 100, id, "low black brush")
		"collie":
			_check(bounds.position.y >= 15 and white > 12, id, "low tail, white tip")


func _run() -> void:
	var paths := OS.get_cmdline_user_args()
	var sheet := Image.create_empty(1020, 620, false, Image.FORMAT_RGBA8) if paths else null
	if sheet:
		sheet.fill(Color("131022"))
	var shapes := {}
	for index in Art.COATS.size():
		var id: String = Art.COATS.keys()[index]
		var tex := Tail.texture(id)
		_check(tex != null and tex == Tail.texture(id), id, "texture reuse")
		if not tex:
			continue
		var tail := tex.get_image()
		_check(tex.get_size() == Vector2.ONE * 32 and tail.has_mipmaps(), id, "logical size and mipmaps")
		tail.clear_mipmaps()
		var rect := tail.get_used_rect()
		_check(Rect2i(1,1,126,126).encloses(rect), id, "no clipped edges")
		var pt := Vector2i(12 + index % 4 * 252, 12 + index / 4 * 152)
		if sheet:
			var portrait := Art.create(id).get_image()
			portrait.clear_mipmaps()
			portrait.resize(83,83,Image.INTERPOLATE_LANCZOS)
			sheet.fill_rect(Rect2i(pt, Vector2i(240,140)), Color("342f4b"))
			sheet.fill_rect(Rect2i(pt + Vector2i(0,137), Vector2i(240,3)), Art.accent(id))
			sheet.blend_rect(portrait, Rect2i(0,0,83,83), pt + Vector2i(7,29))
			sheet.blend_rect(tail, Rect2i(0,0,128,128), pt + Vector2i(82,5))
		tail.resize(32,32,Image.INTERPOLATE_LANCZOS)
		_check(tail.get_pixelv(Vector2i(Tail.ROOT)).a > 0.95, id, "opaque pivot")
		_check_markings(id, tail)
		var mask := BitMap.new()
		mask.create_from_image_alpha(tail)
		var shape := hash(mask.convert_to_image().get_data())
		_check(mask.get_true_bit_count() > 40 and not shapes.has(shape), id, "readable and distinct silhouette")
		shapes[shape] = id
		var held: WeakRef = weakref(tex)
		tex = null
		_check(not held.get_ref(), id, "cache releases inactive texture")
		if sheet:
			sheet.blend_rect(tail, Rect2i(0,0,32,32), pt + Vector2i(202,53))
	if sheet:
		_check(sheet.save_png(paths[0]) == OK, "sheet", "save")
	print("Canine tails: ", shapes.size(), " silhouettes, ", failures, " failures")
	quit(int(failures > 0))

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
		var mask := BitMap.new()
		mask.create_from_image_alpha(tail)
		var shape := hash(mask.convert_to_image().get_data())
		_check(mask.get_true_bit_count() > 40 and not shapes.has(shape), id, "readable and distinct silhouette")
		shapes[shape] = id
		if sheet:
			sheet.blend_rect(tail, Rect2i(0,0,32,32), pt + Vector2i(202,53))
	if sheet:
		_check(sheet.save_png(paths[0]) == OK, "sheet", "save")
	print("Canine tails: ", shapes.size(), " silhouettes, ", failures, " failures")
	quit(int(failures > 0))

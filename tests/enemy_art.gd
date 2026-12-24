# godot --headless --fixed-fps 60 --script res://tests/enemy_art.gd
extends SceneTree

const Art = preload("res://scripts/utils/enemy_art.gd")
const SIZES := {
	"basic": Vector2i(18, 18), "fast": Vector2i(18, 18), "tank": Vector2i(22, 22),
	"ranged": Vector2i(18, 18), "elite": Vector2i(22, 22), "elite_ram": Vector2i(24, 21),
	"elite_oracle": Vector2i(24, 22), "boss": Vector2i(36, 36),
}
var failures := 0
var masks := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


# 在接近场内尺寸的 32×32 网格上比较轮廓，防止怪物只能靠颜色识别。
func _check_shape(id: String, image: Image) -> void:
	image.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	_check_rooftop_details(id, image)
	var mask := BitMap.new()
	mask.create_from_image_alpha(image)
	_check(mask.get_true_bit_count() > 180, id + " silhouette survives shrinking")
	for other in masks:
		var diff := 0
		for y in 32:
			for x in 32:
				if mask.get_bit(x, y) != masks[other].get_bit(x, y):
					diff += 1
		_check(diff >= 48, "%s and %s have nearly identical silhouettes" % [id, other])
	masks[id] = mask


# 小怪缩到战场尺寸后，区分攻击方式的色块仍然应当成片可见。
func _patch(image: Image, area: Rect2i, tint: Color, minimum: int, detail: String) -> void:
	var visible := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := image.get_pixel(x, y)
			if c.a >= 0.75 and c.v >= 0.70 and c.s >= 0.30 and absf(wrapf(c.h - tint.h, -0.5, 0.5)) < 0.07:
				visible += 1
	_check(visible >= minimum, "%s too small (%d pixels)" % [detail, visible])


func _check_rooftop_details(id: String, image: Image) -> void:
	match id:
		"basic":
			for x in [2, 20]:
				_patch(image, Rect2i(x, 3, 10, 9), Color("ff8f80"), 10, "mouse ears")
			_patch(image, Rect2i(12, 22, 8, 7), Color("ffb340"), 10, "stolen cookie")
		"fast":
			for x in [1, 24]:
				_patch(image, Rect2i(x, 6, 7, 16), Color("55b2ff"), 22, "crow wings")
			_patch(image, Rect2i(12, 16, 8, 9), Color("ffd34f"), 12, "crow beak")
		"tank":
			for x in [4, 20]:
				_patch(image, Rect2i(x, 19, 8, 9), Color("bb69ed"), 12, "raccoon barrel")
		"ranged":
			_patch(image, Rect2i(20, 5, 9, 10), Color("7dd84f"), 6, "pepper stem")
			_patch(image, Rect2i(22, 13, 8, 12), Color("ed4838"), 16, "pigeon pepper")


func _run() -> void:
	_check(Art.IDS.size() == SIZES.size(), "eight enemies")
	seed(2319)
	var next := randi()
	seed(2319)
	for id in SIZES:
		var texture := Art.create(id)
		_check(id in Art.IDS and texture != null, id + " missing")
		if texture == null:
			continue
		var image := texture.get_image()
		_check(texture.get_size() == Vector2(SIZES[id]), id + " logical size")
		_check(image.get_size() == Vector2i(256, 256) and image.has_mipmaps(), id + " high resolution mipmaps")
		_check(Rect2i(4, 4, 248, 248).encloses(image.get_used_rect()), id + " clipped outline")
		_check(Art.create(id).get_image().get_data() == image.get_data(), id + " non-repeatable art")
		_check_shape(id, image)
	_check(randi() == next, "enemy art consumed gameplay RNG")
	print("Enemy art checks failed: ", failures)
	quit(1 if failures else 0)

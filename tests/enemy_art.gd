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

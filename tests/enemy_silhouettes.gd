# godot --headless --fixed-fps 60 --script res://tests/enemy_silhouettes.gd
extends SceneTree

const Art := preload("res://scripts/utils/enemy_art.gd")
# EnemyBase 的普通怪倍率；两个精英和魔王为 2 倍。
const SCALE := {"basic": 1.7, "fast": 1.6, "tank": 1.6, "ranged": 1.7, "elite": 1.6}
const WINDUP_RADIUS := {"ranged": 18, "elite_ram": 27, "elite_oracle": 27, "boss": 35}
const ZOOM := 0.9
var failures := 0
var masks := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	for id in Art.IDS:
		var texture: Texture2D = sprites.get_sprite("enemy_" + id)
		var size := Vector2i((texture.get_size() * ZOOM * float(SCALE.get(id, 2.0))).round())
		var image := texture.get_image()
		image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		_check_face(id, image)
		if WINDUP_RADIUS.has(id):
			_check_windup(id, image)
		_check_mask(id, image)
	print("Enemy silhouette checks failed: ", failures)
	quit(int(failures > 0))


# 在场内像素大小下，脸部要同时留有亮色和深色，避免缩小后五官糊成一团。
func _check_face(id: String, image: Image) -> void:
	var size := image.get_size()
	var light := 0
	var dark := 0
	var total := 0
	for y in range(size.y / 4, size.y * 3 / 4):
		for x in range(size.x / 4, size.x * 3 / 4):
			var c := image.get_pixel(x, y)
			total += 1
			if c.a >= 0.5:
				if c.v >= 0.83:
					light += 1
				if c.v <= 0.38:
					dark += 1
	_check(light >= total * 0.15 and dark >= total * 0.20, id + " lost facial contrast")


# 在静止与上浮两帧，按预警弧的中心线每度取一个样本，至少保留 85% 的读条。
func _check_windup(id: String, image: Image) -> void:
	var radius: float = WINDUP_RADIUS[id] * ZOOM
	var size := Vector2(image.get_size())
	for lift: float in [0.0, 3.6 if id == "ranged" else 2.6]:
		var covered := 0
		var center := size / 2 + Vector2.DOWN * lift * ZOOM
		for degree in 360:
			var point := center + Vector2.from_angle(deg_to_rad(degree)) * radius
			if Rect2(Vector2.ZERO, size).has_point(point) and image.get_pixelv(Vector2i(point)).a >= 0.5:
				covered += 1
		_check(covered <= 54, "%s obscures %d degrees of its warning" % [id, covered])


# 统一到最小怪物的场内尺寸，用轮廓差集占并集的比例比较，排除配色与等级大小的影响。
func _check_mask(id: String, image: Image) -> void:
	image.resize(26, 26, Image.INTERPOLATE_LANCZOS)
	var mask := BitMap.new()
	mask.create_from_image_alpha(image)
	for other in masks:
		var union := 0
		var different := 0
		for y in 26:
			for x in 26:
				var a := mask.get_bit(x, y)
				var b: bool = masks[other].get_bit(x, y)
				if a or b:
					union += 1
				if a != b:
					different += 1
		_check(different >= union * 0.15, "%s resembles %s at battle size" % [id, other])
	masks[id] = mask

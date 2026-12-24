extends Node2D

# 致命一击后本体当帧移除。只保留短暂的贴图残像，不推迟掉落或死亡信号。
const LIMIT := 6
const DURATION := 0.105

class Trace:
	var texture: Texture2D
	var pose: Transform2D
	var travel: Vector2
	var age := DURATION

var _pool: Array[Trace] = []
var _cursor := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 余影位于活动单位和掉落下面。
	z_index = -1
	for i in LIMIT:
		_pool.append(Trace.new())
	set_process(false)


func stamp(art: Sprite2D, direction: Vector2, heavy: bool) -> void:
	if art.texture == null:
		return
	var trace := _pool[_cursor]
	_cursor = (_cursor + 1) % LIMIT
	trace.pose = global_transform.affine_inverse() * art.global_transform
	if art.flip_h:
		trace.pose.x *= -1.0
	trace.texture = art.texture
	trace.travel = direction * (14.0 if heavy else 8.0)
	trace.age = 0.0
	set_process(true)
	queue_redraw()


func clear() -> void:
	for trace in _pool:
		trace.texture = null
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	var active := false
	for trace in _pool:
		if trace.texture == null:
			continue
		trace.age += delta
		if trace.age >= DURATION:
			trace.texture = null
		else:
			active = true
	set_process(active)
	queue_redraw()


func _draw() -> void:
	for trace in _pool:
		if trace.texture == null:
			continue
		# 先凝住一瞬，再顺着打击方向飞散，末端快速收小。
		var t := maxf(0.0, (trace.age - 0.022) / (DURATION - 0.022))
		var squash := Vector2(0.86, 1.09) if absf(trace.travel.x) > absf(trace.travel.y) else Vector2(1.09, 0.86)
		var pose := trace.pose.scaled_local(squash.lerp(Vector2(0.57, 0.64), t))
		pose.origin += trace.travel * t * (2.0 - t)
		draw_set_transform_matrix(pose)
		var tint := Color(1.9, 1.65, 1.4, 0.78).lerp(Color(1.0, 1.0, 1.0, 0.0), t)
		draw_texture(trace.texture, -trace.texture.get_size() * 0.5, tint)

extends Node2D

# 所有打击共用绘制节点。同一处短时间内的伤害合并显示，保留玩家受伤提示。
const LIMIT := 32
const ImpactStyle := preload("res://scripts/combat/impact_style.gd")
enum Kind { HIT, KILL, PLAYER }
const PALETTE := [Color("fff7df"), Color("ffd675"), Color("ff667d")]
const CRIT := Color("ffb13d")
const SHADOW := Color("#110d20")


class Impact:
	var origin: Vector2
	var age := 0.0
	var amount := 0.0
	var kind := Kind.HIT
	var drift := 1.0
	var axis := Vector2.RIGHT
	var critical := false
	var heavy := false
	var spark_start := 0.0
	var spark: Color
	var offset := 0.0
	var text := ""
	var size := 0
	var width := 0.0
	var pos: Vector2
	var color: Color


	func set_amount(value: float) -> void:
		amount = value
		text = ("-" if kind == Kind.PLAYER else "") + str(maxi(1, roundi(amount))) + ("!" if critical else "")
		size = 0


var _impacts: Array[Impact] = []
var _direction := 1.0
var _flashes := MultiMesh.new()
var _numbers: Dictionary[int, Array] = {}


func _ready() -> void:
	z_index = 10
	_setup_flashes()
	set_process(false)


func hit(world_pos: Vector2, amount: float, lethal: bool, player_hit: bool,
		critical := false, direction := Vector2.ZERO, source := "") -> void:
	if amount <= 0:
		return
	var p := to_local(world_pos)
	var kind := Kind.PLAYER if player_hit else (Kind.KILL if lethal else Kind.HIT)
	var heavy := ImpactStyle.is_heavy(source)
	for impact in _impacts:
		if impact.age > 0.075 or impact.critical != critical or player_hit != (impact.kind == Kind.PLAYER):
			continue
		if impact.origin.distance_squared_to(p) <= 12 * 12:
			# 轻击接重击、最后一击单独刷新火星，不延长数字合并窗口。
			if impact.kind == Kind.HIT and (lethal or (heavy and not impact.heavy)):
				impact.kind = kind
				impact.heavy = impact.heavy or heavy
				impact.spark_start = impact.age
				impact.spark = _spark_color(source)
				if not direction.is_zero_approx():
					impact.axis = direction.normalized()
			impact.set_amount(impact.amount + amount)
			queue_redraw()
			return
	if _impacts.size() >= LIMIT:
		for i in _impacts.size():
			if _impacts[i].kind != Kind.PLAYER:
				_impacts.remove_at(i)
				break
		if _impacts.size() >= LIMIT:
			if not player_hit:
				return
			_impacts.pop_front()
	var impact := Impact.new()
	impact.origin = p
	impact.kind = kind
	# 同屏连续命中相邻目标时错开数字，命中光点仍在原位置。
	for other in _impacts:
		if other.age < 0.22 and other.origin.distance_squared_to(p) < 34 * 34:
			impact.offset = maxf(impact.offset, other.offset + 17.0)
	impact.offset = fmod(impact.offset, 51.0)
	impact.drift = _direction
	impact.axis = Vector2(_direction, 0) if direction.is_zero_approx() else direction.normalized()
	impact.critical = critical
	impact.heavy = heavy
	impact.set_amount(amount)
	impact.spark = _spark_color(source)
	_direction *= -1.0
	_impacts.append(impact)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	for i in range(_impacts.size() - 1, -1, -1):
		var impact := _impacts[i]
		impact.age += delta
		if impact.age >= _duration(impact.kind):
			_impacts.remove_at(i)
	queue_redraw()
	if _impacts.is_empty():
		set_process(false)


func _duration(kind: int) -> float:
	return 0.42 + kind * 0.08


func _spark_color(source: String) -> Color:
	var family := ItemData.STRIKERS.find(source)
	if family >= 0:
		return ItemData.STRIKE_COLORS[family]
	match source:
		"storm_lantern", "frost_bell", "laser_gun", "snow_claw", "snowball": return Color("81f9ff")
		"coil_hook", "gear_hound", "tesla_coil", "rivet_gun", "impact_drill", "wrench": return Color("d5aaff")
		"ember_kite", "rocket_launcher", "flamethrower", "torch": return Color("ff9f42")
		"whistle_dart", "crossbow", "sword", "twin_fang", "knife", "spear", "fetch_disc": return Color("83ffd2")
		_: return Color("ffe177")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var camera := get_viewport().get_camera_2d()
	var bounds := ArenaBorder.FIELD
	if camera and camera.has_method("play_area"):
		bounds = camera.play_area()
	var visible_hits := bounds.grow(28)
	var flash := 0
	for data in _impacts:
		if data.kind == Kind.PLAYER or not visible_hits.has_point(data.origin):
			continue
		var strong := data.critical or data.heavy
		var duration := 0.25 if data.kind == Kind.KILL else (0.20 if strong else 0.14)
		var t := (data.age - data.spark_start) / duration
		if t < 0.98:
			_flashes.set_instance_transform_2d(flash, Transform2D(data.axis, -data.axis.orthogonal(), data.origin))
			_flashes.set_instance_color(flash, CRIT if data.critical else data.spark)
			_flashes.set_instance_custom_data(flash, Color(t, float(strong),
					float(data.kind == Kind.KILL), float(data.drift > 0.0)))
			flash += 1
		_layout_number(data, font, bounds)
		if not _numbers.has(data.size):
			_numbers[data.size] = []
		_numbers[data.size].append(data)
	_flashes.visible_instance_count = flash
	# 按字号分开画描边和填充，同一字体图集可连画。玩家受伤始终位于最上层。
	for size in _numbers:
		var group := _numbers[size]
		for data: Impact in group:
			_outline(data, font)
		for data: Impact in group:
			draw_string(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, data.color)
		group.clear()
	for data in _impacts:
		if data.kind == Kind.PLAYER:
			_player_flash(data, bounds)
			_layout_number(data, font, bounds)
			_outline(data, font)
			draw_string(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, data.size, data.color)


func _add_disk(vertices: PackedVector2Array, id: int) -> void:
	for corner in [0, 1, 2, 2, 1, 3]:
		vertices.append(Vector2(id, corner))


func _setup_flashes() -> void:
	# 一次性建好 7 条射线、7 个击杀光点和 2 个中心闪光，所有命中共用一次提交。
	# 网格坐标 (编号, 顶点) 交给顶点着色器展开，避免每帧三角化数百个小图形。
	var vertices := PackedVector2Array()
	_add_disk(vertices, 14)
	_add_disk(vertices, 15)
	for i in 7:
		vertices.append_array([Vector2(i, -1), Vector2(i, 0), Vector2(i, 1)])
		_add_disk(vertices, i + 7)
	# 局部 +X 是打击方向。用 UV 存每束火星的速度，避免逐帧逐顶点计算角度。
	const RAYS := [Vector2(1, 0.04), Vector2(0.56, -0.55), Vector2(0.69, 0.42),
			Vector2(-0.31, 0.22), Vector2(-0.40, -0.29), Vector2(0.18, 0.69), Vector2(0.11, -0.72)]
	var rays := PackedVector2Array()
	for vertex in vertices:
		rays.append(RAYS[int(vertex.x) % 7])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = rays
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-48, -48, -1), Vector3(96, 96, 2))
	_flashes.mesh = mesh
	_flashes.use_colors = true
	_flashes.use_custom_data = true
	_flashes.instance_count = LIMIT
	_flashes.visible_instance_count = 0
	var renderer := MultiMeshInstance2D.new()
	renderer.multimesh = _flashes
	renderer.show_behind_parent = true
	var shader := Shader.new()
	shader.code = FLASH_SHADER
	var shader_material := ShaderMaterial.new()
	shader_material.shader = shader
	renderer.material = shader_material
	add_child(renderer)


func _player_flash(data: Impact, bounds: Rect2) -> void:
	var t := data.age / 0.26
	if t >= 1.0:
		return
	var intensity := (1.0 - t) * (1.0 - t)
	var color := Color(PALETTE[Kind.PLAYER], intensity)
	# 只照亮边缘，保留脚下的落点和冲锋路线。
	for side in [-1, 1]:
		var corner := Vector2(bounds.end.x if side > 0 else bounds.position.x, bounds.end.y)
		var top := Vector2(corner.x, bounds.position.y)
		var inward := Vector2(-46 * side, 0)
		var edge := Color(color, 0.5 * intensity)
		var fade := Color(color, 0.0)
		draw_polygon(PackedVector2Array([corner, corner + inward, top + inward, top]), PackedColorArray([edge, fade, fade, edge]))
		var a := -0.88 + (PI if side < 0 else 0.0)
		draw_arc(data.origin, 26 + 16 * (1.0 - intensity), a, a + 1.76, 24, color, 4.5, true)


func _layout_number(data: Impact, font: Font, bounds: Rect2) -> void:
	var player_hit := data.kind == Kind.PLAYER
	var t := data.age / _duration(data.kind)
	var color: Color = CRIT if data.critical else PALETTE[data.kind]
	var size := 16 + 3 * data.kind + (5 if data.critical else 0)
	if player_hit or data.critical:
		size += roundi(6.0 * (1.0 - smoothstep(0.02, 0.34, t)))
	elif data.heavy and data.age - data.spark_start < 0.08:
		size += 3
	var dx := data.drift * 18 * t
	if data.heavy or data.critical:
		dx = data.axis.x * 19.0 * smoothstep(0.0, 0.24, t) + data.drift * 6.0 * t
	var pos := data.origin + Vector2(dx, -22 - data.offset - 33 * (1.0 - (1.0 - t) * (1.0 - t)))
	if size != data.size:
		data.size = size
		data.width = font.get_string_size(data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pos.x = clampf(pos.x - data.width / 2, bounds.position.x + 6, bounds.end.x - 6 - data.width)
	pos.y = clampf(pos.y, bounds.position.y + 6 + size, bounds.end.y - 6)
	var alpha := 1.0 - smoothstep(0.56, 1.0, t)
	data.pos = pos.round()
	data.color = Color(color, alpha)


func _outline(data: Impact, font: Font) -> void:
	draw_string_outline(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, data.size, 5, Color(SHADOW, data.color.a))


const FLASH_SHADER := """
shader_type canvas_item;
render_mode unshaded;
varying vec2 disk;
void vertex() {
	float t = INSTANCE_CUSTOM.x;
	bool hot = INSTANCE_CUSTOM.y > 0.5;
	bool kill = INSTANCE_CUSTOM.z > 0.5;
	float light = 1.0 - t;
	float reach = 5.0 + (1.0 - light * light * light) * (hot ? 33.0 : 23.0);
	int id = int(VERTEX.x);
	float part = VERTEX.y;
	int count = hot ? 7 : 4;
	vec2 ray = vec2(UV.x, INSTANCE_CUSTOM.w > 0.5 ? UV.y : -UV.y);
	disk = vec2(0.0);
	COLOR.a = light;
	if (id < 7) {
		bool white = id == 0 || id == 4 || id == 6;
		if (white) { COLOR.rgb = vec3(1.0); }
		VERTEX = ray * reach;
		if (part != 0.0) {
			VERTEX -= ray * min(reach, (hot ? 25.0 : 18.0) * light);
			VERTEX += vec2(ray.y, -ray.x) * part * light * (hot ? 3.4 : 2.6);
		}
		if (id >= count) { VERTEX = vec2(0.0); }
	} else {
		vec2 corner = vec2(mod(part, 2.0), floor(part / 2.0)) * 2.0 - 1.0;
		vec2 center = (ray * (hot ? 37.0 : 31.0) + vec2(6.0, 0.0)) * (1.0 - light * light);
		float radius = kill ? 2.5 * light : 0.0;
		if (id >= 14) {
			center = vec2(0.0);
			radius = (id == 14 ? 12.0 : 5.0) * max(0.0, 1.0 - 3.0 * t) * (hot ? 1.26 : 1.0);
			COLOR = id == 14 ? vec4(COLOR.rgb, 0.31) : vec4(1.0);
		}
		VERTEX = center + corner * (radius > 0.0 ? radius + 1.5 : 0.0);
		disk = corner * (radius + 1.5) / (radius + 0.65);
	}
}
void fragment() {
	float dist = length(disk);
	float edge = max(fwidth(dist), 0.001);
	COLOR.a *= 1.0 - smoothstep(1.0 - 0.5 * edge, 1.0 + 0.5 * edge, dist);
}
"""

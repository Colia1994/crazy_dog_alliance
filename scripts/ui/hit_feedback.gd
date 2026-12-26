extends Node2D

# 所有打击共用绘制节点。同一处短时间内的伤害合并显示，保留玩家受伤提示。
const LIMIT := 32
const LIGHT_NUMBERS := 6
const Pacing := preload("res://scripts/core/frame_pacing.gd")
const MERGE_TIME := 0.075
const ACCENT_TIME := 0.10
const LANE := 29.0
const ImpactStyle := preload("res://scripts/combat/impact_style.gd")
enum Kind { HIT, KILL, PLAYER }
const PALETTE := [Color("fff7df"), Color("ffd675"), Color("ff667d")]
const CRIT := Color("ffb13d")
const OUTLINE_WIDTH := 5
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
	var lifetime := 0.0
	var spark_start := 0.0
	var spark_length := 0.0
	var spark: Color
	var spark_weight := 0.0
	var emphasis_until := 0.0
	var offset := 0.0
	# 合并相邻目标的数字，保留各自的命中位置、方向与火星。
	var caption: Impact
	var members := 0
	var rise := 0.0
	var text := ""
	var size := 0
	var width := 0.0
	var pos: Vector2
	var color: Color
	var slide := 0.0
	var important := false
	var skipped := false


	func add_amount(value: float, priority := false) -> void:
		if caption:
			caption.add_amount(value, priority)
			return
		if priority:
			important = true
			skipped = false
		amount += value
		text = String.num_int64(maxi(1, roundi(amount)))
		if kind == Kind.PLAYER:
			text = "-" + text
		if critical:
			text += "!"
		size = 0


	func start_spark(tint: Color, direction: Vector2) -> void:
		spark_start = age
		spark = tint
		# 共用一个实例通道区分重击、暴击、普通命中和次级命中。
		spark_weight = 1.0 if heavy else (0.7 if critical else (0.25 if caption else 0.0))
		if heavy:
			var label := caption if caption else self
			label.emphasis_until = label.age + 0.08
		if not direction.is_zero_approx():
			axis = direction.normalized()
		spark_length = 0.25 if kind == Kind.KILL else (0.20 if critical or heavy else 0.14)
		# 共用数字后，次要命中只需保留到火星结束。
		lifetime = spark_start + spark_length if caption else 0.42 + kind * 0.08


	# 直接读取这条反馈的成员，避免每帧反复跨对象取值。
	func layout(font: Font, bounds: Rect2, reserved: Rect2) -> int:
		var player_hit := kind == Kind.PLAYER
		var t := age / lifetime
		var tint: Color = CRIT if critical else PALETTE[kind]
		var font_size := 16 + 3 * kind + (5 if critical else 0)
		if player_hit or critical:
			# 三个整数档位，缩减连击时的字号重排和细字跳动。
			font_size += 6 if t < 0.10 else (3 if t < 0.23 else 0)
		elif age < emphasis_until:
			font_size += 3
		var dx := drift * 18 * t
		if heavy or critical:
			dx = axis.x * 19.0 * smoothstep(0.0, 0.24, t) + drift * 6.0 * t
		# 首帧确定飘字方向，顶部空间不足时向下排。镜头跨过分界后数字不翻转。
		if rise == 0.0:
			rise = -1.0 if origin.y < bounds.position.y + 160.0 else 1.0
		# 合并窗口内固定基线，读清总值后再飘走。
		var travel := 22.0 + offset + 33.0 * smoothstep(MERGE_TIME, 0.46, age)
		var point := origin + Vector2(dx, -rise * travel + (font_size if rise < 0 else 0))
		if font_size != size:
			size = font_size
			width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var desired_x := point.x - width / 2
		point.x = clampf(desired_x + slide, bounds.position.x + 6, bounds.end.x - 6 - width)
		point.y = clampf(point.y, bounds.position.y + 6 + size, bounds.end.y - 6)
		if reserved.size.x > 0 and point.y + 7 > reserved.position.y and point.y - size < reserved.end.y:
			var left := reserved.position.x - width
			var right := reserved.end.x
			if point.x > left and point.x < right:
				# 沿较近的一边让开。记住横向位移，标记消失时不跳回去。
				var go_left := point.x - left < right - point.x and left >= bounds.position.x + 6
				var x := left if go_left or right + width > bounds.end.x - 6 else right
				slide = x - desired_x
				point.x = x
		var alpha := 1.0 - smoothstep(0.56, 1.0, t)
		pos = point.round()
		color = Color(tint, alpha)
		return size


var _impacts: Array[Impact] = []
# 同序存放固定命中点，先筛掉过远的目标，再访问各条反馈的合并状态。
var _origins := PackedVector2Array()
# 武器、道具和玩具的火星颜色仅由来源 ID 决定。
var _spark_cache: Dictionary[String, Color] = {}
var _direction := 1.0
var _flashes := MultiMesh.new()
var _numbers: Dictionary[int, Array] = {}
var trial_icon: Sprite2D
var pacing: Pacing
var _reserved := Rect2()


func _ready() -> void:
	z_index = 10
	_setup_flashes()
	set_process(false)


func hit(world_pos: Vector2, amount: float, lethal: bool, player_hit: bool,
		critical := false, direction := Vector2.ZERO, source := "", featured := false) -> void:
	if amount <= 0:
		return
	var p := to_local(world_pos)
	var kind := Kind.PLAYER if player_hit else (Kind.KILL if lethal else Kind.HIT)
	var heavy := ImpactStyle.weighted_feedback(source)
	var priority := featured or heavy or critical or lethal or player_hit
	# 满屏时，让轻击复用同一小片区域内的火星，避免为相邻目标连续挤掉可见命中。
	var count := _impacts.size()
	var crowded_light := count == LIMIT and kind == Kind.HIT and not heavy and not critical
	var radius_sq := 24 * 24 if crowded_light else 12 * 12
	var group: Impact
	var occupied := 0
	# 按生成时间倒序查找，数字不会重新计时。超过最近一批后只需考虑占用的行。
	for i in range(count - 1, -1, -1):
		var delta := _origins[i] - p
		if absf(delta.x) > 60.0 or absf(delta.y) >= LANE * 4:
			continue
		var other := _impacts[i]
		if other.age > 0.25 or (group and other.age > MERGE_TIME):
			break
		if other.age <= MERGE_TIME and other.critical == critical and player_hit == (other.kind == Kind.PLAYER):
			if delta.length_squared() <= radius_sq and (not other.caption or other.caption.age <= MERGE_TIME):
				# 轻击接重击、最后一击单独刷新火星，不延长数字合并窗口。
				if other.kind == Kind.HIT and (lethal or (heavy and not other.heavy)):
					other.kind = kind
					other.heavy = other.heavy or heavy
					other.start_spark(_spark_color(source), direction)
				other.add_amount(amount, priority)
				queue_redraw()
				return
			if not player_hit and not other.caption and absf(delta.y) < LANE:
				group = other
		if not group and not other.caption:
			# 预留投影到新命中点上方的行，斜向相邻时也不能压住上一行。
			var gap := other.offset - delta.y * (other.rise if other.rise != 0 else 1.0)
			var row := floori(gap / LANE)
			var remainder := gap - row * LANE
			if row >= 0 and row < 4 and remainder < LANE - 3:
				occupied |= 1 << row
			if row >= -1 and row < 3 and remainder > 3:
				occupied |= 1 << (row + 1)
	if count >= LIMIT and not _release_slot(player_hit, group, heavy or critical):
		if group:
			group.add_amount(amount, priority)
			queue_redraw()
		return
	var impact := Impact.new()
	impact.origin = p
	impact.kind = kind
	impact.caption = group
	if group:
		group.members += 1
	else:
		# 每次只分配新数字的行，不移动已显示的标签。
		for row in 4:
			if not (occupied & (1 << row)):
				impact.offset = row * LANE
				break
	impact.drift = _direction
	impact.axis = Vector2(_direction, 0)
	impact.critical = critical
	impact.heavy = heavy
	impact.add_amount(amount, priority)
	impact.start_spark(_spark_color(source), direction)
	_direction *= -1.0
	_impacts.append(impact)
	_origins.append(p)
	set_process(true)
	queue_redraw()


# 保留重击/暴击的起势。全是重击时才允许新的重击抢占最早一个。
func _release_slot(player_hit: bool, group: Impact, strong: bool) -> bool:
	var fallback := -1
	for i in _impacts.size():
		var old := _impacts[i]
		if old.kind == Kind.PLAYER or old == group or old.members > 0:
			continue
		if (old.heavy or old.critical) and old.age - old.spark_start < ACCENT_TIME:
			if fallback < 0:
				fallback = i
			continue
		_remove(i)
		return true
	if fallback >= 0 and (player_hit or strong):
		_remove(fallback)
		return true
	if player_hit:
		_remove(0)
	return player_hit


func _remove(index: int) -> void:
	var old := _impacts[index]
	if old.caption:
		old.caption.members -= 1
	_impacts.remove_at(index)
	_origins.remove_at(index)


func _process(delta: float) -> void:
	for i in range(_impacts.size() - 1, -1, -1):
		var impact := _impacts[i]
		impact.age += delta
		if impact.age >= impact.lifetime:
			_remove(i)
	queue_redraw()
	if _impacts.is_empty():
		set_process(false)


func _spark_color(source: String) -> Color:
	if not _spark_cache.has(source):
		_spark_cache[source] = _lookup_color(source)
	return _spark_cache[source]


func _lookup_color(source: String) -> Color:
	var family := ItemData.STRIKERS.find(source)
	if family >= 0:
		return ItemData.STRIKE_COLORS[family]
	match source:
		"treat_ball": return Color("ffb25b")
		"tug_rope": return Color("ff8c72")
		"return_disc": return Color("72ffda")
		"storm_lantern", "frost_bell", "laser_gun", "snow_claw", "snowball": return Color("81f9ff")
		"coil_hook", "gear_hound", "tesla_coil", "rivet_gun", "impact_drill", "wrench": return Color("d5aaff")
		"ember_kite", "rocket_launcher", "flamethrower", "torch": return Color("ff9f42")
		"whistle_dart", "crossbow", "sword", "twin_fang", "knife", "spear", "fetch_disc": return Color("83ffd2")
		_: return Color("ffe177")


func _number_exclusion() -> Rect2:
	# 前七波的试用包裹与第九波起的折返预警不会同时出现。图标随主奖弹跳。
	if is_instance_valid(trial_icon) and trial_icon.visible:
		return Rect2(to_local(trial_icon.global_position), Vector2.ZERO).grow(24)
	# 折返标只在第二程蓄力时出现。整批数字共查一次，无须遍历怪群。
	var warning := get_tree().get_first_node_in_group("ranged_warning") as Node2D
	if warning and warning.has_method("turn_marker"):
		var marker: Vector2 = warning.turn_marker()
		if marker.is_finite():
			# 鸦脸和弯箭头同样重要，飘字挪开时一起避让。
			return Rect2(to_local(marker), Vector2.ZERO).expand(to_local(warning.global_position)).grow(26)
	return Rect2()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var camera := get_viewport().get_camera_2d()
	var bounds := ArenaBorder.FIELD
	if camera and camera.has_method("play_area"):
		bounds = camera.play_area()
	_reserved = _number_exclusion()
	var visible_hits := bounds.grow(28)
	var flash := 0
	var compact := pacing != null and pacing.compact()
	var ordinary := 0
	var player_hurt := false
	for data in _impacts:
		if data.kind == Kind.PLAYER:
			player_hurt = true
			continue
		if not visible_hits.has_point(data.origin):
			continue
		var t := (data.age - data.spark_start) / data.spark_length
		if t < 0.98:
			_flashes.set_instance_transform_2d(flash, Transform2D(data.axis, -data.axis.orthogonal(), data.origin))
			_flashes.set_instance_color(flash, CRIT if data.critical else data.spark)
			_flashes.set_instance_custom_data(flash, Color(t, data.spark_weight,
					float(data.kind == Kind.KILL), float(data.drift > 0.0)))
			flash += 1
		if data.caption or data.skipped:
			continue
		# 先画火星再决定是否新开普通数字。保留已起势的整条飘字，合入重击时立即恢复。
		if compact and not data.important:
			if ordinary >= LIGHT_NUMBERS and data.rise == 0.0:
				data.skipped = true
				continue
			ordinary += 1
		# 排版时已算出字号，分组、描边和填充都用这一份。
		var size := data.layout(font, bounds, _reserved)
		if not _numbers.has(size):
			_numbers[size] = []
		_numbers[size].append(data)
	_flashes.visible_instance_count = flash
	# 按字号分开画描边和填充，同一字体图集可连画。玩家受伤始终位于最上层。
	for size: int in _numbers:
		var group := _numbers[size]
		for data: Impact in group:
			draw_string_outline(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
					OUTLINE_WIDTH, Color(SHADOW, data.color.a))
		for data: Impact in group:
			draw_string(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, data.color)
		group.clear()
	if not player_hurt:
		return
	for data in _impacts:
		if data.kind == Kind.PLAYER:
			_player_flash(data, bounds)
			_layout_number(data, font, bounds)
			draw_string_outline(font, data.pos, data.text, HORIZONTAL_ALIGNMENT_LEFT, -1, data.size,
					OUTLINE_WIDTH, Color(SHADOW, data.color.a))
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
	data.layout(font, bounds, _reserved)


const FLASH_SHADER := """
shader_type canvas_item;
render_mode unshaded;
varying vec2 disk;
void vertex() {
	float t = INSTANCE_CUSTOM.x;
	bool hot = INSTANCE_CUSTOM.y > 0.5;
	bool heavy = INSTANCE_CUSTOM.y > 0.85;
	bool secondary = !hot && INSTANCE_CUSTOM.y > 0.1;
	bool kill = INSTANCE_CUSTOM.z > 0.5;
	float light = 1.0 - t;
	float reach = 5.0 + (1.0 - light * light * light) * (hot ? 33.0 : 23.0);
	int id = int(VERTEX.x);
	float part = VERTEX.y;
	int count = heavy ? 5 : (hot ? 7 : (secondary ? 3 : 4));
	vec2 ray = vec2(UV.x, INSTANCE_CUSTOM.w > 0.5 ? UV.y : -UV.y);
	// 重击沿入射方向收束，暴击向四周散开。同组轻击只留短火星。
	if (heavy) { ray.y *= 0.68; }
	if (secondary) { reach *= 0.75; }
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
	if (secondary) { COLOR.a *= 0.60; }
}
void fragment() {
	float dist = length(disk);
	float edge = max(fwidth(dist), 0.001);
	COLOR.a *= 1.0 - smoothstep(1.0 - 0.5 * edge, 1.0 + 0.5 * edge, dist);
}
"""

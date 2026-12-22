extends Node2D

# 身体、耳根、脚掌都在玩家的局部坐标系。脚步跟实际路程走，呼吸和摇尾按时间走。
const Art = preload("res://scripts/utils/dog_portraits.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
const INK := Color("231d34")
const CREAM := Color("fff1d5")
# 躯干长度、肩高、一步循环的距离、尾长。角色颜色沿用选角插画。
const SHAPE := {
	"well_rounded": Vector4(24,14,48,19), "apprentice": Vector4(25,15,48,21),
	"brawler": Vector4(23,12,40,10), "one_armed": Vector4(28,17,62,22),
	"gladiator": Vector4(19,12,36,15), "ranger": Vector4(26,15,54,23),
	"hunter": Vector4(22,16,43,17), "mage": Vector4(29,10,36,11),
	"engineer": Vector4(24,14,46,13), "entrepreneur": Vector4(25,13,46,22),
	"chunky": Vector4(27,16,54,23), "schnauzer": Vector4(23,14,44,13),
	"xiaoxue": Vector4(22,13,41,14), "collie": Vector4(27,17,57,24),
	"samoyed": Vector4(25,15,49,22), "dachshund": Vector4(34,10,38,17),
}
var _id: String
var _shape: Vector4
var _head: Sprite2D
@onready var _disc: Texture2D = get_node("/root/SpriteGenerator").battle.disc
@onready var _bar: Texture2D = get_node("/root/SpriteGenerator").battle.bar
var _parts := {}
var _ink: Array[Color]
var _clock := 0.0
var _pace := 0.0
var _bob := 0.0
var _hurt := 0.0
var _tail := 0.0
var _ear := 0.0
var _hip: Vector2
var _chest: Vector2
var heading := Vector2(0.65,0.76)
var cycle := 0.0
var paws := PackedVector2Array()
var _side := 1.0
var _strike_left := 0.0
var _strike_dir := Vector2.ZERO
const SWIPE_DURATION := 0.16
# 武器预览始终朝侧面。只缓存最近两只狗的贴图，动作和碰撞状态由各自的节点持有。
const RUN_PARTS := ["ear", "side", "side_blink", "side_sniff", "back", "front", "front_blink", "front_sniff"]
static var _recent_parts := {}


func strike(direction: Vector2) -> void:
	_strike_dir = direction.normalized()
	_strike_left = SWIPE_DURATION


static func _parts_for(id: String) -> Dictionary:
	var parts: Dictionary = _recent_parts.get(id, {})
	_recent_parts.erase(id)
	if _recent_parts.size() >= 2:
		_recent_parts.erase(_recent_parts.keys()[0])
	_recent_parts[id] = parts
	return parts


# 选角停留时每帧最多画一张。快速出战只补齐尚未完成的部分。
static func prepare(id: String, single_frame := true, preview := false) -> bool:
	var parts := _parts_for(id)
	for part: String in RUN_PARTS:
		if preview and part != "ear" and not part.begins_with("side"):
			continue
		var sniff := part.ends_with("_sniff")
		if parts.has(part) or (sniff and id not in Motion.SNIFFERS):
			continue
		parts[part] = Art.create(id, part.ends_with("_blink"), sniff, part.get_slice("_", 0))
		if single_frame:
			return false
	return true


func setup(id: String, head: Sprite2D, preview := false) -> void:
	_id = id
	_ink.clear()
	_strike_left = 0.0
	_head = head
	_shape = SHAPE[id]
	for hex in Art.COATS[id]:
		_ink.append(Color(hex))
	prepare(id, false, preview)
	_parts = _recent_parts[id]
	paws.resize(4)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 1


func advance(delta: float, motion: Vector2, pace: float, hurt: float) -> void:
	_clock += delta
	_pace = pace
	_hurt = hurt
	cycle = fposmod(cycle + motion.length() * delta / _shape.z, 1.0)
	var aim := motion.normalized() if motion != Vector2.ZERO else Vector2(_side * 0.65,0.76)
	heading = Vector2.from_angle(rotate_toward(heading.angle(), aim.angle(), delta * 24.0))
	if absf(heading.x) > 0.1:
		_side = signf(heading.x)
	var stride := TAU * cycle
	var idle := Motion.pose(_id, _clock)
	var lift := 1.0 + cos(2*stride - 0.6)
	_bob = -lift * pace * 1.75 + idle.origin.y * 28.0 * (1.0-pace) - hurt*3
	var hip_sway := sin(stride)*pace*1.4
	var center := Vector2(-heading.x * 4, 18 - _shape.y + _bob)
	var axis := heading * Vector2(0.5,0.31) * _shape.x
	_hip = center - axis + Vector2(hip_sway * absf(heading.y), 0)
	_chest = center + axis
	_chest.y -= 0.9 + sin(stride*2)*pace
	_ear = sin(stride*2 - 0.75) * pace * 0.19 + sin(_clock*4.5)*0.055
	_tail = sin(_clock*8.0 + 0.5*sin(stride)) * 0.44 + pace*0.16
	for leg in 4:
		# 斜对角落地，支撑期脚掌反向平移，回摆期抬起并收回。
		var t := fposmod(cycle + (0.5 if leg in [1,2] else 0.0), 1.0)
		var swing := clampf((t-0.39)/0.61, 0, 1)
		var offset := (0.195-t if t < 0.39 else -0.195*cos(PI*swing)) * _shape.z
		var side := -1.0 if leg < 2 else 1.0
		var toe := Vector2(-heading.x*4,17) + axis * (-0.88 if leg%2 == 0 else 0.88)
		toe += Vector2(-heading.y*6.3*side*_side, side*absf(heading.x)*2.3)
		toe += (heading * offset * Vector2(1.0,0.46) - Vector2(0,6*sin(PI*swing))) * pace
		paws[leg] = toe
	# 前爪迎向目标，重心随之探出。后腿仍循着走位落地，动作不会移动碰撞体。
	var swipe := _strike_left / SWIPE_DURATION
	if swipe > 0.0:
		_strike_left = maxf(0.0, _strike_left - delta)
		var reach := _strike_dir * Vector2(1, 0.78) * swipe * swipe
		_chest += 5.0 * reach
		_hip += 1.2 * reach
		paws[3] = paws[3].lerp(_chest + 18.0 * _strike_dir - Vector2(0, 4), swipe)
		_ear -= 0.24 * swipe
	var back := heading.y < -0.70
	var key := "back" if back else ("side" if absf(heading.x) > 0.40 else "front")
	var sniff := Motion.sniffing(_clock, pace > 0.5, _id)
	if not back:
		if Motion.blink(_id, _clock):
			key += "_blink"
		elif sniff:
			key += "_sniff"
	_head.texture = _parts[key]
	_head.flip_h = _side < 0
	var scale_factor := 39.0 / Art.SIZE
	_head.scale = Vector2(1.0+hurt*0.13, 1.0-hurt*0.13) * scale_factor
	_head.rotation = idle.get_rotation() * (1-pace) + _side * (0.05*pace + _ear*0.34 + (0.18 if sniff else 0.0))
	_head.position = _chest + Vector2(heading.x * (7 - 2*hurt), -11 - 6 * hurt + (2 if sniff else 0))
	_head.position.y = maxf(-16.0, _head.position.y - _bob*0.26)
	_head.modulate = modulate
	queue_redraw()


# Shared, tintable masks keep the live gait and tail curve without tessellating
# dozens of antialiased circles each frame. The masks have a 1/12 transparent rim.
func _oval(at: Vector2, width: float, height: float, tint: Color) -> void:
	var half := Vector2(width, height) * (12.0 / 11.0)
	draw_texture_rect(_disc, Rect2(at - half, half * 2), false, tint)


func _dot(at: Vector2, radius: float, tint: Color) -> void:
	_oval(at, radius, radius, tint)


func _bone(start: Vector2, end: Vector2, color: Color, width: float) -> void:
	var axis := end - start
	var half := Vector2(axis.length(), width) * (6.0 / 11.0)
	draw_set_transform((start + end) * 0.5, axis.angle())
	draw_texture_rect(_bar, Rect2(-half, half * 2), false, color)
	draw_set_transform(Vector2.ZERO)


func _leg(n: int) -> void:
	var hind := n%2 == 0
	var root := _hip if hind else _chest
	var foot := paws[n]
	var joint := root.lerp(foot,0.52) + Vector2(heading.x * (2.8 if hind else -1.5),-0.8)
	var coat := _ink[0] if n >= 2 else _ink[1]
	var thickness := 4.8 if _id == "one_armed" else 6.3
	for edge in [true,false]:
		var w := thickness + (2.6 if edge else 0.0)
		var color := INK if edge else coat
		_dot(root,w*0.6,color)
		_bone(root,joint,color,w+1.5)
		_bone(joint,foot,color,w)
		_dot(joint,w/2,color)
		_oval(foot+Vector2(_side,0), w*0.65 + 0.4,w*0.46,INK if edge else (CREAM if n >= 2 else coat))


func _wag() -> void:
	var dir := Vector2(-heading.x, -0.88 - 0.42*heading.y).normalized().rotated(-_tail*_side)
	var tip := _hip + dir * _shape.w
	var bend := _hip.lerp(tip,0.56) + Vector2(-6*_side,2)
	var radius := 3.7
	match _id:
		"one_armed","schnauzer","xiaoxue","dachshund": radius = 2.5
		"entrepreneur","apprentice","samoyed":
			radius = 4.9
			tip.x += 8*_side
		"hunter": radius = 2.6
	if heading.y < -0.7:
		tip = _hip + Vector2(sin(_clock*10)*12,6)
		bend = _hip.lerp(tip,0.5) + Vector2(_side*5,-5)
	for edge in [true,false]:
		var r := radius + (1.3 if edge else 0.0)
		for j in 11:
			var t := j*0.1
			var point := _hip.lerp(bend,t).lerp(bend.lerp(tip,t),t)
			var color := CREAM if j >= 8 else _ink[0]
			if _id in ["ranger","one_armed","chunky"]:
				color = _ink[0] if j >= 7 else _ink[1]
			_dot(point, r * (0.83 + sin(t*PI)*0.29 - 0.34*t*t),INK if edge else color)
	if _id == "hunter":
		_dot(tip,6,INK)
		_dot(tip,4.5,_ink[0])


func _draw() -> void:
	var middle := (_hip+_chest)/2
	var deep := 8.5 if _id != "one_armed" else 6.7
	var width := maxf(11, absf(_chest.x-_hip.x)*0.5+deep*0.8)
	if heading.y >= -0.7:
		_wag()
	for n in [0,1]:
		_leg(n)
	_oval(middle,width+1.6,deep+1.7,INK)
	_oval(middle,width,deep,_ink[1])
	_oval(middle-Vector2(0,2),width-0.5,deep-2,_ink[0])
	_oval(middle+Vector2(0,4),width*0.78,deep*0.48,CREAM)
	_leg(2)
	_leg(3)
	# 后腿大腿与臀部连续，露出小腿和爪尖。
	_oval(_hip + Vector2(0, 0.7),5.6,5.7,_ink[0])
	if heading.y < -0.7:
		_oval(_hip,9,6.4,_ink[0])
	# 三角巾的下摆跟着胸口起伏，尾端有一点滞后。
	var scarf := _chest + Vector2(-_side*6,0)
	var tip := scarf + Vector2(-_side*(10+6*_pace), -4 + sin(_clock*10)*2)
	var cloth := PackedVector2Array([scarf+Vector2(0,-5),tip,scarf+Vector2(-_side*4,5),scarf+Vector2(_side*5,2)])
	draw_colored_polygon(cloth, _ink[3])
	cloth.append(cloth[0])
	draw_polyline(cloth,INK,1.4,true)
	_oval(_chest,10,5,INK)
	_oval(_chest,9,4,_ink[2])
	if heading.y > -0.7:
		_dot(_chest + Vector2(0,4),2.8,INK)
		_dot(_chest + Vector2(0,4),1.9,Color("ffdb63"))
	if heading.y < -0.7:
		_wag()
	for side: float in [-1.0,1.0]:
		var root := _head.position + Vector2(side*6,-9)
		var ear_angle: float = _head.rotation + side*_ear * (2.4 if _id in ["ranger","hunter","engineer","schnauzer","xiaoxue","dachshund"] else 1.0)
		draw_set_transform(root,ear_angle,Vector2(-side,1) * (39.0 / Art.SIZE))
		draw_texture(_parts.ear,Vector2(-86,-73))
	draw_set_transform(Vector2.ZERO)

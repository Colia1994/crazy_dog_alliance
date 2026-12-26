extends Node2D

# 身体、耳根、脚掌都在玩家的局部坐标系。脚步跟实际路程走，呼吸和摇尾按时间走。
const Art = preload("res://scripts/utils/dog_portraits.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
const Gear = preload("res://scripts/ui/dog_gear.gd")
const INK := Color("231d34")
const CREAM := Color("fff1d5")
# 躯干长度、肩高、一步循环的距离、尾长。角色颜色沿用选角插画。
const SHAPE := {
	"well_rounded": Vector4(27,15,70,19), "apprentice": Vector4(28,16,68,21),
	"brawler": Vector4(25,13,62,10), "one_armed": Vector4(32,18,78,22),
	"gladiator": Vector4(22,13,58,15), "ranger": Vector4(29,16,74,23),
	"hunter": Vector4(24,17,64,17), "mage": Vector4(30,11,60,11),
	"engineer": Vector4(26,15,66,13), "entrepreneur": Vector4(27,14,65,22),
	"chunky": Vector4(29,17,72,23), "schnauzer": Vector4(26,15,66,13),
	"xiaoxue": Vector4(25,14,62,14), "collie": Vector4(31,18,76,24),
	"samoyed": Vector4(28,16,70,22), "dachshund": Vector4(36,11,58,17),
}
# 同样的走位速度下调节腾空高度、抬爪高度、背部伸展和转弯时的重心摆幅。
# 短腿犬贴地快步，灵缇舒展，重型犬落肩，雪纳瑞提腕。
const GAIT := {
	"well_rounded": Vector4(0.92, 0.95, 1.00, 1.00), "apprentice": Vector4(1.15, 1.1, 1.08, 1.16),
	"brawler": Vector4(0.54, 0.68, 0.78, 1.35), "one_armed": Vector4(0.78, 1.18, 1.28, 0.66),
	"gladiator": Vector4(1.02, 0.86, 0.96, 1.08), "ranger": Vector4(1.03, 1.09, 1.02, 0.92),
	"hunter": Vector4(1.09, 1.16, 0.90, 0.88), "mage": Vector4(0.68, 0.66, 0.88, 1.25),
	"engineer": Vector4(0.69, 0.90, 0.91, 1.12), "entrepreneur": Vector4(1.11, 0.94, 0.86, 1.08),
	"chunky": Vector4(0.71, 0.96, 0.95, 0.90), "schnauzer": Vector4(0.88, 1.11, 0.95, 0.94),
	"xiaoxue": Vector4(0.96, 1.16, 1.04, 0.91), "collie": Vector4(0.86, 1.03, 1.14, 0.78),
	"samoyed": Vector4(1.04, 1.06, 0.94, 1.04), "dachshund": Vector4(0.52, 0.6, 0.84, 1.20),
}
var _gait: Vector4
var _view := "side"
var _push_off := 0.0
var _pivot := 0.0
var _grounded := 0.0
var _moving := false
var _id: String
var _shape: Vector4
var _head: Sprite2D
var _gear: Gear
var _hat: Sprite2D
@onready var _disc: Texture2D = get_node("/root/SpriteGenerator").battle.disc
@onready var _bar: Texture2D = get_node("/root/SpriteGenerator").battle.bar
var _parts := {}
var _ink: Array[Color]
var _clock := 0.0
var _pace := 0.0
var _bob := 0.0
var _gallop := 0.0
var _brake := 0.0
var _bank := 0.0
var _air := 0.0
var _stride := 0.0
var _nose := Vector2(0.65, 0.76).normalized()
var _lift := PackedFloat32Array([0, 0, 0, 0])
# 落地事件取自步态周期，停住、换向时绝不靠计时器补脚印。
var landed_paw := -1
var _tail := 0.0
var _ear := 0.0
var _hip: Vector2
var _chest: Vector2
var heading := _nose
var cycle := 0.0
var paws := PackedVector2Array()
var _side := 1.0
var _strike_left := 0.0
var _strike_dir := Vector2.ZERO
const SWIPE_DURATION := 0.16
# 武器预览始终朝侧面。只缓存最近两只狗的贴图，动作和碰撞状态由各自的节点持有。
const RUN_PARTS := ["ear", "side", "side_blink", "side_sniff", "back", "front", "front_blink", "front_sniff"]
static var _recent_parts := {}


# 商店和宝箱都传持有列表。同一部位展示最新取得的一件，不影响叠加的属性。
func wear(items: Array) -> void:
	if not _gear and items.is_empty():
		return
	if not _gear:
		_gear = Gear.new()
	_gear.fit(items)
	if _gear.worn.is_empty():
		_gear = null
	if _gear and _gear.worn.has(Gear.HEAD):
		if not _hat:
			_hat = Sprite2D.new()
			_head.add_child(_hat)
		var goggles: bool = _gear.worn[Gear.HEAD] in ["scope", "hawk_lens"]
		_hat.position = Vector2(0, -82 if goggles else -125)
		_hat.scale = Vector2.ONE * (1.75 if goggles else 1.40)
		_hat.texture = _gear.textures[Gear.HEAD]
		_hat.flip_h = _head.flip_h
	elif _hat:
		_hat.free()
		_hat = null
	queue_redraw()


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
	_gait = GAIT[id]
	_stride = _shape.z
	for hex in Art.COATS[id]:
		_ink.append(Color(hex))
	prepare(id, false, preview)
	_parts = _recent_parts[id]
	paws.resize(4)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 1


# 低速时交叉小跑。加速后前爪先接地，后腿收拢蹬出，腾空时脊背拉长。
# 数值为四脚的落地相位，顺序是远后、远前、近后、近前。
const TROT := Vector4(0, 0.5, 0.5, 0)
const GALLOP := Vector4(0, 0.68, 0.18, -0.135)
# 前两腿在躯干后绘制。正面和背面按前后腿分层，避免前腿穿过后背。
const LEG_ORDER := {"side": [0, 1, 2, 3], "front": [0, 2, 1, 3], "back": [1, 3, 0, 2]}


func _step(delta: float, motion: Vector2, pace: float) -> void:
	var speed := motion.length()
	var running := speed > 0.01
	_push_off = move_toward(_push_off, 0.0, delta * 7.5)
	_pivot = move_toward(_pivot, 0.0, delta * 9.0)
	_brake = move_toward(_brake, 0.0, delta * 6.5)
	if running:
		var forward := motion / speed
		if not _moving:
			_push_off = smoothstep(35, 175, speed)
			_brake = 0.0
		# 接近掉头时后腿收进腹下，直接换支撑侧。避免 180 度反向时
		# 在数帧中闪过正面或背面，横向来回推杆也不会绕圈。
		if heading.dot(forward) < -0.70:
			_pivot = maxf(_pace, pace)
			_bank = 0.0
			heading = forward
			_nose = forward
		_stride = _shape.z * lerpf(0.46, 1.0, smoothstep(30, 175, speed))
		_gallop = move_toward(_gallop, smoothstep(85, 175, speed), 8.0 * delta)
		var aim := motion.angle()
		# 鼻尖领着肩膀转，臀部慢半步扫过弯。松杆只收腿，不再转回默认朝向。
		_nose = Vector2.from_angle(rotate_toward(_nose.angle(), aim, 42.0 * delta))
		heading = Vector2.from_angle(rotate_toward(heading.angle(), aim, 25.0 * delta))
		# 进出正/背视角使用不同阈值，过斜向时摇杆轻抖不会反复换脸。
		if _nose.y < (-0.69 if _view == "back" else -0.79):
			_view = "back"
		elif _nose.y > (0.84 if _view == "front" else 0.92):
			_view = "front"
		else:
			_view = "side"
			_side = signf(_nose.x)
	elif not heading.is_equal_approx(_nose):
		heading = Vector2.from_angle(rotate_toward(heading.angle(), _nose.angle(), 25.0 * delta))
	var tilt := clampf(heading.angle_to(_nose), -1, 1)
	_bank = move_toward(_bank, tilt, delta * 14.0)
	if not running and _moving:
		_brake = _pace
		_push_off = 0.0
	_moving = running
	_grounded = move_toward(_grounded, float(running), delta * 14.0)
	_pace = pace
	var travel := speed * delta / _stride
	var next := cycle + travel
	var near_touch := lerpf(TROT.z, GALLOP.z, _gallop)
	landed_paw = -1
	if next >= 1.0:
		landed_paw = 0
	elif cycle < near_touch and next >= near_touch:
		landed_paw = 2
	cycle = fposmod(next, 1.0)


func _plant(axis: Vector2) -> void:
	# 纵向跑的身体投影较短，缩短触地时间，触地时两轴都按世界距离退脚。
	var stance := lerpf(0.40, 0.29, _gallop) * (1.0 - 0.25 * absf(heading.y))
	var across := Vector2(-heading.y * 6.8 * _side, absf(heading.x) * 2.4)
	var base := Vector2(-heading.x * 3, 17)
	for leg in 4:
		var hind := leg % 2 == 0
		var t := fposmod(cycle - lerpf(TROT[leg], GALLOP[leg], _gallop), 1.0)
		var swing := clampf((t - stance) / (1.0 - stance), 0, 1)
		# 支撑期脚掌相对地面静止。回摆时提腕、屈膝，先收在腹底再探到下一落点。
		var push := stance * 0.5 - t if t < stance else -0.5 * stance * cos(PI * swing)
		var lift := sin(PI * swing) * _pace
		_lift[leg] = lift
		var toe := base + axis * (-0.88 if hind else 0.88) + across * (-1 if leg < 2 else 1)
		# 摆动前半程提腕屈膝，后半程小腿提前向下一落点伸出。
		var gather := sin(TAU * swing) * lift
		var reach := push * _stride * _grounded + (1.7 if hind else -1.4) * gather
		reach += (-1.4 if hind else 3.4) * _brake
		reach *= 1.0 - 0.72 * _pivot
		toe += heading * reach
		toe.y -= lift * (4.2 + 3.2 * _gallop) * _gait.y * (1.0 + 0.22 * cos(PI * swing))
		paws[leg] = toe


func advance(delta: float, motion: Vector2, pace: float, hurt: float) -> void:
	_clock += delta
	_step(delta, motion, pace)
	var stride := TAU * cycle
	var idle := Motion.pose(_id, _clock) if pace < 1.0 else Transform2D.IDENTITY
	var trot := 0.5 + 0.5 * cos(2 * stride + 0.6)
	var stretch := 0.5 - 0.5 * cos(stride - 0.45)
	_air = lerpf(trot, stretch, _gallop) * pace
	var crouch := _push_off * 1.9 + _pivot * 2.5 + _brake * 1.6
	_bob = -_air * lerpf(3.1, 5.6, _gallop) * _gait.x + crouch + idle.origin.y * 28.0 * (1.0 - pace) - hurt * 3
	var lean := heading * Vector2(1, 0.55) * (3.4 * _brake - 2.8 * _push_off - 4.0 * _pivot)
	var center := Vector2(-heading.x * 3, 18 - _shape.y + _bob) + lean
	var axis := heading * Vector2(0.5, 0.29) * _shape.x
	var spine := axis * (1.0 + _gallop * pace * (0.38 * stretch - 0.19) * _gait.z - 0.13 * _brake - 0.26 * _pivot)
	var pitch := sin(stride - 0.6) * _gallop * pace * 2.2 * _gait.x + 2.6 * _brake - 1.7 * _push_off
	_hip = center - spine - heading.orthogonal() * _bank * 4.0 * _gait.w
	_hip.y -= pitch * 0.7
	_chest = center + spine + Vector2(0, pitch - 1.1)
	_ear = lerpf(sin(2 * stride - 0.8), sin(stride - 0.8), _gallop) * pace * 0.23 + sin(_clock * 4.5) * 0.055
	_ear += (_brake - _push_off * 0.7 - _pivot) * 0.12
	_tail = sin(_clock * 8.0) * (0.44 - pace * 0.26) + sin(stride - 0.4) * 0.23 * pace
	_tail += 0.28 * _brake - 0.23 * _push_off
	_plant(axis)
	# 前爪迎向目标，重心随之探出。后腿仍循着走位落地，动作不会移动碰撞体。
	var swipe := _strike_left / SWIPE_DURATION
	if swipe > 0.0:
		_strike_left = maxf(0.0, _strike_left - delta)
		var reach := _strike_dir * Vector2(1, 0.78) * swipe * swipe
		_chest += 5.0 * reach
		_hip += 1.2 * reach
		paws[3] = paws[3].lerp(_chest + 18.0 * _strike_dir - Vector2(0, 4), swipe)
		_ear -= 0.24 * swipe
	var key := _view
	var sniff := Motion.sniffing(_clock, pace > 0.5, _id)
	if _view != "back":
		if Motion.blink(_id, _clock):
			key += "_blink"
		elif sniff:
			key += "_sniff"
	_head.texture = _parts[key]
	_head.flip_h = _side < 0
	if _hat:
		_hat.flip_h = _head.flip_h
	var scale_factor := (39.0 - 2.5 * pace) / Art.SIZE
	_head.scale = Vector2(1.0+hurt*0.13, 1.0-hurt*0.13) * scale_factor
	_head.rotation = idle.get_rotation() * (1 - pace) + _bank * 0.085
	_head.rotation += _side * (0.04 * pace + _ear * 0.29 + pitch * 0.026 + (0.18 if sniff else 0.0))
	# 头部略滞后于胸口的垂直起伏，转弯时鼻尖先于肩线指向新路线。
	_head.position = _chest + Vector2(_nose.x * (7 + 2 * pace - 2 * hurt - 4 * _pivot), -11 - 6 * hurt + (2 if sniff else 0))
	var head_lift := 5.0 * smoothstep(0.68, 1.0, heading.y)
	_head.position.y = maxf(-21.0, _head.position.y - _bob * 0.40 - pitch * 0.29 - head_lift)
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
	var fold := (3.5 if hind else -2.2) * (1 + _lift[n] * 0.9)
	var joint := root.lerp(foot, 0.52) + Vector2(heading.x * fold, -0.8)
	var near := n >= 2 if _view == "side" else hind == (_view == "back")
	var coat := _ink[0] if near else _ink[1]
	var thickness := 5.1 if _id == "one_armed" else 7.0
	for edge in [true,false]:
		var w := thickness + (2.6 if edge else 0.0)
		var color := INK if edge else coat
		_dot(root,w*0.6,color)
		_bone(root,joint,color,w+1.5)
		_bone(joint,foot,color,w)
		_dot(joint,w/2,color)
		_oval(foot+Vector2(_side,0), w*0.65 + 0.4,w*0.46,INK if edge else (CREAM if near else coat))

	if _gear:
		var slot := Gear.REAR if hind else Gear.FRONT
		var angle := (foot - joint).angle() - PI * 0.5
		var tilt := clampf(wrapf(angle, -PI, PI), -0.55, 0.55)
		_gear.draw_on(self, slot, foot + Vector2(_side, -1.5), tilt, _side, Vector2(17, 15), not near)


func _tail_tip() -> Vector2:
	# 朝镜头跑时尾巴从身侧探出，避免与头顶轮廓相接。
	var flank := smoothstep(0.6, 0.98, heading.y)
	var dir := Vector2(-heading.x - _side * flank * 1.8, -0.94 + 0.66 * _pace - 0.46 * heading.y)
	dir = dir.normalized().rotated(-_tail * _side - _bank * 0.36)
	var tip := _hip + dir * _shape.w
	tip.y = lerpf(tip.y, _hip.y + 7.0 + _tail * 8.0, flank)
	return tip


func _wag() -> void:
	var tip := _tail_tip()
	var bend := _hip.lerp(tip,0.56) + Vector2(-6*_side,2)
	var radius := 3.7
	match _id:
		"one_armed","schnauzer","xiaoxue","dachshund": radius = 2.5
		"entrepreneur","apprentice","samoyed":
			radius = 4.9
			tip.x += (8 - 4 * _pace) * _side
		"hunter": radius = 2.6
	if _view == "back":
		tip = _hip + Vector2(sin(_clock*10) * (11 - 4 * _pace), 5 + 3 * _pace)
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
	var deep := 9.7 if _id != "one_armed" else 7.2
	var profile := absf(heading.x)
	deep += 1.4 * (1.0 - profile)
	var axis := _chest - _hip
	var width := maxf(11, axis.length() * 0.5 + deep * 0.8)
	var shadow := 1.0 - _air * 0.2
	_oval(Vector2(0, 18), width * shadow, 5.0 * shadow, Color(INK, 0.64 - 0.25 * _air))
	if _view != "back":
		_wag()
	var legs: Array = LEG_ORDER[_view]
	_leg(legs[0])
	_leg(legs[1])
	# 肩胯倾斜时，让胸腹保持在同一条脊线上。
	draw_set_transform(middle, (axis if axis.x >= 0 else -axis).angle())
	_oval(Vector2.ZERO, width + 1.6, deep + 1.7, INK)
	_oval(Vector2.ZERO, width, deep, _ink[1])
	_oval(Vector2(0, -2 * profile), width - 0.5, deep - 2, _ink[0])
	if profile > 0.05:
		_oval(Vector2(0, 4), width * 0.78, deep * 0.48, Color(CREAM, profile))
	draw_set_transform(Vector2.ZERO)
	if _gear:
		var coat_angle := (axis if axis.x >= 0 else -axis).angle()
		_gear.draw_on(self, Gear.BODY, middle, coat_angle, _side, Vector2(width * 1.65, deep * 2.1))
	_leg(legs[2])
	_leg(legs[3])
	if _view != "front":
		_oval(_hip + Vector2(0, 0.7), 9.0 if _view == "back" else 6.4, 6.4, _ink[0])
	# 三角巾的下摆跟着胸口起伏，尾端有一点滞后。
	var scarf := _chest + Vector2(-_side*6,0)
	var tip := scarf + Vector2(-_side * (6 + (4 + 6 * _pace) * profile), -4 + sin(_clock * 10) * 1.5 - _ear * 7)
	var cloth := PackedVector2Array([scarf+Vector2(0,-5),tip,scarf+Vector2(-_side*4,5),scarf+Vector2(_side*5,2)])
	draw_colored_polygon(cloth, _ink[3])
	cloth.append(cloth[0])
	draw_polyline(cloth,INK,1.4,true)
	_oval(_chest,10,5,INK)
	_oval(_chest,9,4,_ink[2])
	if _view != "back":
		_dot(_chest + Vector2(0,4),2.8,INK)
		_dot(_chest + Vector2(0,4),1.9,Color("ffdb63"))
	if _view == "back":
		_wag()
	if _gear:
		# 朝镜头跑时从侧边露出背包，避免从头顶穿出。背向镜头时吊坠自然藏在颈下。
		var front := smoothstep(0.6, 1.0, heading.y)
		var pack := _hip.lerp(_chest, 0.30) + Vector2(-_side * (3 + 11 * front),
				-11 + 10 * maxf(-heading.y, 0) + 11 * front)
		var lean := clampf(axis.y * _side * 0.025, -0.24, 0.24)
		_gear.draw_on(self, Gear.PACK, pack, lean, _side, Vector2(23, 22))
		if _view != "back":
			_gear.draw_on(self, Gear.TAG, _chest + Vector2(-_side * 2, 4.5), _ear * 0.6, _side, Vector2(15, 15))
	for side: float in [-1.0,1.0]:
		var root := _head.position + Vector2(side * 42, -55).rotated(_head.rotation) * _head.scale
		var ear_angle: float = _head.rotation + side*_ear * (2.4 if _id in ["ranger","hunter","engineer","schnauzer","xiaoxue","dachshund"] else 1.0)
		draw_set_transform(root,ear_angle,Vector2(-side,1) * _head.scale)
		draw_texture(_parts.ear,Vector2(-86,-73))
	draw_set_transform(Vector2.ZERO)

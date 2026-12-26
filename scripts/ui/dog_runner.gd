extends Node2D

# 身体、耳根、脚掌都在玩家的局部坐标系。脚步跟实际路程走，呼吸和摇尾按时间走。
const Art = preload("res://scripts/utils/dog_portraits.gd")
const Body = preload("res://scripts/utils/canine_body.gd")
const Tail = preload("res://scripts/ui/canine_tail.gd")
const Motion = preload("res://scripts/utils/dog_motion.gd")
const Gear = preload("res://scripts/ui/dog_gear.gd")
const INK := Color("231d34")
const SHADE := Color("aaa1be")
# 躯干长度、肩高、一步循环的距离、尾长。角色颜色沿用选角插画。
const SHAPE := {
	"well_rounded": Vector4(27,15,70,19), "apprentice": Vector4(28,16,68,21),
	"brawler": Vector4(25,13,62,10), "one_armed": Vector4(32,21,78,22),
	"gladiator": Vector4(22,13,58,15), "ranger": Vector4(29,16,74,23),
	"hunter": Vector4(24,18,64,17), "mage": Vector4(30,11,60,11),
	"engineer": Vector4(26,15,66,13), "entrepreneur": Vector4(27,14,65,22),
	"chunky": Vector4(29,18,72,23), "schnauzer": Vector4(26,16,66,13),
	"xiaoxue": Vector4(25,18,62,14), "collie": Vector4(31,19,76,24),
	"samoyed": Vector4(28,16,70,22), "dachshund": Vector4(36,11,58,17),
}
# 同样的走位速度下调节腾空高度、抬爪高度、背部伸展和转弯时的重心摆幅。
# 短腿犬贴地快步，灵缇舒展，重型犬落肩，雪纳瑞提腕。
const GAIT := {
	"well_rounded": Vector4(0.92, 0.95, 1.00, 1.00), "apprentice": Vector4(1.15, 1.1, 1.08, 1.16),
	"brawler": Vector4(0.54, 0.68, 0.82, 1.35), "one_armed": Vector4(0.78, 1.18, 1.28, 0.66),
	"gladiator": Vector4(1.02, 0.86, 0.96, 1.08), "ranger": Vector4(1.03, 1.09, 1.02, 0.92),
	"hunter": Vector4(1.09, 1.16, 0.90, 0.88), "mage": Vector4(0.68, 0.66, 0.88, 1.25),
	"engineer": Vector4(0.69, 0.90, 0.91, 1.12), "entrepreneur": Vector4(1.11, 0.94, 0.86, 1.08),
	"chunky": Vector4(0.71, 0.96, 0.95, 0.90), "schnauzer": Vector4(0.88, 1.11, 0.95, 0.94),
	"xiaoxue": Vector4(0.96, 1.16, 1.04, 0.91), "collie": Vector4(0.86, 1.03, 1.14, 0.78),
	"samoyed": Vector4(1.04, 1.06, 0.94, 1.04), "dachshund": Vector4(0.52, 0.6, 0.84, 1.20),
}
# 侧跑时卷尾向背部收，长尾沿背线展开。尾根仍固定在胯骨上。
const CARRIAGE := {
	"xiaoxue": 0.18, "schnauzer": 0.25, "hunter": 0.35, "samoyed": 0.56,
	"entrepreneur": 0.45, "engineer": -0.18, "dachshund": -0.28,
}
var _gait: Vector4
var _stature := 0.0
var _tail_angle := 0.0
var _asking := 0.0
var _view := "side"
var _away := false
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
var _body: Dictionary
var _parts := {}
var _clock := 0.0
var _pace := 0.0
var _bob := 0.0
var _gallop := 0.0
var _brake := 0.0
var _bank := 0.0
var _air := 0.0
var _stride := 0.0
var _nose := Vector2(0.88, 0.475).normalized()
var _roll := Vector4.ZERO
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
const RUN_PARTS := [
	"ear", "side", "side_blink", "side_sniff", "body", "tail",
	"away", "away_blink", "back", "front", "front_blink", "front_sniff",
]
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
		_hat.position = Vector2(0, -83 if goggles else -119)
		_hat.scale = Vector2.ONE * (1.49 if goggles else 1.28)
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
		if preview and part not in ["ear", "body", "tail"] and not part.begins_with("side"):
			continue
		var sniff := part.ends_with("_sniff")
		if parts.has(part) or (sniff and id not in Motion.SNIFFERS):
			continue
		match part:
			"body":
				parts.body = Body.make(id)
			"tail":
				parts.tail = Tail.texture(id)
			_:
				parts[part] = Art.create(id, part.ends_with("_blink"), sniff, part.get_slice("_", 0))
		if single_frame:
			return false
	return true


func setup(id: String, head: Sprite2D, preview := false) -> void:
	_id = id
	_strike_left = 0.0
	_head = head
	_shape = SHAPE[id]
	_gait = GAIT[id]
	_stature = smoothstep(12.0, 18.0, _shape.y)
	_tail_angle = CARRIAGE.get(id, 0.0)
	_asking = 0.0
	_stride = _shape.z
	prepare(id, false, preview)
	_parts = _recent_parts[id]
	_body = _parts.body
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
	var curve := 0.0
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
		elif _moving and delta > 0.0:
			# 画圆时鼻尖和躯干能在同一帧转到目标方向，仍需按转速微微压肩。
			curve = clampf(heading.angle_to(forward) * 0.085 / delta, -0.6, 0.6) * pace
		_stride = _shape.z * lerpf(0.46, 1.0, smoothstep(30, 175, speed))
		_gallop = move_toward(_gallop, smoothstep(85, 175, speed), 8.0 * delta)
		var aim := motion.angle()
		# 鼻尖领着肩膀转，臀部慢半步扫过弯。松杆只收腿，不再转回默认朝向。
		_nose = Vector2.from_angle(rotate_toward(_nose.angle(), aim, 42.0 * delta))
		heading = Vector2.from_angle(rotate_toward(heading.angle(), aim, 25.0 * delta))
		# 进出正/背视角使用不同阈值，过斜向时摇杆轻抖不会反复换脸。
		_away = _nose.y < (-0.24 if _away else -0.43)
		if _nose.y < (-0.74 if _view == "back" else -0.81):
			_view = "back"
		elif _nose.y > (0.84 if _view == "front" else 0.92):
			_view = "front"
		else:
			_view = "side"
			_side = signf(_nose.x)
	elif not heading.is_equal_approx(_nose):
		heading = Vector2.from_angle(rotate_toward(heading.angle(), _nose.angle(), 25.0 * delta))
	var tilt := clampf(heading.angle_to(_nose) + curve, -1, 1)
	_bank = lerpf(_bank, tilt, 1.0 - exp(-24.0 * delta))
	if absf(_bank) < 0.001:
		_bank = 0.0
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
	var vertical := absf(heading.y)
	var stance := lerpf(0.40, 0.29, _gallop) * (1.0 - 0.53 * vertical)
	var across := Vector2(-heading.y * 7.0 * _side, absf(heading.x) * 2.1)
	var base := Vector2(-heading.x * 2.5, 16.2 - 2.5 * vertical)
	axis.y *= 0.58
	for leg in 4:
		var hind := leg % 2 == 0
		var t := fposmod(cycle - lerpf(TROT[leg], GALLOP[leg], _gallop), 1.0)
		var swing := clampf((t - stance) / (1.0 - stance), 0, 1)
		# 支撑期按实际路程退脚。离地先蹬向身后，脚腕折起再向前伸，
		# 触地前已经开始后摆，避免脚掌在落地瞬间硬折返。
		var arch := sin(PI * swing)
		var lift := arch * _pace * (1.38 - 0.38 * _pace)
		_lift[leg] = lift
		var toe := base + axis * (-0.98 if hind else 1.02) + across * (-1 if leg < 2 else 1)
		toe.x += heading.x * (1 if leg < 2 else -1) * 1.9 * (1.0 - _grounded)
		var push := stance * 0.5 - t
		if t >= stance:
			var swing_range := 1.0 - 0.80 * vertical
			var toss := (1.0 - stance) / TAU * lerpf(0.52, 1.04, _gallop)
			push = -0.5 * stance * cos(PI * swing) - toss * sin(TAU * swing) * swing_range
			push += (-0.078 if hind else 0.066) * arch * arch * _gallop * swing_range
		var reach := push * _stride * _grounded * (1.0 - 0.75 * _pivot)
		reach += (-1.7 if hind else 2.8) * _brake
		toe += heading * reach
		toe.y -= lift * (4.0 + 4.4 * _gallop) * _gait.y * (1.0 + 0.22 * cos(PI * swing)) * (1.0 - 0.44 * vertical)
		_roll[leg] = lift * (0.34 + 0.85 * cos(PI * swing)) * (0.5 + 0.5 * _gallop)
		paws[leg] = toe


func advance(delta: float, motion: Vector2, pace: float, hurt: float) -> void:
	_clock += delta
	_step(delta, motion, pace)
	var stride := TAU * cycle
	var idle := Motion.pose(_id, _clock) if pace < 1.0 else Transform2D.IDENTITY
	var trot := 0.5 - 0.5 * cos(2 * stride - 1.7)
	var stretch := 0.5 - 0.5 * cos(stride - 0.29)
	_air = lerpf(trot, stretch, _gallop) * pace
	var crouch := _push_off * 1.45 + _pivot * 1.8 + _brake * 1.4
	_bob = -_air * lerpf(2.8, 5.6, _gallop) * _gait.x + crouch + idle.origin.y * 23.0 * (1.0 - pace) - hurt * 3
	var lean := heading * Vector2(1, 0.55) * (2.1 * _brake - 2.1 * _push_off - 2.4 * _pivot)
	var center := Vector2(-heading.x * 2.5, 3.7 + (15 - _shape.y) * 0.58 + _bob) + lean
	var axis := heading * Vector2(0.34, 0.187) * _shape.x
	var spine := axis * (1.0 + _gallop * pace * (0.52 * stretch - 0.26) * _gait.z - 0.11 * _brake - 0.23 * _pivot)
	# 后腿发力时胸口抬起，前脚将要着地时臀部跟上。
	var pitch := -sin(stride - 0.52) * _gallop * pace * 1.7 * _gait.x + 1.8 * _brake - 1.1 * _push_off
	var cross := heading.orthogonal()
	var rock := sin(stride) * pace * (1.25 - 0.55 * _gallop) * absf(heading.y)
	_hip = center - spine - cross * (_bank * 3.4 * _gait.w + rock)
	_hip.y -= pitch * 0.64
	_chest = center + spine + Vector2(0, pitch - 0.6) + cross * rock * 0.62
	_ear = lerpf(sin(2 * stride - 1.0), sin(stride - 0.9), _gallop) * pace * 0.16 + sin(_clock * 4.5) * 0.045
	_ear += (_brake - _push_off * 0.7 - _pivot) * 0.10
	_tail = sin(_clock * 8.0) * (0.25 - pace * 0.18) + sin(stride - 0.9) * 0.18 * pace
	_tail += 0.19 * _brake - 0.14 * _push_off
	_plant(axis)
	if _id == "xiaoxue":
		var wait := not _moving and not _away and _strike_left <= 0.0 and hurt == 0.0
		_asking = move_toward(_asking, Motion.waiting_paw(_clock) if wait else 0.0, delta * (4.5 if wait else 12.0))
		# 脚掌抬起时重心留在另一侧，只有跑动周期会留下脚印。
		var paw := _asking * (1.0 - _grounded)
		var front := _view == "front"
		paws[3] += Vector2((-5.6 if front else 4.8) * _side, -8.4 if front else -7.2) * paw
		_chest.x += (1.35 if front else -0.5) * _side * paw
		_lift[3] = maxf(_lift[3], 0.8 * paw)
		_roll[3] -= (0.18 if front else 0.65) * paw
		_ear += 0.064 * paw
	# 前爪迎向目标，重心随之探出。后腿仍循着走位落地，动作不会移动碰撞体。
	var swipe := _strike_left / SWIPE_DURATION
	if swipe > 0.0:
		_strike_left = maxf(0.0, _strike_left - delta)
		var reach := _strike_dir * Vector2(1, 0.78) * swipe * swipe
		_chest += 5.0 * reach
		_hip += 1.2 * reach
		paws[3] = paws[3].lerp(_chest + 18.0 * _strike_dir - Vector2(0, 4), swipe)
		_ear -= 0.24 * swipe
	var key := "away" if _view == "side" and _away else _view
	var sniff := key != "away" and Motion.sniffing(_clock, pace > 0.5, _id)
	if _view != "back":
		if Motion.blink(_id, _clock):
			key += "_blink"
		elif sniff:
			key += "_sniff"
	_head.texture = _parts[key]
	_head.flip_h = _side < 0
	if _hat:
		_hat.flip_h = _head.flip_h
	# 肩高的狗露出胸前毛和前腿，短腿犬仍保留偏大的头。脚掌和碰撞体不跟着缩放。
	var scale_factor := (40.5 - 1.2 * pace - 2.55 * _stature) / Art.SIZE
	var squash := hurt * 0.13 + 0.045 * (_brake + _pivot + _push_off) - 0.018 * _air
	_head.scale = Vector2(1.0 + squash, 1.0 - squash) * scale_factor
	_head.rotation = _side * idle.get_rotation() * (1 - pace) + _bank * 0.086
	_head.rotation += _side * (0.015 * pace + _ear * 0.21 + pitch * 0.037 + (0.072 if sniff else 0.0))
	if _view == "side":
		_head.rotation -= _side * 0.14 * smoothstep(0.12, 0.85, -_nose.y)
	# 脸颊压住肩线，领巾从下颌露出。冲刺时鼻子更靠前，转弯时先于肩膀转向。
	var lead := 4.4 + 0.75 * _stature + 1.7 * pace - 5.8 * _pivot
	_head.position = _chest + Vector2(_nose.x * lead, -11.0 - 2.5 * hurt + (0.9 if sniff else 0.0))
	var head_lift := 0.45 + 0.95 * _stature + 2.55 * smoothstep(0.45, 1.0, heading.y)
	_head.position.y -= _bob * 0.25 + pitch * 0.4 + head_lift
	_head.modulate = modulate
	queue_redraw()


# 图集里的锚点始终留在关节上，肩、腕和掌可以分别转动。
func _piece(tex: Texture2D, at: Vector2, pivot: Vector2, size: Vector2, angle: float, mirror: float, tint := Color.WHITE) -> void:
	draw_set_transform(at, angle, Vector2(mirror, 1))
	draw_texture_rect(tex, Rect2(-pivot, size), false, tint)


# 肘向后、膝向前。用脚掌和肩胯之间的距离求屈曲量，伸直时顺着运动方向展开。
func _joint(root: Vector2, foot: Vector2, hind: bool, lift: float) -> Vector2:
	var axis := foot - root
	var length := axis.length()
	var bend := sqrt(maxf(0.0, 1.0 - length * length / 361.0))
	var flex := (2.6 if hind else 1.8) + 3.8 * lift
	var normal := axis.orthogonal() / maxf(length, 1.0)
	var folding := _side * (1.0 if hind else -1.0)
	if _view != "side":
		folding = signf(root.x) * 0.42
	return root.lerp(foot, 0.53) + normal * (bend * flex * folding)


func _leg(n: int, near: bool) -> void:
	var hind := n % 2 == 0
	var root := _hip if hind else _chest
	var foot := paws[n]
	var tint := Color.WHITE if near else SHADE
	var turn := absf(heading.y)
	root.x -= heading.y * 6.6 * _side * (-1 if n < 2 else 1)
	root.y += (1.6 if n >= 2 else -1.6) * absf(heading.x)
	var joint := _joint(root, foot, hind, _lift[n])
	var upper := joint - root
	var lower := foot - joint
	var lean := wrapf(lower.angle() - PI * 0.5, -PI, PI)
	var breadth := 0.88 if _id == "one_armed" else (1.08 if _id in ["brawler", "samoyed"] else 1.0)
	var span := Vector2(15.2 * breadth, maxf(4.5, lower.length()) * 1.8)
	_piece(_body.leg, joint, span * Vector2(0.5, 0.20), span, lean, _side, tint)
	span = Vector2(22.5 * breadth, maxf(5.2, upper.length()) * 3.50)
	var upper_tilt := upper.angle() - PI * 0.5
	_piece(_body.thigh if hind else _body.arm, root, span * Vector2(0.5, 8.0/36), span, upper_tilt, _side, tint)
	var raising := _lift[n]
	var roll := (_roll[n] * _side + lean * raising * 0.26) * (1.0 - 0.7 * turn)
	var pad := near and _view != "side" and raising > 0.68
	var paw_size := Vector2(14.0, 12.0) * lerpf(1.0, breadth, 0.50) * (1.0 if near else 0.90)
	paw_size.y *= 1.0 + 0.14 * raising - 0.12 * _brake
	_piece(_body.pad if pad else _body.paw, foot, paw_size * 0.5, paw_size, roll, _side, tint)
	if _gear:
		var slot := Gear.REAR if hind else Gear.FRONT
		var tilt := clampf(lean * 0.34 + roll, -0.64, 0.64)
		_gear.draw_on(self, slot, foot + Vector2(0, -0.7), tilt, _side, Vector2(14.0, 12.0), not near)


func _tail_tip() -> Vector2:
	var flank := smoothstep(0.58, 0.97, heading.y)
	var angle := 0.51 - 0.29 * _pace + _tail - 0.32 * _side * _bank
	var tip := _hip - Vector2(_side * cos(angle), sin(angle)) * _shape.w
	tip.y = lerpf(tip.y, _hip.y + 6.0 + _tail * 7.0, flank)
	return tip


func _wag() -> void:
	var base := _hip - Vector2(heading.x * 4.4, 2.8)
	var angle := (_hip - _tail_tip()).angle()
	var tilt := wrapf(angle - (PI if _side < 0 else 0.0), -PI, PI) - _side * 0.48
	var extent := 0.86
	if _view == "back":
		base = _hip + Vector2(-_side * 2.0, 1.1)
		tilt = -_side * (0.10 + _tail * 0.82) + sin(_clock * 9) * 0.19
		extent = 0.72
	elif _view == "front":
		extent = 0.78
	else:
		tilt += _tail_angle * _side
		if _id == "xiaoxue":
			base -= Vector2(_side * 1.1, 1.3)
	extent *= 1.0 - 0.42 * _pivot
	_piece(_parts.tail, base, Tail.ROOT * extent, Vector2.ONE * Tail.SIZE * extent, tilt, _side)


func _draw() -> void:
	var middle := (_hip + _chest) * 0.5
	var axis := _chest - _hip
	var breadth := 0.85 if _id == "one_armed" else (1.08 if _id in ["brawler", "samoyed", "entrepreneur"] else 1.0)
	var width := 11.0 + 0.5 * absf(axis.x)
	var shadow := (1.0 - _air * 0.22) * Vector2(width, 5.0)
	draw_texture_rect(_disc, Rect2(Vector2(0, 18) - shadow, shadow * 2.0), false, Color(INK, 0.62 - 0.26 * _air))
	if _view != "back":
		_wag()
	var legs: Array = LEG_ORDER[_view]
	_leg(legs[0], false)
	_leg(legs[1], false)
	var tilt := clampf(atan2(axis.y * _side, absf(axis.x)), -0.64, 0.64)
	if _view == "side":
		var length := 20.0 + axis.length() * 0.83
		var size := Vector2(length * 48 / 38, 32.0 * breadth * (1.0 - _air * 0.07))
		_piece(_body.body, middle, size * 0.5, size, tilt, _side)
	else:
		tilt = -_bank * 0.16
		var size := Vector2(37 * breadth, 31.0 + _air * 1.5)
		_piece(_body.rump, middle, size * 0.5, size, tilt, _side)
		if _view == "front":
			_piece(_body.chest, _chest, Vector2(14, 8), Vector2(28, 18), tilt, _side)
	if _gear:
		_gear.draw_on(self, Gear.BODY, middle, tilt, _side, Vector2(width * 1.55, 21.0 * breadth))
		if _view == "back":
			_gear.draw_on(self, Gear.PACK, middle + Vector2(0, -2.6), tilt, _side, Vector2(19, 18))
	_leg(legs[2], true)
	_leg(legs[3], true)
	if _view == "back":
		_wag()
	# 领结固定在颈窝，巾角滞后于肩膀，在腾空时展开。
	var collar := _chest + Vector2(_nose.x * 1.2, -1.6 - _stature)
	var cloth := 0.40 + absf(heading.x) * (0.06 + 0.15 * _pace + 0.045 * _air) - 0.22 * _pivot
	if _id == "xiaoxue":
		cloth *= 0.86
	var sway := _side * (0.08 + 0.26 * _pace + _ear * 0.94) + tilt * 0.36
	var tie := collar - Vector2(6.0 * _side, 4.0)
	_piece(_body.streamer, tie, Vector2(37 * cloth, 9), Vector2(44 * cloth, 19), sway, _side)
	var neck := Vector2(25, 17) - Vector2(3, 2) * _stature
	_piece(_body.knot if _view == "back" else _body.bib, collar, neck * 0.5, neck, tilt * 0.44, _side)
	if _gear and _view != "back":
		var front := smoothstep(0.6, 1.0, heading.y)
		var pack := _hip.lerp(_chest, 0.26) + Vector2(-_side * (4 + 8 * front),
				-10 + 6 * maxf(-heading.y, 0) + 9 * front)
		_gear.draw_on(self, Gear.PACK, pack, tilt * 0.38, _side, Vector2(19, 18))
		_gear.draw_on(self, Gear.TAG, collar + Vector2(-_side, 4.5), _ear * 0.6, _side, Vector2(13, 13))
	var floppy := _id in ["ranger","hunter","schnauzer","xiaoxue","dachshund"]
	for side: float in [-1.0, 1.0]:
		var root := _head.position + Vector2(side * 42, -55).rotated(_head.rotation) * _head.scale
		var ear_angle: float = _head.rotation + side * _ear * (2.1 if floppy else 0.92)
		if _view == "side":
			root.x -= (1.6 + 1.3 * _pace) * _side
			ear_angle += _side * (-0.14 if not floppy else 0.22) * _pace
		if _id == "xiaoxue":
			ear_angle += 0.09 * side - 0.13 * _side * _asking
		draw_set_transform(root,ear_angle,Vector2(-side,1) * _head.scale)
		draw_texture(_parts.ear,Vector2(-86,-73))
	draw_set_transform(Vector2.ZERO)

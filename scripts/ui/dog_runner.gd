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
	"engineer": Vector4(26,15,66,13), "entrepreneur": Vector4(25,17,65,20),
	"chunky": Vector4(29,18,72,23), "schnauzer": Vector4(27,15,66,13),
	"xiaoxue": Vector4(25,18,62,14), "collie": Vector4(31,19,76,24),
	"samoyed": Vector4(30,15,70,23), "dachshund": Vector4(36,11,58,17),
}
# 同样的走位速度下调节腾空高度、抬爪高度、背部伸展和转弯时的重心摆幅。
# 短腿犬贴地快步，灵缇舒展，重型犬落肩，雪纳瑞提腕。
const GAIT := {
	"well_rounded": Vector4(0.92, 0.95, 1.00, 1.00), "apprentice": Vector4(1.15, 1.1, 1.08, 1.16),
	"brawler": Vector4(0.54, 0.68, 0.82, 1.35), "one_armed": Vector4(0.78, 1.18, 1.28, 0.66),
	"gladiator": Vector4(1.02, 0.86, 0.96, 1.08), "ranger": Vector4(1.03, 1.09, 1.02, 0.92),
	"hunter": Vector4(1.09, 1.16, 0.90, 0.88), "mage": Vector4(0.68, 0.66, 0.88, 1.25),
	"engineer": Vector4(0.69, 0.90, 0.91, 1.12), "entrepreneur": Vector4(1.16, 1.12, 0.93, 0.92),
	"chunky": Vector4(0.71, 0.96, 0.95, 0.90), "schnauzer": Vector4(0.79, 0.96, 1.00, 0.98),
	"xiaoxue": Vector4(0.96, 1.16, 1.04, 0.91), "collie": Vector4(0.86, 1.03, 1.14, 0.78),
	"samoyed": Vector4(0.89, 0.91, 0.98, 1.21), "dachshund": Vector4(0.52, 0.6, 0.84, 1.20),
}
# 侧跑时卷尾向背部收，长尾沿背线展开。尾根仍固定在胯骨上。
const CARRIAGE := {
	"xiaoxue": 0.18, "schnauzer": 0.25, "hunter": 0.35, "samoyed": 0.63,
	"entrepreneur": 0.26, "engineer": -0.18, "dachshund": -0.28,
}
# 耳根的活动幅度和尾部节奏分开。立耳贴着头转，垂耳在落地后才会甩回来。
var _floppy := false
var _ear_flex := 1.0
var _ear_lag := 0.0
var _listen := 0.0
var _chest_width := 1.0
var _leg_width := 1.0
var _gait: Vector4
var _beats: Vector4
var _wag_rate: float
var _stature := 0.0
var _tail_angle := 0.0
var _asking := 0.0
var _view := "side"
var _away := false
var _quarter := false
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
var _load := 0.0
var _bank := 0.0
var _air := 0.0
var _stride := 0.0
var _nose := Vector2(0.88, 0.475).normalized()
var _roll := Vector4.ZERO
var _lift := PackedFloat32Array([0, 0, 0, 0])
# 支撑脚记录在地面上的落点。四条腿按狗自身的左右固定编号，转过镜头只换绘制顺序。
var _support := 0
var _pads := 0
var _offset := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _has_pose := false
var _settle := 1.0
var _held := 0
var _brake_from := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _rest_dir: Vector2
# 落地事件取自步态周期，停住、换向时绝不靠计时器补脚印。
var landed_paw := -1
var _tail := 0.0
var _ear := 0.0
var _hip: Vector2
var _chest: Vector2
var heading := _nose
# 直接定位到某一帧时，上一段的支点和关节限速不能带过来。
var _cycle := 0.0
var cycle: float:
	get:
		return _cycle
	set(value):
		_cycle = value
		_support = 0
		_has_pose = false
		_offset.fill(Vector2.ZERO)
var paws := PackedVector2Array()
var _side := 1.0
var _strike_left := 0.0
var _strike_dir := Vector2.ZERO
var striking_paw := 3
const SWIPE_DURATION := 0.16
# 武器预览始终朝侧面。只缓存最近两只狗的贴图，动作和碰撞状态由各自的节点持有。
const RUN_PARTS := [
	"ear", "side", "side_blink", "side_sniff", "body", "tail",
	"away", "away_blink", "back", "front", "front_blink", "front_sniff",
	"quarter", "quarter_blink", "quarter_sniff",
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
	# 出手时锁定可见的前爪，运动中穿越镜头也不换手。
	var left := _side < 0 and _view == "side"
	if not _moving:
		left = _strike_dir.x < -0.4
	striking_paw = 1 if left else 3
	_strike_left = SWIPE_DURATION


# 试招的进退步幅由演示区宽度决定。接触状态也跟随该步幅，抬脚时不在空中留影。
func pose_demo_paw(leg: int, at: Vector2, lift := 0.0) -> void:
	paws[leg] = at
	_lift[leg] = lift
	_roll[leg] = 0.30 * lift
	if lift > 0.001:
		_support &= ~(1 << leg)
	else:
		_support |= 1 << leg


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
	_beats = GALLOP
	# 梗犬轻快提腕，长腿犬留出伸展时间，短腿和重型犬四脚接地更紧凑。
	match id:
		"xiaoxue", "hunter", "entrepreneur":
			_beats = Vector4(0, 0.67, 0.14, -0.11)
		"schnauzer", "samoyed":
			_beats = Vector4(0, 0.70, 0.19, -0.12)
		"one_armed", "collie":
			_beats = Vector4(0, 0.72, 0.15, -0.115)
		"brawler", "engineer", "chunky", "mage", "dachshund":
			_beats = Vector4(0, 0.66, 0.20, -0.14)
	_floppy = id in ["ranger", "hunter", "schnauzer", "xiaoxue", "dachshund"]
	_ear_flex = 1.55 if _floppy else 0.62
	match id:
		"ranger", "dachshund": _ear_flex = 2.15
		"xiaoxue": _ear_flex = 1.91
		"schnauzer": _ear_flex = 1.13
		"chunky", "brawler", "engineer": _ear_flex = 0.38
		"apprentice", "gladiator", "entrepreneur": _ear_flex = 0.92
	_ear_lag = 0.0
	_chest_width = 1.0
	_leg_width = 1.0
	match id:
		"one_armed":
			_chest_width = 0.85
			_leg_width = 0.88
		"brawler", "samoyed":
			_chest_width = 1.10
			_leg_width = 1.08
		"xiaoxue", "entrepreneur":
			_chest_width = 0.93
			_leg_width = 0.94
	_wag_rate = lerpf(10.2, 6.8, smoothstep(12.0, 24.0, _shape.w))
	_stature = smoothstep(12.0, 18.0, _shape.y)
	_tail_angle = CARRIAGE.get(id, 0.0)
	_asking = 0.0
	_support = 0
	_has_pose = false
	_settle = 1.0
	if preview:
		heading = Vector2.RIGHT
		_nose = heading
	_rest_dir = heading
	_stride = _shape.z
	prepare(id, false, preview)
	_parts = _recent_parts[id]
	_body = _parts.body
	paws.resize(4)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 1


# 低速时交叉小跑。加速后前爪先接地，后腿收拢蹬出，腾空时脊背拉长。
# 数值为四脚的落地相位。向右跑时依次为远后、远前、近后、近前。
const TROT := Vector4(0, 0.5, 0.5, 0)
const GALLOP := Vector4(0, 0.68, 0.18, -0.135)
# 前两腿在躯干后绘制。正面和背面按前后腿分层，避免前腿穿过后背。
const LEG_ORDER := {"side": [0, 1, 2, 3], "left": [2, 3, 0, 1], "front": [0, 2, 1, 3], "back": [1, 3, 0, 2]}


func _face(forward: Vector2, delta: float) -> void:
	# 鼻尖领着肩膀转，臀部慢半步扫过弯。进出正背视角使用不同阈值。
	var aim := forward.angle()
	_nose = Vector2.from_angle(rotate_toward(_nose.angle(), aim, 42.0 * delta))
	heading = Vector2.from_angle(rotate_toward(heading.angle(), aim, 25.0 * delta))
	_away = _nose.y < (-0.24 if _away else -0.43)
	_quarter = _nose.y > (0.35 if _quarter else 0.51)
	if _nose.y < (-0.74 if _view == "back" else -0.81):
		_view = "back"
	elif _nose.y > (0.84 if _view == "front" else 0.92):
		_view = "front"
	else:
		_view = "side"
		_side = signf(_nose.x)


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
		_face(forward, delta)
	else:
		var turning := _strike_left == SWIPE_DURATION and _nose.dot(_strike_dir) < 0.96 and not _strike_dir.is_zero_approx()
		if _moving or turning:
			# 站定时看向刚出爪的目标。奔跑时多把武器也不会带着脑袋乱甩。
			var aiming := _strike_left > 0.08 and not _strike_dir.is_zero_approx()
			_rest_dir = _strike_dir if aiming else _nose
			_brake = _pace
			_push_off = 0.0
			_settle = 0.0
			for leg in 4:
				_brake_from[leg] = paws[leg]
			_held = _support
			if (_held & 0b0101) == 0b0101:
				# 两只后脚都已踩稳，保留一组对角支点，另一组先踏向新方向。
				_held &= 0b1001 if heading.cross(_rest_dir) > 0 else 0b0110
			if heading.dot(_rest_dir) < -0.70:
				heading = _rest_dir
				_nose = _rest_dir
				_pivot = 0.72
		if _settle < 1.0:
			_face(_rest_dir, delta)
	var tilt := clampf(heading.angle_to(_nose) + curve, -1, 1)
	_bank = lerpf(_bank, tilt, 1.0 - exp(-24.0 * delta))
	if absf(_bank) < 0.001:
		_bank = 0.0
	_settle = 1.0 if running else minf(1.0, _settle + delta / 0.17)
	# 先惯性前探，再压低肩膀。不能在松开摇杆的首帧直接跳到最深的屈膝姿势。
	_load = _brake * smoothstep(0.0, 0.32, _settle)
	_moving = running
	_grounded = move_toward(_grounded, float(running), delta * 14.0)
	_pace = pace
	_cycle = fposmod(_cycle + speed * delta / _stride, 1.0)


func _settle_paw(leg: int, target: Vector2, delta: float) -> void:
	# 先收悬空的爪，再换承重脚。目标按停车时的最终朝向计算，不能跟转动中的肩一起滑。
	var bit := 1 << leg
	var toe := target
	var lifted := 0.0
	if _settle < 1.0:
		var late := (_held & bit) != 0
		# 腾空时松手，先由前掌承接重心，再收后掌。踩稳的脚最后换步。
		var delay := 0.49 if late else 0.0
		if leg % 2 == 0 and (_held & 0b0101) == 0:
			delay = 0.10
		var rest := smoothstep(delay, 1.0 if late else delay + 0.36, _settle)
		if rest == 0.0:
			toe = _brake_from[leg]
			if not late:
				lifted = _lift[leg]
		elif rest < 1.0:
			var from := _brake_from[leg]
			var tuck := sin(PI * rest) * minf(1.0, from.distance_squared_to(target) / 36.0)
			toe = from.lerp(target, rest) - Vector2(0, 2.6 * tuck)
			lifted = maxf(tuck * 0.47, _lift[leg] * (1.0 - rest))
	var limit := 480.0 * delta
	if _has_pose and _asking == 0.0 and delta > 0.0 and paws[leg].distance_squared_to(toe) > limit * limit:
		toe = paws[leg].move_toward(toe, limit)
		lifted = 0.32
	elif lifted == 0.0:
		_support |= bit
	_lift[leg] = lifted
	_offset[leg] = Vector2.ZERO
	_roll[leg] = move_toward(_roll[leg], 0, delta * 11.0)
	paws[leg] = toe


func _plant(delta: float, travel: Vector2) -> void:
	# 纵向跑的身体投影较短，缩短触地时间，触地时两轴都按世界距离退脚。
	var forward := heading if _moving else _rest_dir
	var vertical := absf(forward.y)
	var stance := lerpf(0.40, 0.29, _gallop) * (1.0 - 0.53 * vertical)
	var depth := smoothstep(0.50, 0.96, vertical)
	var base := Vector2(-forward.x * 2.5, 16.2 - 2.5 * vertical)
	var axis := forward * Vector2(0.34, 0.187 * 0.58) * _shape.x
	var previous := _support
	var step_limit := maxf(475.0 * delta, 2.45 * travel.length())
	_support = 0
	_pads = 0
	landed_paw = -1
	for leg in 4:
		var hind := leg % 2 == 0
		var bit := 1 << leg
		var outer := -1 if leg < 2 else 1
		var distant := (forward.y > 0.0) == hind
		var track := 7.0 + depth * (3.2 if distant else -0.35)
		var across := Vector2(-forward.y * track, forward.x * 2.1)
		var toe := base + axis * (-0.98 if hind else 1.02) + across * outer
		toe.x -= forward.x * outer * 1.9 * (1.0 - _grounded if _moving else 1.0)
		if not _moving:
			_settle_paw(leg, toe, delta)
			continue
		var t := fposmod(cycle - lerpf(TROT[leg], _beats[leg], _gallop), 1.0)
		var swing := clampf((t - stance) / (1.0 - stance), 0, 1)
		# 支撑期按实际路程退脚。离地先蹬向身后，脚腕折起再向前伸，
		# 触地前已经开始后摆，避免脚掌在落地瞬间硬折返。
		var arch := sin(PI * swing)
		var lift := arch * _pace * (1.38 - 0.38 * _pace)
		_lift[leg] = lift
		# 透视下远侧的脚从肩胯两旁探出。朝上和朝下跑时仍能看清四脚交替。
		if distant:
			toe.x -= heading.y * depth * 1.8 * lift * outer
		var push := stance * 0.5 - t
		if t >= stance:
			var swing_range := 1.0 - 0.80 * vertical
			var toss := (1.0 - stance) / TAU * lerpf(0.52, 1.04, _gallop)
			push = -0.5 * stance * cos(PI * swing) - toss * sin(TAU * swing) * swing_range
			push += (-0.078 if hind else 0.066) * arch * arch * _gallop * swing_range
		var reach := push * _stride * _grounded * (1.0 - 0.75 * _pivot)
		toe += heading * reach
		toe.y -= lift * (4.0 + 4.4 * _gallop) * _gait.y * (1.0 + 0.22 * cos(PI * swing)) * (1.0 - 0.44 * vertical)
		_roll[leg] = lift * (0.34 + 0.85 * cos(PI * swing)) * (0.5 + 0.5 * _gallop)
		# 后掌在蹬离地面时翻起，前掌在即将触地时朝向镜头。
		if lift > 0.53 and ((hind and swing < 0.34) or (not hind and swing > 0.62)):
			_pads |= bit
		# 落脚后即使转弯或速度改变，掌心也留在天台同一点。抬脚后逐渐消除误差。
		if t <= stance and delta > 0.0:
			var bias := paws[leg] - travel - toe if previous & bit else Vector2.ZERO
			if bias.length_squared() <= 81.0:
				_support |= bit
				_offset[leg] = bias
				toe += bias
				if hind and not (previous & bit) and _grounded >= 1.0:
					landed_paw = leg
			else:
				_offset[leg] = Vector2.ZERO
				_lift[leg] = 0.22
		elif delta > 0.0 and _pivot <= 0.0:
			toe += _offset[leg] * (1.0 - smoothstep(0.0, 0.48, swing))
		else:
			_offset[leg] = Vector2.ZERO
		if _has_pose and delta > 0.0 and paws[leg].distance_squared_to(toe) > step_limit * step_limit:
			# 反向急推时把腿收过腹下。关节有行程限制，角色移动输入仍然即刻响应。
			toe = paws[leg].move_toward(toe, step_limit)
			_lift[leg] = maxf(_lift[leg], 0.32)
			_support &= ~bit
			if landed_paw == leg:
				landed_paw = -1
		paws[leg] = toe


func advance(delta: float, motion: Vector2, pace: float, hurt: float) -> void:
	_clock += delta
	_step(delta, motion, pace)
	var old_chest := _chest
	var old_hip := _hip
	var old_wrist := paws[striking_paw]
	var stride := TAU * cycle
	var idle := Motion.pose(_id, _clock) if pace < 1.0 else Transform2D.IDENTITY
	var trot := 0.5 - 0.5 * cos(2 * stride - 1.7)
	var stretch := 0.5 - 0.5 * cos(stride - 0.29)
	_air = lerpf(trot, stretch, _gallop) * pace
	var weight := idle.origin.x * (1.0 - pace) * _settle
	var crouch := _push_off * 1.45 + _pivot * 1.8 + _load * 1.85 * _gait.w
	_bob = -_air * lerpf(2.8, 5.6, _gallop) * _gait.x + crouch + idle.origin.y * 23.0 * (1.0 - pace) - hurt * 3
	var lean := heading * Vector2(1, 0.55) * (2.6 * _load - 2.1 * _push_off - 2.4 * _pivot)
	lean.x += weight * _side * 20.0
	var center := Vector2(-heading.x * 2.5, 3.7 + (15 - _shape.y) * 0.58 + _bob) + lean
	var axis := heading * Vector2(0.34, 0.187) * _shape.x
	var spine := axis * (1.0 + _gallop * pace * (0.52 * stretch - 0.26) * _gait.z - 0.13 * _load - 0.23 * _pivot)
	# 后腿发力时胸口抬起，前脚将要着地时臀部跟上。
	var pitch := -sin(stride - 0.52) * _gallop * pace * 1.7 * _gait.x + 2.0 * _load - 1.1 * _push_off
	var cross := heading.orthogonal()
	var rock := sin(stride) * pace * (1.25 - 0.55 * _gallop) * absf(heading.y)
	_hip = center - spine - cross * (_bank * 3.4 * _gait.w + rock)
	_hip.y -= pitch * 0.64
	_chest = center + spine + Vector2(0, pitch - 0.6) + cross * rock * 0.62
	if _has_pose and delta > 0.0:
		# 急转时肩膀先换侧，髋部随后跟上，不能一帧把两端对调。
		_chest = old_chest.move_toward(_chest, 310.0 * delta)
		_hip = old_hip.move_toward(_hip, 274.0 * delta)
	var bound := sin(stride - 0.9)
	_ear = lerpf(sin(2 * stride - 1.0), bound, _gallop) * pace * 0.16
	_ear += (_load - _push_off * 0.7 - _pivot) * 0.14
	# 借歪头、探鼻时的重心偏移让一侧耳朵先立起来。尾巴跟着注意力快慢摇动。
	_listen = weight * 3.5
	var attention := minf(1.0, absf(weight) * 26.0)
	_tail = sin(_clock * _wag_rate) * lerpf(0.095 + 0.31 * attention, 0.065, pace)
	_tail += bound * 0.18 * pace + 0.24 * _load - 0.14 * _push_off
	_plant(delta, motion * delta)
	if _id == "xiaoxue":
		_waiting_paw(delta, hurt)
	if _strike_left > 0.0:
		_swipe(delta, old_wrist)
	# 耳根跟随头部，耳尖滞后；急停时仍能看到前一拍的回摆。
	_ear_lag = lerpf(_ear_lag, _ear, 1.0 - exp(-34.0 * delta / _ear_flex)) if _has_pose and delta > 0 else _ear
	_pose_head(delta, pace, hurt, idle, pitch)
	_has_pose = true
	_head.modulate = modulate
	queue_redraw()


func _waiting_paw(delta: float, hurt: float) -> void:
	var wait := not _moving and _settle >= 1.0 and not _away and _strike_left <= 0.0 and hurt == 0.0
	_asking = move_toward(_asking, Motion.waiting_paw(_clock) if wait else 0.0, delta * (4.5 if wait else 12.0))
	# 脚掌抬起时重心留在另一侧，只有跑动周期会留下脚印。
	var paw := _asking if wait else 0.0
	if paw == 0.0:
		return
	var front := _view == "front"
	var leg := 1 if _side < 0 and not front else 3
	paws[leg] += Vector2(-5.6 if front else 4.8 * _side, -8.4 if front else -7.2) * paw
	_chest.x += (1.35 if front else -0.5 * _side) * paw
	_lift[leg] = maxf(_lift[leg], 0.8 * paw)
	if paw > 0.62:
		_pads |= 1 << leg
	_support &= ~(1 << leg)
	_roll[leg] = -(0.18 if front else 0.65) * paw
	_ear += 0.064 * paw


# 前爪迎向目标，重心随之探出。后腿仍循着走位落地，动作不会移动碰撞体。
func _swipe(delta: float, old_wrist: Vector2) -> void:
	_strike_left = maxf(0.0, _strike_left - delta)
	var time := SWIPE_DURATION - _strike_left
	var swipe := smoothstep(0, 0.034, time) * (1.0 - smoothstep(0.038, SWIPE_DURATION, time))
	var reach := _strike_dir * Vector2(1, 0.78) * swipe
	_chest += 3.6 * reach
	_hip += 0.95 * reach
	# 爪痕仍在原判定线上。向身后出招时前腿只收至胸前，避免横穿身体。
	var extend := 6.0 + 9.0 * smoothstep(-0.8, 0.6, _strike_dir.dot(heading))
	var aim := _chest + extend * _strike_dir + Vector2(0, 3.0)
	var wrist := paws[striking_paw].lerp(aim, swipe)
	paws[striking_paw] = old_wrist.move_toward(wrist, 560.0 * delta)
	if swipe > 0.0:
		_lift[striking_paw] = maxf(_lift[striking_paw], swipe)
		_support &= ~(1 << striking_paw)
		_pads &= ~(1 << striking_paw)
	_ear -= 0.24 * swipe


func _pose_head(delta: float, pace: float, hurt: float, idle: Transform2D, pitch: float) -> void:
	var key := "away" if _view == "side" and _away else _view
	if _view == "side" and (_quarter or (_pivot > 0.62 and absf(heading.x) > 0.9)):
		key = "quarter"
	var sniff := Motion.sniff_amount(_clock, pace > 0.5, _id) if not _away else 0.0
	if _view != "back":
		if Motion.blink(_id, _clock):
			key += "_blink"
		elif sniff > Motion.SNIFF_FRAME:
			key += "_sniff"
	_head.texture = _parts[key]
	_head.flip_h = _side < 0
	if _hat:
		_hat.flip_h = _head.flip_h
	# 肩高的狗露出胸前毛和前腿，短腿犬仍保留偏大的头。脚掌和碰撞体不跟着缩放。
	var scale_factor := (40.5 - 1.2 * pace - 2.55 * _stature) / Art.SIZE
	var squash := hurt * 0.13 + 0.045 * (_load + _pivot + _push_off) - 0.018 * _air
	_head.scale = Vector2(1.0 + squash, 1.0 - squash) * scale_factor
	_head.rotation = _side * idle.get_rotation() * (1 - pace) + _bank * 0.086
	var scent := sniff * (1.0 - 0.75 * pace)
	_head.rotation += _side * (0.015 * pace + _ear * 0.21 + pitch * 0.037 + 0.072 * scent)
	if _view == "side":
		_head.rotation -= _side * 0.14 * smoothstep(0.12, 0.85, -_nose.y)
	# 脸颊压住肩线，领巾从下颌露出。冲刺时鼻子更靠前，转弯时先于肩膀转向。
	var lead := 4.4 + 0.75 * _stature + 1.7 * pace - 5.8 * _pivot
	var face := _chest + Vector2(_nose.x * lead + _side * _listen * 5.0, -11.0 - 2.5 * hurt + 0.9 * scent)
	if _id == "schnauzer":
		# 胡椒循迹会贴近地面，小雪则在嗅完抬头伸爪。
		face += Vector2(_nose.x * 1.5, 1.8) * scent
	var head_lift := 0.45 + 0.95 * _stature + 2.55 * smoothstep(0.45, 1.0, heading.y)
	face.y -= _bob * 0.25 + pitch * 0.4 + head_lift
	_head.position = _head.position.move_toward(face, 356.0 * delta) if _has_pose and delta > 0.0 else face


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
	root.x -= heading.y * 6.6 * (-1 if n < 2 else 1)
	root.y += (1.6 if n >= 2 else -1.6) * heading.x
	var joint := _joint(root, foot, hind, _lift[n])
	var upper := joint - root
	var lower := foot - joint
	var lean := wrapf(lower.angle() - PI * 0.5, -PI, PI)
	var breadth := _leg_width
	var span := Vector2(15.2 * breadth, maxf(4.5, lower.length()) * 1.8)
	_piece(_body.leg, joint, span * Vector2(0.5, 0.20), span, lean, _side, tint)
	span = Vector2(22.5 * breadth, maxf(5.2, upper.length()) * 3.50)
	var upper_tilt := upper.angle() - PI * 0.5
	_piece(_body.thigh if hind else _body.arm, root, span * Vector2(0.5, 8.0/36), span, upper_tilt, _side, tint)
	var raising := _lift[n]
	var roll := (_roll[n] * _side + lean * raising * 0.26) * (1.0 - 0.7 * turn)
	var pad := near and _view != "side" and (_pads & (1 << n)) != 0
	var paw_size := Vector2(14.0, 12.0) * lerpf(1.0, breadth, 0.50) * (1.0 if near else 0.90)
	paw_size.y *= 1.0 + 0.14 * raising - 0.12 * _load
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
		tilt = -_side * (0.10 + _tail * 1.13)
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
	var breadth := _chest_width
	var width := 11.0 + 0.5 * absf(axis.x)
	var shadow := (1.0 - _air * 0.22) * Vector2(width, 5.0)
	draw_texture_rect(_disc, Rect2(Vector2(0, 18) - shadow, shadow * 2.0), false, Color(INK, 0.62 - 0.26 * _air))
	var legs: Array = LEG_ORDER["left" if _view == "side" and _side < 0 else _view]
	# 只在近侧承重的脚底投短影，沿用躯干的圆片，不增加节点或贴图。
	for index in range(2, 4):
		var foot: int = legs[index]
		if _support & (1 << foot):
			draw_texture_rect(_disc, Rect2(paws[foot] + Vector2(-4.8, 2.5), Vector2(9.6, 3)), false, Color(INK, 0.46))
	if _view != "back":
		_wag()
	_leg(legs[0], false)
	_leg(legs[1], false)
	var tilt := clampf(atan2(axis.y * _side, absf(axis.x)), -0.64, 0.64)
	if _view == "side":
		var length := 20.0 + axis.length() * 0.83
		if _pivot > 0:
			# 侧身折返时肩胯在投影上重合，躯干仍应保留胸腔厚度。
			length = maxf(length, 20.0 + 8.0 * _pivot)
			tilt *= 1.0 - _pivot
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
	for side: float in [-1.0, 1.0]:
		var root := _head.position + Vector2(side * 42, -55).rotated(_head.rotation) * _head.scale
		var ear_angle: float = _head.rotation + side * _ear_lag * _ear_flex + _listen * _side
		var ear_size := 1.0
		if _view == "side":
			root.x -= (1.6 + 1.3 * _pace) * _side
			ear_angle += _side * (-0.14 if not _floppy else 0.22) * _pace
			# 侧脸转向镜头时，远耳逐渐从头顶后面露出。
			if side == _side:
				var profile := (1.0 - smoothstep(0.15, 0.86, _nose.y)) * (1.0 - _pivot)
				ear_size -= profile * (0.35 if _floppy or _id in ["engineer", "brawler"] else 0.19)
				root.x -= profile * _side * (4.4 if _floppy else 2.8)
		if _id == "engineer":
			root += Vector2(1.9 * side, -1.1)
		elif _id == "collie":
			root += Vector2(0.55 * side, -1.5)
		elif _id == "xiaoxue":
			root.x += 1.1 * _side
			ear_angle += 0.12 * side - 0.18 * _side * _asking
		draw_set_transform(root,ear_angle,Vector2(-side,1) * _head.scale * ear_size)
		draw_texture(_parts.ear,Vector2(-86,-73))
	draw_set_transform(Vector2.ZERO)

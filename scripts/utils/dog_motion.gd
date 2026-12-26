class_name DogMotion
extends RefCounted

const SNIFF_FRAME := 0.58
const SNIFFERS := ["schnauzer", "xiaoxue"]

# 待机周期、跑步周期、首次眨眼时刻（秒）。眨眼独立于步态，起步时不会被打断。
const TIMING := {
	"well_rounded": Vector3(2.65, 0.72, 2.32),
	"apprentice": Vector3(1.94, 0.70, 1.35),
	"brawler": Vector3(2.45, 0.96, 1.77),
	"one_armed": Vector3(1.62, 0.58, 0.32),
	"gladiator": Vector3(1.72, 0.66, 1.51),
	"ranger": Vector3(2.82, 1.10, 1.62),
	"hunter": Vector3(2.10, 0.78, 1.07),
	"mage": Vector3(2.56, 1.35, 1.26),
	"engineer": Vector3(1.88, 0.83, 0.71),
	"entrepreneur": Vector3(2.34, 0.91, 1.61),
	"chunky": Vector3(2.20, 1.06, 0.81),
	"schnauzer": Vector3(2.40, 0.76, 1.68),
	"xiaoxue": Vector3(2.18, 0.69, 1.86),
	"collie": Vector3(1.84, 0.64, 1.43),
	"samoyed": Vector3(2.57, 0.89, 0.95),
	"dachshund": Vector3(2.06, 0.73, 0.61),
}


static func blink(id: String, time: float) -> bool:
	var timing: Vector3 = TIMING.get(id, Vector3.ZERO)
	return timing.x > 0 and fposmod(time - timing.z, timing.x * 2.0) < 0.115


# 先蓄力、再回弹。两端和峰值的速度均为零，峰值可偏离中点。
static func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) if t < peak else 1.0 - smoothstep(peak, end, t)


# 中心为原点，位移按图像边长归一化。压低时同时下移，让脚掌贴地。
static func _pose(x: float, y: float, tilt: float, squash: float, turn := 0.0) -> Transform2D:
	var stretch := Vector2(1.0 + 0.72 * squash - turn, 1.0 - squash)
	return Transform2D(tilt, stretch, 0.0, Vector2(x, y + 0.4 * squash))


static func _sniff(t: float) -> float:
	return _pulse(t, 0.04, 0.18, 0.30) + 0.83 * _pulse(t, 0.29, 0.40, 0.54)


# 表情贴图只有两张，但头颈沿整条曲线探下去，换贴图那一帧不跳位置。
static func sniff_amount(time: float, moving: bool, id: String) -> float:
	if id not in SNIFFERS:
		return 0.0
	var timing: Vector3 = TIMING[id]
	return _sniff(fposmod(time / (timing.y if moving else timing.x), 1.0))


static func sniffing(time: float, moving: bool, id := "schnauzer") -> bool:
	return sniff_amount(time, moving, id) > SNIFF_FRAME


# 小雪嗅完偶尔歪头等一下，隔一个呼吸周期才抬一次爪。
static func waiting_paw(time: float) -> float:
	return _pulse(fposmod(time / TIMING.xiaoxue.x, 2.0), 0.52, 0.71, 0.97)


static func pose(id: String, time: float, moving: bool = false) -> Transform2D:
	var timing: Vector3 = TIMING.get(id, Vector3.ZERO)
	if timing.x == 0:
		return Transform2D.IDENTITY
	var t := fposmod(time / (timing.y if moving else timing.x), 1.0)
	var sway := sin(TAU * t)
	var step := sway * sway
	var run := 1.0 if moving else 0.0
	match id:
		"well_rounded": # 大黄歪头探听，跑动时改为小幅交替摆头。
			var look := _pulse(t, 0.02, 0.17, 0.47) - 0.7 * _pulse(t, 0.48, 0.64, 0.93)
			return _pose(0.025 * look, -0.036 * step * run,
					(0.14 - 0.055 * run) * look, (0.018 + 0.018 * run) * (1 - 1.5 * step))
		"apprentice": # 拆拆连跳，第二次更高，落地有短促的蹲伏。
			var air := 0.68 * _pulse(t, 0.08, 0.23, 0.37) + _pulse(t, 0.38, 0.55, 0.72)
			var land := _pulse(t, 0.00, 0.08, 0.17) + _pulse(t, 0.29, 0.37, 0.47) + _pulse(t, 0.63, 0.73, 0.90)
			return _pose(0.014 * sway, -(0.048 + 0.008 * run) * air, 0.09 * sway, 0.06 * land - 0.03 * air)
		"brawler": # 坦克沉肩稳住，迈步时左右转移重心。
			var brace := smoothstep(0.06, 0.33, t) - smoothstep(0.54, 0.93, t)
			return _pose((0.012 + 0.018 * run) * sway, -0.017 * step * run,
					-0.06 * sway, 0.066 * brace - 0.016 * step + 0.012 * run)
		"one_armed": # 闪电后撤蓄力，前倾短冲，再收身。
			var push := _pulse(t, 0.20, 0.34, 0.69) - 0.58 * _pulse(t, 0.01, 0.20, 0.34)
			return _pose((0.058 - 0.023 * run) * push, -0.018 * push - 0.02 * step * run,
					0.13 * push + 0.025 * run, -0.04 * push + 0.018 * step)
		"gladiator": # 豆豆两记错拍拳步。
			var jab := _pulse(t, 0.01, 0.15, 0.35) - _pulse(t, 0.37, 0.49, 0.78)
			return _pose(0.049 * jab, -(0.012 + 0.019 * run) * step, 0.124 * jab, 0.045 * absf(jab))
		"ranger": # 阿金侧身瞄准，扣动扳机后迅速后坐。
			var aim := smoothstep(0.02, 0.25, t) - smoothstep(0.52, 0.81, t)
			var kick := _pulse(t, 0.51, 0.58, 0.75)
			return _pose(0.034 * aim - 0.063 * kick, -0.027 * kick - 0.028 * step * run,
					0.08 * aim - 0.15 * kick, 0.023 * aim - 0.026 * kick, 0.04 * aim)
		"hunter": # 卷卷踏着八字步摆动。
			return _pose(0.045 * sway, 0.018 * sin(2 * TAU * t) - 0.029 * step * run,
					-0.11 * sway, 0.018 * cos(2 * TAU * t))
		"mage": # 旺财沿小椭圆悬浮，起伏时帽尖稍滞后。
			var float_y := cos(TAU * t)
			return _pose(0.027 * sway, -0.027 + 0.033 * float_y, 0.064 * sway + 0.045 * run,
					0.013 * float_y)
		"engineer": # 铁锤先扬起，落锤后再轻敲一下。
			var wind := _pulse(t, 0.0, 0.25, 0.38)
			var strike := _pulse(t, 0.25, 0.38, 0.52) + 0.62 * _pulse(t, 0.52, 0.61, 0.81)
			return _pose(0.026 * (strike - wind), -0.029 * wind - 0.018 * step * run,
					0.13 * strike - 0.11 * wind, 0.061 * strike - 0.014 * wind)
		"entrepreneur": # 毛毛舒展转身，转到侧面时轮廓收窄。
			var turn := _pulse(t, 0.04, 0.29, 0.62) - _pulse(t, 0.62, 0.76, 0.98)
			return _pose(0.033 * turn, -0.03 * step - 0.016 * run * step, -0.09 * turn,
					-0.018 * step, 0.063 * turn * turn)
		"schnauzer": # 胡椒探头嗅两下，随后抬头辨别方向。
			var sniff := _sniff(t)
			var alert := _pulse(t, 0.53, 0.68, 0.98)
			return _pose(0.038 * sniff - 0.017 * alert, 0.031 * sniff - 0.036 * alert - 0.018 * run * step,
					0.088 * sniff - 0.12 * alert, 0.029 * sniff - 0.03 * alert, 0.015 * sniff)
		"xiaoxue": # 先凑近嗅两下，再朝一侧歪头听。
			var sniff := _sniff(t)
			var listen := smoothstep(0.46, 0.64, t) - smoothstep(0.78, 0.98, t)
			return _pose(-0.02 * sniff + 0.028 * listen, 0.024 * sniff - (0.029 + 0.016 * run) * listen,
					-0.082 * sniff + (0.154 - 0.084 * run) * listen, 0.024 * sniff - 0.016 * listen)
		"collie": # 伏低盯紧飞盘，跟着飞盘起跳接住。
			var wait := smoothstep(0.03, 0.20, t) - smoothstep(0.39, 0.52, t)
			var catch_disc := _pulse(t, 0.41, 0.58, 0.76)
			return _pose(0.029 * wait - 0.038 * catch_disc, -0.048 * catch_disc - 0.014 * run * step,
					-0.10 * wait + 0.14 * catch_disc, 0.069 * wait - 0.015 * catch_disc)
		"samoyed": # 微笑着蹦向左边，晃晃脑袋再落到右边。
			var hop := _pulse(t, 0.02, 0.26, 0.47) + 0.85 * _pulse(t, 0.50, 0.72, 0.98)
			return _pose(-0.04 * sway, -(0.035 + 0.009 * run) * hop,
					0.136 * sway, 0.032 - 0.05 * step)
		"dachshund": # 像弹簧一样先缩肩，再伸长身子探头。
			var coil := _pulse(t, 0.05, 0.31, 0.58)
			var reach := _pulse(t, 0.34, 0.58, 0.93)
			return _pose(0.046 * reach - 0.039 * coil, -0.029 * reach - 0.019 * run * step,
					0.097 * coil - 0.108 * reach, 0.06 * coil - 0.045 * reach, 0.035 * coil)
		"chunky": # 黑风抬脚，交替踏地，停顿后再起步。
			var stamp := _pulse(t, 0.26, 0.35, 0.49) + _pulse(t, 0.71, 0.80, 0.96)
			var lift := _pulse(t, 0.02, 0.23, 0.35) + _pulse(t, 0.49, 0.68, 0.8)
			return _pose(-0.021 * sway, -(0.022 + 0.021 * run) * lift, 0.085 * sway, 0.074 * stamp)
	return Transform2D.IDENTITY

# godot --headless --fixed-fps 60 --script res://tests/pack_life.gd
extends SceneTree

const Runner := preload("res://scripts/ui/dog_runner.gd")
const Art := preload("res://scripts/utils/dog_portraits.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(message)


func _run() -> void:
	var profiles := {}
	for id: String in Runner.SHAPE:
		var rig := Runner.new()
		var head := Sprite2D.new()
		rig.setup(id, head)
		root.add_child(rig)
		root.add_child(head)
		for fps in [30, 60, 120]:
			_stop(rig, fps)
		profiles[id] = _stride(rig)
		rig.free()
		head.free()
	# 比较同品种的犬，忽略头饰、围巾和装备，避免饰品掩盖过于相似的体态。
	for pair in [["xiaoxue", "schnauzer"], ["entrepreneur", "samoyed"]]:
		var light: Vector3 = profiles[pair[0]]
		var heavy: Vector3 = profiles[pair[1]]
		_check(light.x > heavy.x + 1.4, str(pair) + " higher paw lift")
		_check(light.y < heavy.y - 0.8, str(pair) + " higher shoulders")
		_check(light.z > heavy.z + 0.025, str(pair) + " livelier ears")
		_check_faces(pair[0], pair[1])
	# 贵宾的卷毛及边牧额毛随头部转向，罗威纳的镜框只在穿戴时出现。
	for view in ["front", "side", "quarter", "back"]:
		var curls := Art._head("hunter", Art.COATS.hunter, view)
		_check(curls.contains(Art._curls()), "poodle curls on " + view)
		if view != "back":
			var muzzle := Art._features("engineer", Art.COATS.engineer, view, false, false)
			_check(not muzzle.contains("74dcf0"), "no lenses on bare muzzle " + view)
	_check_faces("engineer", "brawler")
	_check_faces("collie", "apprentice")
	print("Dog stops and unadorned profiles: ", failures, " failures")
	quit(int(failures > 0))


func _stop(rig: Runner, fps: int) -> void:
	var dt := 1.0 / fps
	for i in fps / 2:
		rig.advance(dt, Vector2.RIGHT * 200, 1, 0)
	# 在四脚腾空时松开，观察肩膀何时压低，以及前后脚的落地顺序。
	rig.cycle = 0.55
	rig.advance(0, Vector2.RIGHT * 200, 1, 0)
	var label := "%s @%d" % [rig._id, fps]
	var peak := 0.0
	var when := 0.0
	var front := -1
	var hind := -1
	for frame in range(1, ceili(0.25 * fps) + 1):
		rig.advance(dt, Vector2.ZERO, maxf(0, 1.0 - frame * dt * 10), 0)
		if rig._load > peak:
			peak = rig._load
			when = frame * dt
		if front < 0 and rig._support & 0b1010:
			front = frame
		if hind < 0 and rig._support & 0b0101:
			hind = frame
		_check(rig.landed_paw == -1 and rig.cycle == 0.55, label + " no extra step")
	_check(front > 0 and front <= hind and (fps < 60 or front < hind), label + " catch with front feet")
	_check(peak > 0.5 and when >= 0.03 and when <= 0.08, label + " load after contact")
	_check(is_zero_approx(rig._load) and rig._settle == 1, label + " brakes settle")


func _stride(rig: Runner) -> Vector3:
	var dt := rig._shape.z / 200.0 / 120.0
	var height := 0.0
	var shoulder := 0.0
	var flutter := 0.0
	for i in 240:
		rig.advance(dt, Vector2.RIGHT * 200, 1, 0)
		if i >= 120:
			height = maxf(height, 18.3 - rig.paws[3].y)
			shoulder += rig._chest.y
			flutter = maxf(flutter, absf(rig._ear_lag * rig._ear_flex))
	return Vector3(height, shoulder / 120, flutter)


func _check_faces(a: String, b: String) -> void:
	# 直接栅格化不带装饰的头部和五官，按战场头部实际尺度比较外轮廓。
	for view in ["front", "side"]:
		var masks: Array[BitMap] = []
		for id in [a, b]:
			var fur: Array = Art.COATS[id]
			var svg := Art._canvas(id) + Art._head(id, fur, view)
			svg += Art._features(id, fur, view, false, false) + "</g></svg>"
			var img := Image.new()
			_check(img.load_svg_from_string(svg, 40.0 / Art.SIZE) == OK, "bare head " + id)
			var mask := BitMap.new()
			mask.create_from_image_alpha(img)
			masks.append(mask)
		var changed := 0
		for x in 40:
			for y in 40:
				if masks[0].get_bit(x,y) != masks[1].get_bit(x,y):
					changed += 1
		_check(changed > 30, a + " and " + b + " unadorned " + view)

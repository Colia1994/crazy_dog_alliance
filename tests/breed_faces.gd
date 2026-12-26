# godot --headless --fixed-fps 60 --script res://tests/breed_faces.gd
extends SceneTree

const Art := preload("res://scripts/utils/dog_portraits.gd")
const Runner := preload("res://scripts/ui/dog_runner.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _face(id: String, view := "front") -> Image:
	var image := Art.create(id, false, false, view).get_image()
	image.clear_mipmaps()
	image.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	return image


func _marks() -> void:
	var snow := _face("xiaoxue")
	var pepper := _face("schnauzer")
	var brow := snow.get_pixel(21, 17)
	var beard := snow.get_pixel(25, 42)
	var side := _face("xiaoxue", "side").get_pixel(41, 40)
	_check(brow.v > 0.78 and brow.v - snow.get_pixel(32, 15).v > 0.4, "light brows on a dark forehead")
	_check(snow.get_pixel(32, 36).v < 0.20 and snow.get_pixel(24, 26).v < 0.22, "black nose and eyes")
	for tuft in [beard, side]:
		_check(tuft.r > 0.78 and tuft.r - tuft.b > 0.23, "warm beard visible from front and side")
	_check(pepper.get_pixel(25, 42).s < 0.12, "Pepper keeps silver whiskers")
	for id: String in Runner.SHAPE:
		var profile := _face(id, "side")
		var quarter := _face(id, "quarter")
		_check(profile.get_data() != quarter.get_data(), id + " profile and three-quarter differ")
		_check(quarter.get_data() != _face(id).get_data(), id + " diagonal and head-on differ")
	_check(_face("chunky").get_pixel(32, 44).v < 0.45, "shepherd mask")
	_check(_face("engineer").get_pixel(18, 39).s > 0.5, "Rottweiler tan cheeks")
	for id in ["one_armed", "dachshund", "brawler"]:
		var tip := _face(id, "side").get_pixel(57, 32)
		_check(tip.a > 0.9 and (tip.v < 0.35) == (id != "brawler"), id + " nose length")


func _idle(id: String, fps: int) -> void:
	var rig := Runner.new()
	var head := Sprite2D.new()
	rig.setup(id, head)
	root.add_child(rig)
	root.add_child(head)
	var step := 1.0 / fps
	for i in range(fps / 4):
		rig.advance(step, Vector2.DOWN * 180, 1.0, 0.0)
	var stop := rig.cycle
	var raised := false
	var waves := 0
	for i in ceili(Motion.TIMING.xiaoxue.x * 2.0 * fps):
		rig.advance(step, Vector2.ZERO, 0.0, 0.0)
		_check(rig.landed_paw == -1 and rig.cycle == stop, "no idle footprints")
		var up := rig._lift[3] > 0.68
		if up:
			_check(absf(rig._roll[3]) < 0.7 and (rig._support & 8) == 0, "raised paw stays upright")
		if up and not raised:
			waves += 1
			_check(rig.paws[3].y < 10 and absf(rig.paws[3].x) > 10, "paw clears the collar")
			_check(head.rotation > 0.10, "head tilt while the paw is raised")
		raised = up
	_check(waves == int(id == "xiaoxue"), "%s idle gesture @ %d" % [id, fps])
	if id == "xiaoxue":
		rig._clock = Motion.TIMING.xiaoxue.x * 0.5
		for i in range(roundi(0.44 * fps)):
			rig.advance(step, Vector2.ZERO, 0.0, 0.0)
		_check(rig._lift[3] > 0.68, "raises before takeoff")
		for i in range(ceili(0.12 * fps)):
			rig.advance(step, Vector2.RIGHT * 200, 1.0, 0.0)
		_check(is_zero_approx(rig._asking) and rig.cycle != stop, "gesture yields to running")
	rig.free()
	head.free()


func _run() -> void:
	_marks()
	for fps in [30, 60, 120]:
		for id in ["xiaoxue", "schnauzer"]:
			_idle(id, fps)
	print("Canine features and idle gestures: %d failures" % failures)
	quit(int(failures > 0))

# godot --headless --fixed-fps 60 --script res://tests/demo_stride.gd
extends SceneTree

var db := ItemDatabase.new()
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	root.add_child(db)
	var demo = load("res://scripts/ui/weapon_demo.gd").new()
	root.add_child(demo)
	demo.size = Vector2(348, 140)
	demo.preview("xiaoxue", db.get_weapon_by_id("snow_claw"))
	var rig = demo._runner
	_check(rig._parts.has("side") and not rig._parts.has("back"), "no extra synchronous views")
	for fps in [30, 60, 120]:
		_check_step(demo, fps, "knife", 19)
		_check_step(demo, fps, "riot_shield", 10)
		_check_step(demo, fps, "snow_claw", 22)
		_check_shot(demo, fps)
	_check(demo._runner == rig, "one rig across weapon switches")
	_check_switch(demo)
	print("Weapon demo stride checks failed: ", failures)
	quit(int(failures != 0))


func _check_step(demo, fps: int, id: String, reach: int) -> void:
	demo.preview("xiaoxue", db.get_weapon_by_id(id))
	var rig = demo._runner
	var start: Vector2 = rig.position
	var rest: PackedVector2Array = rig.paws.duplicate()
	var frames := 0
	var strikes := 0
	var striking := false
	for i in roundi(fps * 1.4):
		demo._process(1.0 / fps)
		var t: float = demo._elapsed
		if t > 0.45 and t < 0.9:
			_check(is_equal_approx(rig.position.x, start.x + reach), id + " stays in reach")
		if rig._strike_left > 0 and not striking:
			_check(t >= 0.54 and t <= 0.54 + 1.0 / fps, "strike at contact")
			strikes += 1
		striking = rig._strike_left > 0
		if (t > 0.05 and t < 0.42) or (t > 0.95 and t < 1.31):
			var support := 0
			var shadows := 0
			for leg in 4:
				var p: Vector2 = rig.transform * rig.paws[leg]
				var planted: Vector2 = start + rest[leg] * rig.scale
				var bearing: bool = (rig._support & (1 << leg)) != 0
				_check(bearing == (rig._lift[leg] <= 0.001), id + " grounded preview shadow")
				var offset := minf(p.distance_to(planted), p.distance_to(planted + Vector2(reach, 0)))
				if bearing:
					_check(offset < 0.01, id + " shadow stays on the floor")
					shadows += 1
				if offset < 0.01:
					support += 1
			_check(shadows >= 2, id + " at least one diagonal pair planted")
			_check(support >= 2 and not rig._head.flip_h, id + " steps without skating or turning")
			frames += 1
	_check(frames > fps / 2 and rig.position.is_equal_approx(start), id + " recovers")
	_check(strikes == int(id == "snow_claw"), id + " exact paw count")


func _check_shot(demo, fps: int) -> void:
	demo.preview("xiaoxue", db.get_weapon_by_id("shotgun"))
	var rig = demo._runner
	var home: Vector2 = rig.position
	var foot: Vector2 = rig.transform * rig.paws[0]
	var minimum := home.x
	for i in roundi(fps * 0.42):
		demo._process(1.0 / fps)
		minimum = minf(minimum, rig.position.x)
		_check(foot.distance_to(rig.transform * rig.paws[0]) < 0.01, "recoil keeps feet planted")
		if demo._elapsed < 0.12:
			_check(rig.position == home, "no recoil before release")
	_check(minimum < home.x - 4.0 and rig.position == home, "braces then returns")


func _check_switch(demo) -> void:
	var claw := db.get_weapon_by_id("snow_claw")
	demo.preview("xiaoxue", claw)
	demo._process(1.45 + 0.55)
	_check(demo._runner._strike_left > 0, "contact after frame skip")
	demo.preview("xiaoxue", claw)
	_check(is_equal_approx(demo._elapsed, 0.55), "reselect preserves phase")
	demo.preview("xiaoxue", db.get_weapon_by_id("pistol"))
	_check(demo._elapsed == 0 and demo._runner._strike_left == 0, "no stale attack")
	demo.preview("xiaoxue", claw)
	demo._process(3.7)
	_check(demo._runner._strike_left == 0, "skipped contact not replayed")
	for weapon in db.get_all_weapons():
		demo.preview("xiaoxue", weapon)
		demo._process(0.13)
		_check(demo.get_child_count() == 1 and demo._runner._view == "side", weapon.id + " one side view")
		_check(Rect2(Vector2.ZERO, demo.size).has_point(demo._runner.position), weapon.id + " in frame")

# godot --headless --fixed-fps 60 --script res://tests/impact_batch.gd
extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func _run() -> void:
	var feedback = load("res://scripts/ui/hit_feedback.gd").new()
	root.add_child(feedback)
	feedback.hit(Vector2(230, 20), 7, false, false)
	feedback.hit(Vector2(210, 30), 12, false, false, true, Vector2.UP)
	feedback.hit(Vector2(210, 30), 3, false, true)
	await process_frame
	var normal = feedback._impacts[0]
	var critical = feedback._impacts[1]
	var player = feedback._impacts[2]
	var batch: MultiMesh = feedback._flashes
	_check(batch.instance_count == feedback.LIMIT and batch.visible_instance_count == 2, "only enemy sparks")
	_check(normal.text == "7" and critical.text == "12!" and player.text == "-3", "number signs")
	_check(normal.size == 16 and player.color == feedback.PALETTE[feedback.Kind.PLAYER], "player and normal style")
	var width: float = normal.width
	feedback.hit(Vector2(231, 20), 123, true, false)
	await process_frame
	_check(normal.text == "130" and normal.size == 19 and normal.width > width, "merged kill remeasured")
	_check(normal.color == feedback.PALETTE[feedback.Kind.KILL], "kill tint")
	_check(batch.visible_instance_count == 2 and feedback._impacts.size() == 3, "merged hit stays in one slot")
	if DisplayServer.get_name() != "headless":
		_check(batch.get_instance_transform_2d(1).x.is_equal_approx(Vector2.UP), "attack direction")
		_check(batch.get_instance_custom_data(0).b > 0.5, "merged hit gets kill sparks")
		_check(batch.get_instance_custom_data(1).g > 0.5, "critical flash")
	feedback._process(0.25)
	await process_frame
	_check(batch.visible_instance_count == 0 and feedback._impacts.size() == 3, "numbers outlive sparks")
	feedback._process(1.0)
	for i in feedback.LIMIT:
		feedback.hit(Vector2(20 * i, 0), i + 1, true, false, true)
	await process_frame
	_check(batch.visible_instance_count == feedback.LIMIT, "full batch")
	for group in feedback._numbers.values():
		_check(group.is_empty(), "temporary digit lists cleared")
	feedback._process(1.0)
	await process_frame
	_check(batch.visible_instance_count == 0 and not feedback.is_processing(), "empty batch after last hit")
	print("Impact batch checks failed: ", failures)
	quit(int(failures > 0))

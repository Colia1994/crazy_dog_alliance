# godot --headless --fixed-fps 60 --script res://tests/dog_gear.gd
extends SceneTree

const Runner = preload("res://scripts/ui/dog_runner.gd")
const Gear = preload("res://scripts/ui/dog_gear.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var db := ItemDatabase.new()
	root.add_child(db)
	var rig := Runner.new()
	var head := Sprite2D.new()
	rig.setup("schnauzer", head)
	root.add_child(rig)
	root.add_child(head)
	rig.advance(0.0, Vector2.ZERO, 0.0, 0.0)
	_check(not rig._gear and not rig._hat and Gear._cache.is_empty(), "no eager graphics")
	var items := db.get_all_items()
	_check(items.size() == 32 and Gear.SLOTS.size() == items.size(), "one slot per item")
	var seen := {}
	for item in items:
		rig.wear([item])
		_check(Gear.SLOTS.has(item.id) and rig._gear != null, "wear " + item.id)
		if not rig._gear:
			continue
		var slot: int = Gear.SLOTS[item.id]
		var texture: Texture2D = rig._gear.textures[slot]
		var image := texture.get_image()
		var bounds := image.get_used_rect()
		_check(bounds.size.x >= 50 and bounds.size.y >= 31 and image.has_mipmaps(), item.id + " wearable size")
		var signature := hash(image.get_data())
		_check(not seen.has(signature), item.id + " distinct shape or trim")
		seen[signature] = true
		_check(is_instance_valid(rig._hat) == (slot == Gear.HEAD), item.id + " no stale hat")
		await process_frame
	rig.wear(["scope", "missile", "leather_vest", "dog_bone", "bloody_hand", "running_shoes", "crown"])
	_check(rig._gear.worn.size() == 6 and rig._gear.worn[Gear.HEAD] == "crown", "latest per limb")
	var hat := rig._hat
	var crown := hat.texture
	_check(hat.get_parent() == head and not hat.show_behind_parent, "hat above head")
	for direction: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		for i in 12:
			rig.advance(1.0/60, direction * 200, 1.0, 0.5)
		_check(hat.global_position.distance_to(head.global_position) < 24 and hat.flip_h == head.flip_h,
				"hat moves with head")
		_check(rig._gear.textures.size() == 6, "gear survives turns")
		await process_frame
	rig.wear(["crown", "hawk_lens", "hawk_lens"])
	_check(rig._hat == hat and hat.texture != crown and head.get_child_count() == 1, "reused hat socket")
	rig.wear(["crown"])
	_check(rig._hat.texture == crown, "texture reuse")
	rig.wear([])
	_check(not rig._gear and not rig._hat and head.get_child_count() == 0, "clear equipment")
	print("Dog gear checks failed: ", failures)
	quit(int(failures > 0))

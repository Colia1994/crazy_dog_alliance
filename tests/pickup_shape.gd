# godot --headless --path . --script res://tests/pickup_shape.gd
extends SceneTree

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed += 1
		push_error(why)


func _run() -> void:
	var factory = load("res://scripts/core/enemy_base.gd")
	var script = load("res://scripts/core/drop_item.gd")
	var shared: CircleShape2D
	for kind in script.DropType.values():
		var item = factory.create_drop()
		item.initial_type = kind
		item.auto_setup_on_ready = true
		var sprite: Sprite2D = item.get_node("Sprite2D")
		_check(sprite.texture is PlaceholderTexture2D and sprite.texture.get_size() == Vector2(8, 8), "pre-ready texture")
		root.add_child(item)
		var ids = item.get_shape_owners()
		_check(ids.size() == 1 and item.shape_owner_get_shape_count(ids[0]) == 1, "one pickup area")
		var circle = item.shape_owner_get_shape(ids[0], 0)
		if shared == null:
			shared = circle
		_check(circle == shared and circle.radius == 5.0, "same shared circle")
		_check(item.shape_owner_get_transform(ids[0]) == Transform2D.IDENTITY, "pickup at origin")
		_check(not item.is_shape_owner_disabled(ids[0]) and item.monitoring and not item.monitorable, "collision enabled")
		_check(item.collision_mask == 1 and item.collision_layer == 0, "player only")
		_check(sprite.texture.get_width() * sprite.scale.x == [18,18,24,32,40][kind], "icon size")
		root.remove_child(item)
		item.request_ready()
		root.add_child(item)
		_check(item.get_shape_owners().size() == 1 and item.shape_owner_get_shape_count(ids[0]) == 1, "no duplicate on reentry")
		item.free()

	var blank = script.new()
	root.add_child(blank)
	_check(blank.get_shape_owners().is_empty(), "no implicit shape without resource")
	blank.free()

	var custom = factory.create_drop()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	custom.add_child(collision)
	root.add_child(custom)
	var owners = custom.get_shape_owners()
	_check(owners.size() == 1 and custom.shape_owner_get_shape(owners[0], 0) == collision.shape, "keep explicit owner")
	custom.free()
	print("Pickup shape failures: ", failed)
	quit(int(failed != 0))

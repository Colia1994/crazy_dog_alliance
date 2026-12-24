extends SceneTree

const Art := preload("res://scripts/utils/item_art.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error(context)


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	var db := ItemDatabase.new()
	root.add_child(db)
	var items := db.get_all_items()
	_check(items.size() == 56 and items.size() == Art.IDS.size(), "item count")
	var images := []
	for item in items:
		_check(Art.IDS.has(item.id), "missing icon " + item.id)
		if not Art.IDS.has(item.id):
			continue
		var texture: ImageTexture = sprites.get_sprite("item_" + item.id)
		_check(texture != null, "render " + item.id)
		if not texture:
			continue
		var image := texture.get_image()
		_check(image.get_size() == Vector2i(96,96) and image.has_mipmaps(), "resolution " + item.id)
		var bounds := image.get_used_rect()
		_check(Rect2i(4,4,88,88).encloses(bounds) and bounds.get_area() >= 3000, item.id + str(bounds))
		_check(not image.get_data() in images, "duplicate icon " + item.id)
		images.append(image.get_data())
	print("Item art checks failed: ", failures)
	quit(1 if failures else 0)

extends SceneTree

const Art = preload("res://scripts/utils/weapon_art.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var db := ItemDatabase.new()
	root.add_child(db)
	var ids := {}
	var images := {}
	for weapon in db.get_all_weapons():
		var id := weapon.id
		var texture := Art.create(id)
		_check(id in Art.IDS and texture != null, id + " art")
		if texture == null:
			continue
		var image := texture.get_image()
		var bounds := image.get_used_rect()
		_check(image.get_size() == Vector2i(96,96) and image.has_mipmaps(), id + " texture")
		_check(bounds.has_area() and Rect2i(4,4,88,88).encloses(bounds), id + " bounds " + str(bounds))
		ids[id] = true
		images[hash(image.get_data())] = true
	_check(ids.size() == 23 and Art.IDS.size() == ids.size() and images.size() == ids.size(), "unique art per weapon")
	print("Weapon art checks failed: ", failures)
	quit(int(failures > 0))

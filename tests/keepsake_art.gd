extends SceneTree

const Art := preload("res://scripts/utils/keepsake_art.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	var characters := CharacterSystem.new()
	root.add_child(characters)
	var dogs := characters.get_all_characters()
	_check(dogs.size() == 16 and dogs.size() == Art.IDS.size(), "one keepsake per dog")
	var masks := {}
	seed(218)
	var next := randi()
	seed(218)
	for dog in dogs:
		var id := dog.id
		var texture: ImageTexture = sprites.get_sprite("keepsake_" + id)
		_check(Art.IDS.has(id) and texture != null, id + " missing keepsake")
		if not texture:
			continue
		var image := texture.get_image()
		_check(image.get_size() == Vector2i(96,96) and image.has_mipmaps(), id + " resolution")
		_check(Rect2i(4,4,88,88).encloses(image.get_used_rect()), id + " transparent margin")
		_check(Art.create(id).get_image().get_data() == image.get_data(), id + " deterministic")
		image.resize(40,40, Image.INTERPOLATE_LANCZOS)
		var mask := BitMap.new()
		mask.create_from_image_alpha(image)
		_check(mask.get_true_bit_count() >= 300, id + " too thin at menu size")
		for other in masks:
			var changed := 0
			for y in 40:
				for x in 40:
					if mask.get_bit(x,y) != masks[other].get_bit(x,y):
						changed += 1
			_check(changed >= 60, id + " too close to silhouette of " + other)
		masks[id] = mask
	_check(randi() == next, "rendering leaves combat random sequence intact")
	print("Keepsake art checks failed: ", failures)
	quit(int(failures > 0))

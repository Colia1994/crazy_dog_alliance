# godot --headless --fixed-fps 60 --script res://tests/dog_styles.gd
extends SceneTree

const Portraits := preload("res://scripts/utils/dog_portraits.gd")

var _failures := 0
var _masks := {}


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _check_silhouette(id: String, image: Image) -> void:
	# 对比近似战斗尺寸的轮廓，避免只有大图能看见的微小差异。
	var small := image.duplicate() as Image
	small.resize(32,32,Image.INTERPOLATE_LANCZOS)
	var mask := BitMap.new()
	mask.create_from_image_alpha(small)
	_expect(mask.get_true_bit_count() > 0, id + " has an empty portrait")
	for other in _masks:
		var changed := 0
		for y in 32:
			for x in 32:
				if mask.get_bit(x, y) != _masks[other].get_bit(x, y):
					changed += 1
		# A palette swap or a few stray pixels should not pass as a distinct silhouette.
		_expect(changed >= 16, "%s and %s have nearly identical silhouettes" % [id, other])
	_masks[id] = mask


func _run() -> void:
	var sprites := root.get_node("SpriteGenerator")
	var manager := root.get_node("GameManager")
	manager.go_to_character_select()
	await scene_changed
	var roster = current_scene
	var dogs: Array[CharacterData] = roster._character_system.get_all_characters()
	_expect(dogs.size() == 12 and Portraits.COATS.size() == dogs.size(), "roster size")
	_expect(sprites.get_sprite("player") == sprites.get_sprite("dog_well_rounded"), "default dog")

	seed(1721)
	var expected := randi()
	seed(1721)
	for dog in dogs:
		var texture: ImageTexture = sprites.get_sprite("dog_" + dog.id)
		_expect(texture != null and texture.get_size() == Vector2(256, 256), "missing or wrong size " + dog.id)
		if texture == null or texture.get_size() != Vector2(256, 256):
			continue
		var image := texture.get_image()
		_check_silhouette(dog.id, image)
		_expect(image.has_mipmaps() and image.get_pixel(0,0).a == 0, dog.id + " filtered transparent artwork")
		var closed := (sprites.get_sprite("blink_" + dog.id) as ImageTexture).get_image()
		_expect(closed.get_size() == image.get_size() and closed.get_data() != image.get_data(), dog.id + " expression")
		var alpha := BitMap.new()
		alpha.create_from_image_alpha(image)
		var blink_alpha := BitMap.new()
		blink_alpha.create_from_image_alpha(closed)
		_expect(alpha.get_true_bit_count() == blink_alpha.get_true_bit_count(), dog.id + " steady blink silhouette")
		var regenerated := Portraits.create(dog.id).get_image()
		_expect(regenerated.get_data() == image.get_data(), "non-repeatable pixels " + dog.id)
	_expect(randi() == expected, "dog sprites consumed gameplay RNG")

	var scene: PackedScene = load("res://scenes/characters/player.tscn")
	for dog in dogs:
		roster._buttons_by_id[dog.id].pressed.emit()
		var texture: ImageTexture = sprites.get_sprite("dog_" + dog.id)
		_expect(roster._portrait.texture == texture, "wrong roster portrait " + dog.id)
		manager.current_character = dog
		var player := scene.instantiate()
		root.add_child(player)
		var runner = player._runner
		_expect(runner._id == dog.id and player.get_node("Sprite2D").texture == runner._parts.side,
				"combat uses the selected dog's separate head " + dog.id)
		_expect(runner._parts.side != texture and runner._parts.ear != null, "independent ears and legs " + dog.id)
		player.free()
	print("Dog styles: %d dogs, %d failure(s)" % [dogs.size(), _failures])
	quit(int(_failures > 0))

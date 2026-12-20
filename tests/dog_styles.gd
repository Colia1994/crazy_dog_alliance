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
	var mask := BitMap.new()
	mask.create_from_image_alpha(image)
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
	_expect(dogs.size() == 11 and Portraits.COATS.size() == dogs.size(), "roster size")
	_expect(sprites.get_sprite("player") == sprites.get_sprite("dog_well_rounded"), "default dog")

	seed(1721)
	var expected := randi()
	seed(1721)
	for dog in dogs:
		var texture: ImageTexture = sprites.get_sprite("dog_" + dog.id)
		_expect(texture != null and texture.get_size() == Vector2(32, 32), "missing or wrong size " + dog.id)
		if texture == null or texture.get_size() != Vector2(32, 32):
			continue
		var image := texture.get_image()
		_check_silhouette(dog.id, image)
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
		_expect(player.get_node("Sprite2D").texture == texture, "wrong player sprite " + dog.id)
		player.free()
	print("Dog styles: %d dogs, %d failure(s)" % [dogs.size(), _failures])
	quit(int(_failures > 0))

extends Node

const EnemyArt := preload("res://scripts/utils/enemy_art.gd")
const ShotArt := preload("res://scripts/utils/shot_art.gd")
const ItemArt := preload("res://scripts/utils/item_art.gd")
const KeepsakeArt := preload("res://scripts/utils/keepsake_art.gd")
const WeaponArt := preload("res://scripts/utils/weapon_art.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
const DogPortraits := preload("res://scripts/utils/dog_portraits.gd")

var sprites: Dictionary = {}
# Adjacent sprites share one texture binding without reordering overlapping drops or enemies.
var _battle: Dictionary[String, AtlasTexture] = {}
var battle: Dictionary[String, AtlasTexture]:
	get:
		prepare_battle()
		return _battle
const MOBS := ["basic", "fast", "tank", "ranged"]


func prepare_battle() -> void:
	if _battle.is_empty():
		_build_battle_sheet(_coin(), _xp())


func get_sprite(sprite_name: String) -> ImageTexture:
	if sprites.has(sprite_name):
		return sprites[sprite_name]
	var texture := _create_sprite(sprite_name)
	if texture:
		sprites[sprite_name] = texture
	return texture


func _create_sprite(key: String) -> ImageTexture:
	match key:
		"player": return get_sprite("dog_well_rounded")
		"drop_material": return get_sprite("ui_material")
		"ui_material": return _texture(_coin())
		"ui_enemy": return _texture(_enemy_counter())
		"drop_xp": return _texture(_xp())
	if key in ShotArt.IDS:
		return ShotArt.create(key)
	var prefix := key.get_slice("_", 0)
	var id := key.substr(prefix.length() + 1)
	match prefix:
		"dog" when id in DogPortraits.COATS: return DogPortraits.create(id)
		"blink" when id in DogPortraits.COATS: return DogPortraits.create(id, true)
		"sniff" when id in Motion.SNIFFERS: return DogPortraits.create(id, false, true)
		"item" when id in ItemArt.IDS or id in ItemArt.TOYS: return ItemArt.create(id)
		"keepsake" when id in KeepsakeArt.IDS: return KeepsakeArt.create(id)
		"enemy" when id in EnemyArt.IDS: return EnemyArt.create(id)
		"icon" when id in WeaponArt.IDS:
			var icon := WeaponArt.create(id)
			icon.set_size_override(Vector2i(20, 20))
			return icon
	return null


func dog_frame(id: String, time: float, moving := false) -> ImageTexture:
	if Motion.blink(id, time):
		return get_sprite("blink_" + id)
	if Motion.sniffing(time, moving, id):
		return get_sprite("sniff_" + id)
	return get_sprite("dog_" + id)


func _coin() -> Image:
	return _counter_icon(
		'<circle cx="48" cy="48" r="42" fill="#ec8726" stroke="#41243a" stroke-width="5"/>' +
		'<circle cx="48" cy="45" r="35" fill="#ffbd3f" stroke="#ffe886" stroke-width="6"/>' +
		'<path d="M31 59Q32 52 41 46Q48 40 55 46Q73 62 59 64H37Q30 64 31 59" fill="#a05821"/>' +
		'<g fill="#a05821"><circle cx="30" cy="42" r="5"/><circle cx="41" cy="31" r="6"/>' +
		'<circle cx="55" cy="31" r="6"/><circle cx="66" cy="42" r="5"/></g>')


func _enemy_counter() -> Image:
	return _counter_icon(
		'<path d="M14 34L9 15L32 24Q48 17 64 24L87 15L82 34C109 92 -13 92 14 34Z" fill="#77d474" stroke="#292341" stroke-width="6"/>' +
		'<path d="M28 33Q42 24 63 31" fill="none" stroke="#c4fa90" stroke-width="5" stroke-linecap="round"/>' +
		'<path d="M21 38L42 46Q24 66 21 38M75 38L54 46Q72 66 75 38" fill="#292341"/>' +
		'<path d="M38 58H58L52 69L47 62L43 67Z" fill="#fff6e0"/>')


func _xp() -> Image:
	return _counter_icon(
		'<path d="M40 10Q48 1 56 10L85 41Q90 48 85 55L56 86Q48 95 40 86L11 55Q6 48 11 41Z" fill="#53cfff" stroke="#241e47" stroke-width="7"/>' +
		'<path d="M13 48L48 25L83 48L48 10Z" fill="#c7ffff"/>' +
		'<path d="M13 48L48 84L83 48L48 61Z" fill="#4075eb"/>' +
		'<path d="M48 25L53 42L69 48L53 54L48 71L43 54L27 48L43 42Z" fill="#fff"/>')


func _build_battle_sheet(coin: Image, xp: Image) -> void:
	# 16px transparent gutters on each side keep adjacent sprites out of the mip levels
	# used by the 18px pickups and 30px enemies. Build on the CPU before texture upload.
	var sheet := Image.create(704, 576, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.TRANSPARENT)
	for i in MOBS.size():
		var id: String = MOBS[i]
		_pack(sheet, "enemy_" + id, EnemyArt.render(id), Vector2i(16 + (i % 2) * 288, 16 + (i / 2) * 288))
	_pack(sheet, "drop_material", coin, Vector2i(592,16))
	_pack(sheet, "drop_xp", xp, Vector2i(592,144))
	_pack(sheet, "disc", _counter_icon('<circle cx="48" cy="48" r="44" fill="white"/>'), Vector2i(592,272))
	_pack(sheet, "paw", _counter_icon('<g fill="white"><circle cx="48" cy="64" r="23"/><circle cx="18" cy="41" r="11.5"/><circle cx="48" cy="23" r="11.5"/><circle cx="78" cy="41" r="11.5"/></g>'), Vector2i(592,400))
	var bar := Image.create(48,48,false,Image.FORMAT_RGBA8)
	bar.fill(Color(1,1,1,0))
	bar.fill_rect(Rect2i(2,2,44,44), Color.WHITE)
	_pack(sheet, "bar", bar, Vector2i(616,512))
	var texture := _texture(sheet)
	for entry in _battle.values():
		entry.atlas = texture


func _pack(sheet: Image, key: String, image: Image, at: Vector2i) -> void:
	var size := image.get_size()
	sheet.blit_rect(image, Rect2i(Vector2i.ZERO, size), at)
	var region := AtlasTexture.new()
	region.region = Rect2(at, size)
	_battle[key] = region


func _counter_icon(body: String) -> Image:
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96">%s</svg>' % body
	if img.load_svg_from_string(svg) != OK:
		push_error("Unable to draw HUD icon")
		return null
	img.fix_alpha_edges()
	return img


func _texture(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

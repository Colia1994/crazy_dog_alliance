extends Node

const EnemyArt := preload("res://scripts/utils/enemy_art.gd")
const ShotArt := preload("res://scripts/utils/shot_art.gd")
const ItemArt := preload("res://scripts/utils/item_art.gd")
const KeepsakeArt := preload("res://scripts/utils/keepsake_art.gd")
const WeaponArt := preload("res://scripts/utils/weapon_art.gd")
const Motion := preload("res://scripts/utils/dog_motion.gd")
const DogPortraits := preload("res://scripts/utils/dog_portraits.gd")

var sprites: Dictionary = {}


func _ready() -> void:
	_generate_all_sprites()


func get_sprite(sprite_name: String) -> ImageTexture:
	return sprites.get(sprite_name, null)


func dog_frame(id: String, time: float, moving := false) -> ImageTexture:
	if Motion.blink(id, time):
		return sprites["blink_" + id]
	if id == "schnauzer" and Motion.sniffing(time, moving):
		return sprites["sniff_schnauzer"]
	return sprites["dog_" + id]


func _generate_all_sprites() -> void:
	for id in DogPortraits.COATS:
		sprites["dog_" + id] = DogPortraits.create(id)
		sprites["blink_" + id] = DogPortraits.create(id, true)
	sprites["sniff_schnauzer"] = DogPortraits.create("schnauzer", false, true)
	sprites["player"] = sprites["dog_well_rounded"]
	# 菜单和计分栏使用大图，保持场内掉落物和小怪的原尺寸。
	sprites["ui_material"] = _counter_icon(
		'<circle cx="48" cy="48" r="42" fill="#ec8726" stroke="#41243a" stroke-width="5"/>' +
		'<circle cx="48" cy="45" r="35" fill="#ffbd3f" stroke="#ffe886" stroke-width="6"/>' +
		'<path d="M31 59Q32 52 41 46Q48 40 55 46Q73 62 59 64H37Q30 64 31 59" fill="#a05821"/>' +
		'<g fill="#a05821"><circle cx="30" cy="42" r="5"/><circle cx="41" cy="31" r="6"/>' +
		'<circle cx="55" cy="31" r="6"/><circle cx="66" cy="42" r="5"/></g>')
	sprites["ui_enemy"] = _counter_icon(
		'<path d="M14 34L9 15L32 24Q48 17 64 24L87 15L82 34C109 92 -13 92 14 34Z" fill="#77d474" stroke="#292341" stroke-width="6"/>' +
		'<path d="M28 33Q42 24 63 31" fill="none" stroke="#c4fa90" stroke-width="5" stroke-linecap="round"/>' +
		'<path d="M21 38L42 46Q24 66 21 38M75 38L54 46Q72 66 75 38" fill="#292341"/>' +
		'<path d="M38 58H58L52 69L47 62L43 67Z" fill="#fff6e0"/>')
	for id in ItemArt.IDS:
		sprites["item_" + id] = ItemArt.create(id)
	for id in KeepsakeArt.IDS:
		sprites["keepsake_" + id] = KeepsakeArt.create(id)
	for id in WeaponArt.IDS:
		# 保持战斗中环绕图标及挥击动画的逻辑尺寸，菜单按控件尺寸采样原图。
		var icon := WeaponArt.create(id)
		icon.set_size_override(Vector2i(20,20))
		sprites["icon_" + id] = icon

	for id in EnemyArt.IDS:
		sprites["enemy_" + id] = EnemyArt.create(id)
	for key in ShotArt.IDS:
		sprites[key] = ShotArt.create(key)
	sprites["drop_material"] = sprites["ui_material"]
	sprites["drop_xp"] = _counter_icon(
		'<path d="M40 10Q48 1 56 10L85 41Q90 48 85 55L56 86Q48 95 40 86L11 55Q6 48 11 41Z" fill="#53cfff" stroke="#241e47" stroke-width="7"/>' +
		'<path d="M13 48L48 25L83 48L48 10Z" fill="#c7ffff"/>' +
		'<path d="M13 48L48 84L83 48L48 61Z" fill="#4075eb"/>' +
		'<path d="M48 25L53 42L69 48L53 54L48 71L43 54L27 48L43 42Z" fill="#fff"/>')


func _counter_icon(body: String) -> ImageTexture:
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96">%s</svg>' % body
	if img.load_svg_from_string(svg) != OK:
		push_error("Unable to draw HUD icon")
		return null
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

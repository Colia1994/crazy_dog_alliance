extends RefCounted

const IDS: Array[String] = ["bullet_normal", "bullet_laser", "bullet_rocket", "bullet_fire",
	"bullet_ball", "bullet_arrow", "bullet_rivet", "bullet_pellet", "bullet_slug",
	"bullet_tracer", "bullet_disc", "bullet_snow", "bullet_dart", "bullet_kite", "bullet_star",
	"bullet_gear", "melee_slash"]
const WEAPON_SHOTS := {
	"whistle_dart":"bullet_dart", "ember_kite":"bullet_kite", "star_bow":"bullet_star", "gear_hound":"bullet_gear",
	"fetch_disc":"bullet_disc", "snowball":"bullet_snow",
	"pistol":"bullet_normal", "revolver":"bullet_slug", "smg":"bullet_tracer",
	"laser_gun":"bullet_laser", "rocket_launcher":"bullet_rocket", "flamethrower":"bullet_fire",
	"crossbow":"bullet_arrow", "shotgun":"bullet_pellet", "rubber_ball":"bullet_ball", "rivet_gun":"bullet_rivet",
}


# 尾迹与弹头分开，弹头滚动时尾迹仍然沿着飞行方向。每个条目四周留透明间隔，
# 让相邻的子弹共用同一张贴图和一次批绘。
const TRAIL_RECT := Rect2(-38, -16, 40, 32)
const TRAIL_SCALE := 2
static var _trail_sheet: ImageTexture
static var _regions: Dictionary[String, Rect2] = {}


# 只画离膛后约 60ms，细束、扇形、钉火和弓弦分别提示射击方向。
static func draw_flash(canvas: CanvasItem, id: String, alpha: float) -> void:
	var color := Color("ffc35b", alpha)
	var reach := 15.0 * alpha
	match id:
		"laser_gun":
			color = Color("81f6ff", alpha)
			canvas.draw_line(Vector2(0, -6), Vector2(0, 6), color, 2.0 * alpha)
			reach *= 1.4
		"crossbow", "star_bow", "whistle_dart":
			color = Color("debcff" if id == "star_bow" else "a9ffd9", alpha)
			canvas.draw_arc(Vector2(-5, 0), 6 + 4 * (1 - alpha), -0.93, 0.93, 6, color, 2.0)
			return
		"rivet_gun", "gear_hound":
			color = Color("ffe07e", alpha)
			for side in [-1, 1]:
				canvas.draw_line(Vector2(2, 0), Vector2(9, 6 * side) * alpha, color, 2.0)
		"shotgun", "rocket_launcher", "revolver":
			for side in [-1, 1]:
				canvas.draw_line(Vector2.ZERO, Vector2(13, 4 * side) * alpha, color, 3.0)
			reach *= 1.3
		"pistol":
			color = Color("e2fb70", alpha)
			reach *= 0.7
	canvas.draw_line(Vector2.ZERO, Vector2(reach, 0), color, alpha * 5.0)
	canvas.draw_line(Vector2.ZERO, Vector2(reach * 0.7, 0), Color(Color.WHITE, alpha), 2.0)


static func draw_trail(canvas: CanvasItem, key: String, length: float) -> void:
	if _trail_sheet == null or not _regions.has(key) or length <= 0.0:
		return
	# 枪口和反弹处从零展开尾迹，不让新方向的尾迹凭空穿到身后。
	var rect := TRAIL_RECT
	var region := _regions[key]
	var crop := maxf(0.0, -rect.position.x - length)
	rect.position.x += crop
	rect.size.x -= crop
	region.position.x += crop * TRAIL_SCALE
	region.size.x -= crop * TRAIL_SCALE
	canvas.draw_texture_rect_region(_trail_sheet, rect, region)


static func _build_trails() -> void:
	var body := ""
	var y := 0
	for key in IDS:
		if key == "melee_slash":
			continue
		body += '<g transform="translate(%d %d)">%s</g>' % [
				-TRAIL_RECT.position.x, y - TRAIL_RECT.position.y, _trail_shape(key)]
		_regions[key] = Rect2(Vector2(0, y) * TRAIL_SCALE, TRAIL_RECT.size * TRAIL_SCALE)
		y += int(TRAIL_RECT.size.y)
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [TRAIL_RECT.size.x, y, body]
	if image.load_svg_from_string(svg, TRAIL_SCALE) != OK:
		push_error("Failed to build shot trails")
		return
	image.fix_alpha_edges()
	image.generate_mipmaps()
	_trail_sheet = ImageTexture.create_from_image(image)


static func _trail_shape(key: String) -> String:
	var color := Color("ffcf62")
	var tail := 23.0
	# 将原来即时绘制圆点和弧线时的约半像素柔化边缘也计入轮廓。
	var marks := ""
	match key:
		"bullet_ball":
			return ('<circle cx="-12" cy="0" r="3.95" fill="#51fdde" opacity=".74"/>' +
					'<circle cx="-19" cy="0" r="2.85" fill="#ffcd57" opacity=".6"/>' +
					'<circle cx="-25" cy="0" r="1.85" fill="#77eedc" opacity=".4"/>')
		"bullet_normal": color = Color("dfef57")
		"bullet_disc":
			color = Color("c5fc61")
			marks = '<path d="M-7.87 11.58A14 14 0 0 1 -8.58 -11.06" fill="none" stroke="#d7ff78" stroke-width="2.5" opacity=".86"/>'
		"bullet_snow":
			color = Color("b0eaff")
			for i in 3:
				marks += '<circle cx="%d" cy="%d" r="%.2f" fill="#eefaff" opacity=".81"/>' % [-14 - 5*i, 4 if i % 2 else -4, 2.65 - i*0.45]
		"bullet_laser":
			color = Color("67eaff")
			tail = 36
		"bullet_arrow":
			color = Color("aeff93")
			tail = 30
		"bullet_rivet": color = Color("a8baff")
		"bullet_fire", "bullet_rocket":
			color = Color("ffb843")
			tail = 28
			for side in [-1, 1]:
				marks += '<circle cx="-16" cy="%d" r="2.15" fill="#fff7a3" opacity=".75"/>' % (side * 4)
		"bullet_dart":
			color = Color("52f7df")
			tail = 29
			marks = '<path d="M-13 -5Q-19 0 -13 5M-20 -7Q-28 0 -20 7" fill="none" stroke="#c9fffc" stroke-width="1.7" opacity=".74"/>'
		"bullet_kite":
			color = Color("ff5446")
			tail = 33
			marks = '<path d="M-9 -2Q-20 -11 -36 -3Q-26 -5 -9 2Q-18 10 -27 6Q-20 14 -5 4Z" fill="#ff9847" opacity=".76"/>'
		"bullet_star":
			color = Color("b490ff")
			tail = 36
			marks = '<path d="M-22 -11L-21 -7L-17 -6L-21 -5L-22 -1L-23 -5L-27 -6L-23 -7ZM-30 2L-29 5L-26 6L-29 7L-30 10L-31 7L-34 6L-31 5Z" fill="#ffef90"/>'
		"bullet_gear":
			color = Color("ff9327")
			tail = 25
			marks = '<path d="M-15 -5L-30 -9M-15 5L-22 8M-22 0H-31" stroke="#ffe55b" stroke-width="2.5" stroke-linecap="round"/>'
		"bullet_pellet": tail = 14
		"bullet_slug": tail = 29
	return marks + _streak(key, tail, 3.8, color, 0.5) + _streak(key + "_core", tail * 0.89, 1.6, color.lightened(0.52), 1.0)


static func _streak(id: String, length: float, width: float, color: Color, opacity: float) -> String:
	var tint := color.to_html(false)
	return ('<defs><linearGradient id="%s"><stop stop-color="#%s" stop-opacity="0"/>' +
			'<stop offset="1" stop-color="#%s" stop-opacity="%.1f"/></linearGradient></defs>' +
			'<path d="M-%.2f 0L0 -%.1fV%.1fZ" fill="url(#%s)"/>') % [id, tint, tint, opacity, length, width, width, id]


# 画布尺寸保持原逻辑大小。小弹丸放大 8 倍光栅化，近战弧使用相同倍率承受射程加成。
static func create(key: String) -> ImageTexture:
	if _trail_sheet == null:
		_build_trails()
	var size := Vector2i(10, 10)
	match key:
		"bullet_laser", "bullet_arrow": size = Vector2i(16, 8)
		"bullet_rocket", "bullet_rivet": size = Vector2i(14, 10)
		"bullet_fire", "bullet_disc", "bullet_snow", "bullet_gear": size = Vector2i(12, 12)
		"bullet_dart": size = Vector2i(14, 8)
		"bullet_kite": size = Vector2i(14, 12)
		"bullet_star": size = Vector2i(18, 10)
		"melee_slash": size = Vector2i(32, 32)
	var body := _shape(key)
	if body.is_empty():
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><g stroke-linejoin="round" stroke-linecap="round">%s</g></svg>' % [size.x * 8, size.y * 8, body]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.set_size_override(size)
	return texture


static func _gradient(top: String, bottom: String) -> String:
	return '<defs><linearGradient id="light" x1="0" x2="0" y1="0" y2="1"><stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>' % [top,bottom]


static func _shape(key: String) -> String:
	match key:
		"bullet_normal":
			return _gradient("feff85", "a8d82c") + '''<circle cx="40" cy="40" r="32" fill="url(#light)" stroke="#322541" stroke-width="6"/>
					<path d="M13 32Q45 38 49 12M31 68Q35 42 67 48" fill="none" stroke="#ffffef" stroke-width="6"/>'''
		"bullet_pellet":
			return _gradient("fff997", "ff9631") + '''<circle cx="40" cy="40" r="35" fill="#ffc438" opacity=".2"/>
					<circle cx="40" cy="40" r="20" fill="url(#light)" stroke="#573152" stroke-width="6"/>
					<path d="M28 38Q30 28 42 29" fill="none" stroke="#fffefa" stroke-width="8"/>'''
		"bullet_laser":
			return _gradient("86ffff","5497ff") + '''<path d="M2 32Q62 12 107 14C132 16 132 48 107 50Q62 52 1 32" fill="#39d8ff" opacity=".35"/>
					<path d="M15 32L109 21C125 21 125 43 109 43Z" fill="url(#light)" stroke="#36daff" stroke-width="4"/>
					<path d="M45 32H111" stroke="#ffffff" stroke-width="8"/>'''
		"bullet_rocket":
			return _gradient("ffffff","88bbff") + '''<path d="M43 21Q22 21 5 40Q22 59 43 59" fill="#ffaf39"/>
					<path d="M45 31L9 40L45 49" fill="#fff8a6"/>
					<path d="M67 23L40 8L33 13L42 40L33 67L40 72L67 57" fill="#ff9d28" stroke="#392748" stroke-width="5"/>
					<path d="M40 23Q78 13 107 40Q78 67 40 57Z" fill="url(#light)" stroke="#362646" stroke-width="6"/>
					<path d="M78 27Q96 32 102 40Q96 48 78 53Z" fill="#ff952a"/>
					<path d="M51 24V56" stroke="#493361" stroke-width="7"/>'''
		"bullet_fire":
			return _gradient("ffe04f","ff8726") + '''<path d="M7 51Q26 60 17 20Q32 21 44 33L39 11Q92 24 89 53C86 95 27 92 7 51Z" fill="url(#light)" stroke="#ffc65b" stroke-width="4"/>
					<path d="M20 47Q39 57 47 44L43 29Q86 42 76 61Q59 83 20 47" fill="#fffabc"/>
					<path d="M50 46Q72 46 65 58Q59 64 50 46" fill="#fff"/>'''
		"bullet_disc":
			return _gradient("ddff73","45b957") + '''<circle cx="48" cy="48" r="42" fill="url(#light)" stroke="#242440" stroke-width="7"/>
					<circle cx="48" cy="48" r="27" fill="#39775e" stroke="#ffffb6" stroke-width="4"/>
					<path d="M34 58L62 30L53 47L65 47L36 68L45 54Z" fill="#faffb7"/>
					<path d="M17 42Q20 21 44 16" stroke="#fff" stroke-width="6" fill="none"/>'''
		"bullet_snow":
			return _gradient("ffffff","8cdafa") + '''<circle cx="48" cy="49" r="41" fill="url(#light)" stroke="#322948" stroke-width="6"/>
					<path d="M35 77Q19 70 19 49Q40 69 74 55Q63 80 35 77" fill="#84bcef"/>
					<path d="M49 23V65M31 33L67 55M31 55L67 33" stroke="#548cc5" stroke-width="6"/>
					<path d="M76 14L80 24L91 28L80 32L76 43L72 32L61 28L72 24Z" fill="#ffafbb" stroke="#fff" stroke-width="2"/>'''
		"bullet_ball":
			return _gradient("79ffff","14a2ad") + '''<circle cx="40" cy="40" r="35" fill="url(#light)" stroke="#322340" stroke-width="6"/>
					<path d="M12 59Q22 24 58 12Q66 17 70 26Q39 31 25 69Q19 67 12 59" fill="#ffd157"/>
					<ellipse cx="28" cy="21" rx="9" ry="6" fill="#fff"/>'''
		"bullet_arrow":
			return _gradient("cfff96","4fd5a5") + '''<path d="M8 14L31 16L46 32L31 48L8 50L17 32Z" fill="#9deb54" stroke="#27314d" stroke-width="5"/>
					<path d="M19 32H99" stroke="#241d3c" stroke-width="13"/><path d="M19 32H99" stroke="#fffbd3" stroke-width="6"/>
					<path d="M73 9L123 32L73 55L85 32Z" fill="url(#light)" stroke="#252644" stroke-width="6"/>
					<path d="M83 18L108 31L93 31Z" fill="#fff"/>'''
		"bullet_rivet":
			return _gradient("f7faff","7397d6") + '''<path d="M28 26H79L106 40L79 54H28Z" fill="url(#light)" stroke="#312247" stroke-width="6"/>
					<rect x="16" y="15" width="24" height="50" rx="8" fill="#ffbb42" stroke="#34254c" stroke-width="6"/>
					<path d="M61 28L55 52M80 28L74 52" stroke="#544a77" stroke-width="6"/>'''
		"bullet_slug":
			return _gradient("fff197","f39037") + '''<path d="M10 18H44Q66 18 75 40Q66 62 44 62H10Z" fill="url(#light)" stroke="#39234b" stroke-width="6"/>
					<path d="M27 20V60" stroke="#59374b" stroke-width="8"/><path d="M38 30H56" stroke="#fff" stroke-width="6"/>'''
		"bullet_tracer":
			return _gradient("fffefa","ffa33f") + '''<path d="M5 40L56 26C82 26 82 54 56 54Z" fill="url(#light)" stroke="#ffc44a" stroke-width="5"/>
					<path d="M43 40H62" stroke="#fff" stroke-width="8"/>'''
		"bullet_dart":
			return _gradient("cefffb","1cb9bf") + '''<path d="M6 12L31 14L54 32L31 50L6 52L18 32Z" fill="#ff6951" stroke="#372344" stroke-width="5"/>
					<path d="M24 26H69L56 9L106 32L56 55L69 38H24Z" fill="url(#light)" stroke="#252644" stroke-width="6"/>
					<path d="M40 24V40" stroke="#ffe882" stroke-width="8"/>'''
		"bullet_kite":
			return _gradient("ffce4f","ff5446") + '''<path d="M6 20Q23 36 53 30V66Q13 76 6 55L27 52Z" fill="#ffa73c" stroke="#723047" stroke-width="4"/>
					<path d="M21 48L70 6L106 48L70 90Z" fill="url(#light)" stroke="#57223d" stroke-width="6"/>
					<path d="M70 11V48H101ZM70 85V48H26Z" fill="#f3443f"/>
					<path d="M70 13V83M29 48H101" stroke="#ffffb0" stroke-width="6"/>'''
		"bullet_star":
			return _gradient("fffed1","ffb327") + '''<path d="M7 12L112 40L7 68L29 40Z" fill="#b987ff" stroke="#574195" stroke-width="5"/>
					<path d="M19 40H80" stroke="#c1ffff" stroke-width="8"/>
					<path d="M88 6L101 27L138 40L101 53L88 74L76 53L48 40L76 27Z" fill="url(#light)" stroke="#513065" stroke-width="6"/>
					<path d="M88 17L95 35L118 40L95 45L88 63L82 45L61 40L82 35Z" fill="#fff"/>'''
		"bullet_gear":
			return _gradient("fff488","ff8e2e") + '''<path d="M78 41L90 42L90 54L78 55L74 64L81 73L73 81L64 74L55 78L54 90L42 90L41 78L32 74L23 81L15 73L22 64L18 55L6 54L6 42L18 41L22 32L15 23L23 15L32 22L41 18L42 6L54 6L55 18L64 22L73 15L81 23L74 32Z" fill="url(#light)" stroke="#422951" stroke-width="6"/>
					<circle cx="48" cy="48" r="21" fill="#e57227" stroke="#623250" stroke-width="6"/>
					<circle cx="48" cy="48" r="9" fill="#fff9a9"/><path d="M43 18L47 9L51 18Z" fill="#fff"/>'''
		"melee_slash":
			return _gradient("fffcd3","80ecfa") + '''<path d="M36 45C156 -64 338 105 207 222Q165 254 110 250C265 197 246 6 36 45" fill="url(#light)" opacity=".36"/>
					<path d="M37 45C162 -64 338 111 201 222Q154 257 80 239C244 242 291 16 37 45" fill="url(#light)"/>
					<path d="M150 14C260 47 292 210 116 242C277 200 246 59 150 14" fill="#fff"/>'''
	return ""

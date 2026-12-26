extends RefCounted

# 右向跑姿，32 × 32 的局部画布，尾根在 (27, 22)。用四倍坐标描线，旋转时保持根部不动。
const Art := preload("res://scripts/utils/dog_portraits.gd")
const SIZE := 32
const ROOT := Vector2(27, 22)
static var _cache := {}


static func texture(id: String) -> Texture2D:
	# 强引用由跑姿的最近两只角色缓存持有，轮换角色时让旧贴图随之释放。
	if _cache.has(id):
		var cached: Texture2D = _cache[id].get_ref()
		if cached:
			return cached
	var fur: Array = Art.COATS[id]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><defs>'
	svg += Art._gradient("fur", fur[0], fur[1]) + '</defs><g stroke-linecap="round" stroke-linejoin="round">'
	svg += _plume(id) + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		push_error("Cannot draw tail for " + id)
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(Vector2i(SIZE, SIZE))
	_cache[id] = weakref(result)
	return result


static func _plume(id: String) -> String:
	var s := ""
	match id:
		"well_rounded": # 大黄，卷起的尾尖沿内圈回钩。
			s = Art._path("M108 101C50 107 18 82 30 44C37 20 73 15 85 37Q94 53 76 63Q79 48 64 52C49 61 69 81 103 74C122 70 127 98 108 101Z","fur",5)
			s += Art._path("M57 25Q73 25 83 39Q89 51 79 58Q79 47 65 49L53 47L60 42L48 40Z", Art.CREAM)
			s += Art._path("M36 62Q33 51 41 42","none",5,"ffe997")
		"apprentice": # 哈士奇，蓬松的白色内侧。
			s = Art._path("M109 104C67 114 20 93 21 56L14 60Q12 21 50 16Q39 30 53 43L57 36C68 65 80 68 107 71C126 72 125 99 109 104Z","fur",5)
			s += Art._path("M46 21Q35 32 51 48L56 43Q68 71 104 75L75 83L82 75Q54 77 39 50L36 59Q26 33 46 21Z","e9f8ff")
			s += Art._path("M30 63Q31 74 44 83","none",5,"9ecfff")
		"brawler": # 斗牛犬短而结实的螺旋尾。
			s = Art._path("M110 104Q85 106 77 87C51 85 49 51 73 48Q98 45 96 64Q109 64 116 79Q125 99 110 104Z","fur",5)
			s += Art._path("M77 87C100 91 103 61 82 64Q74 66 78 74","none",5,Art.INK)
			s += Art._path("M66 65Q67 55 79 55","none",5,"ffd5a6")
		"one_armed": # 灵缇，长鞭尾尖轻轻上挑。
			s = Art._path("M109 98Q76 96 51 78Q17 55 10 36Q8 29 14 31Q29 51 58 63Q79 74 106 77C121 79 120 98 109 98Z","fur",5)
			s += Art._path("M49 63Q68 72 86 78L82 83Q55 74 49 63Z","ffffff")
		"gladiator":
			s = Art._path("M108 100Q64 90 59 56Q55 29 77 26Q91 25 90 41C76 29 68 49 83 63Q91 72 110 76C124 80 121 101 108 100Z","fur",5)
			s += Art._path("M64 47Q66 27 81 29L87 34Q73 31 71 52L68 47L64 53Z",Art.CREAM)
		"ranger": # 金毛，长羽饰毛低垂。
			s = Art._path("M108 102Q84 110 55 93L58 101Q35 97 23 72L22 81Q6 66 9 40Q20 53 38 51C65 45 79 74 107 73C124 74 126 98 108 102Z","fur",5)
			s += Art._path("M13 49Q26 60 44 57Q52 76 84 85Q47 81 32 68L33 75Q20 68 13 49Z","fff0b8")
			s += Art._path("M47 57Q61 59 72 69","none",4,"fff1a1")
		"hunter": # 贵宾，修成毛球的尾尖。
			s = Art._path("M111 99Q85 97 59 67L72 53Q89 74 108 77C121 79 121 98 111 99Z","fur",5)
			s += Art._path("M42 71Q25 68 31 52Q22 36 41 30Q48 11 65 22Q87 18 86 38Q99 51 84 63Q80 79 63 75Q50 86 42 71Z","fur",5)
			s += Art._path("M40 44Q39 35 51 36Q53 23 66 31","none",6,"efb37b")
		"mage":
			s = Art._path("M103 104Q76 104 61 85L68 83Q57 74 60 55Q75 65 89 64Q111 65 118 82Q124 103 103 104Z","fur",5)
			s += Art._path("M63 61Q73 68 87 67L82 78L76 75L77 87Q63 77 63 61Z",Art.CREAM)
		"engineer":
			s = Art._path("M105 103Q69 99 53 65Q44 43 56 34Q61 54 83 64Q99 72 112 74Q128 94 105 103Z","fur",5)
			s += Art._path("M55 57Q66 70 79 74L75 76Q91 80 99 92Q68 87 55 57Z","ed9e63")
			s += Art._path("M65 59Q76 69 92 73","none",5,"9c9ab4")
		"entrepreneur":
			s = Art._path("M109 104C59 115 9 84 25 44L17 48Q26 22 55 21Q78 20 82 40Q84 51 70 58Q72 48 61 52C55 61 74 73 85 66L82 61Q110 59 118 79Q126 100 109 104Z","fur",5)
			s += Art._path("M33 39C47 21 80 25 75 43Q59 31 48 48Q42 60 54 74L42 70Q53 91 81 94Q26 89 33 39Z","f0d7fa")
			s += Art._path("M32 42Q41 28 57 29","none",6,"ffffff")
		"chunky":
			s = Art._path("M109 101C75 110 39 94 23 67L24 78Q7 59 9 32L20 41L19 26C47 32 65 69 107 72Q126 77 109 101Z","fur",5)
			s += Art._path("M16 45Q30 58 45 63L39 54Q57 70 82 73L72 76L92 89Q49 87 30 60L31 67Z","c29a82")
			s += Art._path("M26 34Q39 40 52 52","none",5,"a6a0bb")
		"schnauzer":
			s = Art._path("M108 102Q74 109 59 80L53 86L51 62L45 65Q47 43 64 30Q70 47 85 52L82 57Q87 68 111 73Q127 89 108 102Z","fur",5)
			s += Art._path("M50 60Q53 45 63 36L79 54L70 53L73 67L60 58L56 70L55 58Z","e3eaf6")
			s += Art._path("M79 67L91 77","none",4,"c2c9db")
		"xiaoxue":
			s = Art._path("M111 101Q80 110 63 86L58 95L52 71L45 76Q48 56 40 42L54 45L51 35Q79 36 89 61L83 59Q89 71 110 73Q127 86 111 101Z","fur",5)
			s += Art._path("M46 47L60 50L56 39Q72 42 79 54L70 51L72 65L60 58L55 68L53 59Z","ffffff")
			s += Art._path("M62 75L64 64Q69 84 94 90Q78 98 62 75Z","99b9e0")
		"collie":
			s = Art._path("M109 102Q76 111 46 88L50 98Q29 90 23 65L19 71Q9 59 10 28Q23 43 41 42Q64 46 75 62L70 58Q83 71 110 72Q126 82 109 102Z","fur",5)
			s += Art._path("M13 35Q26 46 41 45Q53 47 60 53L42 55L49 62L34 61L36 71L23 58L20 65Q13 53 13 35Z","fffcf1")
			s += Art._path("M48 69Q59 83 74 86","none",5,"88819b")
		"samoyed":
			s = Art._path("M111 101Q58 114 33 77L33 88Q8 61 24 36L15 39Q25 13 55 14Q89 11 92 45L82 40Q81 52 70 57Q68 43 56 45C46 53 67 75 84 68L81 62Q110 61 117 78Q124 92 111 101Z","fur",5)
			s += Art._path("M25 49Q36 19 59 24L48 31Q27 50 50 72L41 65Q60 92 94 89Q56 105 29 63L28 74Z","edd9c6")
			s += Art._path("M39 35Q53 20 69 28","none",6,"ffffff")
		"dachshund":
			s = Art._path("M108 98Q85 97 58 73Q33 52 36 26Q37 21 41 24Q52 64 108 76C121 79 120 98 108 98Z","fur",5)
			s += Art._path("M47 44Q73 71 104 80Q67 81 47 44Z","ea9e63")
	return s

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
	# 德牧黑鞍延伸至尾背。小雪是整条短黑尾，保留暖灰色反光。
	if id == "chunky":
		fur = ["574f51", "241f28"]
	elif id == "xiaoxue":
		fur = ["615b58", "292630"]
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
		"brawler": # 斗牛犬短而下挂，第一道折痕露在臀下。
			s = Art._path("M109 74Q93 72 82 81C62 72 46 92 59 109Q72 125 91 112Q98 105 109 102C125 97 122 77 109 74Z","fur",5)
			s += Art._path("M82 81C101 93 88 115 74 106Q66 101 75 96","none",5,Art.INK)
			s += Art._path("M63 94Q65 85 75 86","none",5,"ffd5a6")
		"one_armed": # 灵缇，长鞭尾尖轻轻上挑。
			s = Art._path("M109 98Q76 96 51 78Q17 55 10 36Q8 29 14 31Q29 51 58 63Q79 74 106 77C121 79 120 98 109 98Z","fur",5)
			s += Art._path("M49 63Q68 72 86 78L82 83Q55 74 49 63Z","ffffff")
		"gladiator":
			s = Art._path("M108 100Q64 90 59 56Q55 29 77 26Q91 25 90 41C76 29 68 49 83 63Q91 72 110 76C124 80 121 101 108 100Z","fur",5)
			s += Art._path("M64 47Q66 27 81 29L87 34Q73 31 71 52L68 47L64 53Z",Art.CREAM)
		"ranger": # 金毛沿背线伸展，尾腹分出长短两层金色羽毛。
			s = Art._path("M108 102Q90 109 70 97L74 106Q51 104 39 85L42 96Q28 90 19 69L19 77Q5 63 9 40Q23 53 40 51C65 47 78 73 108 73C124 73 125 98 108 102Z","fur",5)
			s += Art._path("M13 49Q26 60 46 57Q60 76 85 85Q57 82 40 68L46 80Q24 69 13 49Z","fff0b8")
			s += Art._path("M46 78Q56 85 66 86L64 90L78 95Q57 94 46 78Z","ffc671")
			s += Art._path("M48 57Q61 59 72 69","none",4,"fff1a1")
		"hunter": # 贵宾，修成毛球的尾尖。
			s = Art._path("M111 99Q85 97 59 67L72 53Q89 74 108 77C121 79 121 98 111 99Z","fur",5)
			s += Art._path("M42 71Q25 68 31 52Q22 36 41 30Q48 11 65 22Q87 18 86 38Q99 51 84 63Q80 79 63 75Q50 86 42 71Z","fur",5)
			s += Art._path("M39 45Q39 34 51 36Q53 23 66 31","none",6,"fbc787")
			s += Art._path("M76 46Q67 39 61 47Q58 54 66 55M43 60Q53 56 58 65","none",5,"d69462")
		"mage":
			s = Art._path("M103 104Q76 104 61 85L68 83Q57 74 60 55Q75 65 89 64Q111 65 118 82Q124 103 103 104Z","fur",5)
			s += Art._path("M63 61Q73 68 87 67L82 78L76 75L77 87Q63 77 63 61Z",Art.CREAM)
		"engineer":
			s = Art._path("M105 103Q69 99 53 65Q44 43 56 34Q61 54 83 64Q99 72 112 74Q128 94 105 103Z","fur",5)
			s += Art._path("M62 68Q73 77 85 79L82 82Q94 84 100 93Q74 87 62 68Z","cd7943")
			s += Art._path("M65 59Q76 69 92 73","none",5,"9c9ab4")
		"entrepreneur": # 萨摩耶的蓬松背卷，毛毛的尾尖轻翘，奶糖的外缘更饱满。
			s = Art._path("M110 104C67 115 24 100 22 66L17 72Q12 55 23 40L14 44Q24 16 55 19Q81 16 89 44L81 41Q82 54 69 59Q73 45 60 50C50 56 69 76 87 67L82 60Q109 58 118 79Q126 100 110 104Z","fur",5)
			s += Art._path("M33 40Q53 13 77 38Q53 26 44 52Q41 60 55 75L43 70Q56 93 82 94Q40 90 30 57L29 64Z","e9d4f6")
			s += Art._path("M32 42Q41 28 57 29","none",6,"ffffff")
		"chunky": # 德牧尾背黑，内侧留一束棕色，末端轻翘。
			s = Art._path("M109 73Q89 70 58 90L62 83Q44 89 28 84L33 90Q17 86 9 78Q12 97 32 108L28 99Q44 118 68 116L61 111Q85 112 111 103C125 99 122 76 109 73Z","fur",5)
			s += Art._path("M31 93Q47 99 60 97L55 101Q70 104 96 96Q70 113 45 103L52 103Z","b97c48")
			s += Art._path("M69 90Q86 80 97 80","none",5,"817475")
		"schnauzer":
			s = Art._path("M108 102Q74 109 59 80L53 86L51 62L45 65Q47 43 64 30Q70 47 85 52L82 57Q87 68 111 73Q127 89 108 102Z","fur",5)
			s += Art._path("M50 60Q53 45 63 36L79 54L70 53L73 67L60 58L56 70L55 58Z","e3eaf6")
			s += Art._path("M79 67L91 77","none",4,"c2c9db")
		"xiaoxue": # 小雪的尾尖是短圆毛簇，与银灰胡椒的锯齿状白尖区分。
			s = Art._path("M111 100Q89 103 79 83L79 89Q68 80 70 61L67 65Q66 50 76 40C81 35 89 38 91 46L92 52L94 48Q96 66 110 76C123 84 122 99 111 100Z","fur",5)
			s += Art._path("M74 60Q74 49 83 45","none",6,"a69684")
			s += Art._path("M75 68L80 64Q84 78 99 86Q83 84 75 68Z","81766d")
		"collie": # 边牧尾根低，末端白色钩尖上翘。
			s = Art._path("M109 72Q91 71 67 87L69 81Q49 96 34 84L37 90Q16 83 12 62Q1 83 17 100L16 92Q31 116 56 115L48 110Q68 119 93 104Q120 102 118 88Q118 76 109 72Z","fur",5)
			s += Art._path("M12 70Q18 86 40 94L40 91Q51 95 60 93L48 99L57 103L43 103L44 109Q29 106 13 87L14 92Q8 84 12 70Z","fffcf1")
			s += Art._path("M71 92Q87 81 97 80","none",5,"898194")
		"samoyed":
			s = Art._path("M111 101Q58 115 35 83L37 93Q12 76 17 54L11 59Q10 35 31 23L21 24Q44 3 74 17Q95 22 96 46L88 40Q87 53 75 59Q72 42 58 46C45 52 67 75 84 68L81 62Q110 61 117 78Q124 92 111 101Z","fur",5)
			s += Art._path("M22 50Q36 19 59 24L48 31Q26 50 50 72L41 65Q60 92 94 89Q56 105 29 63L28 74Z","edd9c6")
			s += Art._path("M39 35Q53 20 69 28","none",6,"ffffff")
		"dachshund": # 腊肠犬尾巴顺脊柱延伸，尾尖逐渐收细。
			s = Art._path("M108 98Q68 90 26 42Q22 36 29 37Q61 65 108 76C121 79 120 98 108 98Z","fur",5)
			s += Art._path("M47 54Q73 71 104 80Q70 80 47 54Z","ea9e63")
	return s

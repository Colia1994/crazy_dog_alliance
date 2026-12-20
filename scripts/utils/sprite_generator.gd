extends Node

# SpriteGenerator — 程序化像素精灵生成器 (Autoload 单例)
#
# 使用正统像素画技法: 行宽表定形、4色阶渐变、自动轮廓线。
# 管线: _fill_rows → _shade_body → draw features → _auto_outline

const COL_TRANSPARENT: Color = Color(0, 0, 0, 0)

# ---------- 颜色常量 ----------

const INK: Color = Color("#2D2D2D")

# 敌人
const ENEMY_BASIC_BODY: Color = Color("#4CAF50")
const ENEMY_BASIC_DARK: Color = Color("#2E7D32")
const ENEMY_BASIC_EYE: Color = Color("#FF1744")

const ENEMY_FAST_BODY: Color = Color("#2196F3")
const ENEMY_FAST_DARK: Color = Color("#0D47A1")
const ENEMY_FAST_HIGHLIGHT: Color = Color("#90CAF9")

const ENEMY_TANK_BODY: Color = Color("#9C27B0")
const ENEMY_TANK_DARK: Color = Color("#4A148C")
const ENEMY_TANK_HIGHLIGHT: Color = Color("#CE93D8")

const ENEMY_BOSS_BODY: Color = Color("#F44336")
const ENEMY_BOSS_DARK: Color = Color("#7F0000")
const ENEMY_BOSS_HORN: Color = Color("#FF9800")
const ENEMY_BOSS_EYE: Color = Color("#FFEB3B")

# 弹丸
const BULLET_NORMAL: Color = Color("#FFD700")
const BULLET_NORMAL_CORE: Color = Color("#FFFFC0")
const BULLET_LASER: Color = Color("#FF1744")
const BULLET_LASER_CORE: Color = Color("#FFB0B0")
const BULLET_ROCKET_BODY: Color = Color("#FF6600")
const BULLET_ROCKET_DARK: Color = Color("#B33800")
const BULLET_FIRE_OUTER: Color = Color("#FF4500")
const BULLET_FIRE_INNER: Color = Color("#FFCC00")

# 近战
const SLASH_COLOR: Color = Color(1.0, 1.0, 1.0, 0.85)
const SLASH_CORE: Color = Color(1.0, 1.0, 1.0, 1.0)

# 掉落
const DROP_MATERIAL_OUTER: Color = Color("#FFA000")
const DROP_MATERIAL_INNER: Color = Color("#FFE066")
const DROP_XP_OUTER: Color = Color("#1E88E5")
const DROP_XP_INNER: Color = Color("#90CAF9")

# 武器图标
const ICON_FIST: Color = Color("#DEB887")
const ICON_FIST_DARK: Color = Color("#8B5A2B")
const ICON_PISTOL_BODY: Color = Color("#b1c9da")
const ICON_PISTOL_DARK: Color = Color("#526083")
const ICON_SWORD_BLADE: Color = Color("#E0E0E0")
const ICON_SWORD_HILT: Color = Color("#8B5A2B")
const ICON_WRENCH_BODY: Color = Color("#90A4AE")
const ICON_WRENCH_DARK: Color = Color("#455A64")
const ICON_KNIFE_BLADE: Color = Color("#D8DEE9")
const ICON_KNIFE_HILT: Color = Color("#4E342E")
const ICON_SPEAR_SHAFT: Color = Color("#8D6E3A")
const ICON_SPEAR_DARK: Color = Color("#4E3818")
const ICON_SPEAR_TIP: Color = Color("#E0E0E0")
const ICON_HAMMER_HEAD: Color = Color("#9E9E9E")
const ICON_HAMMER_DARK: Color = Color("#37474F")
const ICON_HAMMER_SHAFT: Color = Color("#8D6E3A")
const ICON_SAW_BODY: Color = Color("#CFD8DC")
const ICON_SAW_DARK: Color = Color("#37474F")
const ICON_SAW_CORE: Color = Color("#FFC107")
const ICON_REVOLVER_BODY: Color = Color("#a5b4c7")
const ICON_REVOLVER_DARK: Color = Color("#485377")
const ICON_REVOLVER_GRIP: Color = Color("#cf8257")
const ICON_SMG_BODY: Color = Color("#59698c")
const ICON_SMG_LIGHT: Color = Color("#b7cce3")
const ICON_LASER_BODY: Color = Color("#1976D2")
const ICON_LASER_DARK: Color = Color("#0D47A1")
const ICON_LASER_GLOW: Color = Color("#80DEEA")
const ICON_ROCKET_BODY: Color = Color("#a5ca51")
const ICON_ROCKET_DARK: Color = Color("#527342")
const ICON_ROCKET_TIP: Color = Color("#9E9E9E")
const ICON_FLAME_BODY: Color = Color("#E65100")
const ICON_FLAME_DARK: Color = Color("#7E2D00")
const ICON_FLAME_FIRE: Color = Color("#FF6F00")
const ICON_FLAME_TIP: Color = Color("#FFEB3B")
const ICON_CROSSBOW_WOOD: Color = Color("#6D4C2A")
const ICON_CROSSBOW_DARK: Color = Color("#3E2515")
const ICON_CROSSBOW_STRING: Color = Color("#E0E0E0")
const ICON_TORCH_HANDLE: Color = Color("#6D4C2A")
const ICON_TORCH_DARK: Color = Color("#3E2515")
const ICON_TORCH_FLAME: Color = Color("#FF6F00")
const ICON_TORCH_FLAME_TIP: Color = Color("#FFEB3B")


var sprites: Dictionary = {}


func _ready() -> void:
	_generate_all_sprites()


func get_sprite(sprite_name: String) -> ImageTexture:
	return sprites.get(sprite_name, null)


# ---------- 顶层生成入口 ----------

func _generate_all_sprites() -> void:
	for id in COATS:
		sprites["dog_" + id] = _dog(COATS[id])
	sprites["player"] = sprites["dog_well_rounded"]
	for id in ITEM_ICONS:
		sprites["item_" + id] = _item_icon(ITEM_ICONS[id])

	sprites["enemy_basic"] = _create_enemy_basic()
	sprites["enemy_fast"] = _create_enemy_fast()
	sprites["enemy_tank"] = _create_enemy_tank()
	sprites["enemy_boss"] = _create_enemy_boss()
	sprites["enemy_ranged"] = _create_enemy_ranged()
	sprites["enemy_elite"] = _create_enemy_elite()
	sprites["enemy_elite_ram"] = _elite_texture(RAM_HALF)
	sprites["enemy_elite_oracle"] = _elite_texture(ORACLE_HALF)

	sprites["bullet_normal"] = _create_bullet_normal()
	sprites["bullet_laser"] = _create_bullet_laser()
	sprites["bullet_rocket"] = _create_bullet_rocket()
	sprites["bullet_fire"] = _create_bullet_fire()
	sprites["bullet_ball"] = _ball(10)

	sprites["melee_slash"] = _create_melee_slash()

	sprites["drop_material"] = _create_drop_material()
	sprites["drop_xp"] = _create_drop_xp()

	sprites["icon_fist"] = _expand_icon_20(_create_icon_fist())
	sprites["icon_knife"] = _expand_icon_20(_create_icon_knife())
	sprites["icon_sword"] = _expand_icon_20(_create_icon_sword())
	sprites["icon_spear"] = _expand_icon_20(_create_icon_spear())
	sprites["icon_hammer"] = _expand_icon_20(_create_icon_hammer())
	sprites["icon_circular_saw"] = _expand_icon_20(_create_icon_circular_saw())
	sprites["icon_pistol"] = _expand_icon_20(_create_icon_pistol())
	sprites["icon_revolver"] = _expand_icon_20(_create_icon_revolver())
	sprites["icon_smg"] = _expand_icon_20(_create_icon_smg())
	sprites["icon_laser_gun"] = _expand_icon_20(_create_icon_laser_gun())
	sprites["icon_rocket_launcher"] = _expand_icon_20(_create_icon_rocket_launcher())
	sprites["icon_flamethrower"] = _expand_icon_20(_create_icon_flamethrower())
	sprites["icon_crossbow"] = _expand_icon_20(_create_icon_crossbow())
	sprites["icon_wrench"] = _expand_icon_20(_create_icon_wrench())
	sprites["icon_torch"] = _expand_icon_20(_create_icon_torch())
	for id in ARMORY_ICONS:
		sprites["icon_" + id] = _expand_icon_20(_gear_texture(ARMORY_ICONS[id]))
	sprites["icon_rubber_ball"] = _expand_icon_20(_ball(16))


# ---------- 通用绘图工具 ----------

static func _new_image(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COL_TRANSPARENT)
	return img


static func _set_pixel_safe(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, c)


static func _fill_circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	var r2: float = r * r
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, c)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			_set_pixel_safe(img, x, y, c)


static func _draw_line_h(img: Image, x0: int, x1: int, y: int, c: Color) -> void:
	for x in range(min(x0, x1), max(x0, x1) + 1):
		_set_pixel_safe(img, x, y, c)


static func _draw_line_v(img: Image, x: int, y0: int, y1: int, c: Color) -> void:
	for y in range(min(y0, y1), max(y0, y1) + 1):
		_set_pixel_safe(img, x, y, c)


func _expand_icon_20(tex: ImageTexture) -> ImageTexture:
	var src: Image = tex.get_image()
	var img: Image = _new_image(20, 20)
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var c: Color = src.get_pixel(x, y)
			if c.a > 0.0:
				_set_pixel_safe(img, x + 2, y + 2, c)
	var ol: Color = Color(0.0, 0.0, 0.0, 0.3)
	for y in range(20):
		for x in range(20):
			if img.get_pixel(x, y).a > 0.01:
				continue
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < 20 and ny < 20:
					if img.get_pixel(nx, ny).a > 0.3:
						img.set_pixel(x, y, ol)
						break
	return ImageTexture.create_from_image(img)


static func _fill_rows(img: Image, cx: int, start_y: int, row_half_widths: Array, color: Color) -> void:
	for i in range(row_half_widths.size()):
		var hw: int = int(row_half_widths[i])
		if hw < 0:
			continue
		var y: int = start_y + i
		for x in range(cx - hw, cx + hw + 1):
			_set_pixel_safe(img, x, y, color)


static func _auto_outline(img: Image, outline_color: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var edges: Array = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a < 0.01:
				continue
			var is_edge: bool = false
			if x == 0 or img.get_pixel(x - 1, y).a < 0.01:
				is_edge = true
			if not is_edge and (x == w - 1 or img.get_pixel(x + 1, y).a < 0.01):
				is_edge = true
			if not is_edge and (y == 0 or img.get_pixel(x, y - 1).a < 0.01):
				is_edge = true
			if not is_edge and (y == h - 1 or img.get_pixel(x, y + 1).a < 0.01):
				is_edge = true
			if is_edge:
				edges.append(Vector2i(x, y))
	for p in edges:
		img.set_pixel(p.x, p.y, outline_color)


static func _shade_body(img: Image, base_color: Color, shadow_color: Color, highlight_color: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_y: int = h
	var max_y: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).is_equal_approx(base_color):
				min_y = min(min_y, y)
				max_y = max(max_y, y)
	if min_y >= max_y:
		return
	var span: float = float(max_y - min_y)
	for y in range(min_y, max_y + 1):
		var t: float = float(y - min_y) / span
		for x in range(w):
			if img.get_pixel(x, y).is_equal_approx(base_color):
				if t < 0.3:
					img.set_pixel(x, y, highlight_color)
				elif t > 0.7:
					img.set_pixel(x, y, shadow_color)


static func _draw_eyes(img: Image, lx: int, ly: int, rx: int, ry: int, sz: int, pupil_color: Color) -> void:
	_fill_rect(img, lx, ly, sz, sz, Color.WHITE)
	_fill_rect(img, rx, ry, sz, sz, Color.WHITE)
	var ps: int = max(1, sz - 1)
	var off: int = sz - ps
	_fill_rect(img, lx + off, ly + off, ps, ps, pupil_color)
	_fill_rect(img, rx + off, ry + off, ps, ps, pupil_color)
	_set_pixel_safe(img, lx, ly, Color.WHITE)
	_set_pixel_safe(img, rx, ry, Color.WHITE)


# ---------- 玩家 ----------

# Fur, markings, scarf, ear shape. A single mirrored pixel mask keeps the
# selection portraits, title art and in-world characters identical.
const COATS := {
	"well_rounded": ["f6a446", "bf622c", "ff4e58", "point"],
	"apprentice": ["7588a8", "394368", "51d5ff", "mask"],
	"brawler": ["c08360", "785047", "72e1ae", "fold"],
	"one_armed": ["ebe6dd", "857795", "ff638c", "mask"],
	"gladiator": ["c58d5f", "794340", "cd87ff", "point"],
	"ranger": ["ffd66b", "d58637", "4dcdb3", "fold"],
	"hunter": ["ce8862", "844137", "ade581", "curl"],
	"mage": ["ff914c", "bc4c30", "8c74ff", "blaze"],
	"engineer": ["61546a", "352f44", "ffac29", "fold"],
	"entrepreneur": ["fff4e4", "c6b4b8", "ff7796", "curl"],
	"chunky": ["625570", "332845", "f54a37", "blaze"],
}

const HALF_DOG := [
	"................",
	"....##..........",
	"...#hh#.........",
	"...#hfh#........",
	"..#hfppf#..#####",
	"..#hfpppf##hhhhh",
	"..#hfpppsfhhhhhh",
	"..#hfppsffffffff",
	"..#ffssffffhhfff",
	"..#ffffwwfffffff",
	"..#fffwwwwffffff",
	"..#fffffff###fff",
	"..#ffffff####fff",
	".#ffffff#ww##fff",
	".#fffffw#####ffw",
	".#ffffww#####www",
	".#ffppwww###ww##",
	"#sffppwwwwwww###",
	".#sffwwwwwwwww##",
	".#sswwwwwww#www#",
	"..#sswwwwwww###p",
	"...##swwwwwwww#p",
	".....##ddddwwww#",
	"....#aaccccccccc",
	"...#accaaacccccc",
	"....##cc##aaaaag",
	".....#a##ssfdwwg",
	"......##fffswwww",
	"......#hhffswwwd",
	".....#wwwwds####",
	".....#ddddd#....",
	"......#####.....",
]

func _dog(coat: Array) -> ImageTexture:
	var fur := Color(coat[0])
	var spots := Color(coat[1])
	var scarf := Color(coat[2])
	var colors := {"#":Color("1b152d"),"f":fur,"h":fur.lightened(0.37),"s":spots,
		"p":Color("ff8473"),"w":Color("fff4db"),"d":Color("e9b996"),
		"a":scarf.darkened(0.36),"c":scarf,"g":Color("ffe765")}
	var img := _new_image(32,32)
	for y in HALF_DOG.size():
		for x in 16:
			var key: String = HALF_DOG[y][x]
			if coat[3] in ["fold","curl"] and y < 9 and x <= 10:
				key = "."
			if coat[3] in ["blaze","mask"] and y > 4 and y < 16 and x >= 14 + int(y < 9):
				key = "w"
			if coat[3] == "mask" and x > 4 and x < 13 and y > 7 and y < 15 and key == "f":
				key = "s"
			if colors.has(key):
				img.set_pixel(x,y,colors[key])
				img.set_pixel(31-x,y,colors[key])
	if coat[3] in ["fold","curl"]:
		for cx in [4,27]:
			_fill_rows(img,cx,5,[2,3,4,4,4,4,4,4,4,4,3,2],colors["#"])
			_fill_rows(img,cx,6,[2,3,3,3,3,3,3,3,3,2],spots)
			_fill_rows(img,cx,6,[2,3,3,2],fur)
		if coat[3] == "curl":
			for cx in [8,13,18,23]:
				# Keep the fringe above the eye highlights.
				var top := 1 if cx in [13,18] else 3
				_fill_rows(img,cx,top,[1,3,4,4,3,3],colors["#"])
				_fill_rows(img,cx,top+1,[1,3,3,3,3],fur)
				_fill_rows(img,cx,top+1,[1,2],colors["h"])
	_fill_rect(img,14,16,3,1,Color("635268"))
	_fill_rect(img,14,25,4,3,colors["#"])
	_fill_rect(img,15,25,2,2,colors["g"])
	return ImageTexture.create_from_image(img)


# 12px item silhouettes. x = body, o = shade, + = highlight, * = trim.
const ITEM_ICONS := {
	"fertilizer": ["94c35d","...oooooo.../...xxxxxx.../....****..../...xxxxxx.../..++xxxxxo../..+xx*xxxo../..xx***xxo../..xxx*xxoo../..xxx*xxoo../..xxoooooo.."],
	"coffee": ["e97c62","....+..+..../...+..+...../..++++++++../..ooooooo.../..+xxxxxx++./..+xxxxxx.+./..+xxxxxx++./..xoooooo.../...ooooo..../.++++++++++."],
	"book": ["8e78ef","...ooooooo../..++++++++o./.xxxxxxxxx+./.x++xxxxxx+./.x+++++xxx+./.xxxxxxxxx+./.xoooxxxxx+./.xoooxxxxxo./.xxxxxxxxxo./.oooooooooo."],
	"coupon": ["ffd26b",".........../.........../.xxxxxxxxxx./.x+oxxxx+ox./.xoooxx+xxx./..xxx++xxx../.xxx+xxooox./.xo+xxxx+ox./.xxxxxxxxxx./.oooooooooo."],
	"bandage": ["f4b984","........xx../.......x++x./......xxxxxo/.....x+xxxxo/....x+*+xxo./...x+***+o../..xx+*+xo.../.xxxx+xo..../.x++xxo...../..xxoo......"],
	"running_shoes": ["66d7ce","..xxx......./..+xxo....../..+xxxo...../..xxx++o..../..xxxx++o.../..oxxxxxxxo./..ooooooooo./..+++++++++."],
	"dangerous_bunny": ["f98aac","..xx....xx../..x+....x+../..x+....x+../..xx....xx../..++++++++../.++xxxxxxx+./.+x*xxxx*x+./.+x*xxxx*x+./.xxx+oo+xxx./..xxxxxxxx../...oooooo..."],
	"little_frog": ["82d568","..xxx..xxx../..x+x..x+x../.xxoxxxxoxx./.xxxxxxxxxx./.xxooooooxx./..xxxxxxxx../...x++++x.../..xx++++xx../.xxxooooxxx."],
	"metal_detector": ["89c7ef",".......***../.......*..../......xx..../.....xo...../.....x....../....xo....../....x......./..xxxxxx..../.xx....xx.../..oooooo...."],
	"piggy_bank": ["ff8d9b",".....**...../.....**..x../...xxxxxxx../..xxoooxxx../.xxxxxxxxxx./.xoxxxxxxo../.x+xxxxxxxoo/.xxxxxxxxxoo/..ooooooox../..xx...xx..."],
	"leather_vest": ["d79265","..xx....xx../..x+x..x+x../..xxx++xxx../.oxxxooxxxo./.oxxxooxxxo./..xxx*xxxx../..xxx*xxxx../..xxx*xxxx../..oooooooo.."],
	"scope": ["71c7fe","....xxxx..../..xx.**.xx../.x...**...x./.x........x./x....++....x/x**.++++.**x/x....++....x/.x........x./.x...**...x./..xx.**.xx../....xxxx...."],
	"adrenaline": ["f66686",".......++.../......++++../.....xo++.+./....xxxo.+../...x+xxxo.../..x+xxxo..../..xxxxo...../...xxo....../..+........./.+.........."],
	"clover": ["70d182","..xxx..xxx../.x++xxxx++x./.x+xxxxxx+x./..xxx**xxx../.xxxx**xxxx./.x+xxxxxx+x./..xxx..xxx../.....x....../....x......./...x........"],
	"crown": ["ffcf60",".....**...../.+...xx...+./.xx.x++x.xx./.xxxxxxxxxx./.xooxxxxoox./..xxx**xxx../..xxx**xxx../..oooooooo../..++++++++.."],
	"missile": ["ff7850",".....xx...../....x++x..../....xxxx..../...x++++x.../...x+oo+x.../...x+oo+x.../...x++++x.../..xxooooxx../..x.xxxx.x../....****..../.....**....."],
	"dog_bone": ["ffdb9c",".......+++../.......+xx../......++xx+./.....++xxxo./....++xooo../...++xxo..../..++xxo...../.++xxo....../.+xxxo....../..ooxo......"],
	"exoskeleton": ["9eacf0","..xx....xx../.+xx....x+x./.xxxx++xxxx./.oooxxxxooo./..x+x**x+x../..xxx**xxx../...xxxxxx.../...ooxxoo.../..xxx..xxx../..ooo..ooo.."],
	"focus": ["cc86fc",".....xx...../....x++x..../...x++xxo.../..x++xxxxo../.xxxx**xxxo./.xxxx**xxxo./..oxxxxxoo../...oxxxoo.../....oxoo..../.....oo....."],
	"bloody_hand": ["ff5e78",".....x....../...x.x.x..../...x.x.x.x../...xxxxxxx../.x.xxxxxxx../.xxxxxxxxx../..xxx++xxo../..xx++++xo../...xx++xo.../....oooo...."],
	"hand_wrap": ["fc5d62","............/...xxxxxx.../..x++++++x../.x+xxxxxxxo./.xxooxx++xo./.oxxx++xxoo./..o++xxxoo../...xxoo++.../..x*++++oo../.xxooxxxoo../.x..ooooo.../.o.........."],
	"iron_bracer": ["a8b8e2","............/..********../.**++++++**./..xxx**xxo../..+ox**oxo../..+oxxxoxo../..+ox**oxo../..+ox**oxo../..xooooooo../.**++++++**./..oooooooo../............"],
	"wolf_medal": ["ff4b69",".xx....xx.../.x+x..x+xo../..x+xx+xo.../...oxxxo..../....***...../...*****..../...*+++*..../...++++x..../....+++o..../....++o...../....+o....../...+o......."],
	"tracer_round": ["5cdbff",".........**./........*+*./.......***o./......+xxo../.....+xxo.../.**.+xxo.*../...+xxo.*.../..x+xo.*..../..oxx......./.*.oo......./*.........../............"],
	"drum_mag": ["72b9de","....+xxx..../....+xxo..../...oooooo.../..x++++xxo../.x+xxxxxxxo./.+xx****xxo./.+x*oxxo*xo./.xxo*++*xxo./.oxxoooooxo./..oxxxxxoo../...oooooo.../............"],
	"hawk_lens": ["56edcf","............/....xxxx..../..xx++++xx../.x+xxxxxxxo./.x+ox***oxo./x+xo*+xo*xxo/xxx*+oox*xxo/.xxo***oxxo./.oxxxxxxxoo./..ooxxxxoo../....oooo..../............"],
	"ember_flask": ["e05ba0","....****..../....x**o..../....+xxo..../....+..o..../...+...xo.../..+.x*..xo../.+.x***.xxo./.+x**+**xxo./.xx*+++*xxo./.oxxxxxxxxo./..oxxxxxoo../...oooooo..."],
	"frost_prism": ["6fedff",".....+....../....++x..+../...++xxo.+../..++xxxox.../..+xxxxooo../..+xxxoooo../..+xxooooo../..+xxoooox../...+xooox.../.+..+xoo..../.....xo...../.....o......"],
	"aurora_lamp": ["c190ff","....xxxx..../...x....o.../...x....o.../..********../.xxoxxxxoxo./.+o.xx+.oxo./.+oxx++.oxo./.+ox++xxoxo./.xo.++x.oxo./.xoxxxx.oxo./..********../...oooooo..."],
	"brass_gear": ["ffcc65",".....xx...../..x..+x..x../.x+xx++xxxo./..x+xxxxxo../..+xooooox../x++xo..oxxxo/xxxxo..oxxoo/..xxooooxo../..oxxxxxxo../.xoxxoooxxo./..o..xo..o../.....oo....."],
	"pocket_dynamo": ["47d9cc","......***.../......o...../......o...../...xxxxxx.../..+oooooxo../.x+xxxxxxxo./.+x*x*x*xxo./.+x*x*x*xxo./.xx*x*x*xxo./.oxxxxxxooo./..oo....oo../.xxoo..xxoo."],
	"flux_core": ["36e7e0","....****..../...**oo**.../..oxxxxxxo../.x+xx++xxxo./.++x++++xxo./.xxx+**+xxo./.xxx+**+xxo./.xox++++xoo./.oxxx++xxoo./..oxxxxxoo../...**oo**.../....****...."],
}

func _item_icon(spec: Array) -> ImageTexture:
	var base := Color(spec[0])
	var palette := {"x":base,"o":base.darkened(0.42),"+":Color("fff6de"),"*":Color("ffae4c")}
	var rows: PackedStringArray = spec[1].split("/")
	var img := _new_image(14,14)
	for y in rows.size():
		for x in rows[y].length():
			var key := rows[y][x]
			if palette.has(key):
				img.set_pixel(x+1,y+1,palette[key])
	return ImageTexture.create_from_image(img)


# ---------- 敌人 ----------

func _create_enemy_basic() -> ImageTexture:
	var img: Image = _new_image(18, 18)
	var cx: int = 9
	var ol: Color = Color("#1B5E20")
	var sh: Color = ENEMY_BASIC_DARK
	var base: Color = ENEMY_BASIC_BODY
	var hi: Color = Color("#A5D6A7")
	# Dome body — wider at middle, narrower top/bottom
	_fill_rows(img, cx, 3, [3, 5, 6, 7, 7, 8, 8, 7, 7, 6, 5, 3], base)
	_shade_body(img, base, sh, hi)
	# Extra body highlights for volume
	var super_hi: Color = Color("#C8E6C9")
	_set_pixel_safe(img, 7, 4, super_hi)
	_set_pixel_safe(img, 8, 5, super_hi)
	# Small horns on top with gradient
	_set_pixel_safe(img, 6, 2, sh)
	_set_pixel_safe(img, 6, 1, ol)
	_set_pixel_safe(img, 12, 2, sh)
	_set_pixel_safe(img, 12, 1, ol)
	# Red eyes 3×2 with white glint
	_fill_rect(img, 5, 7, 3, 2, ENEMY_BASIC_EYE)
	_fill_rect(img, 11, 7, 3, 2, ENEMY_BASIC_EYE)
	_set_pixel_safe(img, 5, 7, Color.WHITE)
	_set_pixel_safe(img, 11, 7, Color.WHITE)
	# Grinning mouth with teeth
	_draw_line_h(img, 6, 12, 11, sh)
	_set_pixel_safe(img, 7, 11, Color.WHITE)
	_set_pixel_safe(img, 9, 11, Color.WHITE)
	_set_pixel_safe(img, 11, 11, Color.WHITE)
	# Highlight blob on top-left
	_fill_rect(img, 5, 4, 2, 2, hi)
	# Body texture spots
	_set_pixel_safe(img, 12, 5, sh)
	_set_pixel_safe(img, 6, 10, sh)
	_set_pixel_safe(img, 13, 12, sh)
	# Drip tentacles with gradient tips
	_set_pixel_safe(img, 5, 15, base)
	_set_pixel_safe(img, 5, 16, sh)
	_set_pixel_safe(img, 5, 17, ol)
	_set_pixel_safe(img, 9, 15, base)
	_set_pixel_safe(img, 9, 16, sh)
	_set_pixel_safe(img, 9, 17, ol)
	_set_pixel_safe(img, 13, 15, base)
	_set_pixel_safe(img, 13, 16, sh)
	_set_pixel_safe(img, 13, 17, ol)
	_auto_outline(img, ol)
	return ImageTexture.create_from_image(img)


func _create_enemy_fast() -> ImageTexture:
	var img: Image = _new_image(18, 18)
	var cx: int = 9
	var ol: Color = ENEMY_FAST_DARK
	var sh: Color = Color("#1565C0")
	var base: Color = ENEMY_FAST_BODY
	var hi: Color = ENEMY_FAST_HIGHLIGHT
	# Compact body
	_fill_rows(img, cx, 7, [2, 3, 3, 3, 2, 2], base)
	# Left wing membrane
	_fill_rect(img, 4, 4, 4, 1, base)
	_fill_rect(img, 2, 5, 6, 1, base)
	_fill_rect(img, 0, 6, 8, 1, base)
	_fill_rect(img, 0, 7, 7, 1, base)
	_fill_rect(img, 1, 8, 6, 1, base)
	_fill_rect(img, 3, 9, 4, 1, base)
	_fill_rect(img, 5, 10, 2, 1, base)
	# Right wing membrane (mirror)
	_fill_rect(img, 12, 4, 4, 1, base)
	_fill_rect(img, 11, 5, 6, 1, base)
	_fill_rect(img, 11, 6, 7, 1, base)
	_fill_rect(img, 12, 7, 6, 1, base)
	_fill_rect(img, 12, 8, 5, 1, base)
	_fill_rect(img, 12, 9, 4, 1, base)
	_fill_rect(img, 12, 10, 2, 1, base)
	_shade_body(img, base, sh, hi)
	# Ear-head bridge (connects ears to body)
	_fill_rect(img, 8, 6, 3, 1, base)
	_set_pixel_safe(img, 8, 5, sh)
	_set_pixel_safe(img, 10, 5, sh)
	# Wing bone lines
	_set_pixel_safe(img, 5, 5, sh)
	_set_pixel_safe(img, 3, 6, sh)
	_set_pixel_safe(img, 1, 7, sh)
	_set_pixel_safe(img, 4, 8, sh)
	_set_pixel_safe(img, 2, 9, sh)
	_set_pixel_safe(img, 13, 5, sh)
	_set_pixel_safe(img, 15, 6, sh)
	_set_pixel_safe(img, 17, 7, sh)
	_set_pixel_safe(img, 14, 8, sh)
	_set_pixel_safe(img, 16, 9, sh)
	# Wing membrane highlights (top edge)
	var wing_hi: Color = Color("#90CAF9")
	_set_pixel_safe(img, 4, 4, wing_hi)
	_set_pixel_safe(img, 5, 4, wing_hi)
	_set_pixel_safe(img, 3, 5, wing_hi)
	_set_pixel_safe(img, 13, 4, wing_hi)
	_set_pixel_safe(img, 14, 4, wing_hi)
	_set_pixel_safe(img, 15, 5, wing_hi)
	# Red eyes
	_fill_rect(img, 7, 8, 2, 1, ENEMY_BASIC_EYE)
	_fill_rect(img, 10, 8, 2, 1, ENEMY_BASIC_EYE)
	_set_pixel_safe(img, 7, 8, Color.WHITE)
	_set_pixel_safe(img, 11, 8, Color.WHITE)
	# Fangs
	_set_pixel_safe(img, 8, 11, Color.WHITE)
	_set_pixel_safe(img, 10, 11, Color.WHITE)
	_set_pixel_safe(img, 8, 12, Color.WHITE)
	_set_pixel_safe(img, 10, 12, Color.WHITE)
	# Small claws at bottom
	_set_pixel_safe(img, 8, 13, sh)
	_set_pixel_safe(img, 10, 13, sh)
	# Body highlight
	_set_pixel_safe(img, 8, 7, hi)
	_auto_outline(img, ol)
	return ImageTexture.create_from_image(img)


func _create_enemy_tank() -> ImageTexture:
	var img: Image = _new_image(22, 22)
	var cx: int = 11
	var ol: Color = ENEMY_TANK_DARK
	var sh: Color = Color("#7B1FA2")
	var base: Color = ENEMY_TANK_BODY
	var hi: Color = ENEMY_TANK_HIGHLIGHT
	_fill_rows(img, cx, 5, [4, 6, 7, 8, 9, 9, 9, 9, 9, 9, 8, 7, 6, 5, 4], base)
	_shade_body(img, base, sh, hi)
	# Metallic armor highlight rows
	var metal_hi: Color = Color("#E1BEE7")
	_draw_line_h(img, 5, 17, 10, metal_hi)
	_draw_line_h(img, 5, 17, 15, metal_hi)
	# Horizontal armor plate lines
	_draw_line_h(img, 4, 18, 9, ol)
	_draw_line_h(img, 4, 18, 14, ol)
	# Vertical center seam
	_draw_line_v(img, 10, 6, 18, ol)
	_draw_line_v(img, 11, 6, 18, ol)
	# Plate rivets with metallic glint
	for rx in [5, 16]:
		for ry in [7, 12, 17]:
			_set_pixel_safe(img, rx, ry, Color("#3E0063"))
			if ry > 6:
				_set_pixel_safe(img, rx, ry - 1, metal_hi)
	# Head with mandibles
	_fill_rect(img, 7, 3, 8, 2, ol)
	_fill_rect(img, 8, 3, 6, 1, base)
	_set_pixel_safe(img, 6, 3, ol)
	_set_pixel_safe(img, 5, 2, ol)
	_set_pixel_safe(img, 15, 3, ol)
	_set_pixel_safe(img, 16, 2, ol)
	# Eyes (small angry slits)
	_fill_rect(img, 8, 6, 2, 1, ENEMY_BASIC_EYE)
	_fill_rect(img, 12, 6, 2, 1, ENEMY_BASIC_EYE)
	_set_pixel_safe(img, 9, 6, Color.WHITE)
	_set_pixel_safe(img, 13, 6, Color.WHITE)
	# 3 pairs of thick legs with joint highlights
	for ly in [8, 12, 16]:
		_fill_rect(img, 0, ly, 2, 2, sh)
		_set_pixel_safe(img, 0, ly, hi)
		_fill_rect(img, 20, ly, 2, 2, sh)
		_set_pixel_safe(img, 21, ly, hi)
	# Body texture cracks
	_set_pixel_safe(img, 7, 11, sh)
	_set_pixel_safe(img, 14, 16, sh)
	_auto_outline(img, ol)
	return ImageTexture.create_from_image(img)


func _create_enemy_boss() -> ImageTexture:
	var img: Image = _new_image(36, 36)
	var cx: int = 18
	var ol: Color = ENEMY_BOSS_DARK
	var sh: Color = Color("#B71C1C")
	var base: Color = ENEMY_BOSS_BODY
	var hi: Color = Color("#EF9A9A")
	var horn: Color = ENEMY_BOSS_HORN
	var eye: Color = ENEMY_BOSS_EYE
	# Massive body
	_fill_rows(img, cx, 10, [5, 7, 9, 11, 12, 13, 14, 14, 15, 15, 15, 15, 15, 14, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5], base)
	_shade_body(img, base, sh, hi)
	# Horns — tapered from base to tip with gradient
	_fill_rows(img, 10, 0, [0, 1, 1, 1, 2, 2, 2, 3, 3, 3], horn)
	_fill_rows(img, 26, 0, [0, 1, 1, 1, 2, 2, 2, 3, 3, 3], horn)
	var horn_tip: Color = Color("#FFF9C4")
	var horn_mid: Color = Color("#FFD54F")
	# Horn inner highlights — gradient from tip (bright) to base (dim)
	for i in range(7):
		var hc: Color = horn_tip if i < 3 else horn_mid
		_set_pixel_safe(img, 10, i, hc)
		_set_pixel_safe(img, 26, i, hc)
	# Armor cross pattern
	_draw_line_h(img, 6, 30, 20, ol)
	_draw_line_h(img, 6, 30, 21, ol)
	_draw_line_v(img, 17, 12, 31, ol)
	_draw_line_v(img, 18, 12, 31, ol)
	# Body dark-red vein textures
	var vein: Color = Color("#8B0000")
	_set_pixel_safe(img, 8, 14, vein)
	_set_pixel_safe(img, 9, 15, vein)
	_set_pixel_safe(img, 27, 14, vein)
	_set_pixel_safe(img, 26, 15, vein)
	_set_pixel_safe(img, 14, 28, vein)
	_set_pixel_safe(img, 22, 28, vein)
	# Large glowing eyes 5×4
	_fill_rect(img, 10, 16, 5, 4, eye)
	_fill_rect(img, 21, 16, 5, 4, eye)
	# Eye inner bright core
	_set_pixel_safe(img, 11, 17, Color("#FFFF8D"))
	_set_pixel_safe(img, 13, 17, Color("#FFFF8D"))
	_set_pixel_safe(img, 22, 17, Color("#FFFF8D"))
	_set_pixel_safe(img, 24, 17, Color("#FFFF8D"))
	# Slit pupils
	_draw_line_v(img, 12, 16, 19, INK)
	_draw_line_v(img, 23, 16, 19, INK)
	# Mouth with fangs
	_draw_line_h(img, 11, 25, 24, ol)
	_draw_line_h(img, 11, 25, 25, ol)
	for fang_x in [12, 16, 20, 24]:
		_set_pixel_safe(img, fang_x, 23, Color.WHITE)
		_set_pixel_safe(img, fang_x, 24, Color.WHITE)
	for fang_x in [14, 18, 22]:
		_set_pixel_safe(img, fang_x, 26, Color.WHITE)
		_set_pixel_safe(img, fang_x, 27, Color.WHITE)
	# Shoulder spikes with highlights
	_set_pixel_safe(img, 4, 13, ol)
	_set_pixel_safe(img, 3, 12, ol)
	_set_pixel_safe(img, 2, 11, horn)
	_set_pixel_safe(img, 2, 10, horn_mid)
	_set_pixel_safe(img, 31, 13, ol)
	_set_pixel_safe(img, 32, 12, ol)
	_set_pixel_safe(img, 33, 11, horn)
	_set_pixel_safe(img, 33, 10, horn_mid)
	# Claws
	for ci in range(3):
		_set_pixel_safe(img, 3, 28 + ci * 2, ol)
		_set_pixel_safe(img, 2, 29 + ci * 2, horn)
		_set_pixel_safe(img, 32, 28 + ci * 2, ol)
		_set_pixel_safe(img, 33, 29 + ci * 2, horn)
	# Chest diamond accents (brighter)
	for py in [22, 26]:
		for px in [12, 16, 20, 24]:
			_set_pixel_safe(img, px, py, hi)
	# Extra body super-highlights
	_set_pixel_safe(img, 12, 12, Color("#FFCDD2"))
	_set_pixel_safe(img, 24, 12, Color("#FFCDD2"))
	_auto_outline(img, ol)
	# Eye glow aura (after outline, only on transparent pixels) — wider
	var glow_c: Color = Color(eye.r, eye.g, eye.b, 0.35)
	var glow_dim: Color = Color(eye.r, eye.g, eye.b, 0.15)
	for ex in [9, 15, 20, 26]:
		for ey in range(15, 21):
			if img.get_pixel(ex, ey).a < 0.01:
				_set_pixel_safe(img, ex, ey, glow_c)
	for ex in [8, 16, 19, 27]:
		for ey in range(15, 21):
			if ex >= 0 and ex < 36 and img.get_pixel(ex, ey).a < 0.01:
				_set_pixel_safe(img, ex, ey, glow_dim)
	return ImageTexture.create_from_image(img)


func _create_enemy_ranged() -> ImageTexture:
	var img: Image = _new_image(18, 18)
	var cx: int = 9
	var ol: Color = Color("#B8860B")
	var sh: Color = Color("#DAA520")
	var base: Color = Color("#FFC107")
	var hi: Color = Color("#FFE082")
	# Tapered robe body (A-shape)
	_fill_rows(img, cx, 3, [2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7, 5], base)
	_shade_body(img, base, sh, hi)
	# Robe fabric texture — subtle vertical stripes
	for ry in range(8, 15):
		for rx in [5, 8, 11]:
			if rx >= cx - (ry - 3) and rx <= cx + (ry - 3):
				_set_pixel_safe(img, rx, ry, sh)
	# Robe body gradient — darker at bottom hem
	for rx in range(3, 15):
		if img.get_pixel(rx, 14).a > 0.5:
			_set_pixel_safe(img, rx, 14, sh)
		if img.get_pixel(rx, 13).a > 0.5:
			_set_pixel_safe(img, rx, 13, sh)
	# Hood peak
	_set_pixel_safe(img, 9, 1, ol)
	_set_pixel_safe(img, 9, 2, ol)
	_set_pixel_safe(img, 8, 2, ol)
	# Hood shading — darker edges
	_set_pixel_safe(img, 7, 3, sh)
	_set_pixel_safe(img, 11, 3, sh)
	_set_pixel_safe(img, 7, 4, sh)
	_set_pixel_safe(img, 11, 4, sh)
	# Hood shadow (face area)
	_fill_rect(img, 6, 5, 5, 3, Color("#5D4037"))
	# Face shadow gradient — lighter center
	_set_pixel_safe(img, 8, 5, Color("#6D4C41"))
	_set_pixel_safe(img, 9, 5, Color("#6D4C41"))
	# Glowing yellow eyes in shadow
	_set_pixel_safe(img, 7, 6, ENEMY_BOSS_EYE)
	_set_pixel_safe(img, 10, 6, ENEMY_BOSS_EYE)
	# Eye glint
	_set_pixel_safe(img, 7, 5, Color(1.0, 1.0, 0.8, 0.4))
	_set_pixel_safe(img, 10, 5, Color(1.0, 1.0, 0.8, 0.4))
	# Belt with buckle
	_draw_line_h(img, 5, 13, 10, ol)
	_set_pixel_safe(img, 9, 10, hi)
	# Robe bottom trim
	_draw_line_h(img, 3, 14, 15, ol)
	_set_pixel_safe(img, 4, 16, ol)
	_set_pixel_safe(img, 13, 16, ol)
	# Staff (to the right)
	var staff_c: Color = Color("#6D4C41")
	var staff_hi: Color = Color("#8D6E63")
	_draw_line_v(img, 15, 1, 16, staff_c)
	# Staff wood grain highlight
	_set_pixel_safe(img, 15, 5, staff_hi)
	_set_pixel_safe(img, 15, 9, staff_hi)
	_set_pixel_safe(img, 15, 13, staff_hi)
	_set_pixel_safe(img, 15, 17, Color("#4E342E"))
	# Orb on top of staff — larger glow
	var orb: Color = Color("#E040FB")
	_fill_rect(img, 14, 0, 3, 2, orb)
	_set_pixel_safe(img, 14, 0, Color("#F8BBD0"))
	_set_pixel_safe(img, 15, 0, Color("#F3E5F5"))
	_auto_outline(img, ol)
	# Orb glow (after outline) — wider aura
	var orb_glow: Color = Color(orb.r, orb.g, orb.b, 0.3)
	var orb_dim: Color = Color(orb.r, orb.g, orb.b, 0.15)
	for gx in [13, 17]:
		for gy in range(0, 3):
			if gx >= 0 and gx < 18 and img.get_pixel(gx, gy).a < 0.01:
				_set_pixel_safe(img, gx, gy, orb_glow)
	for gx in [12, 17]:
		for gy in range(0, 4):
			if gx >= 0 and gx < 18 and gy < 18 and img.get_pixel(gx, gy).a < 0.01:
				_set_pixel_safe(img, gx, gy, orb_dim)
	# Eye glow aura in face shadow
	for gx in [6, 11]:
		if img.get_pixel(gx, 6).a < 0.01:
			_set_pixel_safe(img, gx, 6, Color(ENEMY_BOSS_EYE.r, ENEMY_BOSS_EYE.g, ENEMY_BOSS_EYE.b, 0.2))
	return ImageTexture.create_from_image(img)


# 画左半边并镜像。铁卫用金色弯角和甲胄，祭司用冰蓝兜帽和悬浮火种。
const RAM_HALF := [
	"..oo........", ".owa.......o", ".owao....ooa", ".owro..oowwa",
	".owao.owsssa", ".oawooawhhhr", "..oawaohhosa", "...oraoosssa",
	"....oohhoooo", "..oooohhwcoo", ".oawwoosocco", "oaaarohsoooo",
	"orarroohhhhr", "orrroorrossr", ".oooohawhooa", ".oshoorraaow",
	".ohoorroowha", "..oooossoooo", "....ohhsooro", "...ohsso.oro",
	"...oooo...oo",
]
const ORACLE_HALF := [
	"...........o", "..........oc", ".........ocw", "........obcc",
	"........obww", ".......obcwc", "......obwwca", ".....ocwcbaa",
	".....ocbooah", "....ocbooooh", "..o.ocbocwoo", ".oc.obboocwo",
	".owo.obboooo", "occbo.owwoob", "occo.obccwob", ".oo.oobbccwa",
	".ocobcboobaw", ".ocbcpo.obbo", "..obo..obcbo", ".....ooccboo",
	".....ocbbo..", ".....obo....",
]


func _elite_texture(rows: Array) -> ImageTexture:
	var colors := {"o":"201630", "w":"fffce6", "a":"ffbf3f", "r":"d8562f", "s":"524565",
		"h":"adb3d8", "c":"58edff", "b":"3c7edc", "p":"8e54e9"}
	var width: int = rows[0].length()
	var img := _new_image(width * 2, rows.size())
	for y in rows.size():
		for x in width:
			var key: String = rows[y][x]
			if colors.has(key):
				var color := Color(colors[key])
				img.set_pixel(x, y, color)
				img.set_pixel(width * 2 - x - 1, y, color)
	return ImageTexture.create_from_image(img)


func _create_enemy_elite() -> ImageTexture:
	var img: Image = _new_image(22, 22)
	var cx: int = 11
	var ol: Color = Color("#006064")
	var sh: Color = Color("#00838F")
	var base: Color = Color("#00BCD4")
	var hi: Color = Color("#80DEEA")
	var crown: Color = ENEMY_BOSS_HORN
	var crown_gem: Color = ENEMY_BASIC_EYE
	_fill_rows(img, cx, 6, [4, 6, 7, 8, 9, 9, 9, 9, 8, 7, 6, 5, 4], base)
	_shade_body(img, base, sh, hi)
	# Body shimmer highlights
	var super_hi: Color = Color("#B2EBF2")
	_set_pixel_safe(img, 9, 8, super_hi)
	_set_pixel_safe(img, 13, 8, super_hi)
	_set_pixel_safe(img, 10, 12, super_hi)
	_set_pixel_safe(img, 12, 16, super_hi)
	# Crown — 3 spikes with gems
	_fill_rect(img, 5, 5, 12, 2, crown)
	_draw_line_h(img, 5, 16, 6, ol)
	_set_pixel_safe(img, 6, 4, crown)
	_set_pixel_safe(img, 6, 3, crown)
	_set_pixel_safe(img, 10, 4, crown)
	_set_pixel_safe(img, 11, 4, crown)
	_set_pixel_safe(img, 10, 3, crown)
	_set_pixel_safe(img, 11, 3, crown)
	_set_pixel_safe(img, 10, 2, crown)
	_set_pixel_safe(img, 15, 4, crown)
	_set_pixel_safe(img, 15, 3, crown)
	# Crown golden glints
	var crown_hi: Color = Color("#FFF8E1")
	_set_pixel_safe(img, 7, 5, crown_hi)
	_set_pixel_safe(img, 12, 5, crown_hi)
	_set_pixel_safe(img, 10, 3, crown_hi)
	# Gems on tips — brighter
	_set_pixel_safe(img, 6, 3, crown_gem)
	_set_pixel_safe(img, 10, 2, crown_gem)
	_set_pixel_safe(img, 15, 3, crown_gem)
	# Gem glint pixels
	_set_pixel_safe(img, 6, 2, Color(1.0, 1.0, 1.0, 0.5))
	_set_pixel_safe(img, 15, 2, Color(1.0, 1.0, 1.0, 0.5))
	# Red eyes with white glint
	_fill_rect(img, 7, 10, 3, 2, ENEMY_BASIC_EYE)
	_fill_rect(img, 13, 10, 3, 2, ENEMY_BASIC_EYE)
	_set_pixel_safe(img, 7, 10, Color.WHITE)
	_set_pixel_safe(img, 13, 10, Color.WHITE)
	# Angry eyebrow ridges
	_draw_line_h(img, 7, 9, 9, ol)
	_draw_line_h(img, 13, 15, 9, ol)
	# Mouth with fangs
	_draw_line_h(img, 8, 14, 14, ol)
	_set_pixel_safe(img, 8, 13, ol)
	_set_pixel_safe(img, 14, 13, ol)
	_set_pixel_safe(img, 9, 13, Color.WHITE)
	_set_pixel_safe(img, 13, 13, Color.WHITE)
	# Shoulder plates with highlights
	_fill_rect(img, 1, 9, 3, 4, sh)
	_fill_rect(img, 18, 9, 3, 4, sh)
	_set_pixel_safe(img, 2, 9, hi)
	_set_pixel_safe(img, 19, 9, hi)
	_set_pixel_safe(img, 1, 10, ol)
	_set_pixel_safe(img, 20, 10, ol)
	# Feet with highlight
	_fill_rect(img, 6, 19, 3, 2, ol)
	_fill_rect(img, 13, 19, 3, 2, ol)
	_set_pixel_safe(img, 7, 19, sh)
	_set_pixel_safe(img, 14, 19, sh)
	_auto_outline(img, ol)
	# Aura ring (after outline) — double layer
	var aura: Color = Color(0.0, 0.74, 0.83, 0.22)
	var aura_dim: Color = Color(0.0, 0.74, 0.83, 0.10)
	for y in range(22):
		for x in range(22):
			var dx: float = float(x) - 10.5
			var dy: float = float(y) - 12.0
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 10.5 and d > 9.5 and img.get_pixel(x, y).a < 0.01:
				_set_pixel_safe(img, x, y, aura)
			elif d <= 11.5 and d > 10.5 and img.get_pixel(x, y).a < 0.01:
				_set_pixel_safe(img, x, y, aura_dim)
	# Eye glow after outline
	var eye_glow: Color = Color(ENEMY_BASIC_EYE.r, ENEMY_BASIC_EYE.g, ENEMY_BASIC_EYE.b, 0.2)
	for ex in [6, 10, 12, 16]:
		for ey in range(9, 13):
			if ex >= 0 and ex < 22 and img.get_pixel(ex, ey).a < 0.01:
				_set_pixel_safe(img, ex, ey, eye_glow)
	return ImageTexture.create_from_image(img)


# ---------- 弹丸 ----------

func _create_bullet_normal() -> ImageTexture:
	var img: Image = _new_image(10, 10)
	var cx: float = 4.5
	var cy: float = 4.5
	for y in range(10):
		for x in range(10):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 4.8:
				if d <= 1.2:
					img.set_pixel(x, y, Color(1.0, 1.0, 0.95, 1.0))
				elif d <= 2.0:
					img.set_pixel(x, y, BULLET_NORMAL_CORE)
				elif d <= 2.8:
					img.set_pixel(x, y, BULLET_NORMAL)
				elif d <= 3.5:
					var a: float = lerpf(0.7, 0.25, (d - 2.8) / 0.7)
					img.set_pixel(x, y, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, a))
				else:
					var a: float = lerpf(0.2, 0.06, (d - 3.5) / 1.3)
					img.set_pixel(x, y, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, a))
	img.set_pixel(0, 4, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.1))
	img.set_pixel(0, 5, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.1))
	img.set_pixel(1, 4, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.2))
	img.set_pixel(1, 5, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.2))
	img.set_pixel(1, 3, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.08))
	img.set_pixel(1, 6, Color(BULLET_NORMAL.r, BULLET_NORMAL.g, BULLET_NORMAL.b, 0.08))
	return ImageTexture.create_from_image(img)


func _create_bullet_laser() -> ImageTexture:
	var img: Image = _new_image(16, 8)
	var cx_f: float = 8.0
	var outer_glow: Color = Color(0.9, 0.15, 0.25, 0.12)
	var glow: Color = Color(0.9, 0.2, 0.3, 0.25)
	var mid: Color = Color(1.0, 0.3, 0.35, 0.7)
	for x in range(1, 15):
		var t: float = 1.0 - absf(float(x) - cx_f) / 8.0
		if t <= 0.0:
			continue
		img.set_pixel(x, 0, Color(outer_glow.r, outer_glow.g, outer_glow.b, outer_glow.a * t))
		img.set_pixel(x, 7, Color(outer_glow.r, outer_glow.g, outer_glow.b, outer_glow.a * t))
	for x in range(2, 14):
		var t: float = 1.0 - absf(float(x) - cx_f) / 8.0
		img.set_pixel(x, 1, Color(glow.r, glow.g, glow.b, glow.a * t))
		img.set_pixel(x, 6, Color(glow.r, glow.g, glow.b, glow.a * t))
	for x in range(1, 15):
		var t: float = 1.0 - absf(float(x) - cx_f) / 8.0
		if t <= 0.0:
			continue
		img.set_pixel(x, 2, Color(mid.r, mid.g, mid.b, mid.a * t))
		img.set_pixel(x, 5, Color(mid.r, mid.g, mid.b, mid.a * t))
	for x in range(16):
		var t: float = 1.0 - absf(float(x) - cx_f) / 8.5
		if t <= 0.0:
			continue
		var core_a: float = clampf(t, 0.0, 1.0)
		img.set_pixel(x, 3, Color(BULLET_LASER.r, BULLET_LASER.g, BULLET_LASER.b, core_a))
		img.set_pixel(x, 4, Color(BULLET_LASER.r, BULLET_LASER.g, BULLET_LASER.b, core_a))
	for x in range(5, 11):
		img.set_pixel(x, 3, BULLET_LASER_CORE)
		img.set_pixel(x, 4, BULLET_LASER_CORE)
	for x in range(6, 10):
		img.set_pixel(x, 3, Color(1.0, 0.95, 0.95, 1.0))
		img.set_pixel(x, 4, Color(1.0, 0.95, 0.95, 1.0))
	return ImageTexture.create_from_image(img)


func _create_bullet_rocket() -> ImageTexture:
	var img: Image = _new_image(14, 10)
	var nose: Color = Color(0.6, 0.6, 0.6, 1.0)
	var nose_hi: Color = Color(0.85, 0.85, 0.85, 1.0)
	var nose_tip: Color = Color(0.7, 0.7, 0.7, 1.0)
	var body: Color = BULLET_ROCKET_BODY
	var body_dk: Color = BULLET_ROCKET_DARK
	var body_hi: Color = Color(lerp(body.r, 1.0, 0.3), lerp(body.g, 1.0, 0.3), lerp(body.b, 1.0, 0.3), 1.0)
	var fin: Color = Color(0.45, 0.45, 0.45, 1.0)
	var fin_dk: Color = Color(0.35, 0.35, 0.35, 1.0)
	var flame_r: Color = Color(0.9, 0.15, 0.05, 1.0)
	var flame_o: Color = Color(1.0, 0.45, 0.0, 0.9)
	var flame_y: Color = BULLET_FIRE_INNER
	var flame_w: Color = Color(1.0, 0.95, 0.8, 0.9)
	# Nose cone
	img.set_pixel(11, 4, nose); img.set_pixel(11, 5, nose)
	img.set_pixel(12, 4, nose_hi); img.set_pixel(12, 5, nose_hi)
	img.set_pixel(13, 4, nose_tip); img.set_pixel(13, 5, nose_tip)
	img.set_pixel(10, 3, nose); img.set_pixel(10, 6, nose)
	# Body
	for x in range(5, 11):
		img.set_pixel(x, 3, body_dk)
		img.set_pixel(x, 6, body_dk)
		img.set_pixel(x, 4, body)
		img.set_pixel(x, 5, body)
	for x in range(6, 10):
		img.set_pixel(x, 4, body_hi)
	for x in range(6, 9):
		img.set_pixel(x, 4, Color(1.0, 0.5, 0.15, 1.0))
	# Fins
	img.set_pixel(4, 1, fin_dk); img.set_pixel(4, 8, fin_dk)
	img.set_pixel(4, 2, fin); img.set_pixel(4, 7, fin)
	img.set_pixel(4, 3, fin); img.set_pixel(4, 6, fin)
	img.set_pixel(5, 1, fin); img.set_pixel(5, 8, fin)
	img.set_pixel(5, 2, body_dk); img.set_pixel(5, 7, body_dk)
	img.set_pixel(4, 4, body_dk); img.set_pixel(4, 5, body_dk)
	# Exhaust flame — wider and more layered
	img.set_pixel(3, 4, flame_w); img.set_pixel(3, 5, flame_w)
	img.set_pixel(2, 4, flame_y); img.set_pixel(2, 5, flame_y)
	img.set_pixel(2, 3, flame_o); img.set_pixel(2, 6, flame_o)
	img.set_pixel(1, 4, flame_o); img.set_pixel(1, 5, flame_o)
	img.set_pixel(1, 3, flame_r); img.set_pixel(1, 6, flame_r)
	img.set_pixel(0, 4, flame_r); img.set_pixel(0, 5, flame_r)
	img.set_pixel(0, 3, Color(flame_r.r, flame_r.g, flame_r.b, 0.5))
	img.set_pixel(0, 6, Color(flame_r.r, flame_r.g, flame_r.b, 0.5))
	img.set_pixel(0, 2, Color(flame_r.r, flame_r.g, flame_r.b, 0.2))
	img.set_pixel(0, 7, Color(flame_r.r, flame_r.g, flame_r.b, 0.2))
	img.set_pixel(1, 2, Color(flame_r.r, flame_r.g, flame_r.b, 0.3))
	img.set_pixel(1, 7, Color(flame_r.r, flame_r.g, flame_r.b, 0.3))
	return ImageTexture.create_from_image(img)


func _create_bullet_fire() -> ImageTexture:
	var img: Image = _new_image(12, 12)
	var cx: float = 5.5
	var cy: float = 6.0
	var outer: Color = BULLET_FIRE_OUTER
	var mid_outer: Color = Color(1.0, 0.4, 0.0, 0.9)
	var mid: Color = Color(1.0, 0.55, 0.0, 0.95)
	var mid_inner: Color = Color(1.0, 0.7, 0.15, 1.0)
	var inner: Color = BULLET_FIRE_INNER
	var core: Color = Color(1.0, 1.0, 0.85, 1.0)
	for y in range(12):
		for x in range(12):
			var dx: float = float(x) - cx
			var dy: float = (float(y) - cy) / 1.15
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 5.8:
				if d <= 1.0:
					img.set_pixel(x, y, core)
				elif d <= 1.8:
					img.set_pixel(x, y, inner)
				elif d <= 2.5:
					img.set_pixel(x, y, mid_inner)
				elif d <= 3.2:
					img.set_pixel(x, y, mid)
				elif d <= 4.0:
					img.set_pixel(x, y, mid_outer)
				elif d <= 4.8:
					img.set_pixel(x, y, outer)
				else:
					var a: float = lerpf(0.45, 0.1, (d - 4.8) / 1.0)
					img.set_pixel(x, y, Color(outer.r, outer.g, outer.b, a))
	# Flame wisps — top tongues
	img.set_pixel(5, 0, Color(outer.r, outer.g, outer.b, 0.35))
	img.set_pixel(6, 0, Color(outer.r, outer.g, outer.b, 0.3))
	img.set_pixel(4, 1, Color(outer.r, outer.g, outer.b, 0.6))
	img.set_pixel(5, 1, mid_outer)
	img.set_pixel(6, 1, outer)
	img.set_pixel(7, 1, Color(outer.r, outer.g, outer.b, 0.4))
	# Side wisps
	img.set_pixel(0, 5, Color(outer.r, outer.g, outer.b, 0.2))
	img.set_pixel(0, 6, Color(outer.r, outer.g, outer.b, 0.25))
	img.set_pixel(11, 5, Color(outer.r, outer.g, outer.b, 0.2))
	img.set_pixel(11, 6, Color(outer.r, outer.g, outer.b, 0.18))
	# Bottom wisps
	img.set_pixel(5, 11, Color(outer.r, outer.g, outer.b, 0.3))
	img.set_pixel(6, 11, Color(outer.r, outer.g, outer.b, 0.3))
	return ImageTexture.create_from_image(img)


# ---------- 近战 ----------

func _create_melee_slash() -> ImageTexture:
	var img: Image = _new_image(32, 32)
	var cx: float = 4.0
	var cy: float = 16.0
	var r_outer: float = 26.0
	var r_inner: float = 19.0
	for y in range(32):
		for x in range(32):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			var d: float = sqrt(dx * dx + dy * dy)
			if d > r_outer or d < r_inner or dx < 0:
				continue
			var band_t: float = (d - r_inner) / (r_outer - r_inner)
			var angle: float = atan2(dy, dx)
			var sweep_t: float = clampf((angle + PI) / (2.0 * PI), 0.0, 1.0)
			var alpha: float = 1.0
			if band_t < 0.15 or band_t > 0.85:
				alpha *= 0.5
			alpha *= lerpf(1.0, 0.3, sweep_t)
			var core_dist: float = absf(band_t - 0.5) * 2.0
			if core_dist < 0.4:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
			elif core_dist < 0.7:
				img.set_pixel(x, y, Color(0.85, 0.92, 1.0, alpha * 0.85))
			else:
				img.set_pixel(x, y, Color(0.7, 0.8, 1.0, alpha * 0.6))
	return ImageTexture.create_from_image(img)


# ---------- 掉落 ----------

func _create_drop_material() -> ImageTexture:
	var img: Image = _new_image(12, 12)
	var base: Color = Color("#FFA000")
	var sh: Color = Color("#C68400")
	var hi: Color = Color("#FFE066")
	var ol: Color = Color("#8B6000")
	_fill_circle(img, 5.5, 5.5, 5.0, base)
	_shade_body(img, base, sh, hi)
	# Cross emblem
	_draw_line_v(img, 5, 3, 8, ol)
	_draw_line_v(img, 6, 3, 8, ol)
	_draw_line_h(img, 3, 8, 5, ol)
	# Highlight
	_set_pixel_safe(img, 3, 3, Color.WHITE)
	_set_pixel_safe(img, 4, 3, hi)
	_set_pixel_safe(img, 3, 4, hi)
	_auto_outline(img, ol)
	return ImageTexture.create_from_image(img)


func _create_drop_xp() -> ImageTexture:
	var img: Image = _new_image(12, 12)
	var base: Color = Color("#1E88E5")
	var sh: Color = Color("#0D47A1")
	var hi: Color = Color("#90CAF9")
	var ol: Color = Color("#0A3977")
	_fill_rows(img, 6, 1, [1, 2, 3, 4, 5, 5, 4, 3, 2, 1], base)
	_shade_body(img, base, sh, hi)
	_fill_rect(img, 5, 5, 2, 2, Color("#E3F2FD"))
	_auto_outline(img, ol)
	return ImageTexture.create_from_image(img)


# ---------- 武器图标 (16×16 → expanded to 20×20) ----------

# High-contrast 16px silhouettes with a common edge, steel, brass and leather palette.
const ARMORY_ICONS := {
	"rivet_gun": [
		"....hh.....aw...",
		"..wwsswwwwwws...",
		".waaaarssssshh..",
		"warrraahhhwwwwws",
		"hhoaoraosssssooo",
		"shhhhhssssosss..",
		".ossssoooo.ra...",
		"..sbbh.o.o.ra...",
		"..scco.ooo.raa..",
		"..scco.....raa..",
		".hsboo.....ooo..",
		".sssoo..........",
		".oooo...........",
	],
	"impact_drill": [
		"....aaar........",
		"..waarrro.......",
		".wahrraash......",
		"hawwrrraosha....",
		"haorraaasohwhh..",
		"haorraaasoshwhwh",
		"harrraaasowhhso.",
		"shaaaaaaoohso...",
		".osaassoos......",
		"..hccs..o.......",
		"..hccs.oo.......",
		"..sbbs.oo.......",
		".haaaars........",
		".srrrrro........",
	],
	"shotgun": [
		".............aa.",
		".....oo......ao.",
		"...hwwwwwwwwwwws",
		"..osssssssssssoo",
		"..odddssssssssso",
		".aasshhhaaaaahoo",
		"arrrdoosrrrrro..",
		"rrd..soo.dddd...",
		"dd...ooo........",
	],
	"twin_fang": [
		".ww..........ww.",
		".wsh........hsw.",
		".wswh......hwsw.",
		"..wswh....hwsw..",
		"...wswh..hwsw...",
		"....wswhhwsw....",
		".....wswwsw.....",
		"......wwsw......",
		"....ahwswswa....",
		"....aow..woa....",
		"...rdhaa..adr...",
		"..rd..a..aa.dr..",
		".ar..........ra.",
		".a............a.",
	],
	"riot_shield": [
		"......wwww......",
		"...wwwaaaaww....",
		".wwahhhhhhhaww..",
		".whbssssssssahw.",
		".whbsccssccsahw.",
		".whbssssssssahw.",
		".whbsssaasssahw.",
		".whbssaaaassahw.",
		".whbsaassaasahw.",
		"..whbssssssahw..",
		"..shhsssssshs...",
		"...shhbbbbhs....",
		"....sshhwhs.....",
		"......sshs......",
		".......ss.......",
	],
	"frost_bell": [
		"......aaaa......",
		".....ar..ra.....",
		".....hwwwwh.....",
		"....wccccccs....",
		"...wccbcccbbs...",
		"...wccbcwcbbh...",
		"...hccwwwwwbh...",
		"...hccbcwcbbh...",
		"..hcccbccbbbbh..",
		"..hbbbbbbbbbbh..",
		".awwaaaaaaaaaar.",
		".rrrrrrrrrrrrrr.",
		"......haa.......",
		".......rr.......",
	],
	"tesla_coil": [
		"......wwww......",
		"..c..hccccp..c..",
		".cc..hcbbpp..cc.",
		"c....hcpppp....c",
		".cc...pppp...cc.",
		"..c....hh....c..",
		".c..waaaaaar..c.",
		"....rrrrrrrr....",
		"......chhs......",
		"....waaaaaar....",
		"....rrrrrrrr....",
		"......chhs......",
		"...hhhhhhhhhh...",
		"..sbbssccssbbs..",
		"..oooooooooooo..",
	],
}

func _gear_texture(rows: Array) -> ImageTexture:
	var img := _new_image(16, 16)
	var colors := {"h":"9abddd", "w":"fff5db", "s":"59688f", "o":"26213d", "a":"ffd56b",
		"r":"de7045", "d":"8e4548", "b":"4162b2", "c":"62eeff", "p":"955cf1"}
	var top := floori((16 - rows.size()) / 2.0)
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if colors.has(key):
				img.set_pixel(x, y + top, Color(colors[key]))
	return ImageTexture.create_from_image(img)


func _ball(side: int) -> ImageTexture:
	var img := _new_image(side, side)
	var mid := (side - 1) * 0.5
	_fill_circle(img, mid, mid, mid, Color("a32a65"))
	_fill_circle(img, mid, mid - 1, mid - 1, Color("ff5774"))
	for y in side:
		for x in side:
			if img.get_pixel(x, y).a > 0 and absf(y + 0.62 * x - mid * 1.65) < side * 0.12:
				img.set_pixel(x, y, Color("ffe380"))
	_fill_circle(img, mid * 0.62, mid * 0.48, mid * 0.24, Color("fff6da"))
	return ImageTexture.create_from_image(img)


func _create_icon_fist() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 4, 5, 8, 7, ICON_FIST)
	for x in range(4, 12):
		img.set_pixel(x, 4, ICON_FIST_DARK)
		img.set_pixel(x, 12, ICON_FIST_DARK)
	for y in range(4, 13):
		img.set_pixel(3, y, ICON_FIST_DARK)
		img.set_pixel(12, y, ICON_FIST_DARK)
	img.set_pixel(5, 7, ICON_FIST_DARK)
	img.set_pixel(7, 7, ICON_FIST_DARK)
	img.set_pixel(9, 7, ICON_FIST_DARK)
	_fill_rect(img, 1, 8, 3, 3, ICON_FIST)
	img.set_pixel(0, 8, ICON_FIST_DARK)
	img.set_pixel(0, 10, ICON_FIST_DARK)
	img.set_pixel(1, 7, ICON_FIST_DARK)
	img.set_pixel(2, 7, ICON_FIST_DARK)
	img.set_pixel(3, 7, ICON_FIST_DARK)
	img.set_pixel(1, 11, ICON_FIST_DARK)
	img.set_pixel(2, 11, ICON_FIST_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_pistol() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 4, 6, 9, 3, ICON_PISTOL_BODY)
	for x in range(4, 13):
		img.set_pixel(x, 5, ICON_PISTOL_DARK)
		img.set_pixel(x, 9, ICON_PISTOL_DARK)
	img.set_pixel(13, 6, ICON_PISTOL_DARK)
	img.set_pixel(13, 7, ICON_PISTOL_DARK)
	img.set_pixel(13, 8, ICON_PISTOL_DARK)
	_fill_rect(img, 5, 9, 4, 5, ICON_PISTOL_BODY)
	for y in range(9, 14):
		img.set_pixel(4, y, ICON_PISTOL_DARK)
		img.set_pixel(9, y, ICON_PISTOL_DARK)
	for x in range(5, 9):
		img.set_pixel(x, 14, ICON_PISTOL_DARK)
	_fill_rect(img, 4, 6, 8, 1, Color("fff1cf"))
	_fill_rect(img, 5, 10, 2, 4, Color("de9156"))
	img.set_pixel(11, 5, ICON_PISTOL_DARK)
	img.set_pixel(7, 10, ICON_PISTOL_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_sword() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	for i in range(11):
		var x: int = 2 + i
		var y: int = 13 - i
		img.set_pixel(x, y, ICON_SWORD_BLADE)
		_set_pixel_safe(img, x, y - 1, ICON_SWORD_BLADE)
		_set_pixel_safe(img, x + 1, y, INK)
		_set_pixel_safe(img, x, y + 1, INK)
	img.set_pixel(13, 1, ICON_SWORD_BLADE)
	img.set_pixel(14, 1, ICON_SWORD_BLADE)
	img.set_pixel(13, 2, ICON_SWORD_BLADE)
	img.set_pixel(1, 12, ICON_SWORD_HILT)
	img.set_pixel(2, 12, ICON_SWORD_HILT)
	img.set_pixel(3, 13, ICON_SWORD_HILT)
	img.set_pixel(4, 14, ICON_SWORD_HILT)
	img.set_pixel(2, 14, ICON_SWORD_HILT)
	img.set_pixel(1, 13, ICON_SWORD_HILT)
	img.set_pixel(1, 14, ICON_SWORD_HILT)
	img.set_pixel(0, 15, ICON_SWORD_HILT)
	img.set_pixel(1, 15, ICON_SWORD_HILT)
	return ImageTexture.create_from_image(img)


func _create_icon_wrench() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	for i in range(9):
		var x: int = 5 + i
		var y: int = 11 - i
		img.set_pixel(x, y, ICON_WRENCH_BODY)
		_set_pixel_safe(img, x + 1, y, ICON_WRENCH_BODY)
		_set_pixel_safe(img, x, y + 1, ICON_WRENCH_DARK)
	_fill_rect(img, 2, 11, 4, 4, ICON_WRENCH_BODY)
	img.set_pixel(3, 11, ICON_WRENCH_DARK)
	img.set_pixel(2, 12, ICON_WRENCH_DARK)
	img.set_pixel(2, 13, ICON_WRENCH_DARK)
	img.set_pixel(2, 11, COL_TRANSPARENT)
	img.set_pixel(5, 14, COL_TRANSPARENT)
	_fill_rect(img, 12, 1, 3, 3, ICON_WRENCH_BODY)
	img.set_pixel(12, 1, ICON_WRENCH_DARK)
	img.set_pixel(14, 3, ICON_WRENCH_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_knife() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	for i in range(7):
		var x: int = 5 + i
		var y: int = 10 - i
		_set_pixel_safe(img, x, y, ICON_KNIFE_BLADE)
		_set_pixel_safe(img, x + 1, y, ICON_KNIFE_BLADE)
		_set_pixel_safe(img, x + 1, y - 1, Color.WHITE)
	_set_pixel_safe(img, 12, 3, ICON_KNIFE_BLADE)
	_set_pixel_safe(img, 13, 2, ICON_KNIFE_BLADE)
	_set_pixel_safe(img, 3, 11, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 4, 11, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 5, 11, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 6, 12, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 2, 12, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 3, 12, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 2, 13, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 1, 13, ICON_KNIFE_HILT)
	_set_pixel_safe(img, 1, 14, ICON_KNIFE_HILT)
	return ImageTexture.create_from_image(img)


func _create_icon_spear() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	for i in range(11):
		var x: int = 1 + i
		var y: int = 14 - i
		_set_pixel_safe(img, x, y, ICON_SPEAR_SHAFT)
		_set_pixel_safe(img, x + 1, y, ICON_SPEAR_SHAFT)
		_set_pixel_safe(img, x, y + 1, ICON_SPEAR_DARK)
	_set_pixel_safe(img, 12, 3, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 13, 2, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 14, 1, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 13, 3, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 14, 2, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 12, 4, ICON_SPEAR_TIP)
	_set_pixel_safe(img, 0, 14, ICON_SPEAR_DARK)
	_set_pixel_safe(img, 1, 15, ICON_SPEAR_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_hammer() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 3, 2, 10, 4, ICON_HAMMER_HEAD)
	for x in range(3, 13):
		img.set_pixel(x, 1, ICON_HAMMER_DARK)
		img.set_pixel(x, 6, ICON_HAMMER_DARK)
	for y in range(2, 6):
		img.set_pixel(2, y, ICON_HAMMER_DARK)
		img.set_pixel(13, y, ICON_HAMMER_DARK)
	for x in range(4, 12):
		img.set_pixel(x, 3, ICON_HAMMER_DARK)
	_fill_rect(img, 7, 6, 2, 9, ICON_HAMMER_SHAFT)
	for y in range(6, 15):
		img.set_pixel(6, y, ICON_HAMMER_DARK)
		img.set_pixel(9, y, ICON_HAMMER_DARK)
	_set_pixel_safe(img, 6, 14, ICON_HAMMER_DARK)
	_set_pixel_safe(img, 9, 14, ICON_HAMMER_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_circular_saw() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	var cx: float = 7.5
	var cy: float = 7.5
	for ang_i in range(12):
		var a: float = (TAU * float(ang_i)) / 12.0
		var tx: int = int(round(cx + cos(a) * 7.0))
		var ty: int = int(round(cy + sin(a) * 7.0))
		_set_pixel_safe(img, tx, ty, ICON_SAW_DARK)
	for y in range(16):
		for x in range(16):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			var d2: float = dx * dx + dy * dy
			if d2 <= 36.0:
				if d2 >= 25.0:
					img.set_pixel(x, y, ICON_SAW_DARK)
				elif d2 <= 4.0:
					img.set_pixel(x, y, ICON_SAW_CORE)
				else:
					img.set_pixel(x, y, ICON_SAW_BODY)
	img.set_pixel(7, 7, ICON_SAW_DARK)
	img.set_pixel(8, 7, ICON_SAW_DARK)
	for i in range(1, 5):
		img.set_pixel(int(cx) + i - 1, int(cy) - i + 1, ICON_SAW_DARK)
		img.set_pixel(int(cx) - i, int(cy) + i - 1, ICON_SAW_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_revolver() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 7, 6, 6, 3, ICON_REVOLVER_BODY)
	for x in range(7, 13):
		img.set_pixel(x, 5, ICON_REVOLVER_DARK)
		img.set_pixel(x, 9, ICON_REVOLVER_DARK)
	img.set_pixel(13, 6, ICON_REVOLVER_DARK)
	img.set_pixel(13, 7, ICON_REVOLVER_DARK)
	img.set_pixel(13, 8, ICON_REVOLVER_DARK)
	for y in range(4, 11):
		for x in range(3, 10):
			var dx: float = float(x) - 6.0
			var dy: float = float(y) - 7.0
			var d2: float = dx * dx + dy * dy
			if d2 <= 9.0:
				if d2 >= 6.25:
					img.set_pixel(x, y, ICON_REVOLVER_DARK)
				else:
					img.set_pixel(x, y, ICON_REVOLVER_BODY)
	img.set_pixel(6, 5, ICON_REVOLVER_DARK)
	img.set_pixel(8, 7, ICON_REVOLVER_DARK)
	img.set_pixel(6, 9, ICON_REVOLVER_DARK)
	img.set_pixel(4, 7, ICON_REVOLVER_DARK)
	_fill_rect(img, 5, 9, 4, 5, ICON_REVOLVER_GRIP)
	for y in range(9, 14):
		img.set_pixel(4, y, ICON_REVOLVER_DARK)
		img.set_pixel(9, y, ICON_REVOLVER_DARK)
	for x in range(5, 9):
		img.set_pixel(x, 14, ICON_REVOLVER_DARK)
	_fill_rect(img, 8, 6, 5, 1, Color("f3f6ea"))
	_fill_rect(img, 5, 6, 2, 2, Color("ffcc63"))
	img.set_pixel(11, 5, ICON_REVOLVER_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_smg() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 2, 5, 12, 3, ICON_SMG_BODY)
	for x in range(2, 14):
		img.set_pixel(x, 4, ICON_SMG_LIGHT)
	for x in range(2, 14):
		img.set_pixel(x, 8, ICON_SMG_LIGHT)
	img.set_pixel(14, 6, ICON_SMG_BODY)
	img.set_pixel(14, 7, ICON_SMG_BODY)
	img.set_pixel(15, 6, ICON_SMG_LIGHT)
	_fill_rect(img, 7, 8, 3, 5, ICON_SMG_BODY)
	img.set_pixel(6, 9, ICON_SMG_LIGHT)
	img.set_pixel(10, 9, ICON_SMG_LIGHT)
	img.set_pixel(7, 13, ICON_SMG_LIGHT)
	img.set_pixel(9, 13, ICON_SMG_LIGHT)
	_fill_rect(img, 3, 8, 3, 4, ICON_SMG_BODY)
	img.set_pixel(2, 9, ICON_SMG_LIGHT)
	img.set_pixel(2, 11, ICON_SMG_LIGHT)
	img.set_pixel(3, 12, ICON_SMG_LIGHT)
	_fill_rect(img, 4, 5, 7, 1, Color("f7f0de"))
	_fill_rect(img, 7, 11, 3, 2, Color("e59155"))
	img.set_pixel(11, 3, ICON_SMG_BODY)
	img.set_pixel(11, 4, ICON_SMG_LIGHT)
	return ImageTexture.create_from_image(img)


func _create_icon_laser_gun() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 4, 6, 9, 3, ICON_LASER_BODY)
	for x in range(4, 13):
		img.set_pixel(x, 5, ICON_LASER_DARK)
		img.set_pixel(x, 9, ICON_LASER_DARK)
	img.set_pixel(13, 6, ICON_LASER_GLOW)
	img.set_pixel(13, 7, ICON_LASER_GLOW)
	img.set_pixel(13, 8, ICON_LASER_GLOW)
	img.set_pixel(14, 7, ICON_LASER_GLOW)
	for x in range(5, 12):
		img.set_pixel(x, 7, ICON_LASER_GLOW)
	_fill_rect(img, 6, 3, 4, 2, ICON_LASER_BODY)
	img.set_pixel(7, 2, ICON_LASER_GLOW)
	img.set_pixel(8, 2, ICON_LASER_GLOW)
	img.set_pixel(5, 4, ICON_LASER_DARK)
	img.set_pixel(10, 4, ICON_LASER_DARK)
	_fill_rect(img, 5, 9, 4, 5, ICON_LASER_BODY)
	for y in range(9, 14):
		img.set_pixel(4, y, ICON_LASER_DARK)
		img.set_pixel(9, y, ICON_LASER_DARK)
	for x in range(5, 9):
		img.set_pixel(x, 14, ICON_LASER_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_rocket_launcher() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 2, 7, 11, 4, ICON_ROCKET_BODY)
	for x in range(2, 13):
		img.set_pixel(x, 6, ICON_ROCKET_DARK)
		img.set_pixel(x, 11, ICON_ROCKET_DARK)
	img.set_pixel(2, 7, ICON_ROCKET_DARK)
	img.set_pixel(2, 10, ICON_ROCKET_DARK)
	img.set_pixel(13, 6, ICON_ROCKET_DARK)
	img.set_pixel(13, 7, ICON_ROCKET_DARK)
	img.set_pixel(13, 10, ICON_ROCKET_DARK)
	img.set_pixel(13, 11, ICON_ROCKET_DARK)
	img.set_pixel(13, 8, ICON_ROCKET_BODY)
	img.set_pixel(13, 9, ICON_ROCKET_BODY)
	img.set_pixel(14, 8, ICON_ROCKET_DARK)
	img.set_pixel(14, 9, ICON_ROCKET_DARK)
	_fill_rect(img, 5, 4, 5, 2, ICON_ROCKET_DARK)
	img.set_pixel(5, 6, ICON_ROCKET_DARK)
	img.set_pixel(9, 6, ICON_ROCKET_DARK)
	img.set_pixel(11, 8, ICON_ROCKET_TIP)
	img.set_pixel(11, 9, ICON_ROCKET_TIP)
	img.set_pixel(12, 8, ICON_ROCKET_TIP)
	img.set_pixel(12, 9, ICON_ROCKET_TIP)
	_fill_rect(img, 4, 11, 3, 3, ICON_ROCKET_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_flamethrower() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 2, 6, 8, 3, ICON_FLAME_BODY)
	for x in range(2, 10):
		img.set_pixel(x, 5, ICON_FLAME_DARK)
		img.set_pixel(x, 9, ICON_FLAME_DARK)
	img.set_pixel(2, 6, ICON_FLAME_DARK)
	img.set_pixel(2, 8, ICON_FLAME_DARK)
	_fill_rect(img, 4, 3, 3, 2, ICON_FLAME_DARK)
	img.set_pixel(4, 5, ICON_FLAME_DARK)
	img.set_pixel(6, 5, ICON_FLAME_DARK)
	img.set_pixel(10, 6, ICON_FLAME_DARK)
	img.set_pixel(10, 8, ICON_FLAME_DARK)
	img.set_pixel(10, 7, ICON_FLAME_BODY)
	img.set_pixel(11, 7, ICON_FLAME_FIRE)
	img.set_pixel(12, 6, ICON_FLAME_FIRE)
	img.set_pixel(12, 7, ICON_FLAME_TIP)
	img.set_pixel(12, 8, ICON_FLAME_FIRE)
	img.set_pixel(13, 7, ICON_FLAME_FIRE)
	img.set_pixel(13, 6, ICON_FLAME_TIP)
	img.set_pixel(14, 7, ICON_FLAME_TIP)
	img.set_pixel(13, 8, ICON_FLAME_FIRE)
	_fill_rect(img, 3, 9, 3, 4, ICON_FLAME_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_crossbow() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	for y in range(2, 14):
		img.set_pixel(3, y, ICON_CROSSBOW_WOOD)
		img.set_pixel(2, y, ICON_CROSSBOW_DARK)
	img.set_pixel(4, 2, ICON_CROSSBOW_WOOD)
	img.set_pixel(4, 13, ICON_CROSSBOW_WOOD)
	img.set_pixel(4, 1, ICON_CROSSBOW_DARK)
	img.set_pixel(4, 14, ICON_CROSSBOW_DARK)
	_fill_rect(img, 4, 7, 8, 2, ICON_CROSSBOW_WOOD)
	for x in range(4, 12):
		img.set_pixel(x, 6, ICON_CROSSBOW_DARK)
		img.set_pixel(x, 9, ICON_CROSSBOW_DARK)
	img.set_pixel(12, 7, ICON_CROSSBOW_DARK)
	img.set_pixel(12, 8, ICON_CROSSBOW_DARK)
	img.set_pixel(4, 4, ICON_CROSSBOW_STRING)
	img.set_pixel(4, 11, ICON_CROSSBOW_STRING)
	img.set_pixel(5, 5, ICON_CROSSBOW_STRING)
	img.set_pixel(5, 10, ICON_CROSSBOW_STRING)
	for x in range(6, 13):
		img.set_pixel(x, 7, ICON_CROSSBOW_STRING)
	img.set_pixel(13, 7, ICON_CROSSBOW_STRING)
	img.set_pixel(14, 7, ICON_CROSSBOW_DARK)
	img.set_pixel(8, 10, ICON_CROSSBOW_DARK)
	img.set_pixel(8, 11, ICON_CROSSBOW_DARK)
	_fill_rect(img, 7, 11, 3, 3, ICON_CROSSBOW_WOOD)
	img.set_pixel(7, 14, ICON_CROSSBOW_DARK)
	img.set_pixel(9, 14, ICON_CROSSBOW_DARK)
	return ImageTexture.create_from_image(img)


func _create_icon_torch() -> ImageTexture:
	var img: Image = _new_image(16, 16)
	_fill_rect(img, 7, 8, 2, 7, ICON_TORCH_HANDLE)
	img.set_pixel(6, 8, ICON_TORCH_DARK)
	img.set_pixel(9, 8, ICON_TORCH_DARK)
	for y in range(8, 15):
		img.set_pixel(6, y, ICON_TORCH_DARK)
		img.set_pixel(9, y, ICON_TORCH_DARK)
	_fill_rect(img, 6, 7, 4, 1, ICON_TORCH_DARK)
	for y in range(1, 8):
		for x in range(4, 12):
			var dx: float = float(x) - 7.5
			var dy: float = (float(y) - 4.0) * 1.1
			var d2: float = dx * dx + dy * dy
			if d2 <= 9.0:
				if d2 <= 2.5:
					img.set_pixel(x, y, ICON_TORCH_FLAME_TIP)
				else:
					img.set_pixel(x, y, ICON_TORCH_FLAME)
	img.set_pixel(7, 0, ICON_TORCH_FLAME)
	img.set_pixel(8, 0, ICON_TORCH_FLAME)
	img.set_pixel(7, 1, ICON_TORCH_FLAME_TIP)
	img.set_pixel(5, 7, ICON_TORCH_FLAME)
	img.set_pixel(10, 7, ICON_TORCH_FLAME)
	return ImageTexture.create_from_image(img)

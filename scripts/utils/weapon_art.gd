extends RefCounted

const IDS: Array[String] = ["fist", "knife", "sword", "spear", "hammer", "circular_saw", "twin_fang",
	"riot_shield", "pistol", "revolver", "smg", "laser_gun", "rocket_launcher", "flamethrower",
	"crossbow", "shotgun", "rubber_ball", "wrench", "torch", "frost_bell", "tesla_coil",
	"rivet_gun", "impact_drill", "snow_claw", "fetch_disc", "snowball", "spring_bone",
	"chain_leash", "whistle_dart", "ember_kite", "coil_hook",
	"moon_fang", "star_bow", "storm_lantern", "gear_hound"]
const STEEL := "bfd8e8"
const DARK := "53668a"
const GOLD := "ffbc46"
const WOOD := "c87546"
const ICE := "76f2ff"


static func create(id: String) -> ImageTexture:
	var body := _art(id)
	if body.is_empty():
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><g stroke-linejoin="round" stroke-linecap="round">%s</g></svg>' % body
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _p(d: String, color: String, width := 5) -> String:
	return '<path d="%s" fill="#%s" stroke="#281d37" stroke-width="%d"/>' % [d, color, width]


static func _line(d: String, color := "fff6dc", width := 4) -> String:
	return '<path d="%s" fill="none" stroke="#%s" stroke-width="%d"/>' % [d, color, width]


static func _dot(x: int, y: int, r: int, color: String, width := 4) -> String:
	return '<circle cx="%d" cy="%d" r="%d" fill="#%s" stroke="#281d37" stroke-width="%d"/>' % [x, y, r, color, width]


# 掌心朝上。战斗和预览里同一张爪垫跟着腕关节转动。
static func _paw(snow: bool) -> String:
	var pads := "70d5ff" if snow else "ff8385"
	var fur := "e1f8ff" if snow else "ffdf9f"
	var claws := "a3efff" if snow else "fff9e2"
	var palm := _p("M17 60Q2 50 12 35Q17 28 24 29Q29 10 47 21Q63 9 71 28Q89 27 87 47L79 62Q75 86 48 86Q20 86 17 60Z",fur)
	for x in [19, 38, 58, 77]:
		var y := 45 if x in [19, 77] else 33
		palm += _p("M%d %dl6 -15l7 15Z" % [x-6, y-9],claws,3)
		palm += _dot(x,y,8,pads,3)
	palm += _p("M28 64Q43 38 56 49Q74 63 67 72Q61 78 48 73Q32 81 28 70Z",pads,4)
	if snow:
		palm += _line("M48 52V70M40 56L56 66M40 66L56 56","ffffff",3)
		palm += _p("M7 66L14 61L17 51L21 62L28 65L20 69L17 79L14 69Z",ICE,3)
	else:
		palm += _line("M37 63Q41 57 46 56","ffd1ad")
	return palm


static func _art(id: String) -> String:
	match id:
		"fist", "snow_claw":
			return _paw(id == "snow_claw")
		"fetch_disc":
			return _p("M11 54Q26 19 78 22L88 37Q91 55 43 69Q14 78 8 62Z","18835b") \
				+ _p("M10 56C8 36 68 9 80 24C96 44 20 72 10 56Z","b6f752") \
				+ _p("M26 47Q38 29 67 29Q52 45 26 47Z","399967",3) + _line("M23 39Q44 21 63 21","f4ffbc") \
				+ _line("M11 78L29 76M44 85L68 71","c0fa77",5)
		"snowball":
			return _p("M11 48Q11 26 30 23Q38 9 55 15Q75 14 80 35Q96 50 80 67Q75 84 58 83Q43 92 30 81Q7 76 11 48Z","9bd6ff") \
				+ _p("M16 52Q11 30 32 25Q40 13 55 18Q78 15 78 40Q84 55 68 59Q63 72 44 65Q23 70 16 52Z","fff8e8",0) \
				+ _line("M31 50Q50 48 59 33M30 38Q41 33 42 26M46 58Q59 55 65 45","c4e5ff",5) \
				+ _dot(16,21,7,"fbffff",3) + _dot(82,78,6,"fbffff",3) + _dot(70,65,4,"fbffff",0)
		"spring_bone":
			var coil := "M21 48L29 31L37 65L45 31L53 65L61 48"
			return _line(coil,"281d37",12) + _line(coil,STEEL,6) + _p("M8 29H23V67H8Z","ff8444") \
				+ _p("M62 35C46 29 52 8 67 16C81 6 92 26 79 35V61C92 70 81 90 67 80C52 88 46 67 62 61Z","ffedc6") \
				+ _line("M68 33V58","ffffff",5) + _line("M13 36V46",GOLD)
		"knife":
			return _p("M26 55L74 12L84 10Q81 48 45 68Z",STEEL) + _p("M37 59L79 19Q69 48 42 62Z","7ba4c5",0) \
				+ _p("M8 76L31 51L44 63L21 87Z",WOOD) + _line("M22 45L50 72","281d37",8) + _line("M41 47L63 27")
		"sword":
			return _p("M26 55L61 16L87 9L80 35L42 71Z","e9f7ff") + _p("M34 61L82 14L77 34L41 68Z","77b4da",0) \
				+ _p("M10 76L32 53L43 65L20 87Z",WOOD) + _p("M16 47L25 43L53 71L49 80Z",GOLD) + _dot(35,61,7,"f74a68")
		"spear":
			return _p("M8 79L60 25L70 35L17 88Z",WOOD) + _p("M42 41L59 19L87 9L78 37L55 54Z",STEEL) \
				+ _p("M50 45L82 14L75 35L55 50Z","638dbd",0) + _p("M32 47L44 40L55 52L49 64L33 73L40 56Z","ff526c",3)
		"hammer":
			return '<g transform="translate(-3 2) rotate(20 48 45)">' + _p("M39 35H57V83Q48 88 39 83Z","ef664b") \
				+ _line("M41 57L55 51M41 68L55 62M41 79L55 73","ffbb67",5) \
				+ _p("M30 25H66C69 5 94 18 81 33C94 48 69 61 66 40H30C27 61 2 48 15 33C2 18 27 5 30 25Z","ffe6ad") \
				+ _line("M18 26Q17 22 22 22M31 30H63","fffeef",5) + '</g>'
		"circular_saw":
			return _p("M47 9L58 20L74 15L74 32L88 40L78 53L84 69L66 72L56 87L43 77L27 83L24 67L8 59L17 46L10 30L28 25L32 11L44 18Z",STEEL) \
				+ _dot(48,48,23,DARK) + _dot(48,48,14,GOLD) + _dot(48,48,6,"281d37",0) + _line("M18 34L30 31L36 21")
		"twin_fang":
			var blade := _p("M28 85V57L19 49Q10 29 15 10Q31 38 43 40L38 59V85Z",STEEL,4) + _p("M23 52H43V63H23Z","fb696a",3) + _line("M33 66V82",WOOD,6)
			return blade + '<g transform="translate(96 0) scale(-1 1)">' + blade + '</g>'
		"riot_shield":
			return _p("M48 8L83 21Q86 67 48 87Q10 68 13 21Z",STEEL) + _p("M48 21L72 29Q71 57 48 74Q25 58 24 29Z","3761a3",3) \
				+ _p("M48 29L54 40L66 42L57 50L59 62L48 56L37 62L39 50L30 42L42 40Z",GOLD,2)
		"pistol":
			return _p("M22 44H50V65H31L26 80H9Z","fc7147") + _p("M34 47H44V58H31Z",GOLD,2) \
				+ _p("M10 26Q10 20 19 20H47Q55 20 56 27V49H10Z","31b4b3") + _line("M19 29H37M19 37H29","a1ffff") \
				+ _dot(72,35,15,"c9ee49") + _line("M78 24Q65 35 79 45","fff8d8",4) \
				+ _p("M45 25L65 14V56L45 45Z","ff9336") + _line("M59 24V42","ffde84")
		"revolver":
			return _p("M26 36H54V55L27 59L22 81H8Q8 51 26 36Z",WOOD) + _p("M20 26H73V20H84V42H21Z",STEEL) \
				+ _dot(39,41,18,DARK) + _dot(39,41,10,STEEL,2) + _dot(39,41,4,"281d37",0) + _line("M54 31H77")
		"smg":
			return _p("M10 28H30V20H53V27H74V33H87V47H64L71 71L55 76L48 50H33L27 68H11L18 47H10Z",DARK) \
				+ _p("M16 32H69V42H16Z",STEEL,2) + _line("M24 36H40") + _line("M56 52L60 64",GOLD)
		"laser_gun":
			return _p("M10 34L22 22H62L77 34V51L56 58H38L30 78H13L20 54Z","387cee") + _p("M70 26H85V57H70Z",ICE) \
				+ _dot(32,41,14,"184f9a") + _dot(32,41,8,ICE,0) + _line("M51 35H63M51 44H63",ICE)
		"rocket_launcher":
			return _p("M21 36H64V58H48V77H32V58H21Z",DARK) + _p("M9 20L27 26H68V55H27L9 62Z","91c549") \
				+ _p("M65 23Q83 27 88 40Q82 54 65 58Z",STEEL) + _line("M30 29V52M52 29V52","437345",7) + _line("M16 29V45")
		"flamethrower":
			return _p("M15 28H34V39H66V56H44L34 77H19L24 56H11Z","ec6324") + _p("M12 23H33V49H12Z",GOLD) \
				+ _p("M62 28Q66 39 80 15Q101 57 67 61L57 52Z","ff5942",4) + _p("M61 48L78 34Q82 53 66 54Z","fff17c",0)
		"crossbow":
			return _line("M48 12L22 48L48 84",STEEL,3) + _p("M9 40H58V55H9Z",WOOD) \
				+ _p("M43 8Q87 48 43 88L34 81Q66 48 34 15Z",GOLD) + _p("M27 44H67V34L88 48L67 62V52H27Z",STEEL,4)
		"shotgun":
			return _p("M9 49L44 32L54 45L37 60L16 75L9 71Z",WOOD) + _p("M34 36L82 17L88 36L43 54Z",DARK) \
				+ _line("M40 40L80 24",STEEL) + _p("M50 48L76 37L80 48L56 59Z",GOLD,4)
		"rubber_ball":
			return _dot(48,48,38,"ff557e",5) + _p("M13 44Q42 58 61 15L78 28Q60 64 17 66Z","ffdb6c",0) + _dot(32,29,7,"fff1dc",0) + _line("M49 78Q75 74 79 52","c32364")
		"wrench":
			return _p("M9 69L43 36Q39 9 67 9L56 23L68 35L85 23Q87 50 59 51L27 85Q9 91 9 69Z","93b9c9") \
				+ _line("M30 64L53 41","e2f9fa",5) + _dot(21,74,6,DARK)
		"torch":
			return _p("M34 45H62L55 87H41Z",WOOD) + _p("M47 8Q63 12 61 31L74 20Q88 60 48 63Q14 60 22 33L32 41Q27 22 47 8Z","ff6640") \
				+ _p("M49 25Q53 42 64 37Q67 55 48 58Q28 50 49 25Z","ffda42",0) + _p("M32 57H64V67H32Z",GOLD,4)
		"frost_bell":
			return _dot(48,20,11,ICE) + _dot(48,77,10,GOLD) + _p("M16 63Q25 56 25 39Q27 19 48 19Q69 19 71 39Q71 56 80 63V73H16Z","64b6eb") \
				+ _p("M15 62H81V73H15Z",GOLD,4) + _line("M48 29V54M38 35L58 48M38 48L58 35",ICE)
		"tesla_coil":
			return _p("M37 27H59V71H75L81 86H15L21 71H37Z",DARK) + _line("M29 42H67M29 54H67M29 66H67","f6956b",7) \
				+ _dot(48,23,15,ICE,5) + _line("M41 19L47 15") + _line("M17 27L10 41H19L13 54M79 27L86 41H77L83 54",ICE)
		"rivet_gun":
			return _p("M12 26H54V35H85V49H47L34 77H16L22 52H12Z","5282c6") + _p("M35 20H60V59H35Z",GOLD) \
				+ _line("M43 28V48") + _line("M72 36V47",STEEL,6) + _dot(23,39,5,ICE,2)
		"impact_drill":
			return _p("M33 24H60L88 48L60 72H33Z",STEEL) + _line("M63 32L52 63M73 41L66 58",DARK,5) \
				+ _p("M10 36L25 22H48V62H35L28 79H13L19 57L10 50Z","ff9c30") + _line("M20 37H36M24 46H36") + _p("M41 22H54V64H41Z",DARK,4)
		"chain_leash":
			var links := "M25 69L39 57L44 45L55 37"
			return _line(links, "281d37", 16) + _line(links, STEEL, 8) \
				+ _p("M8 74L26 57L39 70L21 87Q11 86 8 74Z","f16d42") + _line("M18 77L29 67",GOLD) \
				+ _dot(42,52,7,STEEL,3) + _dot(42,52,3,"281d37",0) \
				+ _p("M43 24L34 13L52 16L62 7L68 19L85 14L80 30L89 39L74 43L70 57L57 49L43 55L42 39L30 31Z","def7ff",4) \
				+ _dot(60,32,18,DARK) + _line("M49 31Q51 22 61 21") + _dot(65,37,5,GOLD,2)
		"whistle_dart":
			return _line("M21 51Q-4 74 25 80Q41 82 46 56","281d37",10) \
				+ _line("M21 51Q-4 74 25 80Q41 82 46 56","ff6951",5) \
				+ _p("M8 39H33V58H8Z",GOLD) + _p("M26 61V29H43L49 37H82V59H54Q43 79 26 61Z","25bfba") \
				+ _p("M73 30L88 25V71L73 66Z",GOLD) + _line("M81 36V55","fff6b6") \
				+ _line("M56 45H66",ICE) + _dot(38,49,15,"70f0dd") + _dot(38,49,7,"237484",3) \
				+ _line("M41 21L50 12M54 27L66 23","8ffbe1",5)
		"ember_kite":
			return _p("M42 42Q4 33 11 64Q17 57 25 60Q27 70 10 86Q48 83 43 59L54 68L56 41Z","ff503a",4) \
				+ _p("M35 52Q43 71 24 79Q34 69 28 64Z","ffd550",0) \
				+ _p("M21 46L53 10L88 17L82 55L43 66Z","ff8350") \
				+ _p("M25 45L53 14L57 40L44 61Z","ffdd58",0) + _p("M57 40L85 20L80 53L45 63Z","e93151",0) \
				+ _line("M31 55L85 19M53 14L57 40L79 53","fff9c1",4) + _dot(57,39,6,"ffd14b",3)
		"coil_hook":
			return _p("M21 37H51V59H21Z",DARK) + _line("M30 34V62M40 34V62","ffb454",5) \
				+ _p("M8 27H22V69H8Z",STEEL) + _line("M15 35V53","ffffff",3) \
				+ _p("M46 49Q35 13 73 14L89 25L70 37L69 29Q56 29 59 49Z","ff5963") \
				+ _p("M46 47Q35 83 73 82L89 71L70 59L69 67Q56 67 59 47Z","4cabff") \
				+ _dot(51,48,11,STEEL) + _dot(51,48,5,DARK,0) + _line("M83 37L73 48H86L77 59",ICE,4)
		"moon_fang":
			return _p("M8 74L35 47L50 62L22 87Z","8147c4") + _line("M18 70L27 79M25 63L34 72",GOLD,4) \
				+ _p("M24 48Q22 13 80 7Q53 25 57 41Q62 60 88 49Q67 82 43 73Z","ffe06a") \
				+ _p("M30 48Q30 22 69 13Q49 29 54 44Q59 61 81 55Q62 76 45 68Z","9beeff",0) \
				+ _p("M34 43Q37 27 60 18Q37 46 65 61Q46 59 34 43Z","ffffff",0) \
				+ _p("M14 41L41 51L55 82L32 66Z","ffb934",4) + _dot(36,58,9,"57efff",3) \
				+ _p("M76 20L80 30L89 34L80 37L76 47L72 37L63 34L72 30Z","fff8ac",2)
		"star_bow":
			var wing := _p("M22 8Q54 9 68 43L52 48L34 39L44 35L20 25L33 24Z","ffca43",4) \
				+ _line("M35 16Q46 19 55 32","ffffbb",4)
			return _line("M26 12L13 48L26 84","b89bff",4) + wing \
				+ '<g transform="translate(0 96) scale(1 -1)">' + wing + '</g>' \
				+ _p("M8 37L50 42H68V54H50L8 59L17 48Z","976bff",4) \
				+ _p("M58 24L67 40L88 48L67 56L58 72L49 56L32 48L49 40Z","ffefa1",4) \
				+ _p("M58 34L65 48L58 62L51 48Z","62dfff",3) + _line("M21 48H34","fffcff")
		"storm_lantern":
			return _dot(48,20,12,GOLD,4) + _dot(48,20,6,DARK,0) \
				+ _p("M24 23H72Q89 49 71 78H25Q7 49 24 23Z","8857e8") \
				+ _p("M28 31H69Q83 54 64 73H31Q13 46 28 31Z","40368f",0) \
				+ _p("M22 33L30 19H66L74 33ZM23 74H73L68 86H28Z",GOLD,4) \
				+ _p("M24 55Q14 43 32 39Q41 23 56 36Q80 29 78 52Q78 56 69 56Z","a3f8ff",4) \
				+ _p("M47 42H65L54 53H66L41 79L46 61H34Z","ffff95",3) \
				+ _line("M9 38L14 33M82 63L87 70M32 27H52","fffbd1",4)
		"gear_hound":
			return _p("M25 56L55 51L44 79L16 84Z","9750d0") \
				+ _p("M16 52L15 12L36 23L62 14L59 33L79 38V58L64 70L42 67Z","ffb53b") \
				+ _p("M20 21L23 38L33 30ZM44 65L57 53L71 50L62 67Z","ed6540",0) \
				+ _p("M34 28L61 37L49 50L39 44Z","382651",3) + _line("M43 37L52 40",ICE,5) \
				+ _p("M50 51L68 47L63 64L57 57L49 61Z","fff8db",3) + _p("M69 31H88V65H69Z",GOLD,4) + _line("M78 38V54","ffffff",4) \
				+ _p("M41 53L47 54L47 60L41 61L39 66L42 71L37 74L33 71L28 72L26 77L20 76L20 70L16 67L11 68L8 63L12 60L12 54L8 51L11 46L16 47L20 44L20 38L26 37L28 42L33 43L37 40L42 43L39 48Z","fff079",4) \
				+ _dot(27,57,11,"f47a32",4) + _dot(27,57,5,"fff7be",0)
	return ""

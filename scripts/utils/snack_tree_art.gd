extends RefCounted

# 树冠的背光、主色、新叶和高光，顺序为爪币、爱心果、骨头饼干。
const LEAVES := [
	["#07877d", "#20cf93", "#85f496", "#edffc1"],
	["#cd3c68", "#ff7485", "#ffaf9b", "#fff0d5"],
	["#d86324", "#ff9c27", "#ffd952", "#fff7b8"],
]
static var _trees: Dictionary[int, Texture2D] = {}
static var _treat: Texture2D
static var _gold_biscuit: Texture2D
static var _chest: Texture2D


static func texture(kind: int) -> Texture2D:
	if kind < 0 or kind >= LEAVES.size():
		return null
	if not _trees.has(kind):
		var body := _planter() + _crown(LEAVES[kind])
		match kind:
			0: body += _coin()
			1: body += '<g transform="translate(26 4) scale(0.6)">' + _heart() + '</g>'
			2: body += _biscuit()
		_trees[kind] = _render(body, 68)
	return _trees[kind]


static func treat() -> Texture2D:
	if _treat == null:
		_treat = _render(_heart(), 24)
	return _treat


# 八角金章区别于圆形爪币，饼干图案与树冠上的一致。
static func biscuit() -> Texture2D:
	if _gold_biscuit == null:
		var badge := "M64 8L81 24H104V47L120 64L104 81V104H81L64 120L47 104H24V81L8 64L24 47V24H47Z"
		var body := _p(badge, "#ffae23", 9, "#622b30") + _p(badge, "#ffae23", 5, "#fff88c")
		body += _p("M64 12L78 27H100L29 85V79L13 64L28 49V28H49Z", "#ffe951")
		body += '<g transform="translate(64 64) scale(1.18) translate(-64 -48)">' + _biscuit() + '</g>'
		_gold_biscuit = _render(body, 32)
	return _gold_biscuit


static func chest() -> Texture2D:
	if not _chest:
		var body := _p("M15 54Q15 23 42 23H86Q113 23 113 54V98Q113 109 102 109H26Q15 109 15 98Z", "#149689", 10)
		body += _p("M22 48Q25 30 42 30H86Q103 30 106 48Z", "#76ffe1")
		body += _p("M20 87H108V99H20Z", "#136267")
		body += _p("M28 23H42V108H28ZM86 23H100V108H86Z", "#ffc252", 4)
		body += _p("M13 52H115V67H13Z", "#ffe48e", 6)
		body += _p("M48 48H80V72L64 85L48 72Z", "#ffb53d", 6)
		body += _p("M64 56A6 6 0 0 1 67 67L69 72H59L61 67A6 6 0 0 1 64 56", "#322238")
		body += _p("M103 4L108 17L121 22L108 27L103 40L98 27L85 22L98 17Z", "#fffbc3", 3, "#f7a840")
		_chest = _render(body, 40)
	return _chest


static func _render(body: String, size: int) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128">'
	svg += '<g stroke-linejoin="round" stroke-linecap="round">' + body + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg, 2.0 if size == 68 else 1.0) != OK:
		push_error("Failed to draw snack tree")
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(Vector2i(size, size))
	return result


static func _p(d: String, fill: String, width := 0, stroke := "#281d37") -> String:
	return '<path d="%s" fill="%s" stroke-width="%d" stroke="%s"/>' % [d, fill, width, stroke]


static func _planter() -> String:
	var s := _p("M52 99Q60 81 34 69L46 62L62 72L86 62L93 68Q68 81 76 99Z", "#bf633a", 5)
	s += _p("M59 95L59 79L64 80L65 95Z", "#ffb859")
	s += _p("M37 99H91L86 116Q85 121 77 121H51Q43 121 42 116Z", "#e36a4c", 5)
	s += _p("M46 105H77L74 117H52Q48 117 46 105Z", "#ff9b58")
	s += _p("M38 92H90Q96 92 96 98Q96 104 90 104H38Q32 104 32 98Q32 92 38 92Z", "#ffdd90", 5)
	s += _p("M40 97H56", "none", 4, "#fffae4")
	return s


static func _crown(colors: Array) -> String:
	var s := _p("M10 51Q6 30 29 26Q33 11 49 13Q67 -3 85 15Q102 14 106 32C129 42 123 69 106 73Q99 83 78 72Q61 79 45 72C24 88 -2 74 10 51Z", colors[0], 5)
	s += _p("M13 54Q9 32 32 28Q36 14 50 16Q67 1 84 18Q100 17 103 35Q123 42 116 59Q105 70 93 60Q89 73 73 66H47Q28 78 13 64Q18 64 22 58Z", colors[1])
	s += _p("M15 45Q18 33 32 31Q40 43 27 53Q26 45 15 45Z M35 30Q36 17 51 17Q71 0 84 21Q70 18 60 31Q50 24 35 30Z M86 20Q99 20 101 36Q89 35 86 20Z", colors[2])
	s += _p("M20 39Q23 35 28 35M58 17Q64 13 69 14M106 44L110 49", "none", 4, colors[3])
	s += _p("M19 57Q30 56 35 67Q23 69 19 57Z M93 68Q98 54 111 55Q105 69 93 68Z", colors[2])
	return s


static func _coin() -> String:
	var s := _p("M64 31V15", "none", 6)
	s += '<circle cx="64" cy="47" r="27" fill="#ec8425" stroke="#41243a" stroke-width="5"/>'
	s += '<circle cx="64" cy="45" r="21" fill="#ffca3e" stroke="#fff29a" stroke-width="4"/>'
	s += _p("M53 52Q64 34 75 52Q79 60 69 58Q64 56 59 58Q49 60 53 52Z", "#8d4120")
	s += '<g fill="#8d4120"><circle cx="51" cy="42" r="3.5"/><circle cx="59" cy="35" r="4"/>'
	s += '<circle cx="69" cy="35" r="4"/><circle cx="77" cy="42" r="3.5"/></g>'
	return s


# 树上与掉落共用同一颗爱心果。
static func _heart() -> String:
	var s := _p("M64 44Q33 37 34 13Q58 11 64 26Q73 5 97 9Q95 35 64 44Z", "#7bef74", 7)
	s += _p("M64 46C44 17 7 30 10 59Q12 85 59 116Q64 119 69 116Q116 85 118 59C121 30 84 17 64 46Z", "#c41f52", 8)
	s += _p("M65 53C45 22 13 33 15 58Q17 75 52 96Q84 101 111 58C117 29 84 27 65 53Z", "#ff4055")
	s += _p("M26 56Q27 45 40 45", "none", 10, "#fff6d6")
	return s


static func _biscuit() -> String:
	var s := '<g transform="rotate(-24 64 48)">'
	s += _p("M43 38H85C92 20 116 31 103 48C116 65 92 76 85 58H43C36 76 12 65 25 48C12 31 36 20 43 38Z", "#fff9e3", 5)
	s += _p("M25 57Q35 63 41 52H87Q95 62 103 53Q102 69 87 56H41Q31 69 25 57Z", "#ffc680")
	s += '<g fill="#cd8246"><circle cx="55" cy="47" r="2.4"/><circle cx="64" cy="47" r="2.4"/><circle cx="73" cy="47" r="2.4"/></g></g>'
	s += _p("M35 17L38 26L47 29L38 32L35 41L32 32L23 29L32 26Z M95 52L98 61L107 64L98 67L95 76L92 67L83 64L92 61Z", "#fffad3", 3)
	return s

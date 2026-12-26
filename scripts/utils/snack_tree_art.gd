extends RefCounted

# 主人寄来的包裹。深边、箱身、箱盖、亮边各三套，图章与实际掉落一致。
const WRAPS := [
	["#086770", "#14b998", "#40efbd", "#bfffe7"],
	["#ad305d", "#fa6385", "#ff91a2", "#fff0da"],
	["#b44e23", "#ff9422", "#ffd346", "#fffab6"],
]
static var _parcels: Dictionary[int, Texture2D] = {}
static var _canopy: Texture2D
static var _pad: Texture2D
static var _treat: Texture2D
static var _gold_biscuit: Texture2D
static var _chest: Texture2D


static func texture(kind: int) -> Texture2D:
	if kind < 0 or kind >= WRAPS.size():
		return null
	if not _parcels.has(kind):
		var body := _parcel(WRAPS[kind])
		match kind:
			0: body += _coin()
			1: body += '<g transform="translate(37 44) scale(0.42)">' + _heart() + '</g>'
			2:
				body += '<circle cx="64" cy="71" r="27" fill="#e0690a"/>'
				body += '<g transform="translate(11 33) scale(0.84)">' + _biscuit() + '</g>'
		_parcels[kind] = _render(body, 68)
	return _parcels[kind]


# 共用一把伞。下缘四个缝点与降落动画的伞绳起点对应。
static func canopy() -> Texture2D:
	if not _canopy:
		var outline := "M7 89C8 13 120 13 121 89Q107 73 94 88Q77 74 64 88Q50 74 34 88Q20 73 7 89Z"
		var s := _p(outline, "#0d9e98", 6)
		s += _p("M8 83Q14 31 64 32Q26 39 20 76Z M120 83Q114 31 64 32Q102 40 108 76Z", "#41e4be")
		s += _p("M19 81Q24 40 64 32Q104 40 109 81Q101 79 94 88Q63 73 34 88Q27 79 19 81Z", "#fff3cf", 3)
		s += _p("M34 88Q39 34 64 32Q89 34 94 88Q77 74 64 88Q50 74 34 88Z", "#29c5b0", 3)
		s += _p("M40 72Q44 40 64 34Q83 40 88 72Q78 66 64 70Q53 66 40 72Z", "#5af4c1")
		s += _p("M51 47Q56 39 64 39M24 52L20 58", "none", 4, "#fffee8")
		s += '<g transform="translate(17 29) scale(0.73)">' + _paw() + '</g>'
		s += _p(outline, "none", 4)
		_canopy = _render(s, 96)
	return _canopy


# 椭圆与小脚印区别于敌人的圆形范围预警，即使回血包也只用薄荷绿。
static func pad() -> Texture2D:
	if not _pad:
		var s := '<ellipse cx="64" cy="64" rx="51" ry="30" fill="#102540" fill-opacity="0.65"/>'
		var rim := "M20 51Q34 34 64 34Q94 34 108 51M20 77Q34 94 64 94Q94 94 108 77"
		s += _p(rim, "none", 8, "#123044") + _p(rim, "none", 4, "#8dffcc")
		s += _p("M7 54L24 64L7 74ZM121 54L104 64L121 74Z", "#fffacc", 3, "#157a79")
		s += '<g transform="translate(-6 15) scale(1.1)">' + _paw("#94ffdf") + '</g>'
		_pad = _render(s, 106)
	return _pad


static func treat() -> Texture2D:
	if _treat == null:
		_treat = _render(_heart(), 24)
	return _treat


# 八角金章区别于圆形爪币，饼干图案与空投上的一致。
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
	if image.load_svg_from_string(svg, 2.0 if size >= 68 else 1.0) != OK:
		push_error("Failed to draw parcel artwork")
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_size_override(Vector2i(size, size))
	return result


static func _p(d: String, fill: String, width := 0, stroke := "#281d37") -> String:
	return '<path d="%s" fill="%s" stroke-width="%d" stroke="%s"/>' % [d, fill, width, stroke]


static func _parcel(colors: Array) -> String:
	var s := _p("M41 25V19Q41 7 54 7H74Q87 7 87 19V25", "none", 12)
	s += _p("M41 23V19Q41 7 54 7H74Q87 7 87 19V23", "none", 4, "#ffcd70")
	# 箱身、折盖及双层封条。
	s += _p("M11 47L24 21H104L117 47V102Q117 114 105 114H23Q11 114 11 102Z", colors[0], 7)
	s += _p("M14 49H114V94Q114 102 104 102H24Q14 102 14 94Z", colors[1])
	s += _p("M16 88L95 49H112V70L48 102H27Q16 102 16 92Z", colors[2])
	s += _p("M7 46L22 21Q24 18 28 18H100Q104 18 106 21L121 46V59H7Z", colors[1], 6)
	s += _p("M10 44L24 21H104L118 44Z", colors[2])
	s += _p("M12 46H116M47 25H81", "none", 5, colors[3])
	s += _p("M16 64H112", "none", 4, colors[0])
	for flip in ["", "translate(128 0) scale(-1 1)"]:
		s += '<g transform="%s">' % flip
		s += _p("M33 18H45L37 45V113H23V45Z", "#e2924d", 4)
		s += _p("M35 20H42L35 46V101H25V46Z", "#ffdd96")
		s += _p("M34 23L26 45H35L42 23Z", "#fff5cf")
		s += _p("M21 79H39V93H21Z", "#54334a", 3)
		s += _p("M25 82H35V88H25Z", "#ffcf74")
		s += '</g>'
	# 给小狗的心形信封和大号奖励图章。
	s += '<g transform="rotate(15 101 26)">'
	s += _p("M84 13H119V40H84Z", "#fffbe5", 4)
	s += _p("M85 15L102 29L118 15M85 38L96 26M118 38L107 26", "none", 3, "#bc7953")
	s += _p("M102 24C93 15 88 27 102 34C116 27 111 15 102 24Z", "#ed4867")
	s += '</g>'
	s += '<circle cx="64" cy="71" r="30" fill="#fff7dd" stroke="#30203a" stroke-width="5"/>'
	return s


static func _paw(color := "#512539") -> String:
	var s := _p("M49 52Q64 29 79 52Q84 64 64 60Q44 64 49 52Z", color)
	s += '<g fill="' + color + '"><circle cx="46" cy="41" r="5"/><circle cx="58" cy="33" r="5"/>'
	s += '<circle cx="70" cy="33" r="5"/><circle cx="82" cy="41" r="5"/></g>'
	return s


static func _coin() -> String:
	var s := '<circle cx="64" cy="71" r="26" fill="#e68a21"/>'
	s += '<circle cx="64" cy="68" r="23" fill="#ffcf46"/>'
	s += _p("M44 63Q47 52 60 50", "none", 5, "#fff7b8")
	s += '<g transform="translate(6 30) scale(0.9)">' + _paw() + '</g>'
	return s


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

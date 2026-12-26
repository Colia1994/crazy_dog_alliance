extends RefCounted

# 原生矢量部件。画稿每 10 单位对应战场 1 像素；一只狗只栅格化一张小图集。
# 四肢在肩胛和髋部铰接，腕下的爪子独立旋转，脚底朝向镜头时露出肉垫。
const Art := preload("res://scripts/utils/dog_portraits.gd")
const INK := Art.INK
const SCALE := 3
const REGIONS := {
	"body": Rect2(0, 0, 48, 32), "rump": Rect2(48, 0, 36, 36),
	"streamer": Rect2(84, 0, 44, 32),
	"arm": Rect2(0, 36, 24, 36), "thigh": Rect2(24, 36, 24, 36),
	"paw": Rect2(48, 36, 16, 14), "pad": Rect2(64, 36, 16, 14),
	"bib": Rect2(48, 50, 32, 22), "knot": Rect2(80, 50, 32, 22),
	"leg": Rect2(84, 32, 16, 18), "chest": Rect2(100, 32, 28, 18),
}


static func _p(d: String, paint: String, width := 0, edge := INK) -> String:
	return Art._path(d, paint, width, edge)


static func _tuft(dog: String) -> bool:
	return dog in ["schnauzer", "xiaoxue", "samoyed", "entrepreneur", "ranger", "collie", "apprentice"]


static func _body(dog: String, c: Array) -> String:
	# 脊背从后胯拱向肩胛，肋骨后面收腰，留出后腿向前收的空间。
	var s := _p("M54 163C47 106 88 55 158 60C236 67 244 89 308 57C348 37 397 49 412 95Q456 193 383 238C324 280 276 246 239 235Q214 225 184 239C116 270 54 234 54 163Z","coat",14)
	if dog in ["apprentice", "collie", "chunky", "engineer", "schnauzer"]:
		s += _p("M68 131Q87 62 155 68Q232 78 273 78L314 64Q286 147 217 133L227 150Q184 118 137 153Q93 178 68 131Z",c[1])
	elif dog in ["well_rounded", "mage", "dachshund"]:
		s += _p("M77 114Q117 56 185 76Q229 90 266 80Q244 116 200 111L207 124Q157 98 77 114Z",c[0])
	if dog in ["engineer", "chunky", "dachshund"]:
		s += _p("M129 222Q217 192 263 201Q346 213 397 147Q413 224 351 241Q310 253 236 225Q188 212 129 222Z","ef9958")
	else:
		s += _p("M111 220Q170 196 232 202Q289 211 304 165L320 179L352 117Q396 114 410 150Q432 212 362 240Q322 256 247 228Q196 207 163 232Z","fluff")
	if _tuft(dog):
		s += _p("M70 142L36 152L61 122L44 117Q76 78 123 68","coat",12)
		s += _p("M301 189L316 201L340 152L373 162L394 134L416 155Q389 218 353 230Z","fluff")
	s += _p("M106 91Q127 78 156 83","none",11,Color(c[0]).lightened(0.53).to_html(false))
	return s


static func _rump(dog: String, c: Array) -> String:
	var s := _p("M53 192C54 101 94 38 180 38C266 38 306 101 307 192C329 270 274 323 207 309L180 296L153 309C86 323 31 270 53 192Z","coat",15)
	if dog in ["apprentice", "collie", "chunky", "engineer", "schnauzer"]:
		s += _p("M72 146Q83 45 180 46Q277 45 288 146L252 131Q244 172 180 201Q116 172 108 131Z",c[1])
	s += _p("M85 195Q123 147 180 197Q237 147 275 195C318 275 253 323 180 280C107 323 42 275 85 195Z","fluff")
	s += _p("M72 194Q62 155 90 114M288 194Q298 155 270 114","none",10,Color(c[0]).lightened(0.48).to_html(false))
	return s


static func _limb(hind: bool, c: Array) -> String:
	var s := ""
	if hind:
		s += _p("M48 105C22 12 153 0 183 65Q212 114 168 185Q145 222 90 193Q40 166 48 105Z","coat")
		s += _p("M48 95Q36 155 84 188M184 70Q211 116 164 188","none",13)
	else:
		s += _p("M63 82Q63 25 120 30Q193 36 174 99L162 177Q149 213 85 195Q59 130 63 82Z","coat")
		s += _p("M63 87Q56 135 82 182M178 87L163 179","none",13)
	s += _p("M79 69Q89 45 120 45","none",10,Color(c[0]).lightened(0.56).to_html(false))
	return s


static func _wrist(dog: String) -> String:
	var s := _p("M29 37Q47 1 103 14Q137 26 124 72L117 144Q73 161 46 146Z","coat")
	if _tuft(dog):
		s += _p("M43 76L63 92L96 65L107 84L120 74L115 142L51 135Z","fluff")
	return s + _p("M29 34Q24 65 46 146Q73 161 117 144L127 46","none",12)


static func _paw(pad: bool) -> String:
	if pad:
		return _p("M23 78Q12 39 43 33Q58 8 81 26Q108 12 117 38Q142 40 137 78C133 132 36 130 23 78Z","fluff",12) + _p("M48 86Q57 70 66 73Q82 51 95 74Q117 73 110 94Q81 107 55 97Z","c37482") + Art._oval(48,55,10,12,"c37482") + Art._oval(77,46,11,13,"c37482") + Art._oval(109,55,10,12,"c37482")
	var s := _p("M28 54Q29 24 61 20Q98 13 116 44Q146 50 141 82Q139 110 102 111H53Q15 108 21 75Z","fluff",12)
	s += _p("M81 105Q78 88 88 79M111 105Q109 87 117 80","none",8,"a58283")
	return s


static func _streamer(c: Array) -> String:
	var s := _p("M375 138C284 143 198 212 84 190L109 212L67 233Q240 269 382 166Z",c[3],12)
	s += _p("M389 137Q315 74 233 94C164 111 124 126 36 70L70 133L21 144Q111 209 212 174Q281 145 375 173Z","cloth",13)
	s += _p("M334 123Q290 99 221 123Q165 143 112 129Q161 157 222 139Q258 122 334 123Z",Color(c[2]).lightened(0.57).to_html(false))
	return s


static func _bib(back: bool, c: Array) -> String:
	var s := _p("M33 54Q166 100 286 46Q313 94 269 123Q203 163 158 162Q101 153 40 118Q13 103 33 54Z","cloth",13)
	s += _p("M51 84Q156 130 264 77","none",11,Color(c[2]).lightened(0.58).to_html(false))
	if back:
		return s + _p("M132 83Q167 63 188 87L197 130Q168 151 123 127Z","cloth",10)
	s += _p("M133 141a39 38 0 1 0 78 0a39 38 0 1 0 -78 0Z","brass",11)
	s += _p("M154 133L164 122","none",10,"fff8da")
	return s


static func make(dog: String) -> Dictionary:
	var c: Array = Art.COATS[dog]
	var shade := Color(c[0]).lerp(Color(c[1]), 0.68)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720"><defs>'
	svg += Art._gradient("coat", c[0], shade.to_html(false))
	svg += Art._gradient("fluff", "fffdf2", "eedacc" if dog in ["well_rounded","ranger","mage","brawler"] else "d7daef")
	svg += Art._gradient("cloth", c[2], c[3]) + Art._gradient("brass","fff49a","ffa024")
	svg += '</defs><g stroke-linejoin="round" stroke-linecap="round">'
	var pieces := {
		"body": _body(dog, c), "rump": _rump(dog, c), "streamer": _streamer(c),
		"arm": _limb(false, c), "thigh": _limb(true, c),
		"paw": _paw(false), "pad": _paw(true), "bib": _bib(false, c), "knot": _bib(true, c),
		"leg": _wrist(dog),
		"chest": _p("M32 36L93 62L140 37L187 62L248 36Q253 97 214 133L190 111L140 161L90 111L66 133Q27 97 32 36Z","fluff",13)
	}
	for key in pieces:
		var pos: Vector2 = REGIONS[key].position * 10
		svg += '<g transform="translate(%d %d)">' % [pos.x, pos.y] + pieces[key] + '</g>'
	svg += '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg, SCALE / 10.0) != OK:
		push_error("Cannot draw running body " + dog)
		return {}
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var atlas := ImageTexture.create_from_image(image)
	var parts := {}
	for key in REGIONS:
		var part := AtlasTexture.new()
		part.atlas = atlas
		var region: Rect2 = REGIONS[key]
		part.region = Rect2(region.position * SCALE, region.size * SCALE)
		part.filter_clip = true
		parts[key] = part
	return parts

extends RefCounted

# 原生矢量部件。画稿每 10 单位对应战场 1 像素；一只狗只栅格化一张小图集。
# 四肢在肩胛和髋部铰接，腕下的爪子独立旋转，脚底朝向镜头时露出肉垫。
const Art := preload("res://scripts/utils/dog_portraits.gd")
const INK := Art.INK
const SADDLE := "241f28"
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


# 侧身画稿中后胯和肩膀分别落在 (130,160)、(350,160)。
# 身材的主要差异放在两腿之间，奔跑时前臂、后腿和领巾都不会遮住腹线。
static func _outline(dog: String) -> String:
	match dog:
		"one_armed": # 灵缇的腹线从腰部陡降至深胸。
			return "M55 158Q48 90 126 70C204 52 254 83 312 61Q397 35 417 120C451 260 340 316 256 230C193 164 171 197 125 215Q53 232 55 158Z"
		"brawler", "engineer":
			return "M51 170Q36 58 132 56C204 53 234 82 300 44C380 6 443 79 438 171Q439 293 324 282Q258 277 215 255Q176 240 128 252Q62 257 51 170Z"
		"gladiator":
			return "M70 145Q85 63 161 75Q233 95 308 70C413 36 446 231 332 240Q298 243 240 217Q201 195 149 220C96 238 60 191 70 145Z"
		"dachshund":
			return "M42 161Q42 87 123 87L344 77Q436 73 437 167C445 268 344 281 272 240Q228 219 154 230Q40 249 42 161Z"
		"mage":
			return "M40 156Q41 46 162 56Q266 72 328 49Q410 29 432 137C456 243 387 284 275 267L128 265Q30 265 40 156Z"
		"hunter":
			return "M52 157Q25 117 77 90Q85 35 155 60C222 91 248 87 291 52Q339 11 366 48Q429 41 420 104Q463 156 422 189Q432 250 375 247Q341 287 291 245Q264 252 238 221Q213 204 171 224Q112 261 83 220Q28 216 52 157Z"
		"ranger":
			return "M49 171L30 176Q48 91 113 66Q165 54 220 70Q255 78 310 54Q400 18 427 123Q452 242 344 268L356 245Q300 277 242 262L260 247Q180 258 131 238L72 253Q32 219 49 171Z"
		"entrepreneur":
			return "M49 149L33 154Q54 66 137 66Q219 68 292 47L281 35Q352 23 390 53L384 39Q442 74 435 156L449 147Q451 233 373 255L385 234Q326 268 253 222Q184 187 112 245L113 225Q83 240 55 216L68 212Q38 197 49 149Z"
		"samoyed":
			return "M45 158L24 168Q27 104 74 78L53 72Q105 22 184 42Q248 61 318 32Q414 7 442 138L422 129Q460 211 401 261L395 240Q360 301 267 274L282 259Q216 279 158 268Q70 301 35 230L53 231Q31 195 45 158Z"
		"collie", "apprentice", "chunky":
			return "M52 164L31 173Q55 77 148 67C208 63 250 79 309 46Q395 12 424 117Q463 215 357 264L365 243Q324 274 248 230Q197 202 154 238Q57 279 52 164Z"
		"schnauzer": # 胡椒的银白裙毛剪成方形，下摆贴着两条腿。
			return "M53 145Q53 62 141 58L299 53Q380 19 421 111L425 254L384 247L383 263L352 247L347 266L175 255L155 267L153 251L89 256L92 234Q43 231 53 145Z"
		"xiaoxue":
			return "M53 145Q53 62 141 58L299 53Q384 25 415 108Q453 221 369 260L370 242Q338 270 281 247Q227 225 178 240L118 250L129 234Q39 242 53 145Z"
	return "M54 163C47 106 88 55 158 60C236 67 244 89 308 57C348 37 397 49 412 95Q456 193 383 238C324 280 276 246 239 235Q214 225 184 239C116 270 54 234 54 163Z"


static func _body(dog: String, c: Array) -> String:
	var contour := _outline(dog)
	var s := Art.rim_light(c, contour, 20, 9) + _p(contour,"coat",14)
	match dog:
		"xiaoxue": # 小雪腹部随背毛，白色只留在胸前和脚踝。
			s += _p("M69 120Q99 56 166 72L269 66L248 80L293 75L260 104Q207 86 163 102L169 92L123 119L130 101Q97 104 69 120Z","8b827b")
			s += _p("M86 174Q192 146 293 163L347 201Q318 256 254 233Q170 216 124 225Z", c[1])
			s += _p("M252 226Q283 210 291 164L303 181L328 111Q365 95 407 129Q438 198 374 244L374 226Q346 264 252 226Z","fluff")
		"schnauzer":
			s += _p("M67 135Q77 61 160 65L316 59Q256 150 170 134L181 152Q126 129 67 135Z",c[1])
			s += _p("M112 218Q185 193 237 193L224 180Q293 195 338 123Q393 94 415 158Q419 215 375 241L377 228Q347 260 266 233Z","fluff")
		"chunky": # 德牧背鞍，尾根、髋部与背线连成一块。
			s += _p("M46 148Q78 64 171 74C235 70 264 79 319 51Q301 94 286 165Q249 205 176 171Q103 130 46 148Z",SADDLE)
		"collie":
			s += _p("M56 132Q86 67 158 75L263 71L252 199Q161 180 92 224Z",c[1])
			s += _p("M237 77L302 58L280 124L304 110L294 164Q346 200 419 140Q446 202 369 246L374 225Q295 268 206 213L244 201L226 168L245 179Z","fluff")
		"apprentice":
			s += _p("M50 145Q89 65 162 75Q275 81 323 50Q270 144 178 140L199 155Q121 130 50 145Z",c[1])
			s += _p("M96 203Q176 149 233 164L217 146Q272 163 328 119Q392 81 422 145Q439 214 367 249L375 226Q334 268 246 220Q180 193 132 238Z","fluff")
		"mage", "brawler":
			s += _p("M131 237Q255 218 281 160L300 99Q347 120 413 120Q457 247 341 263Q293 263 227 249Z","fluff")
		"ranger":
			s += _p("M95 203Q167 221 227 191L209 181Q308 188 369 102Q416 138 399 198L335 257L344 232Q306 257 263 256L281 234L180 237Z","fluff")
		"hunter":
			s += _p("M269 121Q262 75 313 67Q338 34 365 64Q406 57 404 106Q426 169 373 179Q333 224 292 188Q239 179 269 121Z",c[0])
		"engineer":
			s += _p("M277 172Q307 133 349 155Q381 131 422 145Q438 225 371 262Q343 271 321 221Q288 211 277 172Z","fluff")
		"dachshund":
			s += _p("M239 221Q339 225 397 145Q418 203 371 245Q315 266 239 221Z","fluff")
		"entrepreneur": # 奶油色的背毛在肩部收窄，留出腰线。
			s += _p("M56 137L47 140Q67 69 144 73Q195 80 255 62L221 98L243 90Q209 150 160 146L173 127Q103 151 72 190Z","f2c799")
			s += _p("M274 119Q302 90 335 89L326 72Q399 70 427 139L409 130Q428 189 379 220L386 202Q335 229 288 184L307 185Z","ffffff")
		"samoyed":
			s += _p("M70 140Q142 96 223 153L222 129Q291 149 318 67L327 99Q365 75 390 111Q353 227 256 226L273 204Q132 238 70 140Z","fluff")
		"one_armed":
			s += _p("M183 165C250 133 322 244 394 121Q420 202 355 253C294 288 257 175 183 165Z","fluff")
		_:
			s += _p("M232 201Q331 201 363 108Q398 149 385 197Q369 264 295 233Z","fluff")
	return s


static func _rump(dog: String, c: Array) -> String:
	var s := ""
	match dog:
		"hunter":
			s = _p("M61 137Q49 89 106 72Q127 23 180 48Q233 23 254 72Q311 89 299 137Q345 184 306 217Q326 281 266 281Q236 335 180 303Q124 335 94 281Q34 281 54 217Q15 184 61 137Z","coat",15)
		"entrepreneur":
			s = _p("M30 180L20 194Q22 47 180 36Q338 47 340 194L330 180Q336 271 268 298L271 281Q202 319 180 294Q158 319 89 281L92 298Q24 271 30 180Z","coat",15)
			s += _p("M51 134Q98 69 180 84Q262 69 309 134L289 131Q288 211 215 201L223 185Q169 205 125 178L127 200Q68 195 51 134Z","f2c799")
		"samoyed", "ranger":
			s = _p("M42 184L24 193Q25 30 180 30Q335 30 336 193L318 184Q341 277 253 312L255 291Q212 318 180 307Q148 318 105 291L107 312Q19 277 42 184Z","coat",15)
		_:
			s = _p("M53 192C54 101 94 38 180 38C266 38 306 101 307 192C329 270 274 323 207 309L180 296L153 309C86 323 31 270 53 192Z","coat",15)
	match dog:
		"chunky", "apprentice", "collie", "schnauzer":
			s += _p("M62 157Q83 45 180 46Q277 45 298 157L252 137Q244 189 180 212Q116 189 108 137Z",SADDLE if dog == "chunky" else c[1])
		"xiaoxue":
			s += _p("M68 187Q165 133 292 187Q307 282 229 297L180 285L131 297Q53 282 68 187Z",c[1])
	if dog in ["mage", "apprentice", "samoyed", "entrepreneur", "ranger"]:
		s += _p("M85 195Q123 147 180 197Q237 147 275 195C318 275 253 323 180 280C107 323 42 275 85 195Z","fluff")
	return s


static func _limb(dog: String, hind: bool, c: Array) -> String:
	var s := ""
	if dog == "hunter":
		s = _p("M57 133Q12 104 59 66Q54 23 102 37Q141 6 167 47Q216 43 192 106Q222 164 163 172Q106 227 57 133Z","coat")
		s += _p("M41 83Q24 113 57 133Q52 180 102 188M192 106Q222 164 163 172","none",13)
	elif hind:
		s += _p("M48 105C22 12 153 0 183 65Q212 114 168 185Q145 222 90 193Q40 166 48 105Z","coat")
		s += _p("M48 95Q36 155 84 188M184 70Q211 116 164 188","none",13)
		if dog == "chunky":
			s += _p("M45 105C28 12 153 0 183 65Q194 85 188 113Q135 74 45 105Z",SADDLE)
		elif dog in ["ranger", "samoyed", "entrepreneur"]:
			s += _p("M62 63Q12 110 23 164L46 151L39 203Q89 182 113 132","coat",12)
	elif dog in ["engineer", "brawler"]:
		s += _p("M49 87Q40 24 120 23Q204 26 192 90L182 185Q123 214 64 185Z","coat")
		s += _p("M49 85L64 185M192 90L182 185","none",13)
	else:
		s += _p("M63 82Q63 25 120 30Q193 36 174 99L162 177Q149 213 85 195Q59 130 63 82Z","coat")
		s += _p("M63 87Q56 135 82 182M178 87L163 179","none",13)
	# 袜口横跨腿宽，落在下肢转轴上方，收腿和伸展时都能接住下肢。
	if dog in ["collie", "apprentice", "engineer", "mage", "xiaoxue", "schnauzer", "dachshund"]:
		if hind:
			s += _p("M57 146Q116 165 181 136L163 185Q135 220 88 191Q65 169 57 146Z","fluff")
		elif dog == "engineer":
			s += _p("M61 132Q120 148 184 111L175 185Q123 210 69 182Z","fluff")
		else:
			s += _p("M76 119Q121 144 165 118L157 177Q141 207 87 195Z","fluff")
	var glint := "847778" if dog == "chunky" and hind else Color(c[0]).lightened(0.42).to_html(false)
	s += _p("M79 69Q89 45 120 45","none",10,glint)
	if dog in ["one_armed", "gladiator"]:
		return '<g transform="translate(24 0) scale(.8 1)">' + s + '</g>'
	return s


static func _wrist(dog: String) -> String:
	if dog == "xiaoxue": # 绒毛从脚踝垂到白爪，侧跑时露出三角形的绒边。
		return _p("M30 39Q51 8 93 15Q125 18 125 66L138 88L126 85L132 126L116 119Q115 150 77 152Q44 151 35 121L24 127L31 85L19 91Z","fluff",11)
	if dog == "hunter":
		return _p("M27 84Q7 33 58 32Q103 3 124 47Q154 60 131 96Q155 143 102 152Q47 167 27 132Q6 119 27 84Z","coat",12)
	var paint := "coat" if dog in ["well_rounded", "chunky", "ranger", "gladiator"] else "fluff"
	if dog in ["one_armed", "gladiator"]:
		return _p("M42 34Q71 3 113 34L110 144Q73 161 51 146Z",paint,12)
	return _p("M29 37Q47 1 103 14Q137 26 124 72L117 144Q73 161 46 146Z",paint) + _p("M29 34Q24 65 46 146Q73 161 117 144L127 46","none",12)


static func _paw(dog: String, pad: bool) -> String:
	var paint := "coat" if dog in ["chunky", "hunter"] else "fluff"
	var s := ""
	if pad:
		var skin := "653e42" if dog in ["engineer", "dachshund", "hunter", "chunky"] else "c37482"
		if dog == "xiaoxue":
			skin = "392f2d"
		s = _p("M23 78Q12 39 43 33Q58 8 81 26Q108 12 117 38Q142 40 137 78C133 132 36 130 23 78Z",paint,12)
		s += _p("M48 86Q57 70 66 73Q82 51 95 74Q117 73 110 94Q81 107 55 97Z",skin)
		s += Art._oval(48,55,10,12,skin) + Art._oval(77,46,11,13,skin) + Art._oval(109,55,10,12,skin)
	else:
		s = _p("M28 54Q29 24 61 20Q98 13 116 44Q146 50 141 82Q139 110 102 111H53Q15 108 21 75Z",paint,12)
		s += _p("M81 105Q78 88 88 79M111 105Q109 87 117 80","none",8,"9c6655")
	if dog == "gladiator":
		return '<g transform="translate(12 10) scale(.85)">' + s + '</g>'
	return s


static func _chest(dog: String) -> String:
	if dog in ["brawler", "engineer"]:
		return _p("M20 42Q140 20 260 42Q266 128 214 136L172 118L140 151L108 118L66 136Q14 128 20 42Z","fluff",13)
	if dog in ["one_armed", "gladiator", "dachshund", "well_rounded"]:
		return _p("M55 35Q140 71 225 35Q215 131 140 152Q65 131 55 35Z","fluff",13)
	if dog == "hunter":
		return _p("M41 45Q116 18 196 36Q272 50 224 109Q208 168 140 142Q75 168 57 112Q20 91 41 45Z","coat",13)
	if dog == "samoyed":
		return _p("M20 47Q72 51 93 39Q140 63 187 39Q208 51 260 47Q281 122 220 136L224 121Q199 167 140 153Q81 167 56 121L60 136Q-1 122 20 47Z","fluff",12)
	if dog == "xiaoxue":
		return _p("M60 36L140 54L220 36Q237 104 180 133L177 116L140 161L103 116L100 133Q43 104 60 36Z","fluff",13)
	return _p("M32 36L93 62L140 37L187 62L248 36Q253 97 214 133L190 111L140 161L90 111L66 133Q27 97 32 36Z","fluff",13)


static func _fluff(dog: String) -> String:
	match dog:
		"engineer", "dachshund":
			return Art._gradient("fluff","f9ad60","b35b34")
		"chunky":
			return Art._gradient("fluff","efbd84","b76b3f")
		"ranger", "well_rounded":
			return Art._gradient("fluff","ffebaf","f2b34f")
		"xiaoxue":
			return Art._gradient("fluff","fff8ea","c6bcb3")
		"mage", "brawler", "entrepreneur", "gladiator":
			return Art._gradient("fluff","fffdf2","eedacc")
	return Art._gradient("fluff","fbfcff","d7daef")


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
	svg += _fluff(dog)
	svg += Art._gradient("cloth", c[2], c[3]) + Art._gradient("brass","fff49a","ffa024")
	svg += '</defs><g stroke-linejoin="round" stroke-linecap="round">'
	var pieces := {
		"body": _body(dog, c), "rump": _rump(dog, c), "streamer": _streamer(c),
		"arm": _limb(dog, false, c), "thigh": _limb(dog, true, c),
		"paw": _paw(dog, false), "pad": _paw(dog, true), "bib": _bib(false, c), "knot": _bib(true, c),
		"leg": _wrist(dog),
		"chest": _chest(dog)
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

extends RefCounted

# 以 256 单位画布描出轮廓，启动时生成带 mipmap 的表情帧。所有场景共用缓存。
const SIZE := 256
const INK := "281d37"
const CREAM := "fff5df"
# 浅毛色、深毛色、角色色、服饰阴影。
const COATS := {
	"well_rounded": ["ffd47b","b96423","ffb442","e63544"],
	"apprentice": ["8596ad","2d384f","63d9ff","2071d4"],
	"brawler": ["d89769","854638","51d3b3","156b73"],
	"one_armed": ["f2efff","aea6ce","ff6680","bf244e"],
	"gladiator": ["ffb887","a45738","fa84d7","ac2f76"],
	"ranger": ["ffda80","e99a40","a8e564","2b8957"],
	"hunter": ["b77549","703a32","f0cf86","874125"],
	"mage": ["ffae56","d65d30","b596ff","6738cf"],
	"engineer": ["46414a","211e28","ff954a","d6581c"],
	"entrepreneur": ["fffefe","eaded7","ff89df","c232a1"],
	"chunky": ["eebb74","9f5933","93adff","425388"],
	"schnauzer": ["b2becb","595e73","93f5dc","0d928c"],
	"xiaoxue": ["716b67","302c31","69edff","387cea"],
	"collie": ["646177","242138","d5f955","449c39"],
	"samoyed": ["fffefa","f9eada","ff7660","cc293a"],
	"dachshund": ["86503b","412635","ffb36b","b84d24"],
}


static func accent(id: String) -> Color:
	return Color(COATS.get(id, COATS.well_rounded)[2])


# 深色毛在天台的蓝紫色地面上容易和阴影连在一起。只在纹理生成时画受光的上缘。
static func rim_light(c: Array, shape: String, width: int, rise: int) -> String:
	if Color(c[0]).v > 0.76:
		return ""
	var light := Color(c[2]).lerp(Color("fff4df"), 0.59).to_html(false)
	return '<g transform="translate(0 -%d)">' % rise + _path(shape, "none", width, light) + '</g>'


static func _paint(fill: String) -> String:
	if fill == "none":
		return fill
	return "#" + fill if fill.is_valid_hex_number() else "url(#%s)" % fill


static func _path(d: String, fill := "none", w := 0, stroke := INK) -> String:
	return '<path d="%s" fill="%s" stroke="#%s" stroke-width="%d"/>' % [d,_paint(fill),stroke,w]


static func _oval(x: int, y: int, rx: int, ry: int, fill: String, w := 0) -> String:
	return '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="%s" stroke="#%s" stroke-width="%d"/>' % [x,y,rx,ry,_paint(fill),INK,w]


static func _both(part: String) -> String:
	return part + '<g transform="translate(256 0) scale(-1 1)">' + part + '</g>'


static func _gradient(key: String, top: String, bottom: String) -> String:
	return '<linearGradient id="%s" x1="0%%" x2="0%%" y1="0%%" y2="100%%"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>' % [key,top,bottom]


static func _canvas(id: String) -> String:
	var c: Array = COATS[id]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><defs>'
	svg += _gradient("fur", c[0], c[1]) + _gradient("gear", c[2], c[3])
	svg += _gradient("gold", "fff596","ff9634") + _gradient("ice","9af7ff","4393ee")
	if id == "xiaoxue":
		svg += _gradient("malt", "fff1d1", "d89e60") + _gradient("silk", "fcf4e5", "bdb5af")
	return svg + '</defs><g stroke-linejoin="round" stroke-linecap="round">'


static func _features(id: String, c: Array, part: String, blink: bool, sniff: bool) -> String:
	if id == "xiaoxue":
		return _snow_face(part, blink, sniff)
	if part == "away":
		return _away(id, c, blink)
	if part == "side":
		return _profile(id, c, blink, sniff)
	return _quarter(id, c, blink, sniff) if part == "quarter" else _face(id, c, blink, sniff)


static func create(id: String, blink := false, sniff := false, part := "portrait") -> ImageTexture:
	var c: Array = COATS[id]
	var svg := _canvas(id)
	if part == "portrait":
		svg += _body(id, c)
	svg += _head(id, c, part)
	if part == "back":
		svg += _rear(id, c)
	elif part != "ear":
		svg += _features(id, c, part, blink, sniff)
		if part == "away" or (id == "engineer" and part == "side"):
			svg += _helmet(part == "side") if id == "engineer" else _hat(id, c, id in ["brawler","gladiator"])
		else:
			var oblique := part in ["side", "quarter"]
			var hat := _hat(id, c, oblique)
			# 正对镜头时配饰居中，侧跑的帽檐略向前探。
			if oblique and id not in ["xiaoxue", "hunter", "engineer", "one_armed"]:
				hat = '<g transform="translate(12 0) scale(.96 1)">' + hat + '</g>'
			svg += hat
	svg += '</g></svg>'
	var image := Image.new()
	# 战场头部宽约 39，武器演示放大到 47。大幅选角立绘仍用原尺寸。
	if image.load_svg_from_string(svg, 1.0 if part == "portrait" else 0.5) != OK:
		push_error("Cannot draw companion " + id)
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	if part != "portrait":
		texture.set_size_override(Vector2i(SIZE, SIZE))
	return texture

# 角色转身时保留羽冠、护目镜侧翼等识别轮廓，眼镜、帽徽等正面细节不翻到脑后。
static func _rear(id: String, c: Array) -> String:
	match id:
		"one_armed":
			return _wings() + _path("M45 66Q128 104 211 66L209 90Q128 124 47 90Z","gear",6)
		"brawler":
			return _path("M44 80Q128 95 212 80L208 57Q128 73 48 57Z","gear",5) + _both(_oval(76,74,7,7,"fff4ba",3))
		"gladiator":
			return _crest() + _path("M49 110C42 12 214 12 207 110L191 130Q128 109 65 130Z","gold",6)
		"chunky":
			return _cap() + _path("M93 83L128 105L163 83L163 102L128 124L93 102Z","ffe8a1",4)
		"engineer":
			return _helmet()
		"schnauzer":
			var tuft := _path("M84 44L98 22L119 33L132 9L145 33L167 20L160 44L142 70L136 57L101 80L106 56Z","4b495f",5)
			return tuft + _path("M61 153Q128 177 195 153L184 177Q128 205 72 177Z","gear",5)
		"xiaoxue":
			var tuft := _path("M62 112Q109 74 173 88L157 93Q177 91 197 102L206 143L196 137L191 159Q128 196 65 159L60 137L50 143Z","3f3a3b")
			tuft += _path("M71 97Q87 74 113 73L104 81Q143 69 172 81Q145 76 126 87L133 79Q102 82 95 93L98 83Z","827b76")
			tuft += _path("M75 141L98 158L96 151L117 165M180 142L163 155","none",5,"5d5656")
			return tuft + '<g transform="translate(256 0) scale(-1 1)">' + _hat(id, c) + '</g>'
		"dachshund":
			return _path("M58 61Q128 86 198 61L205 84Q128 106 51 84Z","gear",5) + _path("M112 73H144V97H112Z","gold",4)
		"hunter":
			return ""
		"collie":
			return _path("M123 60L148 66L133 115L150 181L116 184L124 131L110 121Z","fffdf6") + _hat(id, c)
	return _hat(id, c)


static func _body(id: String, c: Array) -> String:
	if id == "xiaoxue":
		var bib := _path("M63 165Q48 200 66 221Q78 235 128 236Q178 235 190 215Q202 197 188 166Z","fur",6)
		bib += _path("M91 184L90 204L99 201L102 226L112 219L128 233L141 220L154 225L156 205L164 209L162 185Z","silk",4)
		bib += _both(_path("M64 195L58 219L52 218Q41 241 71 246Q107 252 98 230L88 222L90 203Z","silk",6))
		bib += _both(_path("M62 241L65 233M78 243L80 236","none",4,"b09888"))
		bib += _path("M172 179Q210 169 236 193L220 198L228 212Q201 215 174 192Z","gear",5)
		bib += _path("M76 172Q129 207 182 168L179 192Q137 218 99 202L85 208Z","gear",5)
		bib += _path("M195 182L215 188M154 197L168 189","none",4,"c5ffff")
		return bib + _oval(159,201,9,9,"ffbd4b",4) + _oval(157,198,3,3,"fff7cd")
	var s := _path("M78 163Q43 171 61 210Q67 218 78 215L86 231Q128 247 170 231L178 215Q200 219 199 191Q198 170 177 165Z","gear",6)
	s += _both(_path("M78 211Q60 230 79 241Q97 248 112 238L110 219Z","fur",6))
	s += _both(_path("M69 225Q84 218 102 229L101 238Q76 245 69 225Z",CREAM))
	s += _path("M83 181Q68 199 85 224Q128 240 171 224Q185 199 173 181Z","gear",5)
	s += _path("M100 184Q105 213 128 226Q151 213 156 184Z",CREAM,4)
	s += _both(_path("M53 187Q42 208 66 219Q79 222 83 207Q84 188 69 183","fur",5))
	s += _both(_oval(65,205,10,9,CREAM))
	if id in ["brawler","gladiator","chunky"]:
		s += _both(_path("M82 178Q49 159 35 189L51 205L79 198Z","gear",6))
		s += _both(_path("M45 188L56 180L70 183","none",4,"fff3c1"))
		s += _both(_oval(58,193,4,4,"ffe8a1"))
	if id == "schnauzer":
		s += _path("M182 170Q222 165 241 194L220 196L228 216Q195 214 178 189Z","gear",5)
		s += _path("M199 181Q210 181 220 187","none",4,"befff2")
		s += _path("M73 172Q74 207 128 220Q183 208 184 172Z","gear",5)
	elif id == "samoyed":
		s += _path("M77 167Q38 173 12 201L37 206L33 225Q67 218 102 191Z","gear",6)
		s += _path("M46 180L58 214M63 177L76 204","none",6,CREAM)
		s += _path("M63 168Q54 202 81 205Q128 219 175 205Q204 200 193 168Z","gear",6)
	elif id == "well_rounded" or id == "one_armed":
		s += _path("M84 180Q53 177 24 202L47 205L45 222Q76 214 96 192Z","e83950",5)
		s += _path("M78 176Q91 205 134 211L179 178Z","ff4851",5)
	else:
		s += _path("M76 173Q76 201 128 202Q181 201 180 173Z","gear",5)
	if id == "entrepreneur":
		s += _path("M128 218C93 200 117 185 128 197C143 182 160 202 128 218Z","ff6f99",4)
	else:
		s += _oval(128,202,12,12,"ffd360",4) + _oval(124,198,4,3,"fffbc4")
	return s


static func _head(id: String, c: Array, part: String) -> String:
	var ears := _path("M41 114Q17 72 34 19Q38 6 53 15Q88 33 98 68Z","fur",6)
	ears += _path("M49 77Q37 54 44 30Q63 37 76 61Z","ff9085",4)
	var shape := "M128 40Q191 38 210 99Q219 112 227 132L218 131Q223 152 210 164Q187 189 128 189Q69 189 46 164Q33 152 38 131L29 132Q37 112 46 99Q65 38 128 40Z"
	match id:
		"schnauzer":
			ears = _path("M93 59Q38 5 15 58L27 107L63 122Z","fur",6)
			shape = "M128 26Q206 23 210 78L214 146L201 140L203 162Q183 183 128 183Q73 183 53 162L55 140L42 146L46 78Q50 23 128 26Z"
		"xiaoxue":
			# 耳朵向两侧折下，露出暖棕耳窝和一条浅银色毛边。
			ears = _path("M105 71Q91 5 61 12L22 28Q3 35 8 56L12 106L19 94L26 119L65 105L81 75Z","silk",6)
			ears += _path("M21 45Q54 13 69 25Q84 36 64 99L29 110L39 73Z","693d35",5)
			ears += _path("M70 24Q42 31 31 102L23 89L18 98L15 55Q11 39 37 31Z","fur")
			ears += _path("M69 24Q51 30 34 99","none",7,"f8ecd6")
			ears += _path("M55 26Q28 39 25 66L34 54L30 70Q49 31 55 26Z","b8ada3")
			shape = "M51 116Q39 66 75 48L68 45Q75 38 92 35L85 27L114 31L110 20Q124 21 135 29L158 22L154 34Q202 42 204 90L213 123L203 119L213 150L199 145L189 171Q128 202 67 171L58 149L45 156L53 122L43 127Z"
			if part == "side":
				shape = "M51 104Q50 62 89 36L81 28L106 29L101 18L131 25L148 19L146 28Q187 37 193 68L193 94L213 112L206 143L180 165L154 187L119 179L115 187L87 169L82 176L57 149L50 156L52 128L43 134Z"
		"collie":
			# 边牧半立耳。外耳向侧后张开，三角形耳尖向前折。
			ears = _path("M28 113L13 85L16 82L11 40L36 10Q42 2 54 12L99 74Z","fur",6)
			ears += _path("M33 95L23 55L53 32L75 70L55 72L60 84Z","e89c9f",4)
			ears += _path("M7 65L12 31Q21 8 41 7L55 12L64 31Q38 21 7 65Z","46425a",5)
			ears += _path("M17 36Q24 17 44 14","none",5,"a8a5b6")
			shape = "M128 31Q196 30 211 99L231 120L216 122L235 143L211 144L221 164L193 162Q172 189 128 189Q84 189 63 162L35 164L45 144L21 143L40 122L25 120L45 99Q60 30 128 31Z"
		"samoyed":
			ears = _path("M40 102Q20 62 37 24Q47 2 70 21L99 57Z","fur",6)
			ears += _path("M50 75Q39 48 52 31Q70 42 81 65Z","ffab99",4)
			shape = "M128 34Q197 30 207 81Q231 87 227 108Q254 133 232 150Q235 171 209 172Q199 195 165 187Q128 202 91 187Q57 195 47 172Q21 171 24 150Q2 133 29 108Q25 87 49 81Q59 30 128 34Z"
		"dachshund":
			ears = _path("M85 58Q62 35 43 58C20 76 -4 185 22 205Q46 225 63 194Q81 160 85 58Z","fur",7)
			ears += _path("M44 82Q24 124 26 166","none",7,"b87551")
			shape = "M128 29C70 29 55 67 55 133Q55 179 128 188Q201 179 201 133C201 67 186 29 128 29Z"
		"apprentice":
			ears = _path("M43 99Q21 75 34 18Q38 2 52 13L95 57Z","fur",6)
			ears += _path("M49 70L45 29L76 57Z","c5dffe",4)
			shape = "M128 38Q185 26 206 89L232 104L222 112L246 149L216 146L223 164L186 167L164 184L128 192L92 184L70 167L33 164L40 146L10 149L34 112L24 104L50 89Q71 26 128 38Z"
		"ranger":
			ears = _path("M79 73C42 34 22 70 11 112L6 142L15 136Q5 177 36 190L34 176Q48 190 65 175L84 107Z","d98638",7)
			ears += _path("M41 87Q20 110 23 144M44 122Q34 146 44 165","none",7,"ffbf5b")
			shape = "M48 79Q56 39 128 37Q200 39 208 79L213 133L220 145L210 144Q206 177 164 187Q128 195 92 187Q50 177 46 144L36 145L43 133Z"
		"engineer":
			# 罗威纳的耳根与额顶齐平，耳尖向前垂至颊边。
			ears = _path("M98 56Q61 25 39 40Q2 61 5 91L24 140Q31 154 45 142L80 88Z","fur",7)
			ears += _path("M10 94Q14 64 46 50L30 77L36 137Z","716b78")
			ears += _path("M34 132L31 83Q45 60 77 59L45 116Z","272331",4)
			ears += _path("M11 80Q27 42 59 42","none",6,"958284")
			shape = "M128 34Q207 30 218 79L230 128Q236 164 207 183L164 195H92L49 183Q20 164 26 128L38 79Q49 30 128 34Z"
		"brawler":
			shape = "M128 45Q193 42 208 81L229 147Q236 183 203 189Q128 204 53 189Q20 183 27 147L48 81Q63 42 128 45Z"
			ears = _path("M86 61Q23 12 12 87L47 114Z","fur",6) + _path("M16 85L53 65L46 99Z","965045")
		"one_armed":
			ears = _path("M85 65C56 22 20 35 10 63Q18 85 39 99L38 76Q56 92 77 82Z","fur",6)
			ears += _path("M16 61Q33 37 60 58L38 56Q33 69 48 78Q23 77 16 61Z","c28197",4)
			shape = "M128 38Q197 35 194 105Q195 135 168 160L150 191Q128 206 106 191L88 160Q61 135 62 105Q59 35 128 38Z"
			if part in ["side","away"]:
				shape = "M105 37Q174 30 183 91L201 123Q193 165 146 175Q77 178 53 137Q21 51 105 37Z"
		"gladiator":
			ears = _path("M64 146C11 120 1 60 8 31Q11 13 31 25Q68 43 97 88Z","fur",6)
			ears += _path("M56 116Q22 92 20 41Q55 55 77 91L61 87Z","ff9b91",4)
			shape = "M128 31C67 30 37 75 47 126Q56 173 128 186Q200 173 209 126C219 75 189 30 128 31Z"
		"hunter":
			ears = _path("M75 65Q13 42 16 92Q-3 120 17 133C-4 172 26 199 55 181Q92 179 75 65Z","fur",6)
			ears += _path("M18 132Q37 111 48 130M26 159Q38 143 50 153","none",6,c[0])
			shape = "M128 30Q207 30 203 107Q216 138 190 152Q188 180 154 179Q128 205 102 179Q68 180 66 152Q40 138 53 107Q49 30 128 30Z"
		"mage":
			ears = _path("M39 126Q3 89 9 27Q12 5 42 21Q83 42 94 84Z","fur",6)
			ears += _path("M34 86Q21 61 22 34Q52 45 70 76Z","ff967e",4)
			shape = "M128 34Q216 34 215 124Q237 135 228 155Q190 185 128 185Q66 185 28 155Q19 135 41 124Q40 34 128 34Z"
		"entrepreneur":
			ears = _path("M39 109Q10 64 19 19Q21 3 36 12Q90 39 100 72Z","fur",6)
			ears += _path("M39 95Q20 55 24 21Q29 12 42 23L89 63Z","f2c799")
			ears += _path("M47 77Q36 57 35 33Q58 46 71 66Z","e99284",4)
			shape = "M128 34Q206 38 207 100L226 122L216 121L231 148L211 145L213 160Q195 177 168 175Q128 208 88 175Q61 177 43 160L45 145L25 148L40 121L30 122L49 100Q50 38 128 34Z"
		"chunky":
			ears = _path("M36 111Q21 67 35 12Q40 -1 50 9Q87 39 96 72Z","353039",6)
			ears += _path("M39 94Q29 61 44 18Q71 49 75 74Z","ca7848")
			ears += _path("M46 75L43 44L62 71Z","673534")
			shape = "M128 36Q186 29 208 89L228 123L215 119L225 151L211 143Q181 179 147 191L128 198L109 191Q75 179 45 143L31 151L41 119L28 123L48 89Q70 29 128 36Z"
	if part == "ear":
		if id == "schnauzer":
			return _path("M83 59Q31 5 13 61L20 113Q24 128 41 102L69 57Z","494458",6) + _path("M24 56Q30 40 50 47L28 88Z","757686")
		return ears
	var s := (_both(ears) if part == "portrait" else rim_light(c, shape, 13, 5)) + _path(shape,"fur",6)
	# 额毛属于头部轮廓，脱下装备或转到背面时仍保留。
	match id:
		"well_rounded":
			s += _path("M92 52Q98 36 121 43L112 29Q148 29 160 52","fur",5)
			s += _path("M99 51Q108 45 120 47","none",4,"ffe2a2")
		"apprentice":
			s += _path("M126 66L96 28L118 32L107 10Q146 8 152 34L175 21L150 56","fur",5)
			s += _path("M121 36L135 48","none",4,"80e9ff")
		"hunter":
			s += '<g transform="scale(1 .9)">' + _curls() + '</g>' if part == "side" else _curls()
		"collie":
			s += _path("M98 46L80 28L115 32L107 13Q144 10 170 43","fur",5)
			if part in ["side", "away"]:
				s += _path("M144 34L171 46L184 77L166 88L168 66L151 53Z","fffdf6")
			elif part != "back":
				s += _path("M116 27L142 34L156 74L125 78L134 55L121 58L127 47Z","fffdf6")
		"entrepreneur":
			s += _path("M144 62C100 28 65 62 80 81Q56 83 50 101Q30 63 69 44L115 28L157 36","fur",5)
			# 萨摩耶也有饼干色耳毛。让浅金色从耳根延伸到脸侧，转身后仍能认出来。
			s += _both(_path("M54 103Q54 62 93 46L84 66Q77 74 85 93L74 90L66 120L59 116L46 130Z","f2c799"))
	if part == "side" and id not in ["xiaoxue","one_armed","dachshund"]:
		# 侧面额头收窄，为长短不同的鼻梁留出空间。
		if id in ["gladiator", "entrepreneur"]:
			return s
		return '<g transform="translate(1 0) scale(.89 1)">' + s + '</g>'
	if part in ["back","side","quarter","away"]:
		return s
	match id:
		"collie":
			s += _path("M48 134L62 140Q128 125 194 140L208 134Q194 184 128 187Q62 184 48 134Z","fffdf6")
		"samoyed":
			s += _both(_path("M53 134Q53 105 78 85Q103 69 128 95L129 182Q69 190 53 134Z","ffffff"))
			s += _both(_path("M57 144Q42 144 40 132M73 160Q55 165 49 159","none",5,"efbb9d"))
		"dachshund":
			s += _both(_oval(88,98,12,6,"ffb064"))
			s += _both(_path("M62 150Q83 138 99 147L128 143V178Q92 185 62 150Z","df8954"))
		"schnauzer":
			s += _path("M88 43L104 46L97 24L121 32L132 12L143 31L164 22L154 49","fur",5)
			if part == "portrait":
				s += _both(_path("M65 46Q31 18 13 61L20 113Q24 128 41 102L69 57Z","494458",6))
				s += _both(_path("M24 56Q30 40 50 47L28 88Z","757686"))
			s += _both(_path("M53 126Q62 76 114 92L118 126L81 154L53 145Z","38374f"))
			s += _both(_path("M78 54L91 65M92 51L102 60","none",4,"c1c3cd"))
		"apprentice":
			s += _both(_path("M128 85Q99 51 71 76Q55 91 56 124L44 134Q64 172 128 173Z","e2f5ff"))
			s += _path("M107 52Q131 49 149 52L128 75Z","bddbff")
		"brawler":
			s += _path("M111 49Q124 56 139 48L151 117L120 151L94 124Z",CREAM)
			s += _both(_path("M66 141Q42 90 89 88Q111 90 116 129Z","714038"))
			s += _both(_path("M86 88Q98 77 114 91M99 101L115 108","none",5,"96503f"))
		"one_armed":
			s += _path("M76 71Q89 51 119 48L90 97L111 95L73 141L82 111L65 118Z","ec4868")
		"engineer":
			s += _both(_path("M36 135Q56 119 86 151L99 148L110 177Q70 191 42 166Z","c67338"))
			s += _both(_oval(87,103,15,10,"ffae57"))
		"chunky":
			s += _both(_path("M42 99L59 61L128 45V117L98 90L73 87L73 98L54 92Z","353039"))
			s += _both(_path("M52 125Q54 158 104 160L112 179L72 162Z","ffd38e"))
		"gladiator","mage":
			s += _path("M123 56L138 63Q138 95 158 134L98 141Q120 95 123 56Z",CREAM)
		"well_rounded":
			s += _both(_oval(88,92,13,7,"fff1ca"))
	# 连续的奶油色脸颊与双瓣口鼻。
	if id == "one_armed":
		s += _path("M110 116Q127 134 146 116L163 163L146 187Q128 201 110 187L93 163Z","ffffff")
	elif id == "ranger":
		s += _path("M57 142Q102 149 108 128L148 128Q154 149 199 142Q190 182 128 185Q66 182 57 142Z","ffdd94")
	elif id in ["well_rounded","apprentice","mage","gladiator","entrepreneur"]:
		s += _path("M42 135Q63 151 90 140L128 129L166 140Q192 151 214 135Q211 181 128 185Q45 181 42 135Z",CREAM)
	return s

# 灵缇的额段很浅，鼻梁顺着额头向前延伸。腊肠的鼻梁更低，耳朵更长。
static func _long_profile(id: String, blink: bool, away: bool) -> String:
	var racer := id == "one_armed"
	var s := ""
	var color := "fffcf5" if racer else "df8d50"
	var x := 111 if racer else 126
	if away:
		x += 29
	var y := 106 if away else 112
	if racer:
		s += _path("M72 56L123 57L87 94L106 91L62 134L76 107L52 116Z","ee4868")
		if not away:
			s += _path("M124 99Q141 93 162 97L207 119L232 128L210 151L148 151Z","ebedf8")
	else:
		s += _oval(x-4,y-24,15,7,"ffa65f")
	if away:
		s += _path("M113 143L147 139L182 102Q211 87 239 87Q258 104 239 121Q198 164 151 165Z",color)
		s += _path("M182 103Q200 94 238 87Q250 97 243 115Q211 155 155 165","none",6)
		s += _path("M177 137L204 128Q220 123 230 109","none",5)
		s += _path("M213 94Q214 83 242 78Q255 79 248 98Q246 106 239 109Q224 111 213 94Z",INK,3)
		s += _oval(231,87,8,3,"9492a8")
	else:
		s += _path("M69 136Q96 146 132 123L151 115Q184 114 238 127Q253 156 223 164Q209 177 182 173Q137 192 106 173Q78 160 69 136Z",color)
		s += _path("M151 115Q184 114 238 127Q253 156 223 164Q209 177 182 173Q150 187 121 179","none",6)
		s += _path("M144 145Q157 166 187 156Q205 151 230 153","none",6)
		s += _path("M214 126C215 114 251 118 251 132Q248 149 232 151Q214 146 214 126Z",INK,4)
		s += _oval(230,126,7,3,"9892a6")
	if blink:
		s += _path("M%d %dq16 -12 32 0" % [x-16,y],"none",7)
	else:
		s += _oval(x,y,16,15 if racer else 17,INK)
		s += _oval(x+2,y+8,9,4,"d57465" if racer else "f2a75d") + _oval(x-4,y-5,5,5,"ffffff")
	if racer:
		s += _path("M%d %dl37 12" % [x-21,y-20],"none",8)
	else:
		s += _oval(x-26,y+20,11,5,"f68a72")
	return s


# 横跑时保留近眼、远眼和一侧脸颊。近眼比远眼大，鼻梁和嘴都偏向跑动方向。
static func _profile(id: String, c: Array, blink: bool, sniff: bool) -> String:
	if id in ["one_armed","dachshund"]:
		return _long_profile(id, blink, false)
	var s := ""
	var muzzle := CREAM
	var x := 133
	var y := 111
	var radius := 19
	match id:
		"schnauzer":
			s += _path("M62 54L89 31L88 15L121 31L142 14L142 36L164 27L152 58","fur",5)
			s += _path("M68 138Q68 82 132 83L173 114L145 148Z","39364b")
			x = 134
		"apprentice":
			s += _path("M44 142L75 135Q83 78 131 81L168 107L186 88L193 146L156 183L78 169Z","edf6fc")
			s += _path("M91 60L143 67L152 53L139 83Z","c3dcec")
			muzzle = "f5f9ff"
		"chunky":
			s += _path("M41 102L59 64L157 47L185 82L164 85L153 104L127 92L82 95L91 80Z","322f38")
			s += _path("M59 124L87 140L129 133L159 172L113 177L77 159Z","ffce83")
			muzzle = "4e4142"
		"collie":
			s += _path("M144 64L174 69L167 82L198 123L180 135L146 99L160 99Z","fffdf6")
			muzzle = "fffdf6"
		"gladiator","mage":
			s += _path("M146 61L172 65L166 90L191 124L176 153L143 136L157 122Z",CREAM)
			radius = 22 if id == "gladiator" else 18
			y = 118
		"ranger":
			muzzle = "ffe1a8"
			y = 115
		"well_rounded":
			s += _oval(124,82,16,8,"fff4c9")
		"engineer":
			s += _path("M47 135L86 125L149 153L124 185L74 174Z","bf642d")
			s += _oval(128,92,19,10,"ffa04c")
			muzzle = "dd8748"
		"brawler":
			s += _path("M143 73L170 78L199 134L157 144Z",CREAM)
			s += _path("M77 134Q81 77 123 85L149 126Z","77453c")
			s += _path("M125 86L153 95M146 105L164 102","none",5,"935745")
			x = 115
		"hunter":
			x = 117
			muzzle = "ffcd8d"
		"samoyed":
			muzzle = "fffcf5"
			s += _path("M38 114Q66 133 89 122Q75 154 48 144L63 151Q47 158 31 146","none",5,"efc3ac")
		"entrepreneur":
			muzzle = "fffefd"
			radius = 16
	if blink:
		s += _path("M%d %dq%d -16 %d 0" % [x-radius,y,radius,radius*2],"none",7,"ffffff" if id in ["schnauzer","engineer"] else INK)
	else:
		s += _oval(x,y,radius,radius+1,INK)
		s += _oval(x+3,y+10,radius-6,6,c[2]) + _oval(x+4,y+4,radius-7,8,INK)
		s += _oval(x-3,y-7,6,6,"ffffff") + _oval(x+9,y,3,3,"ffffff")
	if id == "schnauzer":
		s += _path("M165 94Q117 83 85 110L92 93L66 105Q80 72 113 69L102 58Q151 52 165 94Z","fffcf2",6)
		if sniff:
			s += '<g transform="rotate(-6 142 147)">'
		s += _path("M89 150L104 182L115 175L137 209L147 192L168 212L181 191L198 201L202 175L222 179L232 145L184 126Z","bccbe1",6)
		s += _path("M93 139Q136 119 196 125L229 123L246 148L232 148L240 166L216 157L207 175L195 159L164 182L161 169L125 187L128 172L74 185L92 165L55 166Z","fffef7",6)
		s += _path("M103 153L137 142M142 161L171 140M183 157L195 144","none",5,"aabdd4")
		s += _oval(221,129,22,15,INK,3) + _oval(218,124,9,3,"9694a7")
		return s + ("</g>" if sniff else "")
	if id == "brawler":
		s += _path("M82 90L137 103","none",8)
		s += _path("M88 151Q98 125 142 133L162 112L212 115Q247 109 236 146L241 153Q246 177 231 186L201 188Q161 204 109 184Z",CREAM,6)
		s += _path("M110 168Q142 157 178 163L222 151M195 142L190 160","none",6)
		s += _path("M139 162L151 140L163 162Z","fffefa",5)
		return s + _oval(199,126,25,15,INK,3) + _oval(200,120,10,4,"908497")
	var stern := id in ["chunky","apprentice"]
	var short := id in ["gladiator", "entrepreneur"]
	if stern:
		s += _path("M102 86L157 102","none",8)
	elif id == "entrepreneur":
		s += _path("M113 85L122 97M103 98L118 105","none",5)
		s += _path("M117 94L144 89","none",5,"ea5296")
	if short:
		s += '<g transform="translate(52 6) scale(.76 .96)">'
	# 犬齿露在德牧下唇，萨摩耶嘴角上提，金毛的舌头在下颌外垂。
	s += _path("M63 136Q114 160 164 124Q182 112 208 121L233 127Q252 156 217 166L182 182L140 187Q97 188 63 136Z",muzzle)
	s += _path("M177 119Q201 114 233 127Q249 155 222 165L187 181Q162 191 128 185","none",6)
	if stern:
		s += _path("M139 153Q171 169 211 149","none",6)
		if id == "chunky":
			s += _path("M163 159L170 143L179 158Z","fffefd",4)
	else:
		s += _path("M125 144Q158 173 211 148Q184 191 148 172Z",INK,4)
		if id in ["ranger", "collie", "mage", "hunter", "samoyed"]:
			s += _path("M142 163Q127 205 155 199Q170 197 173 168Z","ff7990",5)
			s += _path("M156 170L152 181","none",4,"c44156")
		else:
			s += _path("M146 165Q170 160 186 169Q153 187 146 165Z","fa738a")
	if id not in ["engineer","chunky"]:
		s += _oval(94,138,14,6,"ff9099")
	s += _path("M206 125Q206 112 237 115Q254 117 245 135Q237 149 224 146Q208 142 206 125Z","21182c",4)
	s += _oval(226,122,9,3,"9990a3")
	return s + ("</g>" if short else "")


static func _quarter(id: String, c: Array, blink: bool, sniff: bool) -> String:
	var s := ""
	var beard := id == "schnauzer"
	var stern := id in ["chunky", "brawler", "apprentice"]
	var mouth := CREAM
	match id:
		"one_armed":
			s += _path("M64 53L112 51L83 92L107 88L63 137L72 107L54 119Z","ed4769")
			mouth = "fffcf5"
		"dachshund":
			s += _oval(117,92,14,6,"ffa252") + _oval(188,92,9,5,"ffa252")
			mouth = "df8d50"
		"schnauzer":
			s += _path("M85 47L101 44L95 23L121 32L131 12L145 30L164 20L153 48","fur",5)
			var brow := "413e57"
			s += _path("M59 141L76 121Q78 70 152 88L156 123L114 151Z",brow)
			s += _path("M168 125L175 91Q210 72 211 131Z",brow)
		"apprentice":
			s += _path("M56 149L76 130Q72 69 123 83L154 106L167 94Q204 64 213 129L227 143Q207 172 155 176Q89 184 56 149Z","f5f9ff")
			s += _path("M129 51L163 65L179 57L153 86Z","c1daed")
			mouth = "f5f9ff"
		"collie":
			s += _path("M126 66L169 73L154 93L177 141L124 145L145 107L131 109L144 87Z","fffdf6")
			s += _path("M71 139Q114 132 119 148L79 163Z","fffdf6")
			mouth = "fffdf6"
		"brawler":
			s += _path("M142 67L171 69L181 132L142 138Z",CREAM)
			s += _path("M68 131Q73 74 119 87Q147 96 145 131ZM178 132Q174 85 198 87Q212 89 215 133Z","77453c")
			s += _path("M117 83L142 90M143 101L165 97","none",5,"935745")
		"chunky":
			s += _path("M47 114L60 64L177 51L213 94L182 87L153 115L126 90L83 97L85 89Z","353039")
			s += _path("M60 124Q88 148 136 134L168 173L134 180L80 156Z","ffd890")
			mouth = "4e4142"
		"engineer":
			s += _path("M39 133Q48 111 93 142L116 158L81 176Q47 169 39 133Z","c67338")
			s += _oval(110,102,19,10,"ffae57") + _oval(190,102,13,9,"ffae57")
			mouth = "cf783b"
		"hunter":
			mouth = "ffcd8d"
			s += _oval(107,92,17,7,mouth) + _oval(189,93,10,6,mouth)
		"well_rounded":
			s += _oval(109,87,16,8,CREAM) + _oval(189,88,10,6,CREAM)
		"ranger":
			mouth = "ffdf9c"
		"samoyed", "entrepreneur":
			mouth = "fffefd"
		"gladiator", "mage":
			s += _path("M136 61L156 63L172 139L128 138L145 103Z",mouth)
	if not beard and id not in ["chunky","brawler","engineer"]:
		s += _path("M54 133Q88 150 130 132L187 123L207 144Q200 178 157 183Q89 192 54 133Z",mouth)
	# 远眼略窄，留出鼻梁和腮红。帽檐下也要看到高光。
	var eye_y := 110 if beard else 112
	for far in [false, true]:
		var x := 191 if far else 117
		var r := 12 if far else 18
		if id == "gladiator":
			r += 3
		elif id == "entrepreneur":
			r -= 2
		elif id == "brawler":
			x = 182 if far else 92
			r -= 2
		if blink:
			s += _path("M%d %dq%d -16 %d 0" % [x-r,eye_y,r,r*2],"none",7,"f2fbff" if beard else INK)
		else:
			s += _oval(x,eye_y,r,r+4,INK)
			s += _oval(x+1,eye_y+9,r-4,5,"f6ae64" if id == "apprentice" and far else c[2])
			s += _oval(x+1,eye_y+4,r-5,8,INK)
			s += _oval(x-3,eye_y-7,4 if far else 6,5 if far else 6,"ffffff")
			s += _oval(x+6,eye_y+2,2,2,"ffffff")
	if id == "brawler":
		s += _path("M63 94L106 105M173 104L197 95","none",8)
	elif stern:
		s += _path("M89 90L135 103M183 105L201 95","none",8)
	if id not in ["chunky","engineer","brawler","schnauzer"]:
		s += _oval(82,137,14,7,"ff8993")
	if beard:
		s += _path("M148 93Q115 82 75 105L82 93L59 100Q81 68 107 74L98 63Q147 63 148 93ZM169 94Q180 61 209 74L203 79Q216 84 221 103L204 93L208 101Q188 86 169 94Z","fffef9",6)
		s += _path("M80 144L87 176L101 170L111 195L128 185L139 203L157 194L175 210L188 193L203 200L206 184L220 193L222 161L230 163L221 128Z","c4cee6",6)
	if sniff:
		s += '<g transform="rotate(-5 123 140)">'
	if beard:
		s += _path("M148 150Q175 207 202 148Z","f66b84",6)
		s += _path("M182 129Q131 114 68 149L93 148L63 171L97 164L95 180L120 168L116 185Q161 173 182 153Q206 172 225 171L221 163L241 167L232 151L247 143Q228 123 182 129Z","fffdf5",6)
		s += _path("M113 153L133 142M140 161L153 146","none",5,"b2c1d5")
	elif id == "brawler":
		s += _path("M89 140Q98 122 128 122L169 110L214 117Q243 119 234 162Q232 181 212 181L201 188Q151 202 113 184Q95 188 85 165Z",CREAM,6)
		s += _path("M97 164Q130 155 165 163Q193 152 225 161M169 143L165 163","none",6)
		s += _path("M111 161L120 142L132 159ZM194 157L203 141L213 159Z","ffffff",4)
		s += _path("M148 119Q159 109 193 112Q215 119 201 133Q167 158 148 119Z",INK,3)
		s += _oval(174,119,11,4,"918599")
		return s
	else:
		s += _path("M112 143Q145 125 179 133Q208 127 232 131C250 139 236 163 217 168L198 179L147 182",mouth)
		s += _path("M206 129Q233 125 239 141Q243 162 198 179L152 184","none",6)
		s += _path("M94 149Q120 135 143 132L158 179L123 179L100 165Z",mouth)
		if stern:
			s += _path("M145 164Q168 159 183 155Q201 162 213 153","none",5)
			if id == "chunky":
				s += _path("M151 163L157 150L165 161Z","ffffff",4)
		elif id == "entrepreneur":
			s += _path("M129 149Q146 177 183 151Q205 165 215 148","none",6)
		else:
			s += _path("M147 155Q145 184 166 182Q186 181 189 152Z","fa6a84",5)
			s += _path("M131 149Q148 169 183 151Q203 165 217 149","none",6)
			s += _path("M167 161L166 170","none",4,"b6325b")
	if id in ["chunky","engineer","ranger","one_armed","dachshund"]:
		s += _path("M176 129Q194 116 225 127Q238 132 222 145Q200 164 176 129Z","191720",3)
		s += _oval(198,129,10,3,"918599")
	else:
		s += _path("M162 136Q170 128 197 130Q217 134 202 146Q193 155 181 154Q162 148 162 136Z",INK,3)
		s += _oval(179,136,9,3,"918599")
	if sniff:
		s += '</g>'
	return s


# 斜向远离镜头时，鼻尖抬到眼睛侧面，只看到近侧的眼睛和胡须。
static func _away(id: String, c: Array, blink: bool) -> String:
	if id in ["one_armed","dachshund"]:
		return _long_profile(id, blink, true)
	var beard := id == "schnauzer"
	var muzzle := "f6b471" if id in ["engineer","hunter"] else CREAM
	var s := ""
	if beard:
		s += _path("M85 47L101 44L95 23L121 32L131 12L145 30L164 20L153 48","fur",5)
		s += _path("M103 131Q116 78 175 80L200 120L124 150Z","38364c")
		s += _path("M117 135L131 183L148 174L164 195L179 180L203 183L202 158L229 151L220 125Z","c3d6eb",5)
		s += _path("M216 102Q154 109 91 150L124 146L107 169L143 155L143 169L166 154L171 167Q221 152 239 120Z","fffdf5",6)
		s += _path("M159 145L177 128M184 144L199 129","none",5,"b6bed2")
	elif id == "apprentice":
		s += _path("M83 146Q117 135 134 96Q148 70 189 99L206 84L210 145Q143 181 83 146Z","eaf6ff")
	elif id == "collie":
		s += _path("M151 68L186 72L184 83L210 110L186 131L173 91Z","fffdf6")
	elif id == "chunky":
		s += _path("M62 98L81 70L187 62L208 98L178 83L160 96L134 89L126 101Z","353039")
		muzzle = "514142"
	elif id == "engineer":
		s += _oval(158,101,16,10,"ffae57") + _path("M90 139L124 133L164 154L130 170Z","c67338")
	elif id == "brawler":
		s += _path("M122 121Q130 82 160 88L183 124L157 142Z","77453c")
		s += _path("M148 138Q191 92 210 99Q237 92 236 134Q243 157 183 171Q147 175 148 138Z",CREAM,6)
		s += _path("M165 149Q195 136 223 138","none",6) + _path("M177 144L180 129L192 140Z","ffffff",4)
	if not beard and id != "brawler":
		s += _path("M87 144Q154 149 189 115Q217 91 235 105Q250 117 233 134Q170 195 87 144Z",muzzle)
		s += _path("M209 101Q231 93 242 112Q253 139 181 164","none",6)
		s += _path("M175 137Q202 147 229 118","none",6)
	var x := 166 if id == "hunter" else 162
	var y := 119 if id == "hunter" else 110
	if blink:
		s += _path("M147 113Q162 96 178 108","none",7)
	else:
		s += _oval(x,y,16,18,INK) + _oval(x+1,y+8,10,4,c[2]) + _oval(x-3,y-7,5,5,"ffffff")
	if beard:
		s += _path("M109 107L122 91L92 100Q117 67 142 69L130 62Q176 56 184 91Q148 82 109 107Z","fffefa",6)
	elif id in ["apprentice", "chunky", "brawler"]:
		s += _path("M137 92L176 101","none",7)
	elif id == "engineer":
		s += _path("M58 114L126 110","none",6,"74dcf0")
		s += _path("M128 108Q128 89 168 92Q201 89 201 114Q198 136 163 137Q128 137 128 108Z","none",5,"74dcf0")
	if id == "brawler":
		return s + _oval(211,108,22,15,INK) + _oval(206,103,9,3,"9691ae")
	if id not in ["engineer","chunky","schnauzer"]:
		s += _oval(130,129,12,6,"fb8a84")
	s += _path("M209 107Q220 96 242 95Q254 99 244 115Q236 125 221 120Z",INK,4)
	return s + _oval(229,103,7,3,"9691ae")


static func _face(id: String, c: Array, blink: bool, sniff: bool) -> String:
	var s := ""
	var stern := id in ["chunky","brawler","one_armed","apprentice"]
	if id == "schnauzer":
		return _whiskers(blink, sniff)
	if id == "collie":
		s += _path("M107 67H149L136 87L156 143H95L120 94L108 98L118 83Z","fffdf6")
		s += _both(_path("M64 124Q72 89 101 101L114 137L94 145L69 137Z","fffdf6"))
		s += _both(_path("M73 99L103 93","none",5,"cbc6df"))
	if id not in ["engineer","chunky","brawler","one_armed"]:
		s += _both(_oval(67,142,12,6,"f2807a" if id != "apprentice" else "e99fb8"))
	var radius := 19 if id == "gladiator" else 14
	var height := 14 if id in ["one_armed","brawler","hunter"] else 18
	var spot := _oval(90,120,radius,height,INK)
	spot += _oval(90,118 + height / 2,10,6,c[2]) + _oval(90,119,9,10,INK)
	spot += _oval(85,113,5,5,"ffffff") + _oval(96,121,2,2,"ffffff")
	if blink:
		spot = _path("M76 121Q90 109 104 121","none",7)
	elif id == "entrepreneur":
		spot += _path("M81 111L72 106M84 108L81 101","none",4)
	if id == "samoyed":
		spot += _path("M73 99Q85 88 97 96","none",5,"b27862")
	if stern:
		spot += _path("M72 94L107 109","none",8)
	if id == "apprentice" and not blink:
		# 一蓝一琥珀色的虹膜，随朝向保留眼睛原来的颜色。
		s += spot + '<g transform="translate(256 0) scale(-1 1)">' + spot.replace(c[2],"f6ae64") + '</g>'
	else:
		s += _both(spot)
	if id == "brawler":
		s += _path("M64 147Q64 126 98 130Q128 104 158 130Q192 126 192 147Q198 169 174 173Q166 190 128 188Q90 190 82 173Q58 169 64 147Z",CREAM,5)
		s += _path("M78 165Q105 153 128 164Q151 153 178 165M128 143V161","none",6)
		s += _both(_path("M86 161L96 145L104 159Z","ffffff",4))
		s += _path("M101 126Q103 115 128 116Q153 115 155 126C155 148 101 148 101 126Z",INK)
		return s + _oval(122,122,8,3,"8d8499") + _both(_oval(112,133,5,4,"0e0c19"))
	if id == "chunky":
		s += _path("M103 123L128 109L153 123L150 133Q176 142 165 166L143 184Q128 199 113 184L91 166Q80 142 106 133Z","514142")
		s += _path("M100 162L111 166Q128 174 128 154Q128 174 145 166L156 162","none",5)
		s += _path("M108 141Q111 133 128 134Q145 133 148 141Q149 154 128 159Q107 154 108 141Z","19161e")
		return s + _oval(122,140,8,3,"968388")
	if id == "engineer":
		s += _path("M78 152Q83 137 110 141L128 132L146 141Q173 137 178 152Q192 182 148 182L128 178L108 182Q64 182 78 152Z","dc8645")
		s += _path("M95 162Q110 181 128 162Q146 181 161 162","none",6)
		s += _path("M100 147C103 134 153 134 156 147Q156 160 128 165Q100 160 100 147Z","1d1821")
		return s + _oval(120,145,9,3,"837381")
	if id == "one_armed":
		s += _path("M106 164Q126 180 150 164","none",5)
		s += _path("M112 149Q117 139 144 146Q146 159 128 164Q109 159 112 149Z",INK,3)
		return s + _oval(124,149,7,2,"89758b")
	if id == "gladiator":
		s += _path("M110 152Q128 161 146 152Q143 175 128 174Q113 175 110 152Z","f5758b",5)
		s += _path("M102 148Q113 161 128 149Q143 161 154 148","none",5)
		return s + _oval(128,141,13,9,INK) + _oval(125,138,5,2,"89758b")
	if id == "samoyed":
		s += _path("M84 145Q104 160 128 150Q152 160 172 145Q128 217 84 145Z",INK,5)
		s += _path("M104 165C104 192 152 192 152 165Q128 152 104 165Z","ff7286",4)
		s += _path("M128 162V170","none",4,"bf3c69")
		s += _path("M128 145Q104 130 111 125Q128 118 145 125Q152 130 128 145Z",INK,4)
		return s + _oval(123,127,6,2,"89758b")
	if id == "dachshund":
		s += _path("M105 136Q128 116 151 136Q177 171 157 180Q144 191 128 188Q112 191 99 180Q79 171 105 136Z","ee9c5e",4)
		s += _path("M106 169Q117 180 128 170Q143 180 154 167","none",5)
		s += _path("M106 148C106 137 150 137 150 148Q150 161 128 169Q106 161 106 148Z",INK,4)
		return s + _oval(121,146,8,3,"967b86")
	if id == "ranger":
		s += _both(_oval(103,154,33,21,"ffe7af"))
		s += _path("M91 151Q111 164 128 158Q145 164 165 151Q160 179 128 179Q96 179 91 151Z",INK)
		s += _path("M111 166Q128 161 145 166Q142 186 128 185Q114 186 111 166Z","ff8490",4)
		s += _path("M106 138Q110 127 128 128Q146 127 150 138Q150 149 128 155Q106 149 106 138Z",INK)
		return s + _oval(122,135,8,3,"968388")
	s += _both(_oval(111,151,28,19,"ffd49b" if id == "hunter" else CREAM))
	if id == "hunter":
		s += _path("M107 154Q118 165 128 154Q144 169 158 149","none",5)
	elif id == "entrepreneur":
		s += _path("M91 149Q100 175 128 157Q156 175 165 149","none",6)
	else:
		s += _path("M112 157C111 185 145 185 144 157Z","f36780",4)
		s += _path("M128 159L128 167","none",3,"b7365a")
		s += _both(_path("M101 151Q113 166 128 153","none",5))
	s += _path("M128 155C120 155 107 141 115 136C120 132 136 132 141 136C149 141 136 155 128 155Z",INK)
	s += _oval(124,139,6,2,"89758b")
	return s


static func _snow_eye(x: int, y: int, r: int, blink: bool) -> String:
	if blink:
		return _path("M%d %dq%d 13 %d 0" % [x-r,y,r,2*r],"none",6,"f5e6d0")
	var eye := _oval(x,y+2,r+2,r+2,"e9c098") + _oval(x,y,r+2,r+2,"19151a")
	eye += _oval(x,y+3,r-1,r-1,"674132") + _oval(x,y-1,r-2,r-1,"100e14")
	return eye + _oval(x-4,y-6,5,5,"fffefa") + _oval(x+6,y+4,2,2,"fff3d6")


# 小雪的眉弓、深眼窝和圆胡须束始终成组转动。侧脸的近侧胡须挡住下颌。
static func _snow_face(part: String, blink: bool, sniff: bool) -> String:
	var s := ""
	var nose := _path("M-26 -5C-27 -24 25 -24 26 -6Q28 9 0 19Q-26 10 -26 -5Z","141217",4)
	nose += _path("M-16 -7Q-9 -15 7 -11","none",5,"746e77") + _oval(-13,-7,4,3,"f8eee1")
	if sniff:
		nose = '<g transform="translate(0 -5) scale(1.09 1.07)">' + nose + '</g>'
	if part == "away":
		s += _path("M125 118Q141 70 185 76L193 116L137 139Z","312a2a")
		s += _snow_eye(171,98,14,blink)
		s += _path("M129 95Q139 55 169 61L166 53Q196 62 191 81Q160 74 146 94L145 86Z","silk",4)
		s += _path("M115 127L133 132L126 121Q158 122 179 109L206 132Q195 155 158 166L160 172Q128 168 115 147L120 148Z","silk",4)
		s += _path("M133 156Q141 116 182 111Q232 75 247 113Q254 146 222 152L227 158Q195 176 156 158L161 168Z","malt",4)
		s += _path("M152 145Q164 126 185 125M174 150Q182 140 192 138","none",6,"ffedcb")
		return s + '<g transform="translate(230 98) rotate(-20) scale(.84 .88)">' + nose + '</g>'
	if part == "side":
		# 奔跑时只见近侧的眼睛。额头到鼻梁有明显的转折，暖色胡须从鼻翼往下垂。
		s += _path("M78 66Q85 39 111 39L104 48Q135 26 157 42L143 44L152 50L122 48L125 57L100 55Z","918982")
		s += _path("M81 122Q103 72 151 68Q196 61 194 112L183 147L127 155Z","30282b")
		s += _snow_eye(160, 98, 18, blink)
		s += _path("M107 99Q115 67 156 56L150 50Q185 46 202 74L191 73L198 84Q162 68 127 96L130 89Z","silk",4)
		s += _path("M133 76Q154 59 176 64","none",6,"fff8e8")
		s += _path("M73 113L87 125L85 116Q112 136 140 117L135 128L165 115Q179 108 194 102L229 122Q252 134 236 175L229 171Q219 195 184 198L158 205L159 196Q109 197 83 160L81 170Q62 141 73 113Z","silk",4)
		s += _path("M89 131L112 143L112 136L136 132L123 148L119 144L107 154Z","fff8e9")
		s += _path("M119 163Q142 118 193 112Q224 96 243 133Q250 157 234 175L236 163L217 191L216 183Q190 204 163 198L174 186Q155 198 135 183L142 179L119 168L129 166Z","malt",4)
		s += _path("M139 155Q153 136 183 130M154 171Q166 151 186 144M177 177Q191 153 201 152","none",6,"fff4d8")
		s += _path("M189 191Q198 189 204 177L205 183Q227 166 229 148Q230 182 189 191Z","b98053")
		return s + '<g transform="translate(225 119) rotate(-13) scale(.88 .95)">' + nose + '</g>'
	if part == "quarter":
		s += _path("M74 117Q89 65 127 83Q142 94 142 124L92 148Z","30282a")
		s += _snow_eye(189,102,12,blink) + _snow_eye(119,107,17,blink)
		s += _path("M168 87Q170 51 198 67L196 61Q214 72 211 92Q189 77 168 87Z","silk",4)
		s += _path("M76 101Q83 62 118 62L110 55Q148 57 147 89Q118 75 88 101L92 91Z","silk",4)
		s += _path("M73 115L89 127L88 119Q113 136 147 118Q200 103 237 129Q261 153 235 178L237 170Q223 194 198 193Q167 208 129 188L131 195Q91 191 81 163L74 168Q61 147 73 115Z","silk",4)
		s += _path("M104 161Q114 117 179 115C233 100 264 147 237 174L238 164Q224 184 199 174Q187 196 145 193L153 184Q120 188 101 160L111 164Z","malt",4)
		s += _path("M123 151Q141 129 169 132M135 172Q142 153 159 150M155 178L166 166","none",6,"fff1d3")
		s += _path("M98 117Q124 128 141 113L138 123L151 116L149 126L125 131Z","d7cec2")
		return s + '<g transform="translate(208 131) rotate(-9)">' + nose + '</g>'
	s += _both(_path("M49 128Q64 80 95 77Q117 83 118 126L85 158Z","30282a"))
	s += _path("M89 44L113 49L108 37L140 51L157 42L153 54L129 60L119 52L120 60Z","888079")
	s += _snow_eye(91,106,18,blink) + _snow_eye(165,106,18,blink)
	s += _both(_path("M48 104Q53 72 77 63L72 58C98 46 114 59 118 77Q119 90 108 84Q84 78 62 101L65 90Z","silk",4))
	s += _both(_path("M63 83Q81 60 99 67","none",5,"fffbee"))
	s += _path("M58 120Q74 128 83 122L80 131L108 123L128 127L148 123L176 131L173 122Q182 128 198 120Q222 163 187 180L189 170Q171 194 152 188L128 196L104 188Q85 194 67 170L69 180Q34 163 58 120Z","silk",4)
	s += _path("M94 161Q128 156 162 161Q163 202 138 196L128 202L118 196Q93 202 94 161Z","f8dbad",4)
	s += _path("M111 167Q128 192 145 167Z","322025",5)
	s += _both(_path("M128 132Q91 111 67 141Q44 170 78 185L76 176Q85 190 108 189L103 182Q120 179 128 164","malt",4))
	s += _both(_path("M71 162Q76 141 99 139M85 173Q86 162 95 156","none",5,"fff1d3"))
	return s + '<g transform="translate(128 143)">' + nose + '</g>'


# 胡椒留方胡子，眉毛更长。
static func _whiskers(blink: bool, sniff: bool) -> String:
	var eye := _oval(89,111,15,16,INK) + _oval(89,118,11,6,"48978c") + _oval(85,106,5,5,"ffffff")
	if blink:
		eye = _path("M75 110Q89 122 103 110","none",6,"f4f5ff")
	var s := _both(eye)
	s += _both(_path("M116 99Q94 89 68 98L54 104L58 89L48 92Q65 65 98 72L93 65Q124 77 116 99Z","fbfbf6",5))
	s += _path("M66 139L69 181L80 176L84 196L98 190L106 204L119 196L132 212L145 195L160 203L166 187L180 195L185 172L195 177L192 137Z","ccd3e1",5)
	s += _path("M102 162Q128 198 154 162Z","e26d83",5)
	if sniff:
		s += '<g transform="translate(-5 -6) scale(1.04 1)">'
	s += _both(_path("M128 127Q78 113 45 139L54 144L41 164L62 159L61 176L80 166L81 180Q117 174 128 156","fffdf4",5))
	s += _both(_path("M73 154L89 145M95 164L107 149","none",5,"bec5d6"))
	s += _path("M104 132C109 121 148 121 152 132Q153 146 128 151Q103 146 104 132Z",INK)
	s += _oval(121,132,10,3,"817c99")
	if sniff:
		s += _both(_oval(116,141,5,4,"100e1f")) + '</g>'
	return s


static func _cap() -> String:
	var s := _path("M42 82Q12 65 40 45Q72 9 147 25L213 50L211 74Z","gear",6)
	s += _path("M48 81Q98 58 210 67L202 78L62 91Z",INK,4)
	return s


static func _curls() -> String:
	var s := _path("M44 112C11 99 26 53 50 53C44 24 85 14 99 28C112 1 155 8 164 26C195 11 218 34 208 58C236 70 226 108 202 111C194 87 167 106 154 85C142 100 118 106 102 84C88 107 58 86 44 112Z","fur",6)
	s += _path("M47 76Q33 53 68 54Q61 32 89 35M95 63Q89 44 117 46Q116 26 143 28M169 70Q186 51 200 73","none",7,"f1ab69")
	return s


static func _helmet(profile := false) -> String:
	var s := _path("M41 81Q43 13 124 15Q213 11 215 81Z","gold",6)
	s += _path("M109 62L106 15Q128 5 150 15L146 61","gear",5)
	s += _path("M73 38L65 59M183 38L191 59","none",6,"d77928")
	s += _path("M25 83Q20 63 57 63L202 63Q234 62 230 83L205 91L55 91Z","gold",6)
	if profile:
		s += _path("M39 108L92 115","none",9,"74dcf0")
		var lens := "M92 105Q95 90 153 92Q185 96 175 123Q168 145 121 142Q88 138 92 105Z"
		s += _path(lens,"none",10) + _path(lens,"none",5,"74dcf0") + _path("M104 118L113 106","none",5,"cffaff")
	return s


static func _crest() -> String:
	var s := _path("M100 65C48 4 176 -4 196 28L168 30L178 49L139 42L128 63Z","gear",6)
	s += _path("M109 42Q103 13 148 20","none",6,"ffc1d7")
	return s


static func _wings() -> String:
	return _both(_path("M73 102L31 75L50 75L37 55L76 70Z","gold",5))


static func _hat(id: String, _c: Array, side := false) -> String:
	var s := ""
	match id:
		"xiaoxue":
			s += _path("M59 28L83 41L81 50L57 43Z","ice",4)
			s += _path("M69 22L76 34L89 35L82 46L87 59L74 57L65 68L60 55L46 54L54 42L50 30L63 32Z","gear",5)
			s += _path("M69 34L65 56M58 40L76 50M58 48L78 41","none",4,"ffffff")
		"collie":
			s += _path("M201 48L235 23L228 53L244 55L210 78Z","gear",5)
			s += _path("M44 66Q128 35 212 66L214 91Q128 63 42 91Z","gear",6)
			s += _path("M147 53L158 67L145 77M169 56L180 70L168 80","none",6,INK)
		"samoyed":
			s += _path("M57 70Q73 14 128 20Q183 14 199 70Z","gear",6)
			s += _path("M87 59Q91 35 108 30M169 59Q165 35 148 30","none",6,"ffb198")
			s += _path("M58 53Q128 37 198 53Q217 58 202 84Q128 69 54 84Q39 58 58 53Z","fff5e2",6)
			s += _path("M70 68Q128 55 186 68","none",9,"ff594c")
			s += _oval(128,23,19,17,"fffefd",5)
		"dachshund":
			s += _path("M42 60Q128 36 214 60L214 82Q128 65 42 82Z","gear",5)
			s += _both(_oval(93,59,36,35,"gear",6) + _oval(93,59,25,25,"4f4052",4))
			s += _both(_path("M73 63Q69 33 105 42L82 76Z","ffb753"))
			s += _both(_path("M79 60L89 44M91 67L105 45","none",5,CREAM))
			s += _both(_oval(52,71,4,4,"ffec99"))
		"brawler":
			s += _path("M41 95Q95 40 208 84L202 60Q154 27 90 41Q53 47 41 95Z","gear",6)
			s += _path("M99 48L157 49L145 79L111 79Z","ffe295",4)
			s += _path("M118 58H138L128 70Z","0c7b70")
			s += _path("M58 119L72 133M72 119L58 133" if side else "M180 131L195 146M194 131L180 146","none",5,"ffe7bf")
		"one_armed":
			s += '<g transform="translate(11 -2) scale(.91 .98)">'
			s += _wings()
			s += _path("M52 78Q51 33 99 33L155 31Q211 25 203 77Q194 98 157 90L128 77L107 90Q64 100 52 78Z",INK,5)
			s += _both(_path("M61 75Q58 39 99 41Q130 38 113 69Q79 96 61 75Z","ice",4,"ff5377"))
			s += _both(_path("M72 73L88 51M85 75L101 54","none",5,"e4fbff"))
			s += '</g>'
		"gladiator":
			s += _crest()
			if side:
				s += _path("M48 126Q16 40 117 36Q215 28 209 92L142 97L80 87L59 139Z","gold",6)
			else:
				s += _path("M48 143Q16 40 117 36Q218 26 213 125L196 152L184 89L128 102L72 89L60 151Z","gold",6)
			s += _path("M66 66Q119 33 191 65L183 82L131 96L72 83Z","9a4468",4)
			s += _path("M109 72L128 53L147 72L128 98Z","ff6493",4)
			s += _path("M118 73L127 63","none",4,"fff3c6")
		"ranger":
			s += _path("M46 85Q55 46 88 27Q152 53 193 34L207 87Z","gear",6)
			s += _path("M48 72Q128 45 205 70L205 82L49 86Z","ffcd68",4)
			s += _path("M164 78Q193 13 241 13Q237 31 220 37L232 37Q214 62 164 78Z","fb535d",5)
			s += _path("M163 76L220 28","none",4,"ffd781")
			s += _path("M20 91Q71 60 166 74L229 60Q216 103 168 94Q129 77 51 101Z","gear",6)
			s += _oval(174,79,11,11,"ffd457",4)
		"hunter":
			if side:
				s += '<g transform="translate(-49 -7)">'
			s += '<circle cx="166" cy="120" r="26" fill="none" stroke="#281d37" stroke-width="9"/>'
			s += '<circle cx="166" cy="120" r="25" fill="none" stroke="#ffdb7f" stroke-width="5"/>'
			s += _path("M184 139Q213 158 190 188","none",4,"ffcc5d")
			s += _path("M172 101L184 113","none",4,"fff5c2")
			if side:
				s += '</g>'
		"mage":
			s += _path("M51 72Q82 33 131 12L176 19L148 37L199 80Z","gear",6)
			s += _path("M57 66L80 51Q125 60 174 53L189 69L127 80Z","ffb04f",4)
			s += _path("M12 84Q55 64 133 66Q189 73 243 88Q219 111 172 92Q114 72 48 99Q22 102 12 84Z","gear",6)
			s += _path("M127 35L135 55L157 58L141 73L144 94L125 83L104 92L109 71L93 54L117 54Z","gold",4)
			s += _oval(124,62,5,6,"fffce4")
		"engineer":
			s += _helmet()
			s += _path("M35 75H200","none",5,"fff398")
			if side:
				s += _path("M45 111H78M153 114H165","none",10)
				var glass := "M77 103Q95 88 142 98Q162 121 141 139Q117 151 91 139Q76 131 77 103ZM166 109Q175 92 207 97Q222 111 208 131Q188 147 169 131Z"
				return s + _path(glass,"none",10) + _path(glass,"none",5,"74dcf0") + _path("M89 116L97 106","none",5,"cffaff")
			s += _both(_path("M49 110Q50 93 76 94H103Q126 95 122 119L120 131Q114 153 78 143Q48 139 49 110Z","none",9))
			s += _both(_path("M49 110Q50 93 76 94H103Q126 95 122 119L120 131Q114 153 78 143Q48 139 49 110Z","none",4,"74dcf0"))
			s += _both(_path("M61 116L69 105","none",5,"cffaff"))
			s += _path("M122 110H134","none",6)
		"entrepreneur":
			s += _path("M161 37C124 -4 89 4 104 48Q112 71 160 50Q210 82 223 54Q242 0 197 12Z","gear",6)
			s += _path("M132 33L158 44L192 33","none",7,"ffbded")
			s += _oval(162,44,19,19,"ffd861",5)
			s += _path("M155 38H169V51H155Z","bc681e")
			s += _path("M181 89L200 81","none",5,"ef7091")
		"chunky":
			s += _cap()
			s += _path("M67 47L101 40L104 70L90 85L69 73Z","gold",4)
			s += _path("M75 61L85 54L96 60M76 69L86 63L97 68","none",4,"775547")
	return s

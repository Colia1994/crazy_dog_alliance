extends RefCounted

# 以 256 单位画布描出轮廓，启动时生成带 mipmap 的表情帧。所有场景共用缓存。
const SIZE := 256
const INK := "281d37"
const CREAM := "fff5df"
# 浅毛色、深毛色、角色色、服饰阴影。
const COATS := {
	"well_rounded": ["ffca6b","e2732e","ffb442","e63544"],
	"apprentice": ["709eee","263c79","63d9ff","2071d4"],
	"brawler": ["d89769","854638","51d3b3","156b73"],
	"one_armed": ["f2efff","aea6ce","ff6680","bf244e"],
	"gladiator": ["ffb887","a45738","fa84d7","ac2f76"],
	"ranger": ["ffda80","e99a40","a8e564","2b8957"],
	"hunter": ["b77549","703a32","f0cf86","874125"],
	"mage": ["ffae56","d65d30","b596ff","6738cf"],
	"engineer": ["565465","23233c","ff954a","d6581c"],
	"entrepreneur": ["fffdfd","f4dcff","ff89df","c232a1"],
	"chunky": ["68627a","2b263c","93adff","425388"],
	"schnauzer": ["a3aabe","38364c","93f5dc","0d928c"],
	"xiaoxue": ["ffffff","b5c4df","69edff","387cea"],
	"collie": ["646177","242138","d5f955","449c39"],
	"samoyed": ["fffefa","f9eada","ff7660","cc293a"],
	"dachshund": ["86503b","412635","ffb36b","b84d24"],
}


static func accent(id: String) -> Color:
	return Color(COATS.get(id, COATS.well_rounded)[2])


static func _path(d: String, fill := "none", w := 0, stroke := INK) -> String:
	var paint := "none" if fill == "none" else ("url(#%s)" % fill if fill.length() != 6 else "#" + fill)
	return '<path d="%s" fill="%s" stroke="#%s" stroke-width="%d"/>' % [d,paint,stroke,w]


static func _oval(x: int, y: int, rx: int, ry: int, fill: String, w := 0) -> String:
	return '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="#%s" stroke="#%s" stroke-width="%d"/>' % [x,y,rx,ry,fill,INK,w]


static func _both(part: String) -> String:
	return part + '<g transform="translate(256 0) scale(-1 1)">' + part + '</g>'


static func _gradient(key: String, top: String, bottom: String) -> String:
	return '<linearGradient id="%s" x1="0%%" x2="0%%" y1="0%%" y2="100%%"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient>' % [key,top,bottom]


static func create(id: String, blink := false, sniff := false, part := "portrait") -> ImageTexture:
	var c: Array = COATS[id]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><defs>'
	svg += _gradient("fur", c[0], c[1]) + _gradient("gear", c[2], c[3])
	svg += _gradient("gold", "fff596","ff9634") + _gradient("ice","9af7ff","4393ee")
	svg += '</defs><g stroke-linejoin="round" stroke-linecap="round">'
	if part == "portrait":
		svg += _body(id, c)
	svg += _head(id, c, part)
	if part != "ear":
		if part == "back":
			svg += _rear(id, c)
		elif part == "away":
			svg += _away(id, c, blink)
			svg += _helmet() if id == "engineer" else _hat(id, c, id == "brawler")
		else:
			svg += _profile(id, c, blink, sniff) if part == "side" else _face(id, c, blink, sniff)
			var hat := _hat(id, c, part == "side")
			# 正对镜头时配饰居中，侧跑的帽檐略向前探。
			if part == "side" and id not in ["xiaoxue", "hunter", "engineer", "one_armed"]:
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
			# 雪花在同一只耳朵旁，转身时随头翻到右侧。
			return '<g transform="translate(256 0) scale(-1 1)">' + _hat(id, c) + '</g>'
		"dachshund":
			return _path("M58 61Q128 86 198 61L205 84Q128 106 51 84Z","gear",5) + _path("M112 73H144V97H112Z","gold",4)
		"hunter":
			return _curls()
		"collie":
			return _path("M123 60L148 66L133 115L150 181L116 184L124 131L110 121Z","fffdf6") + _hat(id, c)
	return _hat(id, c)


static func _body(id: String, c: Array) -> String:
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
	if id in ["schnauzer","xiaoxue"]:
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
			ears = _path("M79 42Q37 4 9 48L16 103Q21 121 32 112L68 70Z","909bb7",6)
			ears += _path("M19 50Q33 28 58 40Q33 46 23 83Z","dbe2f4")
			shape = "M128 23Q201 21 206 78L220 141L206 137L211 159L192 155L191 171Q128 197 65 171L64 155L45 159L50 137L36 141L50 78Q55 21 128 23Z"
		"collie":
			ears = _path("M30 117L14 55L46 12Q55 4 64 16L100 74Z","fur",6)
			ears += _path("M34 94L29 51L53 31L73 67Z","ed8e89",4)
			ears += _path("M13 60Q11 14 49 10Q61 9 60 26Z","fur",5)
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
			ears = _path("M30 112L15 24Q13 4 31 13L88 53Z","fur",6)
			ears += _path("M38 75L29 30L66 58Z","a6eaff",4)
			shape = "M128 38Q185 26 206 89L232 104L222 112L246 149L216 146L223 164L186 167L164 184L128 192L92 184L70 167L33 164L40 146L10 149L34 112L24 104L50 89Q71 26 128 38Z"
		"ranger":
			ears = _path("M74 60Q26 49 15 105Q2 142 15 166L24 155Q24 188 60 178L75 140Z","fur",7)
			ears += _path("M35 95Q19 124 28 143","none",8,"ffcf74")
		"engineer":
			ears = _path("M88 59Q40 36 20 90C-7 168 53 189 65 136Z","fur",7)
			ears += _path("M46 68Q13 105 29 139","none",6,c[0])
		"brawler":
			shape = "M128 45Q193 42 208 81L229 147Q236 183 203 189Q128 204 53 189Q20 183 27 147L48 81Q63 42 128 45Z"
			ears = _path("M86 61Q23 12 12 87L47 114Z","fur",6) + _path("M16 85L53 65L46 99Z","965045")
		"one_armed":
			ears = _path("M75 79Q20 20 11 52L39 107L67 102Z","fur",6)
			shape = "M128 34Q218 29 205 127L182 165Q128 222 74 165L51 127Q38 29 128 34Z"
		"gladiator":
			ears = _path("M46 130Q6 98 10 45Q12 25 31 34Q76 50 94 78Z","fur",6)
			ears += _path("M51 109Q22 83 23 48Q60 60 74 88Z","ff8796",4)
			shape = "M128 43C65 42 39 91 46 140Q53 185 128 189Q203 185 210 140C217 91 191 42 128 43Z"
		"hunter":
			ears = _path("M75 65Q13 42 16 92Q-3 120 17 133C-4 172 26 199 55 181Q92 179 75 65Z","fur",6)
			ears += _path("M18 132Q37 111 48 130M26 159Q38 143 50 153","none",6,c[0])
		"mage":
			ears = _path("M39 126Q3 89 9 27Q12 5 42 21Q83 42 94 84Z","fur",6)
			ears += _path("M34 86Q21 61 22 34Q52 45 70 76Z","ff967e",4)
			shape = "M128 34Q216 34 215 124Q237 135 228 155Q190 185 128 185Q66 185 28 155Q19 135 41 124Q40 34 128 34Z"
		"entrepreneur":
			shape = "M128 39Q196 33 208 79Q233 90 220 112Q249 135 222 150Q226 173 198 174Q177 198 128 187Q79 198 58 174Q30 173 34 150Q7 135 36 112Q23 90 48 79Q60 35 128 39Z"
		"chunky":
			ears = _path("M40 110L21 14Q22 1 41 11L98 63Z","fur",6) + _path("M44 82L33 26L73 63Z","c36557")
	if part == "ear":
		if id == "schnauzer":
			return _path("M83 59Q31 5 13 61L20 113Q24 128 41 102L69 57Z","494458",6) + _path("M24 56Q30 40 50 47L28 88Z","757686")
		return ears
	var s := (_both(ears) if part == "portrait" else "") + _path(shape,"fur",6)
	if part in ["back","side","away"]:
		return s
	match id:
		"xiaoxue":
			s += _both(_path("M60 115Q60 74 112 90L115 129L77 143L55 132Z","8696b3"))
			s += _both(_path("M72 123L67 130M82 125L78 133","none",5,"ffc2ce"))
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
		"one_armed":
			s += _path("M71 71Q83 51 119 48L90 97L111 95L68 140L79 111L56 117Z","ec4868")
		"engineer","chunky":
			s += _both(_path("M51 128L86 139L104 129L128 148V181Q59 179 51 128Z","db8d59"))
			s += _both(_oval(86,96,14,8,"ffbd7e"))
		"gladiator","ranger","mage":
			s += _path("M123 56L138 63Q138 95 158 134L98 141Q120 95 123 56Z",CREAM)
		"well_rounded":
			s += _both(_oval(88,92,13,7,"fff1ca"))
	# 连续的奶油色脸颊与双瓣口鼻。
	if id == "one_armed":
		s += _path("M61 136L128 123L195 136Q174 173 128 188Q82 173 61 136Z",CREAM)
	elif id in ["well_rounded","apprentice","ranger","mage","gladiator","entrepreneur"]:
		s += _path("M42 135Q63 151 90 140L128 129L166 140Q192 151 214 135Q211 181 128 185Q45 181 42 135Z",CREAM)
	return s

# 横跑时保留近眼、远眼和一侧脸颊。近眼比远眼大，鼻梁和嘴都偏向跑动方向。
static func _profile(id: String, c: Array, blink: bool, sniff: bool) -> String:
	var s := ""
	var beard := id in ["schnauzer", "xiaoxue"]
	var stern := id in ["chunky", "brawler", "one_armed", "apprentice"]
	var mouth := CREAM
	match id:
		"xiaoxue", "schnauzer":
			if id == "schnauzer":
				s += _path("M85 47L101 44L95 23L121 32L131 12L145 30L164 20L153 48","fur",5)
			var brow := "788cae" if id == "xiaoxue" else "413e57"
			s += _path("M59 141L76 121Q78 70 152 88L156 123L114 151Z",brow)
			s += _path("M168 125L175 91Q210 72 211 131Z",brow)
		"apprentice","collie":
			s += _path("M56 149L76 130Q72 69 123 83L151 100L167 94Q204 64 213 129L227 143Q207 172 155 176Q89 184 56 149Z","f5f9ff")
			s += _path("M132 64L162 72L180 62L161 103L146 103Z","f5f9ff")
		"one_armed":
			s += _path("M85 54L140 57L84 99L110 99L59 136L72 112L52 121Z","ee4868")
		"brawler":
			s += _path("M142 67L171 69L181 132L142 138Z",CREAM)
			s += _path("M68 131Q73 74 119 87Q147 96 145 131ZM178 132Q174 85 198 87Q212 89 215 133Z","77453c")
		"hunter","dachshund","engineer","chunky":
			mouth = "ffaa66" if id == "dachshund" else "ffcd8d"
			s += _oval(107,92,17,7,mouth) + _oval(189,93,10,6,mouth)
		"well_rounded":
			s += _oval(109,87,16,8,CREAM) + _oval(189,88,10,6,CREAM)
		"ranger", "gladiator", "mage":
			s += _path("M136 61L156 63L172 139L128 138L145 103Z",mouth)
	if not beard:
		s += _path("M54 133Q88 150 130 132L187 123L207 144Q200 178 157 183Q89 192 54 133Z",mouth)
	# 远眼略窄，留出鼻梁和腮红。帽檐下也要看到高光。
	var eye_y := 110 if beard else 112
	for far in [false, true]:
		var x := 191 if far else 117
		var r := 12 if far else 18
		if blink:
			s += _path("M%d %dq%d -16 %d 0" % [x-r,eye_y,r,r*2],"none",7,"f2fbff" if beard else INK)
		else:
			s += _oval(x,eye_y,r,r+4,INK)
			s += _oval(x+1,eye_y+9,r-4,5,c[2])
			s += _oval(x+1,eye_y+4,r-5,8,INK)
			s += _oval(x-3,eye_y-7,4 if far else 6,5 if far else 6,"ffffff")
			s += _oval(x+6,eye_y+2,2,2,"ffffff")
	if stern:
		s += _path("M89 90L135 103M183 105L201 95","none",8)
	s += _oval(82,137,14,7,"ff8993")
	if beard:
		s += _path("M148 93Q115 82 75 105L82 93L59 100Q81 68 107 74L98 63Q147 63 148 93ZM169 94Q180 61 209 74L203 79Q216 84 221 103L204 93L208 101Q188 86 169 94Z","fffef9",6)
		s += _path("M80 144L87 176L101 170L111 195L128 185L139 203L157 194L175 210L188 193L203 200L206 184L220 193L222 161L230 163L221 128Z","b1d7fb" if id == "xiaoxue" else "c4cee6",6)
	if sniff:
		s += '<g transform="rotate(-5 123 140)">'
	if beard:
		s += _path("M148 150Q175 207 202 148Z","f66b84",6)
		s += _path("M182 129Q131 114 68 149L93 148L63 171L97 164L95 180L120 168L116 185Q161 173 182 153Q206 172 225 171L221 163L241 167L232 151L247 143Q228 123 182 129Z","fffdf5",6)
		s += _path("M113 153L133 142M140 161L153 146","none",5,"b2c1d5")
	else:
		s += _path("M112 143Q145 125 179 133Q208 127 232 131C250 139 236 163 217 168L198 179L147 182",mouth)
		s += _path("M206 129Q233 125 239 141Q243 162 198 179L152 184","none",6)
		s += _path("M94 149Q120 135 143 132L158 179L123 179L100 165Z",mouth)
		if id == "brawler":
			s += _path("M122 147Q113 170 132 179L143 177Q172 198 194 178Q230 187 239 150L216 138",mouth,5)
			s += _path("M134 163Q167 159 179 165Q191 157 223 162","none",6)
			s += _path("M138 162L145 146L154 163ZM200 161L211 145L217 162Z","ffffff",4)
		elif stern:
			s += _path("M145 164Q168 159 183 155Q201 162 213 153","none",5)
			if id == "chunky":
				s += _path("M151 163L157 150L165 161Z","ffffff",4)
		else:
			s += _path("M147 155Q145 184 166 182Q186 181 189 152Z","fa6a84",5)
			s += _path("M131 149Q148 169 183 151Q203 165 217 149","none",6)
			s += _path("M167 161L166 170","none",4,"b6325b")
	if id == "brawler":
		s += _path("M149 130Q162 118 197 124Q222 135 194 148Q164 155 149 130Z",INK,3)
		s += _oval(170,130,10,3,"918599")
	else:
		s += _path("M162 136Q170 128 197 130Q217 134 202 146Q193 155 181 154Q162 148 162 136Z",INK,3)
		s += _oval(179,136,9,3,"918599")
	if sniff:
		s += '</g>'
	return s


# 斜向远离镜头时，鼻尖抬到眼睛侧面，只看到近侧的眼睛和胡须。
static func _away(id: String, c: Array, blink: bool) -> String:
	var beard := id in ["schnauzer","xiaoxue"]
	var muzzle := "f6b471" if id in ["engineer","chunky","hunter","dachshund"] else CREAM
	var s := ""
	if beard:
		if id == "schnauzer":
			s += _path("M85 47L101 44L95 23L121 32L131 12L145 30L164 20L153 48","fur",5)
		s += _path("M103 131Q116 78 175 80L200 120L124 150Z","7785a0" if id == "xiaoxue" else "38364c")
		s += _path("M117 135L131 183L148 174L164 195L179 180L203 183L202 158L229 151L220 125Z","c3d6eb",5)
		s += _path("M216 102Q154 109 91 150L124 146L107 169L143 155L143 169L166 154L171 167Q221 152 239 120Z","fffdf5",6)
		s += _path("M159 145L177 128M184 144L199 129","none",5,"b6bed2")
	elif id in ["apprentice","collie"]:
		s += _path("M83 146Q117 135 134 96Q148 70 189 99L206 84L210 145Q143 181 83 146Z","eaf6ff")
	elif id == "one_armed":
		s += _path("M78 66L128 63L95 96L119 94L62 139L77 112L56 123Z","ee4868")
	elif id in ["dachshund","chunky","engineer"]:
		s += _oval(158,91,16,6,muzzle)
	if not beard:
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
	elif id in ["apprentice", "chunky", "brawler", "one_armed"]:
		s += _path("M137 92L176 101","none",7)
	elif id == "engineer":
		s += _path("M58 114L126 110","none",6,"74dcf0")
		s += _path("M128 108Q128 89 168 92Q201 89 201 114Q198 136 163 137Q128 137 128 108Z","none",5,"74dcf0")
	s += _oval(130,129,12,6,"fb8a84")
	s += _path("M209 107Q220 96 242 95Q254 99 244 115Q236 125 221 120Z",INK,4)
	return s + _oval(229,103,7,3,"9691ae")


static func _face(id: String, c: Array, blink: bool, sniff: bool) -> String:
	var s := ""
	var stern := id in ["chunky","brawler","one_armed","apprentice"]
	if id in ["schnauzer","xiaoxue"]:
		return _whiskers(blink, sniff, id == "xiaoxue")
	if id == "collie":
		s += _path("M107 67H149L136 87L156 143H95L120 94L108 98L118 83Z","fffdf6")
		s += _both(_path("M64 124Q72 89 101 101L114 137L94 145L69 137Z","fffdf6"))
		s += _both(_path("M73 99L103 93","none",5,"cbc6df"))
	if id != "engineer":
		s += _both(_oval(67,142,12,6,"f2807a" if id != "apprentice" else "e99fb8"))
	var spot := _oval(90,120,14,18,INK)
	spot += _oval(90,128,10,6,c[2]) + _oval(90,122,9,10,INK)
	spot += _oval(85,112,5,5,"ffffff") + _oval(96,121,2,2,"ffffff")
	if blink:
		spot = _path("M76 121Q90 109 104 121","none",7)
	elif id == "entrepreneur":
		spot += _path("M81 111L72 106M84 108L81 101","none",4)
	if id == "samoyed":
		spot += _path("M73 99Q85 88 97 96","none",5,"b27862")
	if stern:
		spot += _path("M72 94L107 109","none",8)
	s += _both(spot)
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
	var muzzle: String = "ffd49b" if id in ["hunter","engineer","chunky"] else CREAM
	s += _both(_oval(111,151,28,19,muzzle))
	if id in ["brawler","chunky"]:
		s += _path("M96 165Q113 158 128 165Q143 158 160 165","none",5)
		s += _both(_path("M97 164L102 151L110 163Z","ffffff",3))
	elif id in ["hunter","ranger","one_armed","engineer"]:
		s += _path("M107 154Q118 165 128 154Q144 169 158 149","none",5)
	else:
		s += _path("M112 157C111 185 145 185 144 157Z","f36780",4)
		s += _path("M128 159L128 167","none",3,"b7365a")
		s += _both(_path("M101 151Q113 166 128 153","none",5))
	s += _path("M128 155C120 155 107 141 115 136C120 132 136 132 141 136C149 141 136 155 128 155Z",INK)
	s += _oval(124,139,6,2,"89758b")
	return s


# 雪纳瑞的折耳、两撮白眉和长方形络腮胡要在战斗尺寸也能辨认。
static func _whiskers(blink: bool, sniff: bool, snow: bool) -> String:
	var eye := _oval(89,111,15,16,INK) + _oval(89,118,11,6,"55d5fa" if snow else "48978c") + _oval(85,106,5,5,"ffffff")
	if blink:
		eye = _path("M75 110Q89 122 103 110","none",6,"f4f5ff")
	var s := _both(eye)
	if snow:
		s += _both(_path("M117 92Q97 84 78 94L59 103L65 91L49 94Q59 71 85 72L79 64Q113 64 117 92Z","ffffff",5))
	else:
		s += _both(_path("M116 99Q94 89 68 98L54 104L58 89L48 92Q65 65 98 72L93 65Q124 77 116 99Z","fbfbf6",5))
	s += _path("M66 139L69 181L80 176L84 196L98 190L106 204L119 196L132 212L145 195L160 203L166 187L180 195L185 172L195 177L192 137Z","a4d9ff" if snow else "ccd3e1",5)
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


static func _helmet() -> String:
	var s := _path("M41 81Q43 13 124 15Q213 11 215 81Z","gold",6)
	s += _path("M109 62L106 15Q128 5 150 15L146 61","gear",5)
	s += _path("M73 38L65 59M183 38L191 59","none",6,"d77928")
	s += _path("M25 83Q20 63 57 63L202 63Q234 62 230 83L205 91L55 91Z","gold",6)
	return s


static func _crest() -> String:
	var s := _path("M100 65C48 4 176 -4 196 28L168 30L178 49L139 42L128 63Z","gear",6)
	s += _path("M109 42Q103 13 148 20","none",6,"ffc1d7")
	return s


static func _wings() -> String:
	return _both(_path("M68 102L7 62L35 62L13 22L78 65Z","gold",5))


static func _hat(id: String, _c: Array, side := false) -> String:
	var s := ""
	match id:
		"xiaoxue":
			s += _path("M105 35L87 30Q111 10 140 24L132 12Q158 11 177 35","fdfdff",5)
			s += _path("M32 63L83 20Q92 13 97 24Q99 30 92 36L46 76Z","ice",4)
			s += _path("M53 5L62 24L87 19L74 41L87 63L62 58L53 77L44 58L19 63L32 41L19 19L44 24Z","gear",5)
			s += _path("M53 23V59M37 32L69 50M37 50L69 32","none",5,"ffffff")
		"collie":
			s += _path("M98 46L80 28L115 32L107 13Q144 10 170 43","fur",5)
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
		"well_rounded":
			s += _path("M92 52Q98 36 121 43L112 29Q148 29 160 52","fur",5)
			s += _path("M99 51Q108 45 120 47","none",4,"ffe2a2")
		"apprentice":
			s += _path("M126 66L96 28L118 32L107 10Q146 8 152 34L175 21L150 56","fur",5)
			s += _path("M121 36L135 48","none",4,"80e9ff")
		"brawler":
			s += _path("M41 95Q95 40 208 84L202 60Q154 27 90 41Q53 47 41 95Z","gear",6)
			s += _path("M99 48L157 49L145 79L111 79Z","ffe295",4)
			s += _path("M118 58H138L128 70Z","0c7b70")
			s += _path("M58 119L72 133M72 119L58 133" if side else "M180 131L195 146M194 131L180 146","none",5,"ffe7bf")
		"one_armed":
			s += _wings()
			s += _path("M52 78Q51 33 99 33L155 31Q211 25 203 77Q194 98 157 90L128 77L107 90Q64 100 52 78Z",INK,5)
			s += _both(_path("M61 75Q58 39 99 41Q130 38 113 69Q79 96 61 75Z","ice",4,"ff5377"))
			s += _both(_path("M72 73L88 51M85 75L101 54","none",5,"e4fbff"))
		"gladiator":
			s += _crest()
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
			s += _curls()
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
			s += _path("M144 62C100 28 65 62 80 81Q56 83 50 101Q30 63 69 44L115 28L157 36","fur",5)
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

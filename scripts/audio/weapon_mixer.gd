extends Node

# 6 个装备位可以同时起音，另外两个声部留给上一次挥击的余音。
const VOICES := 8
const BANK := "res://assets/audio/"
const RETRIGGER_MS := 38
const PITCHES := [1.0, 1.032, 0.976, 1.013, 0.958, 1.044, 0.989]
const PEAK_GAIN := 0.19
# 沿用同类武器的短音效，每件独立触发和限流。
const VARIANTS := {
	"chain_leash":["hammer", 0.85], "whistle_dart":["crossbow", 1.28],
	"ember_kite":["flamethrower", 0.82], "coil_hook":["spring_bone", 1.18],
	"moon_fang":["sword", 0.78], "star_bow":["crossbow", 0.79],
	"storm_lantern":["tesla_coil", 0.79], "gear_hound":["rocket_launcher", 1.18],
}

var _clips := {}
var _voices: Array[AudioStreamPlayer] = []
var _last := {}
var _takes := {}
var _cursor := 0
var _levels := PackedFloat32Array()
var _volume := 0.75


func _ready() -> void:
	# Resolve the imported samples once, including in an exported game pack.
	for file in ResourceLoader.list_directory(BANK):
		if file.ends_with(".wav"):
			_clips[file.get_basename()] = load(BANK + file)
	for id in VARIANTS:
		_clips[id] = _clips[VARIANTS[id][0]]
	_levels.resize(VOICES)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(voice)
		_voices.append(voice)


func set_volume(value: float) -> void:
	_volume = clampf(value, 0.0, 1.0)
	if is_zero_approx(_volume):
		silence()
	else:
		_apply_levels()


func silence() -> void:
	for voice in _voices:
		voice.stop()
	_last.clear()


func play(id: String, preview := false) -> void:
	if _volume <= 0.0 or not _clips.has(id):
		return
	var now := Time.get_ticks_msec()
	# Coalesce only identical transients. A preview must never swallow the first shot.
	if not preview:
		if now - int(_last.get(id, -RETRIGGER_MS)) < RETRIGGER_MS:
			return
		_last[id] = now
	var index := _cursor
	for i in VOICES:
		var candidate := (_cursor + i) % VOICES
		if not _voices[candidate].playing:
			index = candidate
			break
	_cursor = (index + 1) % VOICES
	var voice := _voices[index]
	var take: int = _takes.get(id, 0)
	_takes[id] = (take + 1) % PITCHES.size()
	voice.stream = _clips[id]
	voice.pitch_scale = PITCHES[take] * (VARIANTS[id][1] if VARIANTS.has(id) else 1.0)
	_levels[index] = 0.68 if preview else 1.0
	_apply_levels(index)
	voice.play()


func _apply_levels(incoming := -1) -> void:
	var count := 0
	for i in _voices.size():
		if i == incoming or _voices[i].playing:
			count += 1
	if count == 0:
		return
	# Equal gain for the whole volley, including the first slot. At 8 voices
	# the summed worst-case peak of the 0.85-peak clips stays below 0.63.
	var gain := _volume * PEAK_GAIN / sqrt(1.0 + 0.47 * (count - 1))
	for i in _voices.size():
		if i == incoming or _voices[i].playing:
			_voices[i].volume_linear = gain * _levels[i]

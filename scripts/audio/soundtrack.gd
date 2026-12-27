extends Node

signal enabled_changed(enabled: bool)
signal volumes_changed()

const ContactMixer := preload("res://scripts/audio/contact_mixer.gd")
const WeaponMixer := preload("res://scripts/audio/weapon_mixer.gd")
const DEFAULT_MUSIC := 60
const DEFAULT_EFFECTS := 75

const ROOFTOP := "res://assets/music/rooftop.ogg"
const STREET := "res://assets/music/street.ogg"
const OVERDRIVE := "res://assets/music/overdrive.ogg"
const VOLUME := 0.108
const FADE_SECONDS := 0.5

var enabled := true
var music_percent := DEFAULT_MUSIC
var effects_percent := DEFAULT_EFFECTS
var _settings_path := "" if DisplayServer.get_name() == "headless" else "user://audio.cfg"
var _dirty := false
var _attacks: WeaponMixer
var _contacts: ContactMixer
var _weights := [0.0, 0.0]
var _players: Array[AudioStreamPlayer] = []
var _active: AudioStreamPlayer
var _fade: Tween
var _resume_at := {}
var _tap: AudioStreamPlayer
var _tag: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	if OS.has_feature("web"):
		_start.call_deferred(false)
	else:
		_start(true)


func _start(defer_effects := false) -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		# 微信单线程环境下避免在切歌时把整首乐曲解码为采样。
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)
	_tap = _button_sound(false)
	_tag = _button_sound(true)
	_apply_effects()
	if not defer_effects:
		prepare_effects()
	GameManager.state_changed.connect(_sync)
	GameManager.wave_started.connect(_sync)
	_sync()


# 菜单分帧备好战斗音效，提前试听或直接进局也走同一入口。
func prepare_effects() -> void:
	if _attacks or _players.is_empty():
		return
	_attacks = WeaponMixer.new()
	add_child(_attacks)
	_contacts = ContactMixer.new()
	add_child(_contacts)
	_apply_effects()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		if event.alt_pressed or event.is_command_or_control_pressed():
			return
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	enabled = not enabled
	_dirty = true
	save_settings()
	if not enabled and _tap:
		_tap.stop()
		_tag.stop()
		if _attacks:
			_attacks.silence()
			_contacts.silence()
	enabled_changed.emit(enabled)
	if not _players.is_empty():
		_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_settings()


func _load_settings() -> void:
	var settings := ConfigFile.new()
	if _settings_path.is_empty() or settings.load(_settings_path) != OK:
		return
	var on = settings.get_value("audio", "enabled", true)
	var music = settings.get_value("audio", "music", DEFAULT_MUSIC)
	var effects = settings.get_value("audio", "effects", DEFAULT_EFFECTS)
	enabled = on if on is bool else true
	music_percent = clampi(music, 0, 100) if music is int else DEFAULT_MUSIC
	effects_percent = clampi(effects, 0, 100) if effects is int else DEFAULT_EFFECTS


func save_settings() -> void:
	if not _dirty or _settings_path.is_empty():
		return
	var settings := ConfigFile.new()
	settings.set_value("audio", "enabled", enabled)
	settings.set_value("audio", "music", music_percent)
	settings.set_value("audio", "effects", effects_percent)
	if settings.save(_settings_path) == OK:
		_dirty = false


func set_music_percent(value: int) -> void:
	value = clampi(value, 0, 100)
	if value == music_percent:
		return
	music_percent = value
	_dirty = true
	for i in _players.size():
		_set_weight(_weights[i], i)
	volumes_changed.emit()


func set_effects_percent(value: int) -> void:
	value = clampi(value, 0, 100)
	if value == effects_percent:
		return
	effects_percent = value
	_dirty = true
	if _tap:
		_apply_effects()
	volumes_changed.emit()


func _apply_effects() -> void:
	if _attacks:
		_attacks.set_volume(effects_percent / 100.0)
		_contacts.set_volume(effects_percent / 100.0)
	var gain := float(effects_percent) / DEFAULT_EFFECTS
	_tap.volume_linear = db_to_linear(-18.0) * gain
	_tag.volume_linear = db_to_linear(-21.0) * gain
	if effects_percent == 0:
		_tap.stop()
		_tag.stop()


func play_attack(weapon_id: String, preview := false) -> void:
	if enabled and effects_percent > 0:
		if not _attacks:
			prepare_effects()
		if _attacks:
			_attacks.play(weapon_id, preview)


func play_contact(source: String, critical: bool, lethal: bool, player_hit: bool) -> void:
	if enabled and effects_percent > 0:
		if not _contacts:
			prepare_effects()
		if _contacts:
			_contacts.request(source, critical, lethal, player_hit)


func play_sample() -> void:
	play_attack("pistol", true)


# 短木扣与碰撞的两片狗牌。只在启动时合成，不采样游戏的随机数。
func _button_sound(tag: bool) -> AudioStreamPlayer:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 24000
	var pcm := PackedByteArray()
	var count := 5280 if tag else 1680
	pcm.resize(count * 2)
	for i in count:
		var t := float(i) / sound.mix_rate
		var value := 0.0
		if tag:
			for f in [1174.66, 1567.98]:
				var delay := t if f < 1200 else t - 0.046
				if delay > 0:
					var phase: float = TAU * f * delay
					value += (sin(phase) + 0.32 * sin(phase * 2.68)) * exp(-delay * 34) * minf(delay * 900, 1)
		else:
			var phase := TAU * (540.0 * t - 1350.0 * t * t)
			value = (sin(phase) + 0.5 * sin(phase * 2.92) + 0.2 * sin(phase * 4.82)) * exp(-t * 92)
		pcm.encode_s16(i * 2, roundi(value * 11000.0 * minf((count - i) / 200.0, 1.0)))
	sound.data = pcm
	var voice := AudioStreamPlayer.new()
	voice.stream = sound
	voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(voice)
	return voice


func tap() -> void:
	if enabled and effects_percent > 0 and _tap:
		_tap.play()


func jingle() -> void:
	if enabled and effects_percent > 0 and _tag:
		_tag.play()


func _track() -> String:
	match GameManager.current_state:
		GameEnums.GameState.BOSS:
			return OVERDRIVE
		GameEnums.GameState.WAVE_ACTIVE:
			return OVERDRIVE if WaveData.has_boss(GameManager.current_wave) else STREET
		_:
			return ROOFTOP


# 只占用已停止的备用播放器，保留菜单播放位置和仍在淡出的曲目。
func prepare_street() -> void:
	if not enabled or music_percent == 0 or not _active or _active.stream.resource_path != ROOFTOP:
		return
	for player in _players:
		if player == _active or player.playing:
			continue
		if not player.stream or player.stream.resource_path != STREET:
			_assign_track(player, STREET)
		return


func _assign_track(player: AudioStreamPlayer, path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var stream := load(path) as AudioStreamOggVorbis
	if not stream:
		return false
	stream.loop = true
	player.stream = stream
	return true


func _sync(_value := 0) -> void:
	var incoming: AudioStreamPlayer
	if enabled:
		var path := _track()
		if _active and _active.stream.resource_path == path:
			return
		# Returning mid-fade can reuse the other player's current playback.
		for player in _players:
			if player.stream and player.stream.resource_path == path:
				incoming = player
				break
		if not incoming:
			# A third track may arrive before the previous transition has finished.
			incoming = _players[0] if _weights[0] < _weights[1] else _players[1]
			if not _assign_track(incoming, path):
				return
		if not incoming.playing:
			_set_weight(0.0, _players.find(incoming))
			incoming.play(_resume_at.get(path, 0.0))
	elif not _active:
		return
	if _fade:
		_fade.kill()
	_active = incoming
	_fade = create_tween().set_parallel()
	# Crossfade the two tracks independently of the live music slider.
	for i in _players.size():
		var target := 1.0 if _players[i] == _active else 0.0
		_fade.tween_method(_set_weight.bind(i), _weights[i], target, FADE_SECONDS)
	_fade.chain().tween_callback(_stop_inactive)


func _set_weight(weight: float, index: int) -> void:
	_weights[index] = weight
	_players[index].volume_linear = weight * VOLUME * music_percent / DEFAULT_MUSIC


func _stop_inactive() -> void:
	for player in _players:
		if player == _active or not player.playing:
			continue
		# 补给、升级和战斗交替出现，回到曲子时从最近的小节开头接续。
		var track := player.stream as AudioStreamOggVorbis
		if track.resource_path != OVERDRIVE and track.bpm > 0:
			var bar := track.bar_beats * 60.0 / track.bpm
			var next := roundf(player.get_playback_position() / bar) * bar
			_resume_at[track.resource_path] = next if next < track.get_length() - 0.01 else 0.0
		player.stop()

extends Node

signal enabled_changed(enabled: bool)

const ROOFTOP := "res://assets/music/rooftop.ogg"
const STREET := "res://assets/music/street.ogg"
const OVERDRIVE := "res://assets/music/overdrive.ogg"
const VOLUME := 0.16
const FADE_SECONDS := 0.5

var enabled := true
var _players: Array[AudioStreamPlayer] = []
var _active: AudioStreamPlayer
var _fade: Tween
var _resume_at := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	_start()


func _start() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)
	GameManager.state_changed.connect(_sync)
	GameManager.wave_started.connect(_sync)
	_sync()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		if event.alt_pressed or event.is_command_or_control_pressed():
			return
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	enabled = not enabled
	enabled_changed.emit(enabled)
	if not _players.is_empty():
		_sync()


func _track() -> String:
	match GameManager.current_state:
		GameEnums.GameState.BOSS:
			return OVERDRIVE
		GameEnums.GameState.WAVE_ACTIVE:
			return OVERDRIVE if GameManager.current_wave == GameManager.max_waves else STREET
		_:
			return ROOFTOP


func _sync(_value := 0) -> void:
	var incoming: AudioStreamPlayer
	if enabled:
		var path := _track()
		if _active and _active.stream.resource_path == path:
			return
		if not ResourceLoader.exists(path):
			return
		# Returning mid-fade can reuse the other player's current playback.
		for player in _players:
			if player.stream and player.stream.resource_path == path:
				incoming = player
				break
		if not incoming:
			var stream := load(path) as AudioStreamOggVorbis
			if not stream:
				return
			stream.loop = true
			# A third track may arrive before the previous transition has finished.
			incoming = _players[0] if _players[0].volume_linear < _players[1].volume_linear else _players[1]
			incoming.stream = stream
		if not incoming.playing:
			incoming.volume_linear = 0.0
			incoming.play(_resume_at.get(path, 0.0))
	elif not _active:
		return
	if _fade:
		_fade.kill()
	_active = incoming
	_fade = create_tween().set_parallel()
	for player in _players:
		_fade.tween_property(player, "volume_linear", VOLUME if player == _active else 0.0, FADE_SECONDS)
	_fade.chain().tween_callback(_stop_inactive)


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

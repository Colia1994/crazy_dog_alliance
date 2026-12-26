# godot --headless --fixed-fps 60 --script res://tests/contact_sound.gd
extends SceneTree

const Mixer := preload("res://scripts/audio/contact_mixer.gd")
const Cue := Mixer.Cue
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var sound := root.get_node("Soundtrack")
	sound.play_contact("hammer", true, true, false)
	_check(sound._contacts == null, "normal headless runs skip audio")
	seed(6358)
	var next := randi()
	seed(6358)
	sound._start()
	var mix: Mixer = sound._contacts
	var count := sound.get_child_count()
	for i in range(1, mix._clips.size()):
		var sample := mix._clips[i]
		var pcm := sample.data
		var peak := 0
		for j in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(j)))
		_check(peak > 10000 and peak * Mixer.GAINS[i] / 32768.0 < 0.10, "contact peak budget")
		_check(pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0, "clean boundaries")
		_check(sample.get_length() / 0.96 < Mixer.GAP_MS[i] * 0.001, "tail ends before next cue")

	sound.play_contact("pistol", false, false, false)
	await process_frame
	_check(mix._last == Cue.LIGHT and mix.playing, "light contact")
	# Hold the gate for time-independent assertions even on a slow build machine.
	mix._next_ms = Time.get_ticks_msec() + 1000
	sound.play_contact("smg", false, false, false)
	_check(mix._pending == Cue.NONE, "rate limit crosses identical and mixed sources")
	sound.play_contact("pistol", false, true, false)
	_check(mix._pending == Cue.FINISH, "finishing accent")
	for i in 100:
		sound.play_contact("shotgun", false, i % 2 == 0, false)
		sound.play_contact("fist", false, false, false)
	await process_frame
	_check(mix._last == Cue.HEAVY and mix._variation == 2, "one heavy contact for entire burst")
	var heavy := mix.stream
	sound.play_contact("knife", true, false, false)
	sound.play_contact("hammer", false, true, false)
	await process_frame
	_check(mix._last == Cue.CRITICAL and mix.stream != heavy, "critical accent takes priority")
	var crit := mix.stream
	sound.play_contact("", false, false, true)
	sound.play_contact("sword", true, true, false)
	await process_frame
	_check(mix._last == Cue.HURT and mix.stream != crit and mix.playing, "player hurt wins")
	sound.play_contact("sword", true, true, false)
	_check(mix._pending == Cue.NONE, "protect hurt cue")
	_check(sound.get_child_count() == count and randi() == next, "bounded voices and unchanged RNG")

	sound.set_effects_percent(50)
	var gain := mix.volume_linear
	sound.set_music_percent(0)
	_check(is_equal_approx(gain, Mixer.GAINS[Cue.HURT] * 0.5), "live effects level")
	var accents := {}
	for id in ItemData.STRIKERS:
		mix._next_ms = 0
		for i in 10:
			sound.play_contact(id, false, false, false)
		await process_frame
		_check(mix._last == Cue.FOLLOWUP and mix.stream.get_length() < 0.08, "short follow-up contact")
		accents[hash(mix.stream.data)] = true
	_check(accents.size() == 4 and sound.get_child_count() == count, "four accents, no extra players")
	mix._next_ms = 0
	sound.play_contact("tracer_round", false, true, false)
	sound.play_contact("sword", true, true, false)
	_check(mix._pending == Cue.CRITICAL, "critical over follow-up")
	sound.set_effects_percent(0)
	sound.play_contact("", false, false, true)
	_check(not mix.playing and mix._pending == Cue.NONE, "effects mute stops playback")
	sound.set_effects_percent(100)
	sound.play_contact("hammer", false, false, false)
	sound.toggle()
	sound.play_contact("", false, false, true)
	await process_frame
	_check(not mix.playing and mix._pending == Cue.NONE, "master mute cancels deferred cue")
	await create_timer(0.65).timeout
	OS.delay_msec(150)
	await process_frame
	print("Contact sound failures: ", failures)
	quit(int(failures > 0))

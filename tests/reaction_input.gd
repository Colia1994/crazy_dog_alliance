extends RefCounted

# Test-only 60 Hz keyboard driver. Sample the visible cue, then commit that
# direction after a delay. Independent streams keep timing matched across modes.
const SAMPLE := 9
const MIN_DELAY := 14
const MAX_DELAY := 22
const MODES := ["react", "slip", "stress"]

var stats := {"decisions":0, "errors":0, "delay_frames":0}
var _timing := RandomNumberGenerator.new()
var _errors := RandomNumberGenerator.new()
var _slip_chance := 0.0
var _extra_delay := 0
var _correction := Vector2i(27, 45)
var _frame := 0
var _pending: Array[Dictionary] = []
var _held := Vector2.ZERO
var _blocked_until := 0


func _init(run_seed: int, mode: String) -> void:
	assert(mode in MODES)
	_timing.seed = hash(["reaction", run_seed])
	_errors.seed = hash(["mistake", run_seed])
	if mode == "slip":
		_slip_chance = 0.10
	elif mode == "stress":
		_slip_chance = 0.15
		_extra_delay = 13
		_correction = Vector2i(45, 72)


func tick(intent: Vector2) -> Vector2:
	if _frame % SAMPLE == 0:
		var delay := _timing.randi_range(MIN_DELAY, MAX_DELAY) + _extra_delay
		# Delay jitter is shorter than the sampling interval, so inputs stay ordered.
		_pending.append({"due":_frame + delay, "delay":delay, "intent":intent})
	if not _pending.is_empty() and _pending[0].due == _frame:
		var command: Dictionary = _pending.pop_front()
		stats.decisions += 1
		stats.delay_frames += command.delay
		if _frame >= _blocked_until:
			_apply(command.intent)
	_frame += 1
	return _held


func _apply(intent: Vector2) -> void:
	if _slip_chance == 0.0 or _errors.randf() >= _slip_chance:
		_held = intent
		return
	# A missed turn, a released key or the wrong direction lasts until correction.
	var mistake := _errors.randi_range(0, 2)
	var wrong := _held if mistake == 0 else (Vector2.ZERO if mistake == 1 else -intent)
	if wrong == intent:
		_held = intent
		return
	stats.errors += 1
	_held = wrong
	_blocked_until = _frame + _errors.randi_range(_correction.x, _correction.y)

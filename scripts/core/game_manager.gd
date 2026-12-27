extends Node

# GameManager - 全局单例(autoload)。
# 仅承担跨场景的"瘦数据"角色: 角色选择、难度、统计与游戏状态。
# 真正的游戏循环 / 系统协调由 game_scene.gd 在场景内执行。
#
# 场景流转: main_menu.tscn → character_select.tscn → game.tscn → main_menu.tscn

signal state_changed(new_state: GameEnums.GameState)
signal wave_started(wave_number: int)
signal wave_ended(wave_number: int)
signal game_over(victory: bool)
signal stats_updated()
signal arena_ready

const MAIN_MENU_SCENE: String = "res://scenes/main/main_menu.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/main/character_select.tscn"
const GAME_SCENE: String = "res://scenes/main/game.tscn"

# Keep only the scene resources. Every visit still creates new nodes and run state.
var _roster_scene: PackedScene
var _arena_scene: PackedScene
var _prepared_arena: PackedScene
var _warmup: Array[Callable] = []
var _scripts: Array[Resource] = []
var _first_frame := 0
var _warmup_budget_us := 3000 if OS.has_feature("web") else 12500
const ParcelArt := preload("res://scripts/utils/snack_tree_art.gd")

# ---------- 跨场景持久数据 ----------

var current_state: GameEnums.GameState = GameEnums.GameState.MENU
var current_wave: int = 0
var max_waves: int = WaveData.CAMPAIGN_WAVES # 主线通关门槛，无尽不改变它。
var danger_level: GameEnums.DangerLevel = GameEnums.DangerLevel.D0

# 当前选定的角色与难度，由 character_select 写入，由 game_scene 读取。
var current_character: CharacterData = null
var starting_weapon_id := ""
var run_seed: int = 0
var loot_motion := RandomNumberGenerator.new()

# 运行时聚合数据(由 game_scene 同步上来，供 GameOverUI 展示)。
var current_materials: int = 0
var current_xp: int = 0
var current_level: int = 1
var enemies_killed: int = 0
var waves_survived: int = 0
var last_run_victory: bool = false
const Progress := preload("res://scripts/core/crew_progress.gd")
var progress := Progress.new("" if DisplayServer.get_name() == "headless" else Progress.SAVE_PATH)
var newly_unlocked: CharacterData
var progress_error := OK


func _ready() -> void:
	# 即便处于暂停状态(LevelUp / Shop)，单例也应保持响应。
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


# ---------- 状态机 ----------

func change_state(new_state: GameEnums.GameState) -> void:
	if current_state == new_state:
		return
	current_state = new_state
	state_changed.emit(new_state)


# ---------- 跨场景启动 ----------

func is_unlocked(character: CharacterData) -> bool:
	return progress.has_access(character)


func start_new_game(character: CharacterData, danger: GameEnums.DangerLevel = GameEnums.DangerLevel.D0,
		requested_seed: int = 0, weapon_id: String = "") -> bool:
	if character != null and not is_unlocked(character):
		return false
	newly_unlocked = null
	progress_error = OK
	starting_weapon_id = weapon_id
	run_seed = requested_seed if requested_seed > 0 else randi_range(1, 999999999)
	loot_motion.seed = run_seed ^ 0xD097
	current_character = character
	danger_level = danger
	_reset_run_stats()
	change_state(GameEnums.GameState.WAVE_ACTIVE)
	# 实际的场景跳转交由 UI 层完成，避免循环依赖。
	return true


# 微信在主线程编译脚本。首屏先备好选角以及依赖最重的商店脚本，避免连续
# 点进选角和战场时才开始编译。此处只取资源，不实例化商店或战斗节点。
func prepare_match() -> void:
	if _arena_scene or is_processing():
		return
	if not _roster_scene:
		_roster_scene = load(CHARACTER_SELECT_SCENE)
	# Web 没有脚本编译线程，整张战场不能在选角过程中插入。只解析资源，
	# 保持首次进局仍创建全新实例。音乐在首屏就绪后再起播。
	var web := OS.has_feature("web")
	if web:
		_prepared_arena = load(GAME_SCENE)
		SpriteGenerator.prepare_battle()
	else:
		_keep_script("ui/shop_ui")
		for id in SpriteGenerator.DogPortraits.COATS:
			_warmup.append(SpriteGenerator.get_sprite.bind("dog_" + id))
	_warmup.append(Soundtrack.prepare_street)
	if not web:
		_warmup.append(SpriteGenerator.prepare_battle)
	_warmup.append(SpriteGenerator.get_sprite.bind("bullet_normal"))
	_warmup.append(Soundtrack.prepare_effects)
	if not web:
		for path in ["core/elite_enemy", "core/enemy_spawner", "core/wave_manager", "economy/shop_manager",
				"ui/hud", "ui/game_over_ui", "ui/pause_menu", "ui/hit_feedback"]:
			_warmup.append(_keep_script.bind(path))
	# 包裹出现时会同时用到伞、落点和箱身。拆成小任务，避免首次空投在战斗帧里解析 SVG。
	_warmup.append(ParcelArt.pad)
	_warmup.append(ParcelArt.canopy)
	for kind in ParcelArt.WRAPS.size():
		_warmup.append(ParcelArt.texture.bind(kind))
	_warmup.append(ParcelArt.treat)
	_warmup.append(ParcelArt.biscuit)
	_warmup.append(ParcelArt.chest)
	_warmup.append(_load_arena)
	_first_frame = Engine.get_process_frames()
	set_process(true)


func _keep_script(path: String) -> void:
	_scripts.append(load("res://scripts/" + path + ".gd"))


func _process(_delta: float) -> void:
	if Engine.get_process_frames() == _first_frame:
		return
	# 一张立绘或一份脚本本身不可中断。小资源合并，大资源完成后立即让出这一帧。
	var until := Time.get_ticks_usec() + _warmup_budget_us
	while not _warmup.is_empty() and Time.get_ticks_usec() < until:
		var step: Callable = _warmup.pop_front()
		step.call()


func is_arena_ready() -> bool:
	return _arena_scene != null


func _load_arena() -> void:
	_arena_scene = _prepared_arena if _prepared_arena else load(GAME_SCENE)
	_prepared_arena = null
	_scripts.clear()
	set_process(false)
	arena_ready.emit()


# Leave controls in the tree until Godot finishes dispatching the touch and mouse release.
func go_to_main_menu() -> void:
	change_state(GameEnums.GameState.MENU)
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE)


func prepare_first_roster() -> Control:
	if not OS.has_feature("web") or _arena_scene or not _roster_scene:
		return null
	var roster = _roster_scene.instantiate()
	roster.prepare_roster()
	return roster


func go_to_character_select(prepared: Control = null) -> void:
	change_state(GameEnums.GameState.CHARACTER_SELECT)
	get_tree().paused = false
	if not _roster_scene:
		_roster_scene = load(CHARACTER_SELECT_SCENE)
	_first_frame = Engine.get_process_frames()
	if prepared:
		get_tree().change_scene_to_node.call_deferred(prepared)
	else:
		get_tree().change_scene_to_packed.call_deferred(_roster_scene)


func go_to_game() -> void:
	get_tree().paused = false
	if not _arena_scene:
		if is_processing():
			await arena_ready
			if current_state != GameEnums.GameState.WAVE_ACTIVE:
				return
		else:
			_load_arena()
	get_tree().change_scene_to_packed.call_deferred(_arena_scene)


# ---------- 由 game_scene 反向同步 ----------

func sync_wave(wave_number: int) -> void:
	current_wave = wave_number
	wave_started.emit(wave_number)


func sync_wave_ended(wave_number: int) -> void:
	waves_survived = max(waves_survived, wave_number)
	if wave_number > max_waves and last_run_victory and wave_number > progress.best_wave:
		progress_error = progress.record_wave(wave_number)
		if progress_error != OK:
			push_warning("无尽纪录未能保存到本机，当前游戏仍可查看。")
	wave_ended.emit(wave_number)


func sync_runtime(materials: int, xp: int, level: int) -> void:
	current_materials = materials
	current_xp = xp
	current_level = level
	stats_updated.emit()


func register_kill() -> void:
	enemies_killed += 1
	stats_updated.emit()


func finish_run(victory: bool, roster: CharacterSystem = null) -> void:
	last_run_victory = victory
	newly_unlocked = null
	if victory and current_wave == max_waves and current_character != null:
		if roster and not progress.wins.has(current_character.id):
			for dog in roster.get_all_characters():
				if dog.unlock_after == current_character.id:
					newly_unlocked = dog
					break
		progress_error = progress.record(current_character.id)
		if progress_error != OK:
			push_warning("队员解锁进度未能保存到本机，当前游戏仍可使用。")
	change_state(GameEnums.GameState.RESULT)
	game_over.emit(victory)


# ---------- 内部 ----------

func _reset_run_stats() -> void:
	current_wave = 0
	current_materials = 0
	current_xp = 0
	current_level = 1
	enemies_killed = 0
	waves_survived = 0
	last_run_victory = false
	stats_updated.emit()

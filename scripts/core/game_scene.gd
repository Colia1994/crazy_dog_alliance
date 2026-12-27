extends Node2D

# GameScene - 主游戏场景控制器(非全局单例)。
# 职责:
#   - 解析当前场景中已经存在的所有节点(Player / Spawner / 各 Manager / UI)
#   - 完成系统间的引用注入与信号连接
#   - 执行状态切换(波次/商店/升级/结束)
#   - 应用角色被动 / 给予初始武器
#   - 维护掉落物到 EconomyManager / LevelUpManager 的转发
#
# 期望的子节点路径(必须与 game.tscn 中保持一致):
#   Arena/Player
#   Arena/EnemySpawner
#   Arena/Drops
#   Systems/WaveManager
#   Systems/EconomyManager
#   Systems/ShopManager
#   Systems/LevelUpManager
#   Systems/ItemDatabase
#   Systems/CharacterSystem
#   HUD
#   Modals/ShopUI
#   Modals/LevelUpUI
#   Modals/GameOverUI
#   Camera2D


# ---------- 常量 ----------

# 当角色未指定初始武器或指定的武器全部无效时，使用此 ID 兜底，确保玩家至少持有一把武器。
const DEFAULT_STARTING_WEAPON_ID: String = "fist"

const Keepsake := preload("res://scripts/core/keepsake.gd")
# 沿用既有资源路径和碰撞分组，所有空投只由这一处调度。
const SnackTree := preload("res://scripts/core/snack_tree.gd")
const SmallChest := preload("res://scripts/economy/small_chest.gd")
const Watch := preload("res://scripts/core/roof_watch.gd")
const BossChest := preload("res://scripts/economy/boss_chest.gd")
const CHEST_PANEL := "res://scripts/ui/boss_chest_ui.gd"
const CHEST_SCRIPTS := ["res://scripts/ui/toy_demo.gd", "res://scripts/ui/chest_card.gd", CHEST_PANEL]
const ItemLinks := preload("res://scripts/core/item_links.gd")

const ImpactStyle := preload("res://scripts/combat/impact_style.gd")
const ItemStrikes := preload("res://scripts/combat/item_strikes.gd")
const ToyBox := preload("res://scripts/economy/toy_box.gd")
const OwnerToy := preload("res://scripts/combat/owner_toy.gd")
const HitFeedback = preload("res://scripts/ui/hit_feedback.gd")
const ArenaBorderScript: GDScript = preload("res://scripts/core/arena_border.gd")


# ---------- 子系统引用 ----------

@onready var player: PlayerController = $Arena/Player
@onready var spawner: EnemySpawner = $Arena/EnemySpawner
@onready var drops_root: Node2D = $Arena/Drops

@onready var wave_manager: WaveManager = $Systems/WaveManager
@onready var economy_manager: EconomyManager = $Systems/EconomyManager
@onready var shop_manager: ShopManager = $Systems/ShopManager
@onready var level_up_manager: LevelUpManager = $Systems/LevelUpManager
@onready var item_database: ItemDatabase = $Systems/ItemDatabase
@onready var character_system: CharacterSystem = $Systems/CharacterSystem

@onready var hud = $HUD
@onready var shop_ui = $Modals/ShopUI
@onready var level_up_ui = $Modals/LevelUpUI
@onready var game_over_ui = $Modals/GameOverUI
@onready var camera: Camera2D = $Camera2D


# ---------- 运行时状态 ----------

var _attribute_system: AttributeSystem = null
var _selected_character: CharacterData = null
var _current_wave: int = 0
var _is_game_over: bool = false
var _small_chests: Array[String] = []
var _chest_options: Array[Dictionary] = []
var chest_ui: Control
var _encounter_warmup: Tween
var _paused_screen: Control
var _previous_focus: Control
var pause_menu: CanvasLayer = null
var _sweep := preload("res://scripts/ui/wave_sweep.gd").new()
var _item_strikes := ItemStrikes.new()
var _toy: OwnerToy
var _toys_seen := 0
var _trial_pin: Sprite2D
var _borrowed := false
var _feedback := HitFeedback.new()
var _knockouts := preload("res://scripts/ui/knockout.gd").new()
var _free_rerolls := 0
var _free_per_wave := 0
var _discount := 0.0
var _offered_level := 1
var _keepsake := {}
var _tree_roll := {}
var _snack_tree: SnackTree
var _tree_hints_seen := {}
# 上一次为 Gladiator 计算的不同武器数量
var _gladiator_unique_count: int = 0


func _ready() -> void:
	# 暂停时各 Manager 也不应处理逻辑(LevelUpManager 例外，靠 process_mode 控制)。
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# 主人空投按本步移动后的实际距离拆封，早于本步波末结算。
	process_physics_priority = 1

	# 把场景背景刷成深色，让程序化精灵的高饱和颜色更突出。
	RenderingServer.set_default_clear_color(Color("#1A1A2E"))

	_init_references()
	_apply_character_setup()
	_setup_arena()
	_connect_signals()
	_grant_starting_weapons()
	shop_manager.configure_loadout(_selected_character, player.weapon_manager)
	level_up_manager.character = _selected_character
	level_up_manager.weapons = player.weapon_manager

	_setup_pause_menu()
	_initial_hud_sync()
	_start_wave(1)


# ---------- 竞技场 ----------

# 每局独立选择场地。换队员重开时，镜头与所有坐标约束一同切换。
func _setup_arena() -> void:
	var field := ArenaBorder.field_for(_selected_character != null and _selected_character.compact_arena)
	spawner.field = field
	if player != null:
		player.field = field
		player.global_position = Vector2.ZERO

	if camera != null:
		camera.global_position = Vector2.ZERO
		camera.make_current()
		camera.follow(player, field)
		spawner.camera = camera

	# 伤害留在世界层，回收动画单独接管 HUD。
	hud.add_child(_sweep)
	_sweep.finished.connect(_after_sweep)
	$Arena.add_child(_item_strikes)
	$Arena.add_child(_feedback)
	$Arena.add_child(_knockouts)
	var arena_root: Node = get_node_or_null("Arena")
	if arena_root != null and arena_root.get_node_or_null("ArenaBorder") == null:
		var border: Node2D = ArenaBorderScript.new()
		border.field = field
		if OS.has_feature("web"):
			border = border.cached_floor()
		border.name = "ArenaBorder"
		arena_root.add_child(border)
		arena_root.move_child(border, 0)
		var wind := preload("res://scripts/ui/roof_breeze.gd").new()
		arena_root.add_child(wind)
		wind.setup(field)


# ---------- 暂停 ----------

func _setup_pause_menu() -> void:
	var pm_script = preload("res://scripts/ui/pause_menu.gd")
	var pm := CanvasLayer.new()
	pm.name = "PauseMenu"
	pm.set_script(pm_script)
	pm.visible = false
	$Modals.add_child(pm)
	pause_menu = pm
	pause_menu.resume_pressed.connect(_resume_game)
	pause_menu.new_run_requested.connect(_new_run, CONNECT_DEFERRED)
	shop_ui.menu_requested.connect(_pause_game.bind(shop_ui))
	shop_ui.visibility_changed.connect(_schedule_encounter_art)
	level_up_ui.menu_requested.connect(_pause_game.bind(level_up_ui))
	hud.pause_requested.connect(_toggle_pause)
	get_window().focus_exited.connect(_on_focus_lost)


func _on_focus_lost() -> void:
	# 切回窗口后由玩家决定何时继续，避免在后台挨打。
	if not get_tree().paused and GameManager.current_state in [GameEnums.GameState.WAVE_ACTIVE, GameEnums.GameState.BOSS]:
		_toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	if _is_game_over or _sweep.visible or (chest_ui and chest_ui.visible):
		return
	if shop_ui != null and shop_ui.visible:
		return
	if level_up_ui != null and level_up_ui.visible:
		return
	if game_over_ui != null and game_over_ui.visible:
		return
	if pause_menu == null:
		return
	if pause_menu.visible:
		_resume_game()
	else:
		_pause_game()


func _new_run(reselect: bool) -> void:
	if reselect:
		GameManager.go_to_character_select()
	elif GameManager.start_new_game(GameManager.current_character, GameManager.danger_level, 0, GameManager.starting_weapon_id):
		GameManager.go_to_game()


func _pause_game(screen: Control = null) -> void:
	if pause_menu.visible or _is_game_over:
		return
	_paused_screen = screen
	if screen:
		_previous_focus = get_viewport().gui_get_focus_owner()
		screen.hide()
	get_tree().paused = true
	pause_menu.show_pause(_build_pause_data())


func _resume_game() -> void:
	if pause_menu != null:
		pause_menu.visible = false
	if _paused_screen:
		_paused_screen.show()
		_paused_screen = null
		if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
			_previous_focus.grab_focus()
		_previous_focus = null
		return
	get_tree().paused = false


# 只在暂停时读取条件，展示角色被动本身的贡献，不混入道具和套装数值。
func _crew_status(slots: Array) -> String:
	if not _selected_character or not player:
		return ""
	match _selected_character.id:
		"one_armed":
			return "单武增伤 +%d%%" % (int(_selected_character.damage_bonus) + CharacterSystem.solo_bonus(_current_wave))
		"gladiator":
			return "%d 种武器  +%d%%攻速" % [_gladiator_unique_count, _gladiator_unique_count * CharacterSystem.UNIQUE_WEAPON_SPEED]
		"engineer":
			var tools := BuildRules.count_slots(slots)[WeaponData.DamageScaling.ENGINEERING]
			return "工程武器 %d  工程学 +%d" % [tools, _selected_character.engineering_bonus + maxi(0, tools - 1)]
		"chunky":
			if player.current_hp == player.max_hp:
				return _selected_character.role
			return "再跑 %d 像素回血" % ceili(CharacterSystem.PATROL_STEP - player.patrol_distance)
		"schnauzer":
			return "再捡 %d 材料回血" % (CharacterSystem.SCENT_STEP - player.scent_materials)
		"collie":
			return "跑动攻速 +%d%%" % player.running_bonus()
		"ranger":
			return "跑动护甲 +%d" % player.running_bonus()
		"hunter":
			var attrs := player.attribute_system
			if attrs.direct_hits == 0:
				return "弹丸飞满 %d 像素增伤" % CharacterSystem.SNIPER_RANGE
			return "本波直击 %d 次，远射增伤 %d 次" % [attrs.direct_hits, attrs.sniper_hits]
	return _selected_character.role


func _build_pause_data() -> Dictionary:
	var weapons_info: Array = []
	var slots := []
	if player != null and player.weapon_manager != null:
		for slot in player.weapon_manager.weapons:
			if slot != null and slot.data != null:
				slots.append(slot)
				weapons_info.append({
					"id": slot.data.id,
					"name": slot.data.display_name,
					"tier": slot.tier,
					"description": slot.data.description,
					"category": BuildRules.NAMES[slot.data.damage_scaling],
				})
	return {
		"wave": _current_wave,
		"hp": player.current_hp if player else 0,
		"max_hp": player.max_hp if player else 0,
		"materials": economy_manager.get_materials() if economy_manager else 0,
		"weapons": weapons_info,
		"crew_status": _crew_status(slots),
		"frame_summary": wave_manager.frame_pacing.summary(_current_wave) if wave_manager else "",
		"keepsake": _keepsake,
		"attributes": _attribute_system,
		"base_discount": _character_discount(),
		"weapon_slots": slots,
		"owned_items": shop_manager.owned_items if shop_manager else [],
		"items": BuildRules.inventory(shop_manager.owned_items, BuildRules.count_slots(slots)) if shop_manager else [],
	}


# ---------- 初始化 ----------

func _init_references() -> void:
	if GameManager.run_seed == 0:
		GameManager.start_new_game(null)
	for system in [item_database, shop_manager, level_up_manager, spawner, player.attribute_system]:
		system.set_run_seed(GameManager.run_seed)
	if player != null:
		_attribute_system = player.attribute_system
	if shop_manager != null:
		shop_manager.attribute_system = _attribute_system
		shop_manager.item_database = item_database
	if level_up_manager != null:
		level_up_manager.attribute_system = _attribute_system
	if wave_manager != null:
		wave_manager.set_spawner(spawner)
		_feedback.pacing = wave_manager.frame_pacing
		wave_manager.set_danger_level(_danger_level())
	if spawner != null:
		spawner.set_target_player(player)
		# 确保有 enemy_scene
		if spawner.enemy_scene == null:
			spawner.enemy_scene = load("res://scenes/enemies/enemy_base.tscn")


func _connect_signals() -> void:
	# Player
	if player != null:
		if not player.player_died.is_connected(_on_player_died):
			player.player_died.connect(_on_player_died)
		if not player.player_damaged.is_connected(_on_player_damaged):
			player.player_damaged.connect(_on_player_damaged)
		if not player.player_healed.is_connected(_refresh_health):
			player.player_healed.connect(_refresh_health)
		if hud != null and not player.boss_guard_triggered.is_connected(hud.show_boss_guard):
			player.boss_guard_triggered.connect(hud.show_boss_guard)
		if not player.materials_collected.is_connected(_on_player_materials_collected):
			player.materials_collected.connect(_on_player_materials_collected)
		if not player.xp_collected.is_connected(_on_player_xp_collected):
			player.xp_collected.connect(_on_player_xp_collected)
		if player.weapon_manager != null:
			if not player.weapon_manager.weapon_fired.is_connected(_on_weapon_fired):
				player.weapon_manager.weapon_fired.connect(_on_weapon_fired)
			if not player.weapon_manager.weapon_added.is_connected(_on_weapon_added):
				player.weapon_manager.weapon_added.connect(_on_weapon_added)
			if not player.weapon_manager.weapon_removed.is_connected(_on_weapon_removed):
				player.weapon_manager.weapon_removed.connect(_on_weapon_removed)
			player.weapon_manager.weapon_merged.connect(_refresh_keepsake.unbind(2))

	# Spawner
	if spawner != null and not spawner.enemy_spawned.is_connected(_on_enemy_spawned):
		spawner.enemy_spawned.connect(_on_enemy_spawned)

	# WaveManager
	if wave_manager != null:
		wave_manager.wave_cleared.connect(_on_wave_cleared)
		if not wave_manager.wave_completed.is_connected(_on_wave_completed):
			wave_manager.wave_completed.connect(_on_wave_completed)
		if not wave_manager.wave_started.is_connected(_on_wave_started):
			wave_manager.wave_started.connect(_on_wave_started)
		if not wave_manager.wave_timer_updated.is_connected(_on_wave_timer_updated):
			wave_manager.wave_timer_updated.connect(_on_wave_timer_updated)

	# Economy
	if economy_manager != null and not economy_manager.materials_changed.is_connected(_on_materials_changed):
		economy_manager.materials_changed.connect(_on_materials_changed)

	# LevelUp
	if level_up_manager != null:
		if not level_up_manager.level_up.is_connected(_on_level_up):
			level_up_manager.level_up.connect(_on_level_up)
		if not level_up_manager.xp_changed.is_connected(_on_xp_changed):
			level_up_manager.xp_changed.connect(_on_xp_changed)
		if not level_up_manager.upgrade_selected.is_connected(_on_upgrade_selected):
			level_up_manager.upgrade_selected.connect(_on_upgrade_selected)

	# UI
	game_over_ui.chest_requested.connect(_open_chest)
	if shop_ui != null:
		shop_ui.item_purchased.connect(_on_shop_item_purchased)
		shop_ui.rerolled.connect(_on_shop_reroll)
		shop_ui.next_wave_pressed.connect(_on_shop_next_wave)
		shop_ui.slot_locked.connect(_on_shop_slot_locked)
		shop_ui.weapon_sold.connect(_on_shop_weapon_sold)
		shop_ui.merge_requested.connect(_on_shop_merge_requested)
		shop_ui.mix_requested.connect(_on_shop_mix_requested)
	if level_up_ui != null:
		level_up_ui.upgrade_chosen.connect(_on_levelup_chosen)
		level_up_ui.reroll_requested.connect(_on_upgrade_reroll)


# ---------- 角色设置 ----------

func _apply_character_setup() -> void:
	# 优先使用 GameManager 选定的角色；没有则 fallback 到 character_system 的第一个。
	if _has_gm() and GameManager.current_character != null:
		_selected_character = GameManager.current_character
	elif character_system != null:
		var list := character_system.get_unlocked_characters()
		if list.size() > 0:
			_selected_character = list[0]
	if _selected_character == null or _attribute_system == null:
		return
	_attribute_system.apply_character_bonuses(_selected_character)
	if player != null:
		player.weapon_manager.max_weapons = max(1, _selected_character.max_weapons)
		player.set_pickup_radius(PlayerController.DEFAULT_PICKUP_RADIUS + _selected_character.pickup_radius_bonus)


func _grant_starting_weapons() -> void:
	if item_database == null or player == null or player.weapon_manager == null:
		return
	# 再次确保 weapon_manager 拿到 attribute_system 引用(以防 player._ready 时序异常)。
	if player.weapon_manager.attribute_system == null and _attribute_system != null:
		player.weapon_manager.attribute_system = _attribute_system

	# 本局自选武器只替换初始装备，不修改角色模板。非法选择回退到角色默认装备。
	if _selected_character != null and not GameManager.starting_weapon_id.is_empty():
		var choice := item_database.get_weapon_by_id(GameManager.starting_weapon_id)
		if _selected_character.allows_weapon(choice) and not choice.legendary and player.weapon_manager.add_weapon(choice, 0):
			return

	var granted: int = 0
	if _selected_character != null:
		for weapon_id in _selected_character.starting_weapons:
			var w := item_database.get_weapon_by_id(weapon_id)
			if w != null and player.weapon_manager.add_weapon(w, 0):
				granted += 1

	# 兜底: 任何角色(包括未指定 starting_weapons 的)至少持有一把武器。
	if granted == 0:
		var fallback := item_database.get_weapon_by_id(DEFAULT_STARTING_WEAPON_ID)
		if fallback == null:
			# item_database 中没找到 fist 时，退化为任何一把可用武器。
			var all_w := item_database.get_all_weapons()
			if all_w.size() > 0:
				fallback = all_w[0]
		if fallback != null:
			player.weapon_manager.add_weapon(fallback, 0)


# ---------- 波次 ----------

func _start_wave(wave_number: int) -> void:
	_sweep.reset()
	_current_wave = wave_number
	if _selected_character and _selected_character.id == "one_armed":
		_attribute_system.remove_modifier("character:solo", GameEnums.Attribute.DAMAGE)
		_attribute_system.add_modifier("character:solo", GameEnums.Attribute.DAMAGE,
				CharacterSystem.solo_bonus(wave_number))
	_refresh_keepsake()
	player.begin_wave()
	hud.set_hp(player.current_hp, player.max_hp)
	if _has_gm():
		GameManager.sync_wave(wave_number)
		GameManager.change_state(GameEnums.GameState.WAVE_ACTIVE)
	# 隐藏所有 modal
	if shop_ui != null:
		shop_ui.visible = false
	if level_up_ui != null:
		level_up_ui.visible = false
	get_tree().paused = false
	if wave_manager != null:
		wave_manager.start_wave(wave_number)
	if hud != null:
		hud.set_wave(wave_number, wave_manager.MAX_WAVE if wave_manager else 20)


func _on_wave_started(wave_number: int) -> void:
	_clear_tree()
	_return_trial()
	_item_strikes.begin(GameManager.run_seed, wave_number, player.weapon_manager.weapons, shop_manager.owned_items)
	if _toy:
		_toy.begin(wave_number)
	_tree_roll = SnackTree.plan(GameManager.run_seed, wave_number, wave_manager.get_current_wave_data().duration)
	if hud != null:
		hud.show_wave_banner(wave_number, Watch.BANNERS[spawner.watch])


func _on_wave_timer_updated(time_remaining: float) -> void:
	if hud != null:
		hud.set_wave_timer(time_remaining)
	if _tree_roll.is_empty() or time_remaining <= 0:
		return
	var until: float = time_remaining - _tree_roll.remaining
	if until > SnackTree.FLIGHT:
		return
	if not is_instance_valid(_snack_tree):
		_snack_tree = SnackTree.new()
		_snack_tree.field = player.field
		_snack_tree.setup(_tree_roll, drops_root.to_local(player.global_position))
		_snack_tree.struck.connect(_on_tree_struck)
		_snack_tree.dropped.connect(_on_tree_drop)
		drops_root.add_child(_snack_tree)
		set_physics_process(true)
		var variant := _snack_tree.kind
		if _snack_tree.paired or not _tree_hints_seen.has(variant):
			hud.show_tree_hint("主人寄来双份" if _snack_tree.paired else "主人空投", SnackTree.COLORS[variant])
			Soundtrack.jingle()
	_snack_tree.approach(1.0 - until / SnackTree.FLIGHT)
	if _snack_tree.landed:
		_tree_roll = {}
		var kind := _snack_tree.kind
		if _snack_tree.paired:
			hud.show_tree_hint("捡玩具试一波" if _can_try_toy() else "材料＋回血", SnackTree.COLORS[kind])
		elif not _tree_hints_seen.has(kind):
			_tree_hints_seen[kind] = true
			hud.show_tree_hint(SnackTree.HINTS[kind], SnackTree.COLORS[kind])


func _on_tree_struck(at: Vector2, loss: float, broken: bool) -> void:
	_feedback.hit(at, loss, broken, false)
	Soundtrack.play_contact("", false, broken, false)


func _on_tree_drop(item: DropItem) -> void:
	set_physics_process(false)
	var tint: Color = SnackTree.COLORS[_snack_tree.kind]
	if _snack_tree.paired:
		var supplies := item.value if _snack_tree.kind == SnackTree.Kind.PAW else _snack_tree.extra_value
		var heal := item.value if _snack_tree.kind == SnackTree.Kind.HEART else _snack_tree.extra_value
		hud.show_tree_hint("材料%d 回血%d" % [supplies, heal], tint)
		if _can_try_toy():
			_offer_trial(item)
	else:
		_show_parcel_prize(item, tint)
	if SmallChest.from_tree(GameManager.run_seed, _current_wave):
		_drop_chest(item.global_position, SmallChest.TREE)


func _can_try_toy() -> bool:
	# 第一个六波组中只有一次双份。试用不消耗开箱轮次，也不替换已选的正式玩具。
	return _current_wave >= 2 and _current_wave <= 7 and not _toy


func _offer_trial(item: DropItem) -> void:
	var it := item_database.get_item_by_id(ToyBox.pick_id(GameManager.run_seed, _toys_seen))
	_trial_pin = Sprite2D.new()
	_trial_pin.texture = SpriteGenerator.get_sprite("item_" + it.id)
	_trial_pin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_trial_pin.scale = Vector2.ONE * (36.0 / _trial_pin.texture.get_width())
	_trial_pin.position.y = -29
	_trial_pin.z_index = 2
	item.add_child(_trial_pin)
	_feedback.trial_icon = _trial_pin
	item.collected.connect(_claim_trial.bind(_current_wave, it), CONNECT_ONE_SHOT)


func _claim_trial(_type: int, _value: int, wave: int, it: ItemData) -> void:
	# 波末回收同样会触发 collected，不能让试用跟进商店或下一波。
	if wave != _current_wave or _is_game_over or not _can_try_toy() or not is_instance_valid(_trial_pin):
		return
	if GameManager.current_state != GameEnums.GameState.WAVE_ACTIVE or _sweep.visible:
		return
	_trial_pin.hide()
	_trial_pin = null
	_borrowed = true
	_equip_toy(it)
	_toy.begin(wave)
	hud.show_trial_hint(ToyBox.TRIAL_HINT[it.id])


func _return_trial() -> void:
	if is_instance_valid(_trial_pin):
		_trial_pin.hide()
		_trial_pin = null
	if _borrowed:
		_borrowed = false
		_toy.clear()
		_toy.queue_free()
		_toy = null
		hud.unequip_toy()


func _show_parcel_prize(item: DropItem, tint: Color) -> void:
	match item.drop_type:
		DropItem.DropType.MATERIAL:
			hud.show_tree_hint("材料 %d" % item.value, tint)
		DropItem.DropType.TREAT:
			hud.show_tree_hint("捡果回%d血" % item.value, tint)
		DropItem.DropType.BISCUIT:
			hud.show_tree_hint("捡金骨拿双奖", tint)
			var xp := item.bonus_xp
			item.collected.connect(func(_type, coins):
				hud.show_tree_hint("材料 %d  经验 %d" % [coins, xp], tint))


func _drop_chest(at: Vector2, source: String) -> void:
	var drop := EnemyBase.create_drop()
	drop.field = player.field
	drop.position = drops_root.to_local(at)
	drop.initial_type = DropItem.DropType.CHEST
	drop.auto_setup_on_ready = true
	drop.bounce_rng = RandomNumberGenerator.new()
	drop.bounce_rng.seed = hash(["small_chest_motion", GameManager.run_seed, _current_wave, source])
	drop.collected.connect(_store_chest.bind(source), CONNECT_ONE_SHOT)
	drops_root.add_child(drop)
	hud.show_tree_hint("空投小宝箱" if source == SmallChest.TREE else "精英掉小宝箱", Color("80ffe4"))


func _store_chest(_type: int, _value: int, source: String) -> void:
	_small_chests.append(source)
	if not _sweep.visible:
		hud.show_tree_hint("波末三选一", Color("80ffe4"))


func _clear_tree() -> void:
	set_physics_process(false)
	_tree_roll = {}
	if is_instance_valid(_snack_tree):
		_snack_tree.retire()
		_snack_tree = null


func _on_wave_cleared(drops: Array[Node]) -> void:
	if _is_game_over:
		return
	_return_trial()
	if _toy:
		_toy.clear()
	player.end_wave()
	GameManager.change_state(GameEnums.GameState.WAVE_END)
	get_tree().paused = true
	hud.hide_wave_banner()
	# 物理、武器和摇杆暂停。上一击的火花、伤害数字和残像自然收完。
	_feedback.process_mode = Node.PROCESS_MODE_ALWAYS
	_knockouts.process_mode = Node.PROCESS_MODE_ALWAYS
	_sweep.begin(_current_wave, player, camera, drops)


func _on_wave_completed(wave_number: int) -> void:
	if _is_game_over or wave_number != _current_wave or GameManager.waves_survived >= wave_number:
		return
	_clear_tree()
	_item_strikes.clear()
	hud.clear_encounter()
	get_tree().call_group("player_attacks", "queue_free")
	var boss_wave := WaveData.has_boss(wave_number)
	if boss_wave and not wave_manager.boss_defeated:
		_end_run(false)
		return
	GameManager.sync_wave_ended(wave_number)
	_grant_harvesting_bonus()
	if not chest_ui and (boss_wave or not _small_chests.is_empty()):
		# 场上遗漏的箱子已回收。趁回收动画播放分帧准备，不提前掷奖励。
		get_tree().create_timer(0.16).timeout.connect(_prepare_chest.bind(wave_number, []))


func _prepare_chest(wave: int, scripts: Array) -> void:
	if chest_ui or wave != _current_wave or is_queued_for_deletion() or not is_inside_tree() or not _sweep.visible:
		return
	if scripts.size() == CHEST_SCRIPTS.size():
		_ensure_chest_ui()
		return
	# 临时持有依赖，直到面板接管。每次只加载一份，长帧也不会连跑多个步骤。
	scripts.append(load(CHEST_SCRIPTS[scripts.size()]))
	get_tree().create_timer(0.08).timeout.connect(_prepare_chest.bind(wave, scripts))


func _after_sweep() -> void:
	_feedback.process_mode = Node.PROCESS_MODE_INHERIT
	_knockouts.process_mode = Node.PROCESS_MODE_INHERIT
	hud.set_materials(economy_manager.get_materials())
	hud.set_level(level_up_manager.get_current_level(), level_up_manager.get_current_xp(),
			level_up_manager.xp_to_next_level())
	var wave_number := _current_wave
	if WaveData.has_boss(wave_number):
		# 每位首领只掷一次。返回战报、切后台再回来都不能重抽。
		_chest_options = BossChest.roll(GameManager.run_seed, wave_number, shop_manager, player.weapon_manager)
		_end_run(true)
		return
	_open_small_chest()


func _open_small_chest() -> void:
	# 同波有两箱时，第二箱按上一箱领取后的持有上限重新筛选。
	while not _small_chests.is_empty():
		var source := _small_chests[0]
		_chest_options = SmallChest.roll(GameManager.run_seed, _current_wave, source, shop_manager, player.weapon_manager, _toys_seen)
		if not _chest_options.is_empty():
			_ensure_chest_ui()
			chest_ui.show_chest(_current_wave, _chest_options, _attribute_system, source)
			return
		_small_chests.pop_front()
	_begin_intermission()


func _begin_intermission() -> void:
	GameManager.change_state(GameEnums.GameState.WAVE_END)
	# 先结清全部掉落，再依次处理本波积累的升级，最后才生成商店。
	if level_up_manager.has_pending_upgrade():
		_show_upgrade()
	else:
		_enter_shop()


# ---------- 首领宝箱 ----------

func _open_chest() -> void:
	if not _is_game_over or not game_over_ui.visible or _chest_options.is_empty():
		return
	_ensure_chest_ui()
	game_over_ui.hide()
	chest_ui.show_chest(_current_wave, _chest_options, _attribute_system)


func _ensure_chest_ui() -> void:
	if not chest_ui:
		chest_ui = load(CHEST_PANEL).new()
		chest_ui.preview_items = _preview_chest
		chest_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		chest_ui.claimed.connect(_claim_chest)
		chest_ui.back_requested.connect(_back_from_chest)
		$Modals.add_child(chest_ui)


func _preview_chest(options: Array, attrs: AttributeSystem) -> Array[Dictionary]:
	return ItemLinks.chest_hints(options, attrs, player.weapon_manager.weapons,
			shop_manager.owned_items, _character_discount())


func _back_from_chest() -> void:
	if _is_game_over and chest_ui.visible and not _chest_options.is_empty():
		chest_ui.hide()
		game_over_ui.return_from_chest()


func _claim_chest(index: int) -> void:
	if not chest_ui or not chest_ui.visible or _chest_options.is_empty() or index >= _chest_options.size():
		return
	var small := not _is_game_over and not _small_chests.is_empty()
	if not small and not _is_game_over:
		return
	if index < 0 and (not small or index != -1):
		return
	# 先封住重复点击，再触发武器变化等同步通知。
	var choices := _chest_options
	_chest_options = []
	if index >= 0 and not _grant_chest_reward(choices[index]):
		_chest_options = choices
		chest_ui.show_chest(_current_wave, choices, _attribute_system, _small_chests[0] if small else "")
		return
	chest_ui.hide()
	if small:
		if choices.any(func(option): return option.data.id in ToyBox.IDS):
			_toys_seen += 1
		_small_chests.pop_front()
		_open_small_chest()
		return
	_is_game_over = false
	GameManager.newly_unlocked = null
	_begin_intermission()


func _grant_chest_reward(offer: Dictionary) -> bool:
	var data: Resource = offer.data
	if data is ItemData:
		if not shop_manager.can_purchase_item(data):
			return false
		shop_manager.owned_items.append(data)
		_apply_owned_item(data)
		return true
	var wm := player.weapon_manager
	if not data is WeaponData or data.legendary or not _selected_character.allows_weapon(data):
		return false
	var index: int = offer.upgrade_index
	if index >= 0:
		if index >= wm.weapons.size() or wm.weapons[index].data != data:
			return false
		return wm.upgrade_weapon_to(index, offer.tier)
	return wm.add_weapon(data, offer.tier)


# ---------- 商店 ----------

func _enter_shop() -> void:
	if shop_manager == null or shop_ui == null:
		_start_wave(_current_wave + 1)
		return
	if _has_gm():
		GameManager.change_state(GameEnums.GameState.SHOP)
	var luck: float = 0.0
	if _attribute_system != null:
		luck = _attribute_system.get_attribute(GameEnums.Attribute.LUCK)
	_free_rerolls = _free_per_wave
	shop_manager.generate_shop(_current_wave, luck, _price_multiplier())
	_refresh_shop_ui()
	shop_ui.show_animated()
	get_tree().paused = true


# 等商品入场动画结束后再生成下一波的特殊敌人贴图。关店、暂停或离开场景时取消。
func _schedule_encounter_art() -> void:
	if _encounter_warmup:
		_encounter_warmup.kill()
		_encounter_warmup = null
	if shop_ui.is_visible_in_tree():
		_encounter_warmup = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_encounter_warmup.tween_interval(0.25)
		_encounter_warmup.tween_callback(_prepare_encounter_art)


func _prepare_encounter_art() -> void:
	_encounter_warmup = null
	if GameManager.current_state != GameEnums.GameState.SHOP or not wave_manager or is_queued_for_deletion():
		return
	var upcoming := wave_manager.get_wave_config(_current_wave + 1)
	if upcoming.has_elite:
		SpriteGenerator.get_sprite("enemy_" + upcoming.elite_id)
	elif upcoming.is_boss_wave:
		SpriteGenerator.get_sprite("enemy_" + upcoming.boss_id)


func _refresh_shop_ui(locked_slot := -1) -> void:
	if shop_ui == null or shop_manager == null:
		return
	var slots: Array = shop_manager.get_slots()
	var materials: int = economy_manager.get_materials() if economy_manager != null else 0
	var reroll_cost: int = 0 if _free_rerolls > 0 else shop_manager.get_reroll_cost(_current_wave)
	if locked_slot >= 0 and shop_ui.refresh_lock(locked_slot, slots, materials, reroll_cost):
		return

	# 为每个商店枪位计算提示文本。
	var slot_hints: Array = []
	var wm: WeaponManager = null
	if player != null:
		wm = player.weapon_manager
	for s in slots:
		var hint: String = ""
		if s != null and s.item_data != null and s.is_weapon and wm != null:
			var check: Dictionary = shop_manager.can_purchase_weapon(s.item_data, int(s.item_tier), wm)
			if not check.can_buy:
				hint = String(check.reason)
			elif check.will_merge:
				hint = "合成升级 → T%d" % (int(s.item_tier) + 2)
		elif s != null and s.item_data != null and not s.is_weapon and not shop_manager.can_purchase_item(s.item_data):
			hint = "无法继续购买"
		slot_hints.append(hint)

	# 收集已装备武器信息。
	var owned: Array = []
	var max_w: int = 6
	if wm != null:
		max_w = wm.max_weapons
		var count: int = wm.get_weapon_count()
		for index in count:
			var slot := wm.weapons[index]
			if slot == null or slot.data == null:
				continue
			var can_merge := wm.merge_partner(index) >= 0
			owned.append({
				"name": slot.data.display_name,
				"id": slot.data.id,
				"data": slot.data,
				"tier": int(slot.tier),
				"sell_price": shop_manager.get_sell_price(slot.data, int(slot.tier)),
				"can_sell": count > 1,
				"can_merge": can_merge,
				"merge_tier": slot.tier + 1 if can_merge else -1,
			})

	var build := BuildRules.shop_info(wm.weapons, shop_manager.owned_items, slots, slot_hints)
	build.keepsake = _keepsake
	build.base_discount = _character_discount()
	build.wave_hint = Watch.HINTS[Watch.pick(GameManager.run_seed, _current_wave + 1)]
	build.weapon_slots = wm.weapons
	build.owned_items = shop_manager.owned_items
	build.mix_options = shop_manager.mix_options()
	build.mix_target = shop_manager.mix_target
	if _current_wave >= ShopManager.Legend.FIRST_WAVE and max_w > 1:
		build.legend_hint = ShopManager.Legend.hint(_attribute_system, item_database.get_all_weapons(), _selected_character)
	shop_ui.refresh(slots, materials, reroll_cost, slot_hints, owned, max_w, _attribute_system, build)


func _on_shop_mix_requested(family: int) -> void:
	shop_manager.set_mix_target(family)
	shop_ui.refresh_mix(shop_manager.mix_options(), shop_manager.mix_target)


func _on_shop_item_purchased(index: int) -> void:
	if shop_manager == null or economy_manager == null:
		return
	var slot = shop_manager.get_slot(index)
	if slot == null or slot.item_data == null:
		return

	# 武器购买路径: 先评估可行性与是否触发合成。
	if slot.is_weapon and player != null and player.weapon_manager != null:
		var w_pre: WeaponData = slot.item_data
		var tier_pre: int = int(slot.item_tier)
		var check: Dictionary = shop_manager.can_purchase_weapon(w_pre, tier_pre, player.weapon_manager)
		if not check.can_buy:
			return
		if not economy_manager.spend_materials(int(slot.price)):
			return
		var result: Dictionary = shop_manager.purchase_slot(index)
		if not result.success:
			economy_manager.add_materials(int(slot.price))
			return
		var bought: WeaponData = result.item
		if check.will_merge:
			var idx: int = int(check.merge_target_index)
			var old_tier: int = int(player.weapon_manager.weapons[idx].tier)
			var wname: String = bought.display_name
			if player.weapon_manager.merge_weapon_at(idx):
				print("[MERGE] 武器升级: ", wname, " Tier ", old_tier + 1, " → ", old_tier + 2)
		else:
			player.weapon_manager.add_weapon(bought, int(result.tier))
		_refresh_shop_ui()
		return

	if not shop_manager.can_purchase_item(slot.item_data):
		return
	if not economy_manager.spend_materials(int(slot.price)):
		return
	var item_result: Dictionary = shop_manager.purchase_slot(index)
	if not item_result.success:
		economy_manager.add_materials(int(slot.price))
		return
	_apply_owned_item(item_result.item)
	_refresh_shop_ui()


func _equip_toy(it: ItemData) -> void:
	var icon := SpriteGenerator.get_sprite("item_" + it.id)
	_toy = OwnerToy.new()
	$Arena.add_child(_toy)
	_toy.equip(it, icon, player, spawner._living)
	hud.equip_toy(icon, it.display_name)
	_toy.charge_changed.connect(hud.set_toy_charge)


func _apply_owned_item(it: ItemData) -> void:
	if it.id in ToyBox.IDS:
		_equip_toy(it)
	if _attribute_system != null:
		_attribute_system.apply_item_bonuses(it)
	if not it.pair_bonus.is_empty():
		_recompute_dynamic_passives()
	_apply_item_tags(it)
	if player != null:
		player.refresh_stats()
		_refresh_health()
		player.wear_items(shop_manager.owned_items)


func _on_shop_reroll() -> void:
	if shop_manager == null or economy_manager == null:
		return
	var cost: int = shop_manager.get_reroll_cost(_current_wave)
	if _free_rerolls > 0:
		_free_rerolls -= 1
	elif not economy_manager.spend_materials(cost):
		return
	var luck: float = 0.0
	if _attribute_system != null:
		luck = _attribute_system.get_attribute(GameEnums.Attribute.LUCK)
	shop_manager.reroll(_current_wave, luck, _price_multiplier())
	_refresh_shop_ui()


func _on_shop_next_wave() -> void:
	if GameManager.current_state != GameEnums.GameState.SHOP or not shop_ui.visible:
		return
	_start_wave(_current_wave + 1)


func _on_shop_slot_locked(index: int) -> void:
	if shop_manager == null:
		return
	shop_manager.lock_slot(index)
	_refresh_shop_ui(index)


func _on_shop_merge_requested(index: int) -> void:
	if GameManager.current_state != GameEnums.GameState.SHOP or not shop_ui.visible:
		return
	var wm := player.weapon_manager
	# 确认时重新检查同名同级的另一把，合并消耗武器，不改变材料。
	var partner := wm.merge_partner(index)
	if partner >= 0 and wm.merge_weapons(index, partner):
		_refresh_shop_ui()


func _on_shop_weapon_sold(index: int) -> void:
	if player == null or player.weapon_manager == null or economy_manager == null or shop_manager == null:
		return
	var wm: WeaponManager = player.weapon_manager
	# 至少保留 1 把武器。
	if wm.get_weapon_count() <= 1:
		print("[SELL] 拒绝卖出: 玩家仅剩最后一把武器。")
		return
	if index < 0 or index >= wm.weapons.size():
		return
	var slot = wm.weapons[index]
	if slot == null or slot.data == null:
		return
	var price: int = shop_manager.get_sell_price(slot.data, int(slot.tier))
	var wname: String = slot.data.display_name
	var removed: WeaponData = wm.remove_weapon(index)
	if removed == null:
		return
	if price > 0:
		economy_manager.add_materials(price)
	print("[SELL] 卖出武器: ", wname, " 获得材料 ", price)
	_refresh_shop_ui()


# ---------- 升级 ----------

func _on_xp_changed(current_xp: int, xp_needed: int) -> void:
	if level_up_manager and level_up_manager.get_current_level() != GameManager.current_level:
		_refresh_keepsake()
	if hud != null and level_up_manager != null and not _sweep.visible:
		hud.set_level(level_up_manager.get_current_level(), current_xp, xp_needed)
	_sync_runtime_to_gm()


func _on_level_up(new_level: int, _options: Array) -> void:
	_offered_level = new_level
	if GameManager.current_state == GameEnums.GameState.LEVEL_UP:
		_show_upgrade()


func _show_upgrade() -> void:
	GameManager.change_state(GameEnums.GameState.LEVEL_UP)
	get_tree().paused = true
	level_up_ui.show_options(_offered_level, level_up_manager.get_current_options(), _attribute_system,
		player.weapon_manager, level_up_manager.can_reroll())


func _on_upgrade_reroll() -> void:
	if GameManager.current_state == GameEnums.GameState.LEVEL_UP and level_up_manager.reroll_options():
		_show_upgrade()


func _on_levelup_chosen(index: int) -> void:
	if GameManager.current_state != GameEnums.GameState.LEVEL_UP:
		return
	level_up_manager.select_upgrade(index)
	if not level_up_manager.has_pending_upgrade():
		_enter_shop()


func _on_upgrade_selected(_upgrade: UpgradeData) -> void:
	if _selected_character.id == "apprentice":
		var src := "apprentice_passive_lv_%d" % _offered_level
		_attribute_system.add_modifier(src, GameEnums.Attribute.MELEE_DAMAGE, 1.0)
		if _offered_level % 2 == 0:
			_attribute_system.add_modifier(src, GameEnums.Attribute.RANGED_DAMAGE, 1.0)
			_attribute_system.add_modifier(src, GameEnums.Attribute.ELEMENTAL_DAMAGE, 1.0)
			if _offered_level <= CharacterSystem.APPRENTICE_LAST_COST and _attribute_system.get_attribute(GameEnums.Attribute.MAX_HP) > 6.0:
				_attribute_system.add_modifier(src, GameEnums.Attribute.MAX_HP, -1.0)
	player.refresh_stats()
	_refresh_health()


# ---------- 玩家事件 ----------

func _on_player_damaged(damage: float) -> void:
	_feedback.hit(player.global_position, damage, player.current_hp <= 0, true)
	Soundtrack.play_contact("", false, player.current_hp <= 0, true)
	camera.punch(Vector2.DOWN, 3.0, true)
	_refresh_health()


func _refresh_health(_heal := 0.0) -> void:
	if hud != null and player != null:
		hud.set_hp(player.current_hp, player.max_hp)


func _on_player_died() -> void:
	if _is_game_over:
		return
	_end_run(false)


func _on_player_materials_collected(amount: int) -> void:
	if economy_manager != null:
		economy_manager.add_materials(amount)


func _on_player_xp_collected(amount: int) -> void:
	if level_up_manager != null:
		level_up_manager.add_xp(amount)


func _on_materials_changed(new_amount: int) -> void:
	if hud != null and not _sweep.visible:
		hud.set_materials(new_amount)
	_sync_runtime_to_gm()


# 每次出手只响一次，霰弹、穿透和范围攻击不按弹丸或命中数叠加。
func _on_weapon_fired(index: int) -> void:
	var slots := player.weapon_manager.weapons
	if index >= 0 and index < slots.size():
		Soundtrack.play_attack(slots[index].data.id)


# ---------- 武器变化 (动态被动) ----------

func _on_weapon_added(_weapon: WeaponData) -> void:
	_recompute_dynamic_passives()


func _on_weapon_removed(_index: int) -> void:
	_recompute_dynamic_passives()


func _refresh_keepsake() -> void:
	if _selected_character and _attribute_system:
		_keepsake = Keepsake.apply(_attribute_system, _selected_character.id,
				player.weapon_manager.weapons, _current_wave, level_up_manager.get_current_level())


func _recompute_dynamic_passives() -> void:
	if _selected_character == null or _attribute_system == null or player == null:
		return
	BuildRules.apply(_attribute_system, player.weapon_manager.weapons, shop_manager.owned_items)
	# 六件近战的生命上限随换装立即同步。只收紧上限，不靠反复装备回满。
	player.refresh_stats()
	_refresh_keepsake()
	if _selected_character.id == "engineer":
		var count := BuildRules.count_slots(player.weapon_manager.weapons)[WeaponData.DamageScaling.ENGINEERING]
		_attribute_system.remove_modifier("character:tools", GameEnums.Attribute.ENGINEERING)
		_attribute_system.add_modifier("character:tools", GameEnums.Attribute.ENGINEERING, maxi(count - 1, 0))
	if _selected_character.id == "gladiator":
		var unique := _count_unique_weapons()
		if unique != _gladiator_unique_count:
			_attribute_system.remove_modifier("gladiator_unique", GameEnums.Attribute.ATTACK_SPEED)
			if unique > 0:
				_attribute_system.add_modifier(
					"gladiator_unique",
					GameEnums.Attribute.ATTACK_SPEED,
					CharacterSystem.UNIQUE_WEAPON_SPEED * float(unique)
				)
			_gladiator_unique_count = unique


func _count_unique_weapons() -> int:
	if player == null or player.weapon_manager == null:
		return 0
	var ids: Dictionary = {}
	for slot in player.weapon_manager.weapons:
		if slot != null and slot.data != null:
			ids[slot.data.id] = true
	return ids.size()


# ---------- 敌人事件 ----------

func _on_enemy_spawned(enemy: EnemyBase) -> void:
	if enemy == null:
		return
	if enemy.enemy_data.enemy_type in [EnemyData.EnemyType.ELITE, EnemyData.EnemyType.BOSS]:
		hud.track_encounter(enemy)
	enemy.damaged.connect(_on_enemy_damaged.bind(enemy))
	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)


func _on_enemy_damaged(amount: float, enemy: EnemyBase) -> void:
	var lethal := enemy.current_hp <= 0.0
	var critical := enemy.impact_critical
	var source := enemy.impact_source
	var axis := enemy.impact_direction
	var featured := enemy.enemy_data != null and (enemy.enemy_data.enemy_type == EnemyData.EnemyType.BOSS
			or enemy.enemy_data.enemy_type == EnemyData.EnemyType.ELITE)
	_feedback.hit(enemy.global_position, amount, lethal, false, critical, axis, source, featured)
	Soundtrack.play_contact(source, critical, lethal, false)
	if lethal or critical:
		var heavy := ImpactStyle.is_heavy(source)
		if lethal:
			_knockouts.stamp(enemy.get_node("Sprite2D"), axis, heavy or critical)
		if heavy or (critical and lethal):
			camera.punch(axis, 2.1 if heavy and critical else 1.55)
	# 追击沿用命中声、伤害数字和击杀结算，但不重复触发吸血或其他追击。
	if source in ItemData.STRIKERS or (_toy and source == _toy.id):
		return
	if _toy and _toy.id == ToyBox.BALL and not source.is_empty():
		_toy.on_weapon_hit(enemy.global_position)
	_item_strikes.record(enemy, source, amount)
	player.on_hit_enemy()


func _on_enemy_died(enemy: EnemyBase, at: Vector2) -> void:
	if enemy.enemy_data and enemy.enemy_data.enemy_type == EnemyData.EnemyType.ELITE and not _is_game_over:
		_drop_chest(at, SmallChest.ELITE)
	if _has_gm():
		GameManager.register_kill()
		hud.set_kills(GameManager.enemies_killed)


# ---------- 结算 ----------

func _end_run(victory: bool) -> void:
	_clear_tree()
	_return_trial()
	_item_strikes.clear()
	if _toy:
		_toy.clear()
	_is_game_over = true
	hud.clear_encounter()
	if wave_manager != null and wave_manager.is_wave_active():
		wave_manager.set_clock_enabled(false)
	get_tree().paused = true
	if _current_wave > WaveData.CAMPAIGN_WAVES:
		# 通关与解锁只在第 20 波结算。无尽战报不重复发奖，也不覆盖主线胜利。
		GameManager.change_state(GameEnums.GameState.RESULT)
	elif _has_gm():
		GameManager.finish_run(victory, character_system)
	if game_over_ui != null:
		var lvl: int = level_up_manager.get_current_level() if level_up_manager else 1
		var kills: int = GameManager.enemies_killed if _has_gm() else 0
		var waves: int = GameManager.waves_survived
		var timed_out := not victory and WaveData.has_boss(_current_wave) and player.current_hp > 0
		game_over_ui.show_result(victory, waves, kills, lvl, timed_out, not _chest_options.is_empty(), player.last_blow)


# ---------- HUD 同步 ----------

func _initial_hud_sync() -> void:
	if hud == null:
		return
	if player != null:
		hud.set_hp(player.current_hp, player.max_hp)
	hud.set_wave(0, WaveData.CAMPAIGN_WAVES)
	hud.set_wave_timer(0.0)
	hud.set_materials(economy_manager.get_materials() if economy_manager else 0)
	if level_up_manager != null:
		hud.set_level(
			level_up_manager.get_current_level(),
			level_up_manager.get_current_xp(),
			level_up_manager.xp_to_next_level()
		)


func _physics_process(delta: float) -> void:
	if is_instance_valid(_snack_tree) and _snack_tree.current_hp > 0.0:
		_snack_tree.guide(camera.play_area())
		_snack_tree.try_unzip(player.global_position.distance_squared_to(_snack_tree.global_position), delta)


# ---------- 工具 ----------

func _grant_harvesting_bonus() -> void:
	if economy_manager == null or _attribute_system == null:
		return
	var harvesting: float = _attribute_system.get_attribute(GameEnums.Attribute.HARVESTING)
	_sweep.show_harvest(economy_manager.apply_harvesting_bonus(harvesting))


func _danger_level() -> GameEnums.DangerLevel:
	if _has_gm():
		return GameManager.danger_level
	return GameEnums.DangerLevel.D0


func _character_discount() -> int:
	# Entrepreneur 复用 banned_weapon_types 字段携带 PRICE_DISCOUNT_25 标签。
	if _selected_character != null and CharacterSystem.PRICE_DISCOUNT_TAG in _selected_character.banned_weapon_types:
		return 25
	return 0


func _price_multiplier() -> float:
	return maxf(0.5, 1.0 - _character_discount() / 100.0 - _discount)


func _apply_item_tags(item: ItemData) -> void:
	if item == null or player == null:
		return
	for tag in item.tags:
		if not (tag is String):
			continue
		var s: String = tag
		if s.begins_with("price_reduction:"):
			_discount += float(s.get_slice(":", 1)) / 100.0
		elif s.begins_with("free_reroll:"):
			var count := int(s.get_slice(":", 1))
			_free_per_wave += count
			_free_rerolls += count
		elif s.begins_with("pickup_radius:"):
			var inc: float = float(s.substr("pickup_radius:".length()))
			player.set_pickup_radius(player.get_pickup_radius() + inc)


func _sync_runtime_to_gm() -> void:
	if not _has_gm():
		return
	var mats: int = economy_manager.get_materials() if economy_manager else 0
	var lvl: int = level_up_manager.get_current_level() if level_up_manager else 1
	var xp: int = level_up_manager.get_current_xp() if level_up_manager else 0
	GameManager.sync_runtime(mats, xp, lvl)


func _has_gm() -> bool:
	var tree := get_tree()
	return tree != null and tree.root.has_node("GameManager")

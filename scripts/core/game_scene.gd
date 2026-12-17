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

# 通过 preload 引用 ArenaBorder 脚本，避免依赖全局 class_name 缓存——
# 当 arena_border.gd 是新增脚本而 .godot/global_script_class_cache.cfg
# 还未刷新时，直接写 ArenaBorder.new() 会导致 game_scene.gd 解析失败，
# 进而引发整个游戏场景无法加载（敌人也就不会生成）。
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
var _owned_items: Array[ItemData] = []
var pause_menu: CanvasLayer = null
# 是否对玩家应用了"无武器加速"修饰(Brawler)
var _brawler_bonus_applied: bool = false
# 上一次为 Gladiator 计算的不同武器数量
var _gladiator_unique_count: int = 0


func _ready() -> void:
	# 暂停时各 Manager 也不应处理逻辑(LevelUpManager 例外，靠 process_mode 控制)。
	process_mode = Node.PROCESS_MODE_PAUSABLE

	# 把场景背景刷成深色，让程序化精灵的高饱和颜色更突出。
	RenderingServer.set_default_clear_color(Color("#1A1A2E"))

	_init_references()
	_setup_arena()
	_connect_signals()
	_apply_character_setup()
	_grant_starting_weapons()
	_refresh_player_stats()

	_setup_pause_menu()
	_initial_hud_sync()
	_start_wave(1)


# ---------- 竞技场 ----------

# 创建边框可视节点、重置玩家初始位置、固定 Camera 位置。
func _setup_arena() -> void:
	# 玩家生成于竞技场中心。
	if player != null:
		player.global_position = Vector2.ZERO

	if camera != null:
		camera.global_position = Vector2.ZERO
		camera.offset = Vector2(0, -20)
		camera.zoom = Vector2(1.35, 1.35)
		camera.make_current()

	# 生成边框 / 地面网格节点，放在 Arena 下。
	var arena_root: Node = get_node_or_null("Arena")
	if arena_root != null and arena_root.get_node_or_null("ArenaBorder") == null:
		var border: Node2D = ArenaBorderScript.new()
		border.name = "ArenaBorder"
		arena_root.add_child(border)
		arena_root.move_child(border, 0)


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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	if _is_game_over:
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


func _pause_game() -> void:
	get_tree().paused = true
	pause_menu.show_pause(_build_pause_data())


func _resume_game() -> void:
	if pause_menu != null:
		pause_menu.visible = false
	get_tree().paused = false


func _build_pause_data() -> Dictionary:
	var weapons_info: Array = []
	if player != null and player.weapon_manager != null:
		for slot in player.weapon_manager.weapons:
			if slot != null and slot.data != null:
				weapons_info.append({
					"name": slot.data.display_name,
					"tier": slot.tier,
					"description": slot.data.description,
					"type": slot.data.weapon_type,
				})
	var items_info: Array = []
	for it in _owned_items:
		if it != null:
			items_info.append({
				"name": it.display_name,
				"description": it.description,
				"tier": int(it.tier),
			})
	return {
		"wave": _current_wave,
		"hp": player.current_hp if player else 0,
		"max_hp": player.max_hp if player else 0,
		"materials": economy_manager.get_materials() if economy_manager else 0,
		"weapons": weapons_info,
		"items": items_info,
	}


# ---------- 初始化 ----------

func _init_references() -> void:
	if player != null:
		_attribute_system = player.attribute_system
	if shop_manager != null:
		shop_manager.attribute_system = _attribute_system
		shop_manager.item_database = item_database
	if level_up_manager != null:
		level_up_manager.attribute_system = _attribute_system
	if wave_manager != null:
		wave_manager.set_spawner(spawner)
		wave_manager.set_danger_level(_danger_level())
	if spawner != null:
		spawner.set_target_player(player)
		# 保证 Drops 容器存在并把死亡掉落物挂在那里(EnemyBase._drop_loot 使用
		# get_parent() 作为容器，所以敌人本身需要在 Drops 里也行；这里把
		# spawner 配置成"敌人作为 spawner 子节点，掉落物从敌人 get_parent()
		# 即 spawner 处出现在世界里"——足够使用。
		spawner.enemies_container_path = NodePath()
		# 注册一个默认 basic 敌人数据。
		spawner.register_enemy_data(_make_basic_enemy_data())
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
		if not player.materials_collected.is_connected(_on_player_materials_collected):
			player.materials_collected.connect(_on_player_materials_collected)
		if not player.xp_collected.is_connected(_on_player_xp_collected):
			player.xp_collected.connect(_on_player_xp_collected)
		if player.weapon_manager != null:
			if not player.weapon_manager.weapon_added.is_connected(_on_weapon_added):
				player.weapon_manager.weapon_added.connect(_on_weapon_added)
			if not player.weapon_manager.weapon_removed.is_connected(_on_weapon_removed):
				player.weapon_manager.weapon_removed.connect(_on_weapon_removed)

	# Spawner
	if spawner != null and not spawner.enemy_spawned.is_connected(_on_enemy_spawned):
		spawner.enemy_spawned.connect(_on_enemy_spawned)

	# WaveManager
	if wave_manager != null:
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
	if shop_ui != null:
		shop_ui.item_purchased.connect(_on_shop_item_purchased)
		shop_ui.rerolled.connect(_on_shop_reroll)
		shop_ui.next_wave_pressed.connect(_on_shop_next_wave)
		shop_ui.slot_locked.connect(_on_shop_slot_locked)
		shop_ui.weapon_sold.connect(_on_shop_weapon_sold)
	if level_up_ui != null:
		level_up_ui.upgrade_chosen.connect(_on_levelup_chosen)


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


func _grant_starting_weapons() -> void:
	if item_database == null or player == null or player.weapon_manager == null:
		return
	# 再次确保 weapon_manager 拿到 attribute_system 引用(以防 player._ready 时序异常)。
	if player.weapon_manager.attribute_system == null and _attribute_system != null:
		player.weapon_manager.attribute_system = _attribute_system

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
	_current_wave = wave_number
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
	if hud != null:
		hud.show_wave_banner(wave_number)


func _on_wave_timer_updated(time_remaining: float) -> void:
	if hud != null:
		hud.set_wave_timer(time_remaining)


func _on_wave_completed(wave_number: int) -> void:
	if _is_game_over:
		return
	if _has_gm():
		GameManager.sync_wave_ended(wave_number)
	# 应用 Harvesting 加成
	_grant_harvesting_bonus()
	# Wave 20 == Boss == 胜利结算
	if wave_manager != null and wave_number >= wave_manager.MAX_WAVE:
		_end_run(true)
		return
	# 进入商店
	_enter_shop()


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
	shop_manager.generate_shop(_current_wave, luck, _price_multiplier())
	_refresh_shop_ui()
	shop_ui.show_animated()
	get_tree().paused = true


func _refresh_shop_ui() -> void:
	if shop_ui == null or shop_manager == null:
		return
	var slots: Array = shop_manager.get_slots()
	var materials: int = economy_manager.get_materials() if economy_manager != null else 0
	var reroll_cost: int = shop_manager.get_reroll_cost(_current_wave)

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
		slot_hints.append(hint)

	# 收集已装备武器信息。
	var owned: Array = []
	var max_w: int = 6
	if wm != null:
		max_w = wm.max_weapons
		var count: int = wm.get_weapon_count()
		for slot in wm.weapons:
			if slot == null or slot.data == null:
				continue
			owned.append({
				"name": slot.data.display_name,
				"tier": int(slot.tier),
				"sell_price": shop_manager.get_sell_price(slot.data, int(slot.tier)),
				"can_sell": count > 1,
			})

	shop_ui.refresh(slots, materials, reroll_cost, slot_hints, owned, max_w)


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

	# 道具购买路径(保持原逻辑)。
	if not economy_manager.spend_materials(int(slot.price)):
		return
	var item_result: Dictionary = shop_manager.purchase_slot(index)
	if not item_result.success:
		economy_manager.add_materials(int(slot.price))
		return
	var it: ItemData = item_result.item
	if _attribute_system != null:
		_attribute_system.apply_item_bonuses(it)
	_owned_items.append(it)
	_apply_item_tags(it)
	if player != null:
		player.refresh_stats()
	_refresh_shop_ui()


func _on_shop_reroll() -> void:
	if shop_manager == null or economy_manager == null:
		return
	var cost: int = shop_manager.get_reroll_cost(_current_wave)
	if not economy_manager.spend_materials(cost):
		return
	var luck: float = 0.0
	if _attribute_system != null:
		luck = _attribute_system.get_attribute(GameEnums.Attribute.LUCK)
	shop_manager.reroll(_current_wave, luck, _price_multiplier())
	_refresh_shop_ui()


func _on_shop_next_wave() -> void:
	_start_wave(_current_wave + 1)


func _on_shop_slot_locked(index: int) -> void:
	if shop_manager == null:
		return
	shop_manager.lock_slot(index)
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
	if hud != null and level_up_manager != null:
		hud.set_level(level_up_manager.get_current_level(), current_xp, xp_needed)
	_sync_runtime_to_gm()


func _on_level_up(new_level: int, options: Array) -> void:
	if level_up_ui == null:
		# 自动选第一个
		if level_up_manager != null and options.size() > 0:
			level_up_manager.select_upgrade(0)
		return
	if _has_gm():
		GameManager.change_state(GameEnums.GameState.LEVEL_UP)
	level_up_ui.show_options(new_level, options)
	get_tree().paused = true


func _on_levelup_chosen(index: int) -> void:
	if level_up_manager == null:
		return
	level_up_manager.select_upgrade(index)
	# 仅当不在商店阶段时才取消暂停
	if shop_ui == null or not shop_ui.visible:
		get_tree().paused = false
		if _has_gm():
			GameManager.change_state(GameEnums.GameState.WAVE_ACTIVE)


func _on_upgrade_selected(_upgrade: UpgradeData) -> void:
	# Apprentice 被动: 升级时 +2 melee / +1 ranged / +1 elemental / -2 hp
	if _selected_character != null and _selected_character.id == "apprentice" and _attribute_system != null:
		var src := "apprentice_passive_lv_%d" % level_up_manager.get_current_level()
		_attribute_system.add_modifier(src, GameEnums.Attribute.MELEE_DAMAGE, 2.0)
		_attribute_system.add_modifier(src, GameEnums.Attribute.RANGED_DAMAGE, 1.0)
		_attribute_system.add_modifier(src, GameEnums.Attribute.ELEMENTAL_DAMAGE, 1.0)
		_attribute_system.add_modifier(src, GameEnums.Attribute.MAX_HP, -2.0)
	if player != null:
		player.refresh_stats()
	if hud != null:
		hud.set_hp(player.current_hp, player.max_hp)


# ---------- 玩家事件 ----------

func _on_player_damaged(_damage: float) -> void:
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
	if hud != null:
		hud.set_materials(new_amount)
	if shop_ui != null and shop_ui.visible:
		_refresh_shop_ui()
	_sync_runtime_to_gm()


# ---------- 武器变化 (动态被动) ----------

func _on_weapon_added(_weapon: WeaponData) -> void:
	_recompute_dynamic_passives()


func _on_weapon_removed(_index: int) -> void:
	_recompute_dynamic_passives()


func _recompute_dynamic_passives() -> void:
	if _selected_character == null or _attribute_system == null or player == null:
		return
	# Brawler: 无武器时 +50% 攻速。
	if _selected_character.id == "brawler":
		var n: int = player.weapon_manager.get_weapon_count()
		var should_apply: bool = (n == 0)
		if should_apply and not _brawler_bonus_applied:
			_attribute_system.add_modifier("brawler_no_weapon", GameEnums.Attribute.ATTACK_SPEED, 50.0)
			_brawler_bonus_applied = true
		elif not should_apply and _brawler_bonus_applied:
			_attribute_system.remove_modifier("brawler_no_weapon", GameEnums.Attribute.ATTACK_SPEED)
			_brawler_bonus_applied = false
	# Gladiator: 不同武器数 * 20% 攻速。
	if _selected_character.id == "gladiator":
		var unique := _count_unique_weapons()
		if unique != _gladiator_unique_count:
			_attribute_system.remove_modifier("gladiator_unique", GameEnums.Attribute.ATTACK_SPEED)
			if unique > 0:
				_attribute_system.add_modifier(
					"gladiator_unique",
					GameEnums.Attribute.ATTACK_SPEED,
					20.0 * float(unique)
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
	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)


func _on_enemy_died(_enemy: EnemyBase, _pos: Vector2) -> void:
	if _has_gm():
		GameManager.register_kill()


# ---------- 结算 ----------

func _end_run(victory: bool) -> void:
	_is_game_over = true
	if wave_manager != null and wave_manager.is_wave_active():
		wave_manager.set_process(false)
	get_tree().paused = true
	if _has_gm():
		GameManager.finish_run(victory)
	if game_over_ui != null:
		var lvl: int = level_up_manager.get_current_level() if level_up_manager else 1
		var kills: int = GameManager.enemies_killed if _has_gm() else 0
		var waves: int = _current_wave
		game_over_ui.show_result(victory, waves, kills, lvl)


# ---------- HUD 同步 ----------

func _initial_hud_sync() -> void:
	if hud == null:
		return
	if player != null:
		hud.set_hp(player.current_hp, player.max_hp)
	hud.set_wave(0, 20)
	hud.set_wave_timer(0.0)
	hud.set_materials(economy_manager.get_materials() if economy_manager else 0)
	if level_up_manager != null:
		hud.set_level(
			level_up_manager.get_current_level(),
			level_up_manager.get_current_xp(),
			level_up_manager.xp_to_next_level()
		)


func _process(_delta: float) -> void:
	# Camera 固定在原点，不再跟随玩家（竞技场固定大小，整体可见）。
	# HUD 实时刷新血量(invulnerability/heal)
	if hud != null and player != null:
		hud.set_hp(player.current_hp, player.max_hp)


# ---------- 工具 ----------

func _refresh_player_stats() -> void:
	if player != null:
		player.refresh_stats()
		player.current_hp = player.max_hp


func _grant_harvesting_bonus() -> void:
	if economy_manager == null or _attribute_system == null:
		return
	var harvesting: float = _attribute_system.get_attribute(GameEnums.Attribute.HARVESTING)
	economy_manager.apply_harvesting_bonus(harvesting)


func _danger_level() -> GameEnums.DangerLevel:
	if _has_gm():
		return GameManager.danger_level
	return GameEnums.DangerLevel.D0


func _price_multiplier() -> float:
	# Entrepreneur 复用 banned_weapon_types 字段携带 PRICE_DISCOUNT_25 标签。
	if _selected_character != null and CharacterSystem.PRICE_DISCOUNT_TAG in _selected_character.banned_weapon_types:
		return 0.75
	return 1.0


func _apply_item_tags(item: ItemData) -> void:
	if item == null or player == null:
		return
	for tag in item.tags:
		if not (tag is String):
			continue
		var s: String = tag
		if s.begins_with("pickup_radius:"):
			var inc: float = float(s.substr("pickup_radius:".length()))
			player.set_pickup_radius(player.get_pickup_radius() + inc)


func _make_basic_enemy_data() -> EnemyData:
	var d := EnemyData.new()
	d.id = "basic"
	d.display_name = "基础敌人"
	d.enemy_type = EnemyData.EnemyType.BASIC
	d.base_hp = 8
	d.base_speed = 60.0
	d.contact_damage = 1
	d.material_drop_min = 1
	d.material_drop_max = 2
	d.xp_value = 1
	return d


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

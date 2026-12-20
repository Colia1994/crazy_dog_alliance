# godot --headless --fixed-fps 60 --script res://tests/encounter_ui.gd
extends SceneTree

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _enemy(title: String, kind: EnemyData.EnemyType):
	var enemy = load("res://scenes/enemies/enemy_base.tscn").instantiate()
	var data := EnemyData.new()
	data.display_name = title
	data.enemy_type = kind
	data.base_hp = 12346
	data.material_drop_min = 0
	data.material_drop_max = 0
	data.xp_value = 0
	root.add_child(enemy)
	enemy.setup(data, GameEnums.DangerLevel.D0)
	enemy.set_physics_process(false)
	return enemy


func _run() -> void:
	var hud = load("res://scripts/ui/hud.gd").new()
	root.add_child(hud)
	hud.set_hp(16, 22)
	hud.set_wave(10, 20)
	hud.set_wave_timer(34)
	for wave in [10, 12, 14]:
		hud.show_wave_banner(wave)
		await process_frame
		_check(("精英" in hud._wave_banner.text) == (wave != 14), "elite introduction")
		_check(hud._wave_banner.size.x <= 184, "wave tip fits the banner")

	var elite = _enemy("雷角铁卫", EnemyData.EnemyType.ELITE)
	hud.track_encounter(elite)
	_check(hud._encounter_panel.visible and not hud._counters.visible, "swap counters for enemy")
	_check(hud._enemy_name.text == "雷角铁卫" and hud._enemy_stage.text == "精英", "elite heading")
	_check(hud._portrait.texture == elite.get_node("Sprite2D").texture, "use actual enemy portrait")
	_check(hud._hp_label.is_visible_in_tree() and hud._timer_label.is_visible_in_tree(), "keep vitals")
	hud.set_materials(321)
	hud.set_kills(567)
	elite.take_damage(6173)
	_check(hud._enemy_bar.ratio == 0.5 and hud._enemy_stage.text == "精英", "elite has no second phase")

	var boss = _enemy("赤角魔王", EnemyData.EnemyType.BOSS)
	hud.track_encounter(boss)
	elite.retire()
	await process_frame
	_check(hud._enemy_stage.text == "首领 · 一阶段" and hud._enemy_bar.ratio == 1.0, "replace enemy")
	_check(hud._enemy_hp.text == "12346 / 12346", "full HP")
	_check(not hud._enemy_hint.text.is_empty(), "always show a tactic")
	var strip := Rect2(0, 0, 1280, 78)
	for node in hud._encounter_panel.get_children():
		_check(strip.encloses(node.get_global_rect()), "encounter panel overflow")
		_check(node.mouse_filter == Control.MOUSE_FILTER_IGNORE, "do not block movement")
	_check(not hud._enemy_stage.get_global_rect().intersects(hud._enemy_hp.get_global_rect()), "stage fits")
	if boss.has_method("encounter_hint"):
		boss._phase = boss.BossPhase.WINDUP
		await process_frame
		await process_frame
		_check(hud._enemy_hint.text == boss.encounter_hint(), "refresh tactic independently of HP")
	boss.take_damage(6173)
	_check(hud._enemy_stage.text == "首领 · 二阶段" and hud._enemy_bar.ratio == 0.5, "phase at exactly half")
	boss.take_damage(6173)
	_check(hud._counters.visible and not hud._encounter_panel.visible, "restore counters on defeat")
	_check(hud._materials_label.text == "321" and hud._kills_label.text == "567", "counters stay current")

	var oracle = _enemy("霜火祭司", EnemyData.EnemyType.ELITE)
	hud.track_encounter(oracle)
	oracle.retire()
	await process_frame
	_check(not hud._encounter_panel.visible and not hud.is_processing(), "release retired enemy")
	hud.clear_encounter()
	print("Encounter UI checks: %d failure(s)" % _failures)
	quit(int(_failures > 0))

extends Node
## 垂直切片自动化验收：`godot --path . -- --slice-selftest`
## 覆盖：5 Autoload / 数据资源 / 无 HUD 结构 / 输入仲裁 / 三咒语各解一个卡点 /
## 错误咒语反馈（含每卡点错误咒语各 10 次状态不变）/ 跨房转场与状态保留 / 重开清场 / UI 输入锁 / F3。

var _pass: int = 0
var _fail: int = 0
var _root: Node
var _player = null


func run(slice_root: Node) -> void:
	_root = slice_root
	_player = SceneRouter.get_player()
	await _frames(6)
	print("=== MagicWorld 垂直切片《第三幅挂毯之后》自测 (Godot %s) ===" % Engine.get_version_info().string)
	await _test_structure()
	await _test_common_room_and_ui_lock()
	await _test_corridor()
	await _test_hidden_passage()
	await _test_old_lamp_room()
	await _test_restart_and_pause()
	print("SLICE_SELFTEST_RESULT pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
# 断言与输入辅助
# ---------------------------------------------------------------------------

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("PASS  %s  %s" % [test_name, detail])
	else:
		_fail += 1
		print("FAIL  %s  %s" % [test_name, detail])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait_s(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _wait_until(cond: Callable, timeout: float = 5.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if float(Time.get_ticks_msec() - t0) / 1000.0 > timeout:
			return false
		await get_tree().process_frame
	return true


func _send_key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.device = -1
	get_viewport().push_input(ev)


func _tap_key(code: int) -> void:
	_send_key(code, true)
	await get_tree().process_frame
	_send_key(code, false)
	await get_tree().process_frame


func _mouse_btn(button: int, pressed: bool, pos: Vector2 = Vector2(320, 180)) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.device = -1
	ev.factor = 1.0
	# 以逻辑 640×360 视口坐标注入，避免窗口 1280×720 缩放影响点击落点
	get_viewport().push_input(ev, true)


func _click(pos: Vector2) -> void:
	_mouse_btn(MOUSE_BUTTON_LEFT, true, pos)
	await get_tree().process_frame
	_mouse_btn(MOUSE_BUTTON_LEFT, false, pos)
	await get_tree().process_frame


func _press_e() -> void:
	await _tap_key(KEY_E)
	await _phys(2)


func _teleport(x: float) -> void:
	_player.global_position = Vector2(x, 294.0)
	_player.velocity = Vector2.ZERO
	await _phys(4)
	await _frames(2)


func _hold_key(code: int, phys_frames: int) -> void:
	_send_key(code, true)
	for i in phys_frames:
		await get_tree().physics_frame
	_send_key(code, false)
	await get_tree().physics_frame


func _walk_right_until(cond: Callable, max_frames: int = 180) -> int:
	_send_key(KEY_D, true)
	var n := 0
	while n < max_frames and not cond.call():
		await get_tree().physics_frame
		n += 1
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	return n


func _ui() -> Dictionary:
	return UIRoot.get_ui_state()


func _last_float() -> String:
	return str(_ui().get("last_float_text", ""))


func _prompt() -> String:
	return str(_ui().get("prompt_text", ""))


func _current_interact_id() -> String:
	var cur = InteractionSystem.get_current()
	if cur == null or not is_instance_valid(cur):
		return ""
	return str(cur.interact_id)


func _wait_room(room_id: StringName, timeout: float = 6.0) -> bool:
	return await _wait_until(func():
		return SceneRouter.current_room_id == room_id and not SceneRouter.is_transitioning() and GameState.ui_mode == GameState.UIMode.WORLD
	, timeout)


func _select_spell_via_key(spell_id: StringName) -> void:
	var code := KEY_1
	if spell_id == &"leviosa":
		code = KEY_2
	elif spell_id == &"alohomora":
		code = KEY_3
	await _tap_key(code)


func _cast_ready(aim: Vector2, wait_s: float = 0.45) -> bool:
	while SpellSystem.get_cooldown_left() > 0.0 or SpellSystem.is_busy():
		await get_tree().process_frame
	var ok := SpellSystem.try_cast(aim)
	await _wait_s(wait_s)
	return ok


func _room_node(path: String):
	var room = SceneRouter.get_current_room()
	if room == null:
		return null
	return room.get_node_or_null(path)


# ---------------------------------------------------------------------------
# A. 结构与数据驱动
# ---------------------------------------------------------------------------

func _test_structure() -> void:
	_check("autoload_game_state", get_node_or_null("/root/GameState") != null, "GameState")
	_check("autoload_spell_system", get_node_or_null("/root/SpellSystem") != null, "SpellSystem")
	_check("autoload_interaction_system", get_node_or_null("/root/InteractionSystem") != null, "InteractionSystem")
	_check("autoload_ui_root", get_node_or_null("/root/UIRoot") != null, "UIRoot")
	_check("autoload_scene_router", get_node_or_null("/root/SceneRouter") != null, "SceneRouter")

	var proj_ok := int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 640 \
		and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 360 \
		and str(ProjectSettings.get_setting("display/window/stretch/scale_mode")) == "integer" \
		and int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0
	_check("project_pixel_settings", proj_ok, "640x360 integer nearest")

	var actions := ["move_left", "move_right", "interact", "cast", "spell_wheel_hold", "spell_1", "spell_2", "spell_3", "spell_next", "spell_prev", "pause", "debug_toggle"]
	var actions_ok := true
	for a in actions:
		actions_ok = actions_ok and InputMap.has_action(a)
	_check("input_map_actions", actions_ok, "%d actions" % actions.size())

	var catalog: SpellCatalog = SpellSystem.get_catalog()
	_check("spell_catalog_3", catalog != null and catalog.spells.size() == 3, "spells=%d" % (catalog.spells.size() if catalog else -1))
	_check("spell_defs_ids", SpellSystem.get_spell(&"lumos") != null and SpellSystem.get_spell(&"leviosa") != null and SpellSystem.get_spell(&"alohomora") != null, "lumos/leviosa/alohomora")
	var lumos := SpellSystem.get_spell(&"lumos")
	_check("spell_defs_values", lumos.range_px == 260.0 and lumos.cooldown_s == 0.45 and lumos.windup_s == 0.15 and lumos.orb_speed == 420.0, "range/cooldown/windup/speed")

	var t1: SpellTargetDef = load("res://resources/targets/cp1_chandelier.tres")
	var t2: SpellTargetDef = load("res://resources/targets/cp2_veil.tres")
	var t3: SpellTargetDef = load("res://resources/targets/cp3_gate.tres")
	var t4: SpellTargetDef = load("res://resources/targets/cp4_long_lamp.tres")
	_check("target_defs_4", t1 != null and t2 != null and t3 != null and t4 != null \
		and t1.accepted_spell_id == &"leviosa" and t2.accepted_spell_id == &"lumos" \
		and t3.accepted_spell_id == &"alohomora" and t4.accepted_spell_id == &"lumos" \
		and t4.requires_flag == &"talked_nora", "cp1/cp2/cp3/cp4")

	var r_common: RoomDef = SceneRouter.get_room_def(&"common_room")
	var r_corr: RoomDef = SceneRouter.get_room_def(&"corridor")
	var r_pass: RoomDef = SceneRouter.get_room_def(&"hidden_passage")
	var r_lamp: RoomDef = SceneRouter.get_room_def(&"old_lamp_room")
	var rooms_ok := r_common != null and r_corr != null and r_pass != null and r_lamp != null \
		and r_common.width_px == 640.0 and r_corr.width_px == 960.0 and r_pass.width_px == 1120.0 and r_lamp.width_px == 640.0 \
		and r_corr.is_follow() and r_pass.is_follow() and not r_common.is_follow() and not r_lamp.is_follow() \
		and r_pass.get_spawn(&"from_lamp_room") == Vector2(1040, 294) \
		and r_common.fade_out_s == 0.20 and r_common.fade_in_s == 0.20
	_check("room_defs_4_and_defaults", rooms_ok, "640/960/1120/640 + spawn1040 + fade0.2")

	_check("boot_common_room", SceneRouter.current_room_id == &"common_room" and not SceneRouter.is_transitioning(), str(SceneRouter.current_room_id))
	_check("player_spawn_250_y294", is_equal_approx(_player.global_position.x, 250.0) and is_equal_approx(_player.global_position.y, 294.0), str(_player.global_position))
	var cam := SceneRouter.get_camera_rig()
	_check("camera_fixed_center", cam.get_center().is_equal_approx(Vector2(320, 180)), str(cam.get_center()))
	var cam_snap: Dictionary = cam.snapshot()
	_check("camera_limits_640", cam_snap.limit_left == 0 and cam_snap.limit_right == 640 and cam_snap.limit_top == 0 and cam_snap.limit_bottom == 360, str(cam_snap))

	var room = SceneRouter.get_current_room()
	_check("room_common_has_7_layers_and_no_ui", room.get_node_or_null("Layer1_背景") != null and room.get_node_or_null("Layer2_建筑") != null \
		and room.get_node_or_null("YSort_World/Layer3_家具") != null and room.get_node_or_null("YSort_World/Layer4_角色") != null \
		and room.get_node_or_null("Layer5_前景") != null and room.get_node_or_null("Layer6_光效") != null \
		and room.get_node_or_null("Interactions") == null and room.get_node_or_null("Layer7_UI") == null, "layers ok, no Layer7_UI")
	_check("no_common_room_fur05_or_plant", room.get_node_or_null("YSort_World/Layer3_家具/FUR-05_右书架") == null and room.get_node_or_null("Layer5_前景/PLANT-01_前景大叶盆栽") == null \
		and room.get_node_or_null("Layer2_建筑/Door_走廊门") != null, "FUR-05/PLANT removed, door added")

	var ui := _ui()
	_check("no_standalone_hud_initially", not ui.note_open and not ui.dialogue_open and not ui.pause_open and not ui.result_open and not ui.ring_open and ui.first_hint_timer <= 0.0, "clean world HUD")

	# F3 调试
	await _tap_key(KEY_F3)
	_check("F3_toggle_on", bool(_ui().debug_visible), "visible=%s" % str(_ui().debug_visible))
	await _tap_key(KEY_F3)
	_check("F3_toggle_off", not bool(_ui().debug_visible), "visible=%s" % str(_ui().debug_visible))


# ---------------------------------------------------------------------------
# B/C. 休息室 + UI 输入锁 + 环形咒语页
# ---------------------------------------------------------------------------

func _test_common_room_and_ui_lock() -> void:
	# 未持杖：不能选咒/开环/施法
	await _select_spell_via_key(&"leviosa")
	_check("no_spell_before_wand", SpellSystem.current_id == &"lumos", str(SpellSystem.current_id))
	_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(320, 180))
	await _frames(12)
	var ring_before_wand: bool = UIRoot.is_ring_open()
	_mouse_btn(MOUSE_BUTTON_RIGHT, false, Vector2(320, 180))
	await _frames(2)
	_check("no_ring_before_wand", not ring_before_wand, "ring=%s" % str(ring_before_wand))

	# 读信（对象旁提示 + 浮层 + 模态输入锁）
	await _teleport(360.0)
	_check("prompt_note", _current_interact_id() == "common_note" and _prompt() == TextTable.t("prompt.read_note"), "id=%s prompt=%s" % [_current_interact_id(), _prompt()])
	await _press_e()
	var ui := _ui()
	_check("note_opens", ui.note_open and int(ui.ui_mode) == GameState.UIMode.NOTE and ui.note_kind == "note", "mode=%d" % int(ui.ui_mode))
	_check("note_does_not_set_flag_yet", not GameState.has_flag(&"read_note"), "read_note=false")
	var x_before: float = _player.global_position.x
	await _hold_key(KEY_D, 25)
	_check("note_locks_movement", is_equal_approx(_player.global_position.x, x_before), "x=%.1f" % _player.global_position.x)
	var cast_direct := SpellSystem.try_cast(Vector2(400, 280))
	_check("note_locks_cast", not cast_direct and GameState.cast_count == 0, "cast_count=%d" % GameState.cast_count)
	await _press_e()
	_check("note_closes_with_E_no_leak", not _ui().note_open and int(_ui().ui_mode) == GameState.UIMode.WORLD and GameState.has_flag(&"read_note"), "read_note=true")
	_check("E_close_did_not_reopen", _last_float() == "" and not _ui().note_open, "float=%s" % _last_float())

	# 猫查看与再次 E 关闭
	await _teleport(336.0)
	_check("prompt_cat", _current_interact_id() == "common_cat" and _prompt() == TextTable.t("prompt.pet_cat"), "id=%s" % _current_interact_id())
	await _press_e()
	_check("cat_inspect_text", _last_float() == TextTable.t("common.cat.inspect"), _last_float())
	await _press_e()
	_check("cat_float_toggle_close", _last_float() == "", "float='%s'" % _last_float())

	# 未持杖点门：防呆
	await _teleport(608.0)
	_check("prompt_door", _current_interact_id() == "common_door" and _prompt() == TextTable.t("prompt.go_corridor"), "id=%s" % _current_interact_id())
	await _press_e()
	_check("door_blocked_without_wand", SceneRouter.current_room_id == &"common_room" and _last_float() == TextTable.t("common.door.no_wand"), "room=%s text=%s" % [str(SceneRouter.current_room_id), _last_float()])
	await _press_e()  # 关闭浮字

	# 拿魔杖
	await _teleport(95.0)
	_check("prompt_wand", _current_interact_id() == "common_wand" and _prompt() == TextTable.t("prompt.pick_wand"), "id=%s" % _current_interact_id())
	await _press_e()
	_check("wand_picked", GameState.has_flag(&"has_wand") and float(_ui().first_hint_timer) > 0.0, "has_wand=true hint=%.2f" % float(_ui().first_hint_timer))
	_check("wand_prompt_hidden", _current_interact_id() == "common_fire" and _prompt() == TextTable.t("prompt.watch_fire"), "now=%s" % _current_interact_id())
	_check("wand_sprite_hidden", not _room_node("YSort_World/Layer3_家具/Wand_练习魔杖").visible, "hidden")

	# 环形咒语页：右键按住 0.12s 展开
	_mouse_btn(MOUSE_BUTTON_RIGHT, true, Vector2(320, 180))
	await _wait_s(0.2)
	var ring_opened: bool = UIRoot.is_ring_open()
	var slot_centers: Dictionary = UIRoot.get_ring_slot_centers()
	_check("ring_opens_by_hold", ring_opened and slot_centers.size() == 3, "open=%s slots=%d" % [str(ring_opened), slot_centers.size()])
	_mouse_btn(MOUSE_BUTTON_RIGHT, false, Vector2(320, 180))
	await _frames(2)
	_check("ring_release_outside_keeps_spell", not UIRoot.is_ring_open() and SpellSystem.current_id == &"lumos", "spell=%s" % str(SpellSystem.current_id))

	# Tab 打开 + 数字键直选并关闭 + Esc 取消
	_send_key(KEY_TAB, true)
	await _wait_s(0.2)
	var ring_tab: bool = UIRoot.is_ring_open()
	await _tap_key(KEY_2)
	_check("ring_tab_and_number_select", ring_tab and not UIRoot.is_ring_open() and SpellSystem.current_id == &"leviosa", "tab_ring=%s spell=%s" % [str(ring_tab), str(SpellSystem.current_id)])
	_check("first_select_toast", bool(_ui().toast_visible) and bool(_ui().toast_first), "text=%s" % str(_ui().toast_text))
	_send_key(KEY_TAB, true)
	await _wait_s(0.2)
	var ring_tab2: bool = UIRoot.is_ring_open()
	await _tap_key(KEY_ESCAPE)
	_check("ring_esc_cancels_keeps_spell", ring_tab2 and not UIRoot.is_ring_open() and SpellSystem.current_id == &"leviosa", "spell=%s" % str(SpellSystem.current_id))
	await _tap_key(KEY_1)
	_check("number_key_selects_lumos", SpellSystem.current_id == &"lumos", str(SpellSystem.current_id))
	# 滚轮循环
	_mouse_btn(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(320, 180))
	await _frames(2)
	var after_wheel: StringName = SpellSystem.current_id
	_mouse_btn(MOUSE_BUTTON_WHEEL_UP, true, Vector2(320, 180))
	await _frames(2)
	_check("wheel_cycles_spells", after_wheel == &"leviosa" and SpellSystem.current_id == &"lumos", "down=%s up=%s" % [str(after_wheel), str(SpellSystem.current_id)])

	# 持杖出门 → 走廊
	await _teleport(608.0)
	var t0 := Time.get_ticks_msec()
	await _press_e()
	var arrived := await _wait_room(&"corridor", 4.0)
	var trans_ms := Time.get_ticks_msec() - t0
	_check("door_transitions_to_corridor", arrived and SceneRouter.current_room_id == &"corridor", "ms=%d" % trans_ms)
	_check("transition_duration_under_0_6s", trans_ms <= 600, "ms=%d" % trans_ms)
	_check("corridor_spawn_88_state_kept", is_equal_approx(_player.global_position.x, 88.0) and _player.get_facing() == 1 and GameState.has_flag(&"has_wand") and GameState.has_flag(&"read_note"), "x=%.0f facing=%d" % [_player.global_position.x, _player.get_facing()])
	var cam_snap: Dictionary = SceneRouter.get_camera_rig().snapshot()
	_check("corridor_camera_limits", cam_snap.limit_left == 0 and cam_snap.limit_right == 960 and cam_snap.follow, str(cam_snap))


# ---------------------------------------------------------------------------
# D. 走廊：相机跟随 / 卡点一 / 错误矩阵 / 挂毯
# ---------------------------------------------------------------------------

func _test_corridor() -> void:
	var player_x_before: float = _player.global_position.x
	await _teleport(900.0)
	await _frames(4)
	_check("camera_follow_max_scroll", SceneRouter.get_camera_rig().get_center().is_equal_approx(Vector2(640, 180)), str(SceneRouter.get_camera_rig().get_center()))
	await _teleport(88.0)
	await _frames(4)
	_check("camera_follow_left_clamp", SceneRouter.get_camera_rig().get_center().is_equal_approx(Vector2(320, 180)), str(SceneRouter.get_camera_rig().get_center()))
	_check("corridor_targets_registered", SpellSystem.debug_snapshot().targets.has("cp1_chandelier"), str(SpellSystem.debug_snapshot().targets))

	# 吊灯挡路
	await _teleport(560.0)
	await _hold_key(KEY_D, 100)
	var blocked_x: float = _player.global_position.x
	_check("cp1_gate_blocks_player", blocked_x <= 622.0 and blocked_x >= 614.0, "x=%.1f" % blocked_x)

	# 吊钩在 cp1 未解时允许查看（x≈614 时优先吊钩，x=620 时优先吊灯）
	await _teleport(614.0)
	_check("hook_available_before_cp1", _current_interact_id() == "corridor_hook" and _prompt() == TextTable.t("prompt.inspect"), "current=%s" % _current_interact_id())
	await _press_e()
	_check("hook_inspect_text", _last_float() == TextTable.t("corridor.hook.inspect"), _last_float())
	await _press_e()
	await _teleport(620.0)
	_check("chandelier_inspect_reachable", _current_interact_id() == "cp1_chandelier", "current=%s" % _current_interact_id())
	await _press_e()
	_check("chandelier_inspect_text", _last_float() == TextTable.t("target.cp1_chandelier.inspect"), _last_float())
	await _press_e()

	# 错误咒语 ×10：照明与开锁均不改变状态
	await _teleport(590.0)
	var wrong_before: int = GameState.wrong_cast
	await _select_spell_via_key(&"lumos")
	for i in 10:
		await _cast_ready(Vector2(676, 230), 0.46)
	var cp1_after_lumos: bool = GameState.has_flag(&"cp1_chandelier")
	var lumos_text: String = _last_float()
	_check("cp1_lumos_x10_no_state_change", not cp1_after_lumos and GameState.wrong_cast == wrong_before + 10, "wrong=%d" % GameState.wrong_cast)
	_check("cp1_lumos_feedback_text", lumos_text == TextTable.t("target.cp1_chandelier.fail.lumos"), lumos_text)
	await _select_spell_via_key(&"alohomora")
	for i in 10:
		await _cast_ready(Vector2(676, 230), 0.46)
	var cp1_after_alo: bool = GameState.has_flag(&"cp1_chandelier")
	var alo_text: String = _last_float()
	_check("cp1_alohomora_x10_no_state_change", not cp1_after_alo and GameState.wrong_cast == wrong_before + 20, "wrong=%d" % GameState.wrong_cast)
	_check("cp1_alohomora_feedback_text", alo_text == TextTable.t("target.cp1_chandelier.fail.alohomora"), alo_text)
	_check("cp1_nudge_capped_2", GameState.get_target_nudge_count(&"cp1_chandelier") == 2, "nudge=%d" % GameState.get_target_nudge_count(&"cp1_chandelier"))
	_check("cp1_gate_still_closed", not _room_node("Gate_block_chandelier").is_collision_disabled(), "collision enabled")

	# 超距：准星对吊灯 → 「太远了。」且不计错
	await _teleport(350.0)
	await _select_spell_via_key(&"lumos")
	var wrong_before_far: int = GameState.wrong_cast
	await _cast_ready(Vector2(676, 230), 0.95)
	_check("out_of_range_text_and_no_wrong", _last_float() == TextTable.t("spell.out_of_range") and not GameState.has_flag(&"cp1_chandelier") and GameState.wrong_cast == wrong_before_far, _last_float())

	# 正确悬浮：托起吊灯、三烛重燃、暖光池、碰撞移除
	await _teleport(590.0)
	await _select_spell_via_key(&"leviosa")
	var wrong_before_solve: int = GameState.wrong_cast
	await _cast_ready(Vector2(676, 230), 0.35)
	var solved_ok := await _wait_until(func(): return GameState.has_flag(&"cp1_chandelier"), 1.5)
	_check("cp1_solved_by_leviosa", solved_ok and GameState.has_flag(&"cp1_chandelier") and GameState.wrong_cast == wrong_before_solve, "wrong=%d" % GameState.wrong_cast)
	await _wait_s(1.9)
	await _phys(2)
	_check("cp1_visuals_swapped", _room_node("YSort_World/Layer3_家具/Chandelier_Hung").visible and not _room_node("YSort_World/Layer3_家具/Chandelier_Fallen").visible, "hung shown")
	_check("cp1_three_flames_visible", _room_node("YSort_World/Layer3_家具/ChandelierFlame_0").visible and _room_node("YSort_World/Layer3_家具/ChandelierFlame_1").visible and _room_node("YSort_World/Layer3_家具/ChandelierFlame_2").visible, "3 flames")
	_check("cp1_gate_open", _room_node("Gate_block_chandelier").is_collision_disabled(), "collision disabled")

	# 通路打开：可走过 x=724
	await _teleport(560.0)
	await _hold_key(KEY_D, 140)
	_check("cp1_passage_open", _player.global_position.x > 720.0, "x=%.1f" % _player.global_position.x)

	# 已解对象：隐藏 [E] 提示但保留查看；再施悬浮 → 已挂好了
	await _teleport(620.0)
	_check("solved_target_prompt_hidden", _prompt() == "" and _current_interact_id() == "cp1_chandelier", "prompt='%s' current=%s" % [_prompt(), _current_interact_id()])
	await _press_e()
	_check("solved_target_inspect_works", _last_float() == TextTable.t("target.cp1_chandelier.inspect_solved"), _last_float())
	await _press_e()
	await _teleport(590.0)
	await _cast_ready(Vector2(676, 230), 0.45)
	_check("cp1_solved_poke_leviosa", _last_float() == TextTable.t("target.cp1_chandelier.solved.leviosa") and GameState.has_flag(&"cp1_chandelier"), _last_float())

	# 第三幅挂毯：掀开 → 进入暗道
	await _teleport(880.0)
	_check("tapestry_prompt", _current_interact_id() == "corridor_tapestry" and _prompt() == TextTable.t("prompt.unlock_tapestry"), "id=%s prompt=%s" % [_current_interact_id(), _prompt()])
	await _press_e()
	_check("tapestry_open_flag", GameState.has_flag(&"tapestry_open") and SceneRouter.current_room_id == &"corridor", "flag=%s" % str(GameState.has_flag(&"tapestry_open")))
	await _wait_s(0.45)
	await _phys(2)
	_check("tapestry_prompt_changes", _prompt() == TextTable.t("prompt.enter_passage"), "prompt=%s" % _prompt())
	await _press_e()
	var arrived := await _wait_room(&"hidden_passage", 6.0)
	_check("enter_hidden_passage", arrived and SceneRouter.current_room_id == &"hidden_passage" and is_equal_approx(_player.global_position.x, 72.0), "x=%.0f" % _player.global_position.x)
	_check("state_kept_into_passage", GameState.has_flag(&"cp1_chandelier") and GameState.has_flag(&"tapestry_open") and GameState.has_flag(&"has_wand") and GameState.has_flag(&"read_note"), "flags kept")


# ---------------------------------------------------------------------------
# E. 暗道：夜纱 / 墙字 / 旧门
# ---------------------------------------------------------------------------

func _test_hidden_passage() -> void:
	await _frames(4)
	var cam_snap: Dictionary = SceneRouter.get_camera_rig().snapshot()
	_check("passage_camera_limits", cam_snap.limit_left == 0 and cam_snap.limit_right == 1120 and cam_snap.follow, str(cam_snap))
	var room = SceneRouter.get_current_room()
	var dark_node = room.get_node_or_null("DarknessLayer/DarknessRect")
	_check("darkness_shader_present", dark_node != null and dark_node.material is ShaderMaterial and float(dark_node.material.get_shader_parameter("dark_strength")) >= 0.6, "dark=0.65")
	var target_ids: Array = SpellSystem.debug_snapshot().targets
	_check("passage_targets_registered", target_ids.has("cp2_veil") and target_ids.has("cp3_gate") and not target_ids.has("cp1_chandelier"), str(target_ids))

	# 夜纱挡路 + 墙字不可读
	await _teleport(380.0)
	await _hold_key(KEY_D, 90)
	var blocked_x: float = _player.global_position.x
	_check("cp2_gate_blocks_player", blocked_x <= 433.0 and blocked_x >= 418.0, "x=%.1f" % blocked_x)
	var wall_it = room.get_interactable(&"passage_wall_clue")
	_check("wall_clue_locked_before_lumos", wall_it != null and not wall_it.can_interact(), "can_interact=false")
	await _teleport(404.0)
	_check("veil_inspect_reachable", _current_interact_id() == "cp2_veil", "current=%s" % _current_interact_id())
	await _press_e()
	_check("veil_inspect_text", _last_float() == TextTable.t("target.cp2_veil.inspect"), _last_float())
	await _press_e()
	await _teleport(430.0)
	_check("sconce_inspect_reachable", _current_interact_id() == "passage_sconce", "current=%s" % _current_interact_id())
	await _press_e()
	_check("sconce_inspect_text", _last_float() == TextTable.t("passage.sconce.inspect"), _last_float())
	await _press_e()

	# 错误咒语 ×10：悬浮 / 开锁
	await _teleport(390.0)
	var wrong_before: int = GameState.wrong_cast
	await _select_spell_via_key(&"leviosa")
	for i in 10:
		await _cast_ready(Vector2(496, 200), 0.46)
	_check("cp2_leviosa_x10_no_state_change", not GameState.has_flag(&"cp2_veil") and GameState.wrong_cast == wrong_before + 10 and _last_float() == TextTable.t("target.cp2_veil.fail.leviosa"), "wrong=%d text=%s" % [GameState.wrong_cast, _last_float()])
	await _select_spell_via_key(&"alohomora")
	for i in 10:
		await _cast_ready(Vector2(496, 200), 0.46)
	_check("cp2_alohomora_x10_no_state_change", not GameState.has_flag(&"cp2_veil") and GameState.wrong_cast == wrong_before + 20 and _last_float() == TextTable.t("target.cp2_veil.fail.alohomora"), "wrong=%d text=%s" % [GameState.wrong_cast, _last_float()])
	_check("cp2_nudge_capped_2", GameState.get_target_nudge_count(&"cp2_veil") == 2, "nudge=%d" % GameState.get_target_nudge_count(&"cp2_veil"))
	_check("cp2_gate_still_closed", not _room_node("Gate_block_veil").is_collision_disabled() and room.get_interactable(&"passage_wall_clue").can_interact() == false, "gate closed, clue locked")

	# 空壁灯：照明纠偏短句（非卡点）
	await _teleport(390.0)
	await _select_spell_via_key(&"lumos")
	var wrong_before_sconce: int = GameState.wrong_cast
	await _cast_ready(Vector2(432, 172), 0.45)
	_check("sconce_lumos_correction", _last_float() == TextTable.t("passage.sconce.fail.lumos") and not GameState.has_flag(&"cp2_veil") and GameState.wrong_cast == wrong_before_sconce, _last_float())

	# 正确照明：夜纱退散、壁灯燃、墙字显现、通路开
	var cast_ok := await _cast_ready(Vector2(496, 200), 0.35)
	var solved_ok := await _wait_until(func(): return GameState.has_flag(&"cp2_veil"), 1.5)
	_check("cp2_solved_by_lumos", cast_ok and solved_ok and GameState.has_flag(&"cp2_veil"), "flag=true")
	await _wait_s(1.1)
	await _phys(2)
	_check("cp2_veil_gone", not _room_node("Effects/NightVeil").visible, "veil hidden")
	_check("cp2_sconce_lit", _room_node("YSort_World/Layer3_家具/Sconce_Lit").visible and not _room_node("YSort_World/Layer3_家具/Sconce_Empty").visible, "sconce lit")
	_check("cp2_chalk_revealed", _room_node("Layer2_建筑/Decal_ChalkRevealed").visible and not _room_node("Layer2_建筑/Decal_ChalkFaint").visible, "chalk revealed")
	_check("cp2_gate_open_and_clue_enabled", _room_node("Gate_block_veil").is_collision_disabled() and wall_it.can_interact(), "gate open, clue readable")
	var warm_param = dark_node.material.get_shader_parameter("warm_rect")
	_check("cp2_dark_region_lightened", warm_param is Vector4 and warm_param.z > 0.0, str(warm_param))

	# 可走过 x=552
	await _teleport(380.0)
	await _hold_key(KEY_D, 150)
	_check("cp2_passage_open", _player.global_position.x > 550.0, "x=%.1f" % _player.global_position.x)

	# 读墙字（覆盖层 + 输入锁 + 线索 2/2）
	await _teleport(620.0)
	_check("wall_clue_prompt", _current_interact_id() == "passage_wall_clue" and _prompt() == TextTable.t("prompt.read_wall"), "id=%s prompt=%s" % [_current_interact_id(), _prompt()])
	await _press_e()
	_check("wall_clue_opens", _ui().note_open and _ui().note_kind == "wall_clue" and int(_ui().ui_mode) == GameState.UIMode.NOTE, "kind=%s" % str(_ui().note_kind))
	var x_before: float = _player.global_position.x
	await _hold_key(KEY_D, 15)
	_check("wall_note_locks_movement", is_equal_approx(_player.global_position.x, x_before), "x=%.1f" % _player.global_position.x)
	await _press_e()
	_check("wall_clue_read_flag_and_count", not _ui().note_open and GameState.has_flag(&"read_wall_clue") and GameState.clues_count() == 2, "clues=%d" % GameState.clues_count())

	# 超距对旧门：光球在 260px 散开，「太远了。」、不提前解锁
	await _teleport(600.0)
	await _select_spell_via_key(&"alohomora")
	var wrong_before_far: int = GameState.wrong_cast
	await _cast_ready(Vector2(936, 214), 0.95)
	_check("gate_out_of_range_no_unlock", _last_float() == TextTable.t("spell.out_of_range") and not GameState.has_flag(&"cp3_gate") and GameState.wrong_cast == wrong_before_far, _last_float())

	# 旧门挡路 + 查看文本
	await _teleport(840.0)
	await _hold_key(KEY_D, 100)
	var blocked_gate_x: float = _player.global_position.x
	_check("cp3_gate_blocks_player", blocked_gate_x <= 892.0 and blocked_gate_x >= 884.0, "x=%.1f" % blocked_gate_x)
	_check("gate_inspect_reachable", _current_interact_id() == "cp3_gate", "current=%s" % _current_interact_id())
	await _press_e()
	_check("gate_inspect_text", _last_float() == TextTable.t("target.cp3_gate.inspect"), _last_float())
	await _press_e()

	# 错误咒语 ×10：照明 / 悬浮
	await _teleport(880.0)
	var wrong_gate_before: int = GameState.wrong_cast
	await _select_spell_via_key(&"lumos")
	for i in 10:
		await _cast_ready(Vector2(936, 214), 0.46)
	_check("cp3_lumos_x10_no_state_change", not GameState.has_flag(&"cp3_gate") and GameState.wrong_cast == wrong_gate_before + 10 and _last_float() == TextTable.t("target.cp3_gate.fail.lumos"), "wrong=%d text=%s" % [GameState.wrong_cast, _last_float()])
	await _select_spell_via_key(&"leviosa")
	for i in 10:
		await _cast_ready(Vector2(936, 214), 0.46)
	_check("cp3_leviosa_x10_no_state_change", not GameState.has_flag(&"cp3_gate") and GameState.wrong_cast == wrong_gate_before + 20 and _last_float() == TextTable.t("target.cp3_gate.fail.leviosa"), "wrong=%d text=%s" % [GameState.wrong_cast, _last_float()])
	_check("cp3_nudge_capped_2", GameState.get_target_nudge_count(&"cp3_gate") == 2, "nudge=%d" % GameState.get_target_nudge_count(&"cp3_gate"))

	# 手套响应面：「这又不是锁。」不计错
	await _teleport(798.0)
	await _select_spell_via_key(&"leviosa")
	var wrong_before_glove: int = GameState.wrong_cast
	await _cast_ready(Vector2(830, 290), 0.45)
	_check("glove_surface_feedback", _last_float() == TextTable.t("passage.glove.not_lock") and GameState.wrong_cast == wrong_before_glove and not GameState.has_flag(&"cp3_gate"), _last_float())

	# 正确开锁：门开、暖光、通路开
	await _teleport(880.0)
	await _select_spell_via_key(&"alohomora")
	var ok_cast := await _cast_ready(Vector2(936, 214), 0.35)
	var gate_solved := await _wait_until(func(): return GameState.has_flag(&"cp3_gate"), 1.5)
	_check("cp3_solved_by_alohomora", ok_cast and gate_solved and GameState.has_flag(&"cp3_gate"), "flag=true")
	await _wait_s(0.9)
	await _phys(2)
	_check("cp3_gate_open_visual", _room_node("YSort_World/Layer3_家具/OldGate_Open").visible and not _room_node("YSort_World/Layer3_家具/OldGate_Closed").visible, "open sprite shown")
	_check("cp3_gate_collision_open", _room_node("Gate_block_gate").is_collision_disabled(), "collision disabled")
	_check("cp3_exit_warm_light", _room_node("Layer6_光效/ExitPool_1").visible and _room_node("Layer6_光效/ExitHalo").visible, "exit fx visible")

	# 走入 x>=1000 触发转场到旧灯室
	await _teleport(940.0)
	var frames_walked := await _walk_right_until(func(): return SceneRouter.current_room_id == &"old_lamp_room" or SceneRouter.is_transitioning(), 160)
	var arrived := await _wait_room(&"old_lamp_room", 6.0)
	_check("zone_enter_old_lamp_room", arrived and SceneRouter.current_room_id == &"old_lamp_room" and is_equal_approx(_player.global_position.x, 64.0), "frames=%d x=%.0f" % [frames_walked, _player.global_position.x])
	_check("all_flags_kept_into_lamp_room", GameState.has_flag(&"cp1_chandelier") and GameState.has_flag(&"cp2_veil") and GameState.has_flag(&"cp3_gate") and GameState.has_flag(&"tapestry_open") and GameState.has_flag(&"read_wall_clue") and GameState.has_flag(&"read_note"), "flags kept")


# ---------------------------------------------------------------------------
# F. 旧灯室：回程门状态保留 / 对话 / 长明灯 / 结算
# ---------------------------------------------------------------------------

func _test_old_lamp_room() -> void:
	var room = SceneRouter.get_current_room()
	var cam_snap: Dictionary = SceneRouter.get_camera_rig().snapshot()
	_check("lamp_room_fixed_camera", cam_snap.limit_left == 0 and cam_snap.limit_right == 640 and not cam_snap.follow and SceneRouter.get_camera_rig().get_center().is_equal_approx(Vector2(320, 180)), str(cam_snap))

	# 回程门：回暗道出生 x=1040（状态保留），且不会立刻被出口阈值弹回
	await _teleport(64.0)
	_check("lamp_room_return_prompt", _current_interact_id() == "old_lamp_door" and _prompt() == TextTable.t("prompt.back_passage"), "id=%s" % _current_interact_id())
	var t0 := Time.get_ticks_msec()
	await _press_e()
	var back_ok := await _wait_room(&"hidden_passage", 5.0)
	var back_ms := Time.get_ticks_msec() - t0
	_check("return_door_to_passage_spawn1040", back_ok and is_equal_approx(_player.global_position.x, 1040.0) and _player.get_facing() == -1, "x=%.0f ms=%d" % [_player.global_position.x, back_ms])
	_check("warm_transition_under_0_6s", back_ms <= 600, "ms=%d" % back_ms)
	_check("state_kept_back_in_passage", GameState.has_flag(&"cp1_chandelier") and GameState.has_flag(&"cp2_veil") and GameState.has_flag(&"cp3_gate") and GameState.has_flag(&"tapestry_open"), "flags kept")
	await _wait_s(0.6)
	_check("spawn_1040_no_instant_bounce", SceneRouter.current_room_id == &"hidden_passage" and not SceneRouter.is_transitioning(), str(SceneRouter.current_room_id))
	await _phys(2)
	_check("passage_visuals_persist_after_return", _room_node("YSort_World/Layer3_家具/OldGate_Open").visible and not _room_node("Effects/NightVeil").visible and _room_node("Layer2_建筑/Decal_ChalkRevealed").visible, "cp2/cp3 visuals restored")
	var back_room = SceneRouter.get_current_room()
	var back_clue = back_room.get_interactable(&"passage_wall_clue")
	_check("wall_clue_still_readable_after_return", back_clue != null and back_clue.can_interact(), "clue enabled")
	# 再走回旧灯室：进入暗道路径（从 1040 向左走后再越过 x>=1000）
	await _teleport(980.0)
	await _phys(3)
	await _walk_right_until(func(): return SceneRouter.current_room_id == &"old_lamp_room" or SceneRouter.is_transitioning(), 60)
	var arrived_again := await _wait_room(&"old_lamp_room", 5.0)
	_check("zone_exit_reenters_lamp_room", arrived_again and is_equal_approx(_player.global_position.x, 64.0), "x=%.0f" % _player.global_position.x)
	room = SceneRouter.get_current_room()

	# 对话前：查看长明灯 / 三咒语均无反应
	await _teleport(520.0)
	_check("lamp_prompt_before_talk", _current_interact_id() == "cp4_long_lamp", "current=%s" % _current_interact_id())
	await _press_e()
	_check("lamp_blocked_inspect", _last_float() == TextTable.t("target.cp4_long_lamp.blocked_inspect"), _last_float())
	await _press_e()
	var cue_before = room._target_cp4.cue
	_check("lamp_cue_hidden_before_talk", cue_before != null and not cue_before.visible, "cue hidden")
	var wrong_before_lamp: int = GameState.wrong_cast
	var ending_before := GameState.has_flag(&"ending")
	for sid in [&"lumos", &"leviosa", &"alohomora"]:
		await _select_spell_via_key(sid)
		await _cast_ready(Vector2(530, 230), 0.45)
	_check("lamp_before_talk_ignores_all_spells", not GameState.has_flag(&"ending") and GameState.wrong_cast == wrong_before_lamp and int(_ui().ui_mode) == GameState.UIMode.WORLD, "wrong=%d" % GameState.wrong_cast)

	# 与诺拉对话：打开、Esc 取消（不算完成）、重新从第 1 句开始
	await _teleport(430.0)
	_check("nora_prompt", _current_interact_id() == "old_lamp_nora" and _prompt() == TextTable.t("prompt.talk_nora"), "id=%s" % _current_interact_id())
	await _press_e()
	var dlg := _ui()
	_check("dialogue_opens_3_lines_with_note", dlg.dialogue_open and int(dlg.dialogue_line_count) == 3 and int(dlg.ui_mode) == GameState.UIMode.DIALOGUE, "lines=%d" % int(dlg.dialogue_line_count))
	var x_before: float = _player.global_position.x
	await _hold_key(KEY_D, 20)
	_check("dialogue_locks_movement", is_equal_approx(_player.global_position.x, x_before), "x=%.1f" % _player.global_position.x)
	_check("dialogue_locks_cast", not SpellSystem.try_cast(Vector2(500, 250)), "try_cast=false")
	await _tap_key(KEY_ESCAPE)
	_check("dialogue_esc_closes_incomplete", not _ui().dialogue_open and not GameState.has_flag(&"talked_nora") and int(_ui().ui_mode) == GameState.UIMode.WORLD, "talked=false")
	await _press_e()
	_check("dialogue_restarts_from_line1", bool(_ui().dialogue_open) and int(_ui().dialogue_index) == 0, "index=%d" % int(_ui().dialogue_index))
	for i in 12:
		if not bool(_ui().dialogue_open):
			break
		await _press_e()
	await _phys(2)
	_check("dialogue_completes_sets_talked", GameState.has_flag(&"talked_nora") and not _ui().dialogue_open and int(_ui().ui_mode) == GameState.UIMode.WORLD, "talked_nora=true")
	_check("lamp_cue_visible_after_talk", room._target_cp4.cue.visible, "cue visible")

	# 暂停页：可重读线索、继续；模态输入锁（在旧灯室顺手验证）
	await _tap_key(KEY_ESCAPE)
	_check("pause_opens_and_pauses_tree", _ui().pause_open and get_tree().paused and int(_ui().ui_mode) == GameState.UIMode.PAUSE, "paused=true")
	var px_pause: float = _player.global_position.x
	await _hold_key(KEY_D, 20)
	_check("pause_locks_movement", is_equal_approx(_player.global_position.x, px_pause), "x=%.1f" % _player.global_position.x)
	var clue_rect: Rect2 = UIRoot.get_pause_clue_rect("note")
	await _click(clue_rect.position + clue_rect.size * 0.5)
	_check("pause_clue_opens_note_while_paused", _ui().note_open and _ui().note_kind == "note" and get_tree().paused, "note from pause")
	await _press_e()
	_check("note_from_pause_returns_to_pause", not _ui().note_open and _ui().pause_open and get_tree().paused, "back to pause")
	var cont_rect: Rect2 = UIRoot.get_pause_button_rect("continue")
	await _click(cont_rect.position + cont_rect.size * 0.5)
	_check("pause_continue_resumes", not _ui().pause_open and not get_tree().paused and int(_ui().ui_mode) == GameState.UIMode.WORLD, "resumed")

	# 对话后长明灯查看 + 错误咒语反馈
	await _teleport(520.0)
	_check("lamp_prompt_after_talk", _current_interact_id() == "cp4_long_lamp", "current=%s" % _current_interact_id())
	await _press_e()
	_check("lamp_inspect_after_talk", _last_float() == TextTable.t("target.cp4_long_lamp.inspect"), _last_float())
	await _press_e()
	var wrong_before_fail: int = GameState.wrong_cast
	await _select_spell_via_key(&"leviosa")
	await _cast_ready(Vector2(530, 230), 0.45)
	_check("lamp_leviosa_feedback", _last_float() == TextTable.t("target.cp4_long_lamp.fail.leviosa") and not GameState.has_flag(&"ending") and GameState.wrong_cast == wrong_before_fail + 1, _last_float())
	await _select_spell_via_key(&"alohomora")
	await _cast_ready(Vector2(530, 230), 0.45)
	_check("lamp_alohomora_feedback", _last_float() == TextTable.t("target.cp4_long_lamp.fail.alohomora") and not GameState.has_flag(&"ending") and GameState.wrong_cast == wrong_before_fail + 2, _last_float())

	# 正确照明点亮长明灯 → ending 立刻锁输入 → 灯架 8 盏 → 结算卡
	await _select_spell_via_key(&"lumos")
	var cast_count_before: int = GameState.cast_count
	var ok_cast := await _cast_ready(Vector2(530, 230), 0.24)
	var ending_ok := await _wait_until(func(): return GameState.has_flag(&"ending"), 1.0)
	_check("lamp_lit_by_lumos", ok_cast and ending_ok and GameState.has_flag(&"ending"), "ending=true")
	_check("ending_locks_mode_result", int(_ui().ui_mode) == GameState.UIMode.RESULT and not bool(_ui().result_open), "mode=RESULT card pending")
	var lock_x: float = _player.global_position.x
	await _hold_key(KEY_D, 15)
	_check("ending_locks_movement", is_equal_approx(_player.global_position.x, lock_x), "x=%.1f" % _player.global_position.x)
	await _tap_key(KEY_ESCAPE)
	_check("ending_esc_no_pause", not get_tree().paused and not _ui().pause_open and int(_ui().ui_mode) == GameState.UIMode.RESULT, "no pause")
	var result_ok := await _wait_until(func(): return bool(_ui().result_open), 7.0)
	_check("result_card_opens", result_ok and bool(_ui().result_open), "result_open=true")
	var stats: Dictionary = _ui().result_stats
	_check("result_stats_correct", GameState.has_flag(&"ending") and int(stats.get("clues", -1)) == 2 and int(stats.get("cast_count", -1)) == GameState.cast_count and int(stats.get("wrong_cast", -1)) == GameState.wrong_cast and float(stats.get("elapsed_s", 0.0)) > 0.0, "clues=%s casts=%s wrong=%s elapsed=%.1f" % [str(stats.get("clues")), str(stats.get("cast_count")), str(stats.get("wrong_cast")), float(stats.get("elapsed_s", 0.0))])
	await _phys(2)
	_check("ending_visuals_all_lit", _room_node("YSort_World/Layer3_家具/LongLamp_Lit").visible and not _room_node("YSort_World/Layer3_家具/LongLamp_Unlit").visible, "lamp lit")
	var lamps_lit := 0
	for i in range(1, 9):
		var n = _room_node("YSort_World/Layer3_家具/ShelfLamp_%d" % i)
		if n != null and n.visible:
			lamps_lit += 1
	_check("shelf_8_lamps_lit", lamps_lit == 8, "lamps=%d" % lamps_lit)

	# 结算卡输入：Esc 无效；右键切换焦点
	await _tap_key(KEY_ESCAPE)
	_check("result_esc_ignored", not get_tree().paused and not _ui().pause_open and bool(_ui().result_open), "still result")
	_check("result_focus_initial_restart", int(_ui().result_focus) == 0, "focus=0")
	await _tap_key(KEY_RIGHT)
	_check("result_focus_right", int(_ui().result_focus) == 1, "focus=1")
	await _tap_key(KEY_LEFT)
	_check("result_focus_left", int(_ui().result_focus) == 0, "focus=0")


# ---------------------------------------------------------------------------
# G. 结算[再走一次]清场 + 暂停重开二次确认 + 不读信可通关
# ---------------------------------------------------------------------------

func _test_restart_and_pause() -> void:
	var restart_rect: Rect2 = UIRoot.get_result_button_rect("restart")
	var t0 := Time.get_ticks_msec()
	await _click(restart_rect.position + restart_rect.size * 0.5)
	var restarted := await _wait_until(func():
		return SceneRouter.current_room_id == &"common_room" and not SceneRouter.is_transitioning() and GameState.ui_mode == GameState.UIMode.WORLD
	, 4.0)
	var restart_ms := Time.get_ticks_msec() - t0
	_check("result_restart_completes_under_2s", restarted and restart_ms < 2000, "ms=%d" % restart_ms)
	var snap: Dictionary = GameState.snapshot()
	var flags_clean: bool = not snap.has_wand and not snap.read_note and not snap.cp1_chandelier and not snap.cp2_veil and not snap.cp3_gate \
		and not snap.talked_nora and not snap.ending and not snap.tapestry_open and not snap.read_wall_clue
	_check("restart_clears_all_flags", flags_clean, str(snap.flags))
	_check("restart_clears_stats", snap.cast_count == 0 and snap.wrong_cast == 0 and snap.clues == 0 and float(snap.elapsed_s) < 1.0 and snap.play_time_s < 1.0, "casts=%d wrong=%d elapsed=%.2f" % [snap.cast_count, snap.wrong_cast, snap.elapsed_s])
	_check("restart_clears_internal_state", snap.seen_spell_tips.is_empty() and snap.target_runtime.is_empty(), "tips/runtime empty")
	var ss: Dictionary = SpellSystem.debug_snapshot()
	_check("restart_clears_spell_system", ss.current == "lumos" and ss.orb_count == 0 and ss.targets.is_empty() and ss.cooldown == 0.0, str(ss))
	_check("restart_clears_ui_and_overlays", not _ui().result_open and not _ui().pause_open and not _ui().note_open and not _ui().ring_open and not _ui().dialogue_open and _last_float() == "" and float(_ui().fade_alpha) < 0.05, "ui clean")
	_check("restart_player_spawn_reset", SceneRouter.current_room_id == &"common_room" and is_equal_approx(_player.global_position.x, 250.0) and is_equal_approx(_player.global_position.y, 294.0), str(_player.global_position))
	_check("restart_interactables_rebuilt", InteractionSystem.debug_snapshot().item_count == 5, "items=%d" % int(InteractionSystem.debug_snapshot().item_count))
	await _phys(2)
	_check("restart_room_visuals_reset", _room_node("YSort_World/Layer3_家具/Wand_练习魔杖").visible and _room_node("Layer2_建筑/Door_走廊门") != null, "wand visible")
	# 重开后门防呆再次生效
	await _teleport(608.0)
	await _press_e()
	_check("restart_door_blocked_again", SceneRouter.current_room_id == &"common_room" and _last_float() == TextTable.t("common.door.no_wand"), _last_float())
	await _press_e()

	# 不读信也能拿杖出门（B6）
	_check("fresh_read_note_false", not GameState.has_flag(&"read_note"), "read_note=false")
	await _teleport(95.0)
	await _press_e()
	await _teleport(608.0)
	await _press_e()
	var to_corridor := await _wait_room(&"corridor", 5.0)
	_check("no_note_route_can_leave_common_room", to_corridor and SceneRouter.current_room_id == &"corridor" and GameState.has_flag(&"has_wand") and not GameState.has_flag(&"read_note"), "read_note=false in corridor")

	# 4 句对话（未读信时）与 Esc 不置完成标记（在走廊直接测 UI 接口）
	UIRoot.open_dialogue("nora", Callable())
	await _frames(2)
	_check("dialogue_has_4th_line_without_note", bool(_ui().dialogue_open) and int(_ui().dialogue_line_count) == 4, "lines=%d" % int(_ui().dialogue_line_count))
	await _tap_key(KEY_ESCAPE)
	_check("dialogue_esc_keeps_talked_false", not _ui().dialogue_open and not GameState.has_flag(&"talked_nora") and int(_ui().ui_mode) == GameState.UIMode.WORLD, "talked=false")

	# 暂停页 + 重新开始二次确认
	await _tap_key(KEY_ESCAPE)
	_check("pause_opens_corridor", _ui().pause_open and get_tree().paused, "paused=true")
	var b_res: Rect2 = UIRoot.get_pause_button_rect("restart")
	await _click(b_res.position + b_res.size * 0.5)
	_check("pause_restart_first_click_confirms", bool(_ui().pause_confirm_restart) and SceneRouter.current_room_id == &"corridor", "confirm=true")
	await _click(b_res.position + b_res.size * 0.5)
	var restarted2 := await _wait_until(func():
		return SceneRouter.current_room_id == &"common_room" and not SceneRouter.is_transitioning() and GameState.ui_mode == GameState.UIMode.WORLD
	, 4.0)
	_check("pause_restart_second_click_reloads_clean", restarted2 and not get_tree().paused and not GameState.has_flag(&"has_wand") and is_equal_approx(_player.global_position.x, 250.0), "x=%.0f" % _player.global_position.x)
	_check("restart_no_orphan_targets", SpellSystem.get_targets().size() == 0 and SpellSystem.debug_snapshot().orb_count == 0, str(SpellSystem.debug_snapshot()))

	# 休息室施法：仅通用反馈，不改变状态
	await _teleport(95.0)
	await _press_e()  # 重新拿杖
	await _teleport(250.0)
	await _select_spell_via_key(&"leviosa")
	var casts_before: int = GameState.cast_count
	await _cast_ready(Vector2(320, 240), 0.55)
	_check("common_room_cast_generic_feedback", GameState.cast_count == casts_before + 1 and _last_float() == TextTable.t("spell.miss_not_liftable"), _last_float())
	await _select_spell_via_key(&"alohomora")
	await _cast_ready(Vector2(320, 240), 0.55)
	_check("common_room_alo_generic_feedback", _last_float() == TextTable.t("spell.miss_no_lock"), _last_float())

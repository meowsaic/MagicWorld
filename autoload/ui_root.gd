extends Node
## UIRoot —— 全部 UI 与转场遮罩、模态输入仲裁、自定义准星、F3 调试。
## 不保存游戏规则状态；不直接切房间（发 restart_requested / quit_requested）。

signal restart_requested
signal quit_requested
signal dialogue_started
signal dialogue_finished(completed: bool)
signal result_opened

# 公共 UI 状态（供绘制层读取）
var note_open: bool = false
var note_kind: String = "note"
var note_pause_return: bool = false
var dialogue_open: bool = false
var dialogue_lines: Array = []
var dialogue_index: int = 0
var dialogue_char_progress: float = 0.0
var dialogue_speaker: String = ""
var dialogue_on_done: Callable = Callable()
var pause_open: bool = false
var pause_confirm_restart: bool = false
var result_open: bool = false
var result_stats: Dictionary = {}
var result_focus: int = 0
var ring_open: bool = false
var ring_center: Vector2 = Vector2(320, 180)
var ring_hover_id: StringName = &""
var pointer_state: int = 0
var first_hint_timer: float = 0.0
var toast_def: SpellDef = null
var toast_first: bool = false
var toast_timer: float = 0.0
var toast_duration: float = 0.0
var toast_anchor_world: Vector2 = Vector2.ZERO
var debug_visible: bool = false

var _ring_holding: bool = false
var _ring_hold_time: float = 0.0
var _ring_hold_source: String = ""

var prompt_layer: WorldPromptLayer
var hud_layer: HudLayer
var overlay_layer: OverlayLayer
var debug_layer: DebugLayer
var fade_rect: ColorRect
var _world_canvas_layer: CanvasLayer
var _hud_canvas_layer: CanvasLayer
var _overlay_canvas_layer: CanvasLayer
var _fade_canvas_layer: CanvasLayer
var _dev_canvas_layer: CanvasLayer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.preload_ui_textures()
	_build_layers()
	InteractionSystem.prompt_changed.connect(_on_prompt_changed)
	SpellSystem.spell_selected.connect(_on_spell_selected)
	SpellSystem.pointer_state_changed.connect(_on_pointer_state_changed)
	GameState.ui_mode_changed.connect(_on_ui_mode_changed)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _build_layers() -> void:
	_world_canvas_layer = CanvasLayer.new()
	_world_canvas_layer.name = "WorldPromptLayer"
	_world_canvas_layer.layer = 5
	add_child(_world_canvas_layer)
	prompt_layer = WorldPromptLayer.new()
	prompt_layer.name = "PromptCanvas"
	prompt_layer.size = Vector2(640, 360)
	_world_canvas_layer.add_child(prompt_layer)

	_hud_canvas_layer = CanvasLayer.new()
	_hud_canvas_layer.name = "HudLayer"
	_hud_canvas_layer.layer = 10
	add_child(_hud_canvas_layer)
	hud_layer = HudLayer.new()
	hud_layer.name = "HudCanvas"
	hud_layer.size = Vector2(640, 360)
	_hud_canvas_layer.add_child(hud_layer)

	_overlay_canvas_layer = CanvasLayer.new()
	_overlay_canvas_layer.name = "OverlayLayer"
	_overlay_canvas_layer.layer = 20
	add_child(_overlay_canvas_layer)
	overlay_layer = OverlayLayer.new()
	overlay_layer.name = "OverlayCanvas"
	overlay_layer.size = Vector2(640, 360)
	_overlay_canvas_layer.add_child(overlay_layer)

	_fade_canvas_layer = CanvasLayer.new()
	_fade_canvas_layer.name = "FadeLayer"
	_fade_canvas_layer.layer = 30
	add_child(_fade_canvas_layer)
	fade_rect = ColorRect.new()
	fade_rect.name = "FadeRect"
	fade_rect.position = Vector2.ZERO
	fade_rect.size = Vector2(640, 360)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.0901961, 0.12549, 0.219608, 0.0)
	_fade_canvas_layer.add_child(fade_rect)

	_dev_canvas_layer = CanvasLayer.new()
	_dev_canvas_layer.name = "DevLayer"
	_dev_canvas_layer.layer = 40
	add_child(_dev_canvas_layer)
	debug_layer = DebugLayer.new()
	debug_layer.name = "DebugCanvas"
	debug_layer.size = Vector2(640, 360)
	_dev_canvas_layer.add_child(debug_layer)


# ---------------------------------------------------------------------------
# 帧更新
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _ring_holding and not ring_open:
		_ring_hold_time += delta
		if _ring_hold_time >= 0.12:
			if GameState.ui_mode == GameState.UIMode.WORLD and GameState.has_flag(&"has_wand") and not SceneRouter.is_transitioning():
				_open_ring()
			else:
				_ring_holding = false
	if ring_open:
		_update_ring_hover()
	if first_hint_timer > 0.0:
		first_hint_timer = maxf(0.0, first_hint_timer - delta)
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
	if dialogue_open and not dialogue_lines.is_empty():
		var idx: int = clampi(dialogue_index, 0, dialogue_lines.size() - 1)
		var full_len: int = str(dialogue_lines[idx]).length()
		if dialogue_char_progress < float(full_len):
			dialogue_char_progress = minf(float(full_len), dialogue_char_progress + delta * 30.0)


# ---------------------------------------------------------------------------
# 世界提示 / 浮字 / 首次提示 / 咒语切换
# ---------------------------------------------------------------------------

func _on_prompt_changed(_node: Node, prompt_text: String, anchor_world: Vector2) -> void:
	if prompt_text == "":
		prompt_layer.clear_prompt()
	else:
		prompt_layer.set_prompt(prompt_text, anchor_world)


func show_float_text(world_pos: Vector2, text: String, duration: float = 1.8) -> void:
	prompt_layer.show_float(world_pos, text, duration)


func toggle_inspect_float(world_pos: Vector2, text: String, duration: float = 2.8) -> void:
	prompt_layer.toggle_float(world_pos, text, duration)


func show_first_cast_hint() -> void:
	first_hint_timer = 3.0
	print("[SLICE] event=first_cast_hint")


func _on_spell_selected(def: SpellDef, first_time: bool) -> void:
	toast_def = def
	toast_first = first_time
	toast_duration = 2.5 if first_time else 0.8
	toast_timer = toast_duration
	var player = SceneRouter.get_player()
	if player != null and is_instance_valid(player):
		toast_anchor_world = player.get_wand_tip() + Vector2(0, -8)
	else:
		toast_anchor_world = Vector2.ZERO


func _on_pointer_state_changed(state: int) -> void:
	pointer_state = state


func world_to_screen(pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return pos
	return vp.get_canvas_transform() * pos


# ---------------------------------------------------------------------------
# 读信 / 墙字浮层
# ---------------------------------------------------------------------------

func open_note(kind: String) -> void:
	if GameState.ui_mode != GameState.UIMode.WORLD:
		return
	note_open = true
	note_kind = kind
	note_pause_return = false
	GameState.set_ui_mode(GameState.UIMode.NOTE)
	print("[SLICE] event=note_open kind=%s" % kind)


func _open_note_from_pause(kind: String) -> void:
	pause_open = false
	pause_confirm_restart = false
	note_pause_return = true
	note_open = true
	note_kind = kind
	GameState.set_ui_mode(GameState.UIMode.NOTE)


func close_note() -> void:
	if not note_open:
		return
	note_open = false
	if note_kind == "note":
		GameState.set_flag(&"read_note", true)
	elif note_kind == "wall_clue":
		GameState.set_flag(&"read_wall_clue", true)
	print("[SLICE] event=note_closed kind=%s" % note_kind)
	if note_pause_return:
		note_pause_return = false
		pause_open = true
		GameState.set_ui_mode(GameState.UIMode.PAUSE)
	else:
		GameState.set_ui_mode(GameState.UIMode.WORLD)


# ---------------------------------------------------------------------------
# 对话
# ---------------------------------------------------------------------------

func open_dialogue(dialogue_key: String, on_done: Callable) -> void:
	if GameState.ui_mode != GameState.UIMode.WORLD:
		return
	dialogue_lines = []
	dialogue_speaker = ""
	if dialogue_key == "nora":
		dialogue_speaker = TextTable.t("dialogue.nora.name")
		dialogue_lines.append(TextTable.t("dialogue.nora.line1"))
		dialogue_lines.append(TextTable.t("dialogue.nora.line2"))
		dialogue_lines.append(TextTable.t("dialogue.nora.line3"))
		if not GameState.has_flag(&"read_note"):
			dialogue_lines.append(TextTable.t("dialogue.nora.line4"))
	else:
		dialogue_speaker = dialogue_key
		dialogue_lines.append(TextTable.t(dialogue_key))
	dialogue_index = 0
	dialogue_char_progress = 0.0
	dialogue_on_done = on_done
	dialogue_open = true
	GameState.set_ui_mode(GameState.UIMode.DIALOGUE)
	dialogue_started.emit()
	print("[SLICE] event=dialogue_start lines=%d" % dialogue_lines.size())


func _dialogue_advance() -> void:
	if not dialogue_open or dialogue_lines.is_empty():
		return
	var idx: int = clampi(dialogue_index, 0, dialogue_lines.size() - 1)
	var full_len: int = str(dialogue_lines[idx]).length()
	if dialogue_char_progress < float(full_len):
		dialogue_char_progress = float(full_len)
		return
	if dialogue_index + 1 >= dialogue_lines.size():
		_finish_dialogue(true)
	else:
		dialogue_index += 1
		dialogue_char_progress = 0.0


func _finish_dialogue(completed: bool) -> void:
	if not dialogue_open:
		return
	dialogue_open = false
	var cb := dialogue_on_done
	dialogue_on_done = Callable()
	dialogue_lines = []
	dialogue_index = 0
	dialogue_char_progress = 0.0
	GameState.set_ui_mode(GameState.UIMode.WORLD)
	print("[SLICE] event=dialogue_end completed=%s" % str(completed))
	if completed and cb.is_valid():
		cb.call()
	dialogue_finished.emit(completed)


func dialogue_debug_state() -> Dictionary:
	return {
		"dialogue_open": dialogue_open,
		"dialogue_index": dialogue_index,
		"dialogue_line_count": dialogue_lines.size(),
		"dialogue_char_progress": dialogue_char_progress,
		"dialogue_speaker": dialogue_speaker,
	}


# ---------------------------------------------------------------------------
# 暂停页
# ---------------------------------------------------------------------------

func open_pause() -> void:
	if GameState.ui_mode != GameState.UIMode.WORLD or result_open:
		return
	pause_open = true
	pause_confirm_restart = false
	GameState.set_ui_mode(GameState.UIMode.PAUSE)
	get_tree().paused = true
	print("[SLICE] event=pause_open")


func close_pause() -> void:
	if not pause_open:
		return
	pause_open = false
	pause_confirm_restart = false
	get_tree().paused = false
	GameState.set_ui_mode(GameState.UIMode.WORLD)
	print("[SLICE] event=pause_close")


func _pause_restart_pressed() -> void:
	if not pause_confirm_restart:
		pause_confirm_restart = true
		print("[SLICE] event=pause_restart_confirm_prompt")
	else:
		print("[SLICE] event=restart_requested source=pause")
		restart_requested.emit()


func get_pause_button_rect(which: String) -> Rect2:
	if which == "continue":
		return Rect2(184, 252, 128, 22)
	return Rect2(328, 252, 128, 22)


func get_pause_clue_rect(which: String) -> Rect2:
	if which == "note":
		return Rect2(172, 148, 140, 16)
	return Rect2(318, 148, 140, 16)


# ---------------------------------------------------------------------------
# 结算卡
# ---------------------------------------------------------------------------

func open_result(stats: Dictionary) -> void:
	GameState.stop_timer()
	stamp_timer = Time.get_ticks_msec()
	result_stats = stats.duplicate(true)
	result_stats["elapsed_s"] = GameState.elapsed_s
	result_open = true
	result_focus = 0
	GameState.set_ui_mode(GameState.UIMode.RESULT)
	ring_open = false
	ring_hover_id = &""
	if prompt_layer != null:
		prompt_layer.clear_all()
	print("[SLICE] event=result shown elapsed=%.2f casts=%d wrong=%d clues=%d" % [GameState.elapsed_s, GameState.cast_count, GameState.wrong_cast, GameState.clues_count()])
	result_opened.emit()


var stamp_timer: int = 0


func get_result_button_rect(which: String) -> Rect2:
	if which == "restart":
		return Rect2(188, 220, 128, 24)
	return Rect2(348, 220, 104, 24)


func _activate_result_focus() -> void:
	if result_focus == 0:
		print("[SLICE] event=restart_requested source=result")
		restart_requested.emit()
	else:
		print("[SLICE] event=quit_requested source=result")
		quit_requested.emit()


# ---------------------------------------------------------------------------
# 环形咒语页
# ---------------------------------------------------------------------------

func is_ring_open() -> bool:
	return ring_open


func _open_ring() -> void:
	ring_open = true
	var mouse_pos := get_viewport().get_mouse_position()
	ring_center = Vector2(clampf(round(mouse_pos.x), 56.0, 584.0), clampf(round(mouse_pos.y), 56.0, 304.0))
	ring_hover_id = &""
	_ring_holding = false
	_ring_hold_time = 0.0
	_update_ring_hover()
	print("[SLICE] event=ring_open center=%s" % str(ring_center))


func _close_ring() -> void:
	ring_open = false
	ring_hover_id = &""
	_ring_holding = false
	_ring_hold_time = 0.0


func _cancel_ring() -> void:
	_close_ring()
	_ring_hold_source = ""


func get_ring_slot_centers() -> Dictionary:
	var out: Dictionary = {}
	var offsets := {0: Vector2(0, -36), 1: Vector2(-31, 18), 2: Vector2(31, 18)}
	for id in SpellSystem.get_ring_order():
		var def := SpellSystem.get_spell(id)
		if def == null:
			continue
		var off: Vector2 = offsets.get(def.ring_slot, Vector2.ZERO)
		out[id] = ring_center + off
	return out


func get_ring_slot_rects() -> Dictionary:
	var out: Dictionary = {}
	var centers := get_ring_slot_centers()
	for id in centers.keys():
		var c: Vector2 = centers[id]
		out[id] = Rect2(c.x - 12, c.y - 12, 24, 24)
	return out


func _update_ring_hover() -> void:
	var m := get_viewport().get_mouse_position()
	var rects := get_ring_slot_rects()
	var found: StringName = &""
	for id in rects.keys():
		var r: Rect2 = rects[id]
		if r.grow(2.0).has_point(m):
			found = id
			break
	ring_hover_id = found


func _finish_ring_selection() -> void:
	_update_ring_hover()
	var chosen := ring_hover_id
	_close_ring()
	_ring_hold_source = ""
	if chosen != &"":
		SpellSystem.select_spell(chosen)


# ---------------------------------------------------------------------------
# 输入仲裁
# ---------------------------------------------------------------------------

func _key_matches(event: InputEvent, code: int) -> bool:
	if not (event is InputEventKey):
		return false
	if not event.pressed or event.echo:
		return false
	return event.keycode == code or event.physical_keycode == code


func _key_release_matches(event: InputEvent, code: int) -> bool:
	if not (event is InputEventKey):
		return false
	if event.pressed:
		return false
	return event.keycode == code or event.physical_keycode == code


func _is_pause_key(event: InputEvent) -> bool:
	if _key_matches(event, KEY_ESCAPE):
		return true
	return event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("pause")


func _is_interact_key(event: InputEvent) -> bool:
	if _key_matches(event, KEY_E):
		return true
	return event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("interact")


func _is_confirm_key(event: InputEvent) -> bool:
	return _key_matches(event, KEY_E) or _key_matches(event, KEY_ENTER) or _key_matches(event, KEY_KP_ENTER)


func _is_lmb(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _is_rmb(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT


func _is_rmb_release(event: InputEvent) -> bool:
	return event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT


func _wheel_step(event: InputEvent) -> int:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return 1
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			return -1
	return 0


func _number_spell_id(event: InputEvent) -> StringName:
	if _key_matches(event, KEY_1):
		return &"lumos"
	if _key_matches(event, KEY_2):
		return &"leviosa"
	if _key_matches(event, KEY_3):
		return &"alohomora"
	return &""


func _consume(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		if GameState.ui_mode != GameState.UIMode.WORLD:
			_consume(event)
		return
	match GameState.ui_mode:
		GameState.UIMode.NOTE:
			_handle_note_input(event)
		GameState.UIMode.DIALOGUE:
			_handle_dialogue_input(event)
		GameState.UIMode.PAUSE:
			_handle_pause_input(event)
		GameState.UIMode.RESULT:
			_handle_result_input(event)
		GameState.UIMode.TRANSITION:
			_consume(event)
		_:
			_handle_world_input(event)


func _handle_note_input(event: InputEvent) -> void:
	if _is_interact_key(event) or _is_lmb(event) or _is_pause_key(event):
		_consume(event)
		close_note()
		return
	_consume(event)


func _handle_dialogue_input(event: InputEvent) -> void:
	if _is_pause_key(event):
		_consume(event)
		_finish_dialogue(false)
		return
	if _is_interact_key(event) or _is_lmb(event):
		_consume(event)
		_dialogue_advance()
		return
	_consume(event)


func _handle_pause_input(event: InputEvent) -> void:
	if _is_pause_key(event):
		_consume(event)
		close_pause()
		return
	if _is_lmb(event):
		_consume(event)
		var pos: Vector2 = event.position
		if get_pause_button_rect("continue").has_point(pos):
			close_pause()
		elif get_pause_button_rect("restart").has_point(pos):
			_pause_restart_pressed()
		elif get_pause_clue_rect("note").has_point(pos) and GameState.has_flag(&"read_note"):
			_open_note_from_pause("note")
		elif get_pause_clue_rect("wall").has_point(pos) and GameState.has_flag(&"read_wall_clue"):
			_open_note_from_pause("wall_clue")
		else:
			pause_confirm_restart = false
		return
	if _is_confirm_key(event):
		_consume(event)
		if pause_confirm_restart:
			_pause_restart_pressed()
		return
	_consume(event)


func _handle_result_input(event: InputEvent) -> void:
	if not result_open:
		_consume(event)
		return
	if _is_lmb(event):
		_consume(event)
		var pos: Vector2 = event.position
		if get_result_button_rect("restart").has_point(pos):
			result_focus = 0
			_activate_result_focus()
		elif get_result_button_rect("quit").has_point(pos):
			result_focus = 1
			_activate_result_focus()
		return
	if _key_matches(event, KEY_LEFT) or _key_matches(event, KEY_A):
		_consume(event)
		result_focus = 0
		return
	if _key_matches(event, KEY_RIGHT) or _key_matches(event, KEY_D):
		_consume(event)
		result_focus = 1
		return
	if _is_confirm_key(event):
		_consume(event)
		_activate_result_focus()
		return
	# RESULT 下 Esc 无效、不叠加暂停；其余按键一律吞掉
	_consume(event)


func _handle_world_input(event: InputEvent) -> void:
	if OS.is_debug_build() and _key_matches(event, KEY_F3):
		debug_visible = not debug_visible
		_consume(event)
		print("[SLICE] event=debug_toggle visible=%s" % str(debug_visible))
		return

	var has_wand: bool = GameState.has_flag(&"has_wand")

	# 按住右键 / Tab 展开环形咒语页
	if _is_rmb(event) or _key_matches(event, KEY_TAB):
		if has_wand and not SceneRouter.is_transitioning():
			_ring_holding = true
			_ring_hold_time = 0.0
			_ring_hold_source = "right" if _is_rmb(event) else "tab"
			_consume(event)
		return
	if (_is_rmb_release(event) and _ring_hold_source == "right") or (_key_release_matches(event, KEY_TAB) and _ring_hold_source == "tab"):
		if _ring_holding or ring_open:
			_ring_holding = false
			_ring_hold_time = 0.0
			if ring_open:
				_finish_ring_selection()
			else:
				_ring_hold_source = ""
			_consume(event)
		return

	if ring_open:
		if _is_pause_key(event):
			_consume(event)
			_cancel_ring()
			return
		var num_id := _number_spell_id(event)
		if num_id != &"":
			_consume(event)
			SpellSystem.select_spell(num_id)
			_close_ring()
			_ring_hold_source = ""
			return
		var step := _wheel_step(event)
		if step != 0:
			_consume(event)
			SpellSystem.cycle_spell(step)
			_update_ring_hover()
			return
		_consume(event)
		return

	# 世界模式
	var num_id2 := _number_spell_id(event)
	if num_id2 != &"":
		if has_wand:
			SpellSystem.select_spell(num_id2)
		return
	var step2 := _wheel_step(event)
	if step2 != 0:
		if has_wand:
			SpellSystem.cycle_spell(step2)
		return
	if _is_pause_key(event):
		_consume(event)
		open_pause()
		return


func _on_ui_mode_changed(mode: int) -> void:
	if mode != GameState.UIMode.WORLD:
		if ring_open or _ring_holding:
			_close_ring()
			_ring_hold_source = ""
	if mode != GameState.UIMode.PAUSE and mode != GameState.UIMode.NOTE:
		# 非暂停类模式确保树不残留暂停
		if mode != GameState.UIMode.PAUSE and get_tree().paused and not pause_open:
			get_tree().paused = false


# ---------------------------------------------------------------------------
# 转场遮罩
# ---------------------------------------------------------------------------

func set_fade_alpha(a: float) -> void:
	if fade_rect != null:
		fade_rect.color = Color(0.0901961, 0.12549, 0.219608, clampf(a, 0.0, 1.0))


func get_fade_alpha() -> float:
	return fade_rect.color.a if fade_rect != null else 0.0


func fade_out(dur: float) -> void:
	if fade_rect == null:
		return
	if dur <= 0.0:
		set_fade_alpha(1.0)
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, dur)
	await tw.finished


func fade_in(dur: float) -> void:
	if fade_rect == null:
		return
	if dur <= 0.0:
		set_fade_alpha(0.0)
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, dur)
	await tw.finished


# ---------------------------------------------------------------------------
# 重置与快照
# ---------------------------------------------------------------------------

func reset_ui() -> void:
	note_open = false
	note_kind = "note"
	note_pause_return = false
	dialogue_open = false
	dialogue_lines = []
	dialogue_index = 0
	dialogue_char_progress = 0.0
	dialogue_speaker = ""
	dialogue_on_done = Callable()
	pause_open = false
	pause_confirm_restart = false
	result_open = false
	result_stats = {}
	result_focus = 0
	ring_open = false
	ring_hover_id = &""
	_ring_holding = false
	_ring_hold_time = 0.0
	_ring_hold_source = ""
	pointer_state = SpellSystem.PointerState.NORMAL
	first_hint_timer = 0.0
	toast_def = null
	toast_first = false
	toast_timer = 0.0
	toast_duration = 0.0
	debug_visible = false
	get_tree().paused = false
	set_fade_alpha(0.0)
	if prompt_layer != null:
		prompt_layer.clear_all()
	if hud_layer != null:
		hud_layer.queue_redraw()
	if overlay_layer != null:
		overlay_layer.queue_redraw()
	if debug_layer != null:
		debug_layer.queue_redraw()


func get_ui_state() -> Dictionary:
	var st := {
		"ui_mode": GameState.ui_mode,
		"note_open": note_open,
		"note_kind": note_kind,
		"dialogue_open": dialogue_open,
		"dialogue_index": dialogue_index,
		"dialogue_line_count": dialogue_lines.size(),
		"pause_open": pause_open,
		"pause_confirm_restart": pause_confirm_restart,
		"result_open": result_open,
		"result_stats": result_stats.duplicate(true),
		"result_focus": result_focus,
		"ring_open": ring_open,
		"ring_center": ring_center,
		"ring_hover": String(ring_hover_id),
		"first_hint_timer": first_hint_timer,
		"toast_visible": toast_timer > 0.0,
		"toast_text": (toast_def.get_display_name() if toast_def != null else ""),
		"toast_first": toast_first,
		"pointer_state": pointer_state,
		"debug_visible": debug_visible,
		"last_float_text": prompt_layer.get_last_float_text() if prompt_layer != null else "",
		"prompt_text": prompt_layer.get_prompt_text() if prompt_layer != null else "",
		"floats": prompt_layer.get_floats() if prompt_layer != null else [],
		"paused": get_tree().paused,
		"fade_alpha": get_fade_alpha(),
	}
	var ds := dialogue_debug_state()
	st.merge(ds, true)
	return st

extends Node
## GameState —— 纯数据会话状态：标记、UI 模式、统计、每目标错误计数。
## 不持有任何节点或场景引用，不判定咒语对错，不播放表现。

signal flag_changed(id: StringName, value: Variant)
signal ui_mode_changed(mode: int)
signal reset

enum UIMode { WORLD, NOTE, DIALOGUE, PAUSE, RESULT, TRANSITION }

const INITIAL_FLAGS := {
	&"has_wand": false,
	&"read_note": false,
	&"cp1_chandelier": false,
	&"cp2_veil": false,
	&"cp3_gate": false,
	&"talked_nora": false,
	&"ending": false,
	&"tapestry_open": false,
	&"read_wall_clue": false,
}

var flags: Dictionary = {}
var ui_mode: int = UIMode.WORLD
var current_room_id: StringName = &"common_room"

var cast_count: int = 0
var wrong_cast: int = 0
var seen_spell_tips: Dictionary = {}
var target_runtime: Dictionary = {}

var _start_msec: int = 0
var _timer_stopped: bool = false
var _frozen_elapsed: float = 0.0
var elapsed_s: float = 0.0
var play_time_s: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_all()


func reset_all() -> void:
	flags = INITIAL_FLAGS.duplicate(true)
	ui_mode = UIMode.WORLD
	current_room_id = &"common_room"
	cast_count = 0
	wrong_cast = 0
	seen_spell_tips = {}
	target_runtime = {}
	_start_msec = Time.get_ticks_msec()
	_timer_stopped = false
	_frozen_elapsed = 0.0
	elapsed_s = 0.0
	play_time_s = 0.0
	reset.emit()


func restart_clock() -> void:
	_start_msec = Time.get_ticks_msec()
	_timer_stopped = false
	_frozen_elapsed = 0.0
	elapsed_s = 0.0
	play_time_s = 0.0


func stop_timer() -> void:
	if _timer_stopped:
		return
	elapsed_s = float(Time.get_ticks_msec() - _start_msec) / 1000.0
	_frozen_elapsed = elapsed_s
	_timer_stopped = true


func _process(delta: float) -> void:
	if _timer_stopped:
		elapsed_s = _frozen_elapsed
	else:
		elapsed_s = float(Time.get_ticks_msec() - _start_msec) / 1000.0
	if ui_mode == UIMode.WORLD and not get_tree().paused:
		play_time_s += delta


# ---------------------------------------------------------------------------
# 标记
# ---------------------------------------------------------------------------

func get_flag(id: StringName) -> Variant:
	if flags.has(id):
		return flags[id]
	return false


func has_flag(id: StringName) -> bool:
	return bool(get_flag(id))


func set_flag(id: StringName, value: Variant) -> void:
	if flags.has(id) and flags[id] == value:
		return
	flags[id] = value
	print("[SLICE] event=flag id=%s value=%s" % [String(id), str(value)])
	flag_changed.emit(id, value)


# ---------------------------------------------------------------------------
# UI 模式
# ---------------------------------------------------------------------------

func set_ui_mode(mode: int) -> void:
	if ui_mode == mode:
		return
	ui_mode = mode
	ui_mode_changed.emit(mode)


func can_control_world() -> bool:
	return ui_mode == UIMode.WORLD


func can_cast() -> bool:
	return ui_mode == UIMode.WORLD and has_flag(&"has_wand")


# ---------------------------------------------------------------------------
# 统计 / 提示 / 纠偏
# ---------------------------------------------------------------------------

func record_cast() -> void:
	cast_count += 1


func record_wrong() -> void:
	wrong_cast += 1


func clues_count() -> int:
	var n := 0
	if has_flag(&"read_note"):
		n += 1
	if has_flag(&"read_wall_clue"):
		n += 1
	return n


func mark_spell_tip_seen(spell_id: StringName) -> bool:
	## 返回 true 表示本局首次切换到该咒语。
	if seen_spell_tips.has(spell_id):
		return false
	seen_spell_tips[spell_id] = true
	return true


func _target_state(target_id: StringName) -> Dictionary:
	if not target_runtime.has(target_id):
		target_runtime[target_id] = {"streak": 0, "nudge_count": 0}
	return target_runtime[target_id]


func get_target_streak(target_id: StringName) -> int:
	return int(_target_state(target_id).get("streak", 0))


func get_target_nudge_count(target_id: StringName) -> int:
	return int(_target_state(target_id).get("nudge_count", 0))


func register_target_error(target_id: StringName, nudge_after: int, max_nudge: int) -> Dictionary:
	var st := _target_state(target_id)
	st["streak"] = int(st.get("streak", 0)) + 1
	var triggered := false
	if int(st["streak"]) >= nudge_after and int(st.get("nudge_count", 0)) < max_nudge:
		st["nudge_count"] = int(st.get("nudge_count", 0)) + 1
		st["streak"] = 0
		triggered = true
	return {"streak": int(st["streak"]), "nudge_count": int(st["nudge_count"]), "triggered": triggered}


func clear_target_streak(target_id: StringName) -> void:
	var st := _target_state(target_id)
	st["streak"] = 0


func get_objective_key() -> String:
	if not has_flag(&"has_wand"):
		return "objective.no_wand"
	if not has_flag(&"cp1_chandelier"):
		return "objective.find_passage"
	if not has_flag(&"tapestry_open"):
		return "objective.open_tapestry"
	if not has_flag(&"cp2_veil"):
		if current_room_id == &"hidden_passage":
			return "objective.dark_passage"
		return "objective.enter_passage"
	if not has_flag(&"cp3_gate"):
		return "objective.read_and_open"
	if not has_flag(&"talked_nora"):
		return "objective.find_nora"
	return "objective.light_long_lamp"


func get_objective_text() -> String:
	return TextTable.t(get_objective_key())


func snapshot() -> Dictionary:
	return {
		"room": String(current_room_id),
		"ui_mode": ui_mode,
		"flags": flags.duplicate(true),
		"has_wand": has_flag(&"has_wand"),
		"read_note": has_flag(&"read_note"),
		"cp1_chandelier": has_flag(&"cp1_chandelier"),
		"cp2_veil": has_flag(&"cp2_veil"),
		"cp3_gate": has_flag(&"cp3_gate"),
		"talked_nora": has_flag(&"talked_nora"),
		"ending": has_flag(&"ending"),
		"tapestry_open": has_flag(&"tapestry_open"),
		"read_wall_clue": has_flag(&"read_wall_clue"),
		"cast_count": cast_count,
		"wrong_cast": wrong_cast,
		"clues": clues_count(),
		"elapsed_s": elapsed_s,
		"play_time_s": play_time_s,
		"seen_spell_tips": seen_spell_tips.duplicate(true),
		"target_runtime": target_runtime.duplicate(true),
		"objective": get_objective_text(),
	}

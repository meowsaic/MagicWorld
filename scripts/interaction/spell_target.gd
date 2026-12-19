class_name SpellTarget
extends Interactable
## 咒语卡点 / 目标：接受咒语、成功/失败反馈、状态由 GameState 标记驱动（单一真相）。

var target_def: SpellTargetDef
var rig: Node = null
var cue: CueView = null
var _solving: bool = false


func _ready() -> void:
	prompt_verb_key = target_def.prompt_verb_key if target_def else "prompt.inspect"
	radius_px = target_def.inspect_radius_px if target_def else 48.0
	super._ready()
	SpellSystem.register_target(self)
	if target_def != null:
		use_anchor_world = true
		anchor_world = target_def.prompt_anchor
		_build_cue()
		if not GameState.flag_changed.is_connected(_on_flag_changed):
			GameState.flag_changed.connect(_on_flag_changed)


func _exit_tree() -> void:
	SpellSystem.unregister_target(self)
	super._exit_tree()


func _build_cue() -> void:
	if target_def == null:
		return
	cue = CueView.new()
	cue.name = "CueView"
	cue.mode = "target"
	cue.cue_color = target_def.cue_color
	cue.icon_tex = target_def.cue_icon
	cue.period_s = 2.0
	cue.position = target_def.cue_pos
	add_child(cue)
	cue.visible = _cue_should_show()


func _cue_should_show() -> bool:
	if target_def == null or is_solved():
		return false
	if target_def.requires_flag != &"" and not GameState.has_flag(target_def.requires_flag):
		return false
	return true


func _on_flag_changed(id: StringName, _value: Variant) -> void:
	if target_def == null or cue == null:
		return
	if id == target_def.solved_flag or (target_def.requires_flag != &"" and id == target_def.requires_flag):
		cue.visible = _cue_should_show()


func is_solved() -> bool:
	return target_def != null and GameState.has_flag(target_def.solved_flag)


func can_interact() -> bool:
	return true


func is_prompt_visible() -> bool:
	return not is_solved()


func get_prompt() -> String:
	return TextTable.t("prompt.inspect")


func get_inspect_text() -> String:
	if target_def == null:
		return ""
	if is_solved():
		return TextTable.t(target_def.solved_inspect_text_key)
	if target_def.requires_flag != &"" and not GameState.has_flag(target_def.requires_flag):
		if target_def.blocked_inspect_text_key != "":
			return TextTable.t(target_def.blocked_inspect_text_key)
	if target_def.inspect_text_key != "":
		return TextTable.t(target_def.inspect_text_key)
	return ""


func get_prompt_anchor() -> Vector2:
	if target_def != null:
		return target_def.prompt_anchor
	return global_position + Vector2(0, -56)


func get_priority() -> float:
	if target_def != null:
		return target_def.interact_priority
	return 0.0


func get_hit_rect() -> Rect2:
	return target_def.hit_rect if target_def else Rect2()


func is_active_hit_target() -> bool:
	if target_def == null or _solving:
		return false
	return true


func is_pointer_target() -> bool:
	if target_def == null or _solving:
		return false
	if is_solved():
		return false
	if target_def.requires_flag != &"" and not GameState.has_flag(target_def.requires_flag):
		return false
	return true


func _first_sentence(text: String) -> String:
	for sep in ["。", "？", "！"]:
		var idx := text.find(sep)
		if idx >= 0:
			return text.substr(0, idx + 1)
	return text


func handle_spell(spell: SpellDef, hit_point: Vector2) -> Dictionary:
	if target_def == null or spell == null:
		return {"result": "ignored"}
	if _solving:
		return {"result": "solving"}
	if is_solved():
		if target_def.inert_when_solved:
			return {"result": "inert"}
		var poke_key := target_def.get_solved_line_key(spell.id)
		if poke_key == "":
			poke_key = target_def.get_fail_text_key(spell.id)
		if poke_key != "":
			UIRoot.show_float_text(target_def.float_anchor, TextTable.t(poke_key), 1.8)
		if rig != null and rig.has_method("on_target_poked"):
			rig.on_target_poked(self, spell, hit_point)
		else:
			SliceFx.spawn_fizzle(SceneRouter.get_fx_root(), spell, hit_point)
		return {"result": "solved_poke", "line_key": poke_key}
	if target_def.requires_flag != &"" and not GameState.has_flag(target_def.requires_flag):
		print("[SLICE] event=target_ignored target=%s spell=%s" % [String(target_def.id), String(spell.id)])
		return {"result": "ignored"}
	if target_def.accepts_spell(spell):
		_solving = true
		GameState.clear_target_streak(target_def.id)
		GameState.set_flag(target_def.solved_flag, true)
		if target_def.locks_input_on_solve:
			GameState.set_ui_mode(GameState.UIMode.RESULT)
		if cue != null:
			cue.visible = false
		print("[SLICE] event=target_solved target=%s spell=%s" % [String(target_def.id), String(spell.id)])
		if rig != null and rig.has_method("on_solve_started"):
			rig.on_solve_started(self, spell)
		else:
			finish_solving()
		return {"result": "success"}
	# 错误咒语：不改标记、计错、连续 3 次触发纠偏
	GameState.record_wrong()
	var err_state: Dictionary = GameState.register_target_error(target_def.id, target_def.retry_nudge_after, target_def.max_nudge)
	var line_key := target_def.get_fail_text_key(spell.id)
	if line_key == "":
		line_key = target_def.default_fail_text_key
	if line_key != "":
		UIRoot.show_float_text(target_def.float_anchor, TextTable.t(line_key), 1.8)
	print("[SLICE] event=target_rejected target=%s spell=%s streak=%d nudge=%d wrong_total=%d" % [
		String(target_def.id), String(spell.id), int(err_state.streak), int(err_state.nudge_count), GameState.wrong_cast
	])
	if rig != null and rig.has_method("on_target_failed"):
		rig.on_target_failed(self, spell, hit_point, line_key)
	else:
		SliceFx.spawn_fizzle(SceneRouter.get_fx_root(), spell, hit_point)
	if bool(err_state.get("triggered", false)):
		if cue != null:
			cue.apply_nudge()
		if rig != null and rig.has_method("on_target_nudged"):
			rig.on_target_nudged(self)
		var raw := TextTable.t(target_def.inspect_text_key)
		UIRoot.show_float_text(target_def.float_anchor, _first_sentence(raw), 2.5)
	return {"result": "wrong", "line_key": line_key, "nudge": bool(err_state.get("triggered", false))}


func finish_solving() -> void:
	_solving = false

class_name SpellTargetDef
extends Resource
## 咒语卡点 / 目标的数据定义（吊灯、夜纱、旧门、长明灯）。

@export var id: StringName = &""
@export var room_id: StringName = &""
@export var hit_rect: Rect2 = Rect2()
@export var accepted_spell_id: StringName = &""
@export var required_tags: Array[StringName] = []
@export var requires_flag: StringName = &""
@export var solved_flag: StringName = &""
@export var locks_input_on_solve: bool = false
@export var inert_when_solved: bool = false
@export var cue_color: Color = Color.WHITE
@export var cue_icon: Texture2D
@export var cue_pos: Vector2 = Vector2.ZERO
@export var float_anchor: Vector2 = Vector2.ZERO
@export var prompt_anchor: Vector2 = Vector2.ZERO
@export var interact_x: float = 0.0
@export var inspect_radius_px: float = 48.0
@export var interact_priority: float = 0.0
@export var prompt_verb_key: String = "prompt.inspect"
@export var inspect_text_key: String = ""
@export var solved_inspect_text_key: String = ""
@export var blocked_inspect_text_key: String = ""
@export var fail_text_keys: Dictionary = {}
@export var default_fail_text_key: String = ""
@export var out_of_range_text_key: String = "spell.out_of_range"
@export var solved_lines: Dictionary = {}
@export var retry_nudge_after: int = 3
@export var max_nudge: int = 2
@export var push_back_px: float = 0.0
@export var display_name_key: String = ""


func accepts_spell(spell: SpellDef) -> bool:
	if spell == null:
		return false
	if spell.id != accepted_spell_id:
		return false
	return spell.covers_tags(required_tags)


func get_fail_text_key(spell_id: StringName) -> String:
	var sid := String(spell_id)
	if fail_text_keys.has(sid):
		return str(fail_text_keys[sid])
	return default_fail_text_key


func get_solved_line_key(spell_id: StringName) -> String:
	var sid := String(spell_id)
	if solved_lines.has(sid):
		return str(solved_lines[sid])
	return ""

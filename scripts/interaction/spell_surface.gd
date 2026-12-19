class_name SpellSurface
extends Node2D
## 非卡点场景响应面：只按 spell_id → 文本键返回专属反馈，不改标记、不计错。

@export var surface_id: StringName = &""
@export var hit_rect: Rect2 = Rect2()
@export var lines: Dictionary = {}
@export var disable_flag: StringName = &""
@export var active_flag: StringName = &""
@export var float_anchor: Vector2 = Vector2.ZERO
@export var use_float_anchor: bool = false
@export var rig: Node = null


func _ready() -> void:
	SpellSystem.register_surface(self)


func _exit_tree() -> void:
	SpellSystem.unregister_surface(self)


func is_active() -> bool:
	if disable_flag != &"" and GameState.has_flag(disable_flag):
		return false
	if active_flag != &"" and not GameState.has_flag(active_flag):
		return false
	return true


func handles_spell(spell: SpellDef) -> bool:
	if spell == null or not is_active():
		return false
	return lines.has(String(spell.id))


func get_float_anchor() -> Vector2:
	if use_float_anchor:
		return float_anchor
	return Vector2(hit_rect.position.x + hit_rect.size.x * 0.5, hit_rect.position.y - 8.0)


func handle_spell(spell: SpellDef, hit_point: Vector2) -> bool:
	if not handles_spell(spell):
		return false
	var key := str(lines[String(spell.id)])
	if key != "":
		UIRoot.show_float_text(get_float_anchor(), TextTable.t(key), 1.8)
	if rig != null and rig.has_method("on_surface_action"):
		rig.on_surface_action(self, spell, hit_point)
	else:
		SliceFx.spawn_fizzle(SceneRouter.get_fx_root(), spell, hit_point)
	return true

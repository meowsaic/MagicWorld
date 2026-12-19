class_name Interactable
extends Node2D
## 统一可交互物基类：查看 / 读信 / 拾取 / 掀挂毯 / 对话 / 转场。
## 进入场景树时注册到 InteractionSystem，离开时注销。

signal interacted(actor: Node)

enum Action { INSPECT, READ_NOTE, PICKUP_WAND, UNLOCK_TAPESTRY, TALK, TRANSITION }

@export var interact_id: StringName = &""
@export var action: Action = Action.INSPECT
@export var prompt_verb_key: String = "prompt.inspect"
@export var inspect_text_key: String = ""
@export var solved_inspect_text_key: String = ""
@export var blocked_text_key: String = ""
@export var radius_px: float = 48.0
@export var required_flag: StringName = &""
@export var hide_prompt_when_flag: StringName = &""
@export var prompt_show_flag: StringName = &""
@export var disable_when_flag: StringName = &""
@export var enable_flag: StringName = &""
@export var target_room_id: StringName = &""
@export var target_spawn_id: StringName = &""
@export var note_kind: String = "note"
@export var use_anchor_world: bool = false
@export var anchor_world: Vector2 = Vector2.ZERO
@export var priority_bias: float = 0.0


func _ready() -> void:
	InteractionSystem.register(self)


func _exit_tree() -> void:
	InteractionSystem.unregister(self)


func can_interact() -> bool:
	if disable_when_flag != &"" and GameState.has_flag(disable_when_flag):
		return false
	if enable_flag != &"" and not GameState.has_flag(enable_flag):
		return false
	return true


func is_prompt_visible() -> bool:
	if prompt_verb_key == "":
		return false
	if prompt_show_flag != &"" and not GameState.has_flag(prompt_show_flag):
		return false
	if hide_prompt_when_flag != &"" and GameState.has_flag(hide_prompt_when_flag):
		return false
	return true


func get_prompt() -> String:
	return TextTable.t(prompt_verb_key)


func get_inspect_text() -> String:
	if hide_prompt_when_flag != &"" and GameState.has_flag(hide_prompt_when_flag) and solved_inspect_text_key != "":
		return TextTable.t(solved_inspect_text_key)
	if inspect_text_key == "":
		return ""
	return TextTable.t(inspect_text_key)


func get_radius_px() -> float:
	return radius_px


func get_prompt_anchor() -> Vector2:
	if use_anchor_world:
		return anchor_world
	return global_position + Vector2(0, -56)


func get_priority() -> float:
	return priority_bias


func get_distance_x(world_x: float) -> float:
	return absf(world_x - global_position.x)


func interact(actor: Node) -> void:
	match action:
		Action.INSPECT:
			var text := get_inspect_text()
			if text != "":
				UIRoot.toggle_inspect_float(get_prompt_anchor(), text, 2.8)
			interacted.emit(actor)
		Action.READ_NOTE:
			UIRoot.open_note(note_kind)
			interacted.emit(actor)
		Action.PICKUP_WAND:
			if GameState.has_flag(&"has_wand"):
				return
			GameState.set_flag(&"has_wand", true)
			UIRoot.show_first_cast_hint()
			interacted.emit(actor)
		Action.UNLOCK_TAPESTRY:
			if not GameState.has_flag(&"tapestry_open"):
				if required_flag != &"" and not GameState.has_flag(required_flag):
					if blocked_text_key != "":
						UIRoot.show_float_text(get_prompt_anchor(), TextTable.t(blocked_text_key), 1.8)
					return
				GameState.set_flag(&"tapestry_open", true)
				interacted.emit(actor)
			else:
				interacted.emit(actor)
				if target_room_id != &"":
					SceneRouter.go_to(target_room_id, target_spawn_id)
		Action.TALK:
			UIRoot.open_dialogue("nora", Callable(self, "_on_talk_finished"))
			interacted.emit(actor)
		Action.TRANSITION:
			if required_flag != &"" and not GameState.has_flag(required_flag):
				if blocked_text_key != "":
					UIRoot.show_float_text(get_prompt_anchor(), TextTable.t(blocked_text_key), 1.8)
				return
			interacted.emit(actor)
			SceneRouter.go_to(target_room_id, target_spawn_id)


func _on_talk_finished() -> void:
	GameState.set_flag(&"talked_nora", true)

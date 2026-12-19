class_name RoomDef
extends Resource
## 房间级配置：尺寸、相机、出生点、环境光与转场时长。

@export var id: StringName = &""
@export var scene_path: String = ""
@export var width_px: float = 640.0
@export var camera_mode: StringName = &"fixed"  # fixed / follow
@export var camera_y: float = 180.0
@export var walk_line_y: float = 294.0
@export var floor_y: float = 244.0
@export var walk_speed: float = 76.0
@export var spawns: Dictionary = {}
@export var ambient: StringName = &"normal"  # normal / dark
@export var fade_out_s: float = 0.20
@export var fade_in_s: float = 0.20
@export var display_name_key: String = ""


func is_follow() -> bool:
	return camera_mode == &"follow"


func get_spawn(spawn_id: StringName) -> Vector2:
	if spawns.has(spawn_id):
		return spawns[spawn_id]
	return Vector2(width_px * 0.5, walk_line_y)

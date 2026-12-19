class_name CastleGroundsPlayer
extends CharacterBody2D
## 城堡外场地 32×48 占位角色：仅 A/D 或 ←/→ 水平移动，用于验证尺度、视差与 Y-sort。
## 节点原点在脚底中心（y = 走线），与道具同处 World_YSort，按 y 值排序遮挡。

@export var move_speed: float = 88.0
@export var min_x: float = 20.0
@export var max_x: float = 1900.0
@export var walk_line_y: float = 300.0
@export var start_position: Vector2 = Vector2(150.0, 300.0)
@export var walk_frame_time: float = 0.12
@export var frame_count: int = 4

@onready var sprite: Sprite2D = $Sprite

var _facing: int = 1
var _walk_time: float = 0.0
var _moving: bool = false

const _WALK_CYCLE: Array[int] = [1, 2, 3, 2]


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	position = start_position


## 由根脚本按 asset_manifest.json 的 l04_character 段调用。
func apply_config(cfg: Dictionary) -> void:
	move_speed = float(cfg.get("speed", move_speed))
	min_x = float(cfg.get("min_x", min_x))
	max_x = float(cfg.get("max_x", max_x))
	walk_line_y = float(cfg.get("walk_line_y", walk_line_y))
	walk_frame_time = float(cfg.get("walk_frame_time", walk_frame_time))
	frame_count = int(cfg.get("frames", frame_count))
	var start_cfg: Array = cfg.get("start", [start_position.x, start_position.y])
	start_position = Vector2(float(start_cfg[0]), float(start_cfg[1]))
	position = Vector2(round(start_position.x), round(walk_line_y))
	velocity = Vector2.ZERO
	_facing = 1
	_walk_time = 0.0
	_moving = false
	if sprite != null:
		sprite.flip_h = false
		sprite.frame = 0


func _physics_process(delta: float) -> void:
	var axis := clampf(Input.get_axis("move_left", "move_right"), -1.0, 1.0)
	if absf(axis) > 0.01:
		velocity.x = axis * move_speed
		_moving = true
		_facing = 1 if axis > 0.0 else -1
		_walk_time += delta
	else:
		velocity.x = 0.0
		_moving = false
		_walk_time = 0.0
	velocity.y = 0.0
	move_and_slide()
	position.x = clampf(position.x, min_x, max_x)
	position.y = walk_line_y
	_update_sprite()


func _update_sprite() -> void:
	if sprite == null:
		return
	sprite.flip_h = _facing < 0
	if _moving and frame_count >= 4:
		var step := int(_walk_time / maxf(walk_frame_time, 0.01)) % _WALK_CYCLE.size()
		sprite.frame = _WALK_CYCLE[step]
	else:
		sprite.frame = 0


func is_moving() -> bool:
	return _moving


func get_facing() -> int:
	return _facing


func get_walk_frame() -> int:
	return sprite.frame if sprite != null else 0

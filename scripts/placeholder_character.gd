extends Node2D
## 32×48 占位角色：A/D 水平移动、朝向翻转、4 帧行走动画；节点原点在脚底中心，供 Y-sort 使用。

const SPEED := 80.0
const MIN_X := 20.0
const MAX_X := 620.0
const START_POS := Vector2(232.0, 294.0)  # 默认脚底线 y=294（manifest ARC-04 notes）
const WALK_FRAME_TIME := 0.12

@onready var sprite: Sprite2D = $Sprite

var _left := false
var _right := false
var _walk_time := 0.0
var _facing := 1


func _ready() -> void:
	reset()


func reset() -> void:
	position = START_POS
	_facing = 1
	_walk_time = 0.0
	_left = false
	_right = false
	sprite.flip_h = false
	sprite.frame = 0


func set_key(keycode: int, pressed: bool) -> void:
	if keycode == KEY_A:
		_left = pressed
	elif keycode == KEY_D:
		_right = pressed


func is_moving() -> bool:
	return _left != _right


func get_facing() -> int:
	return _facing


func _physics_process(delta: float) -> void:
	var dir := 0.0
	if _left:
		dir -= 1.0
	if _right:
		dir += 1.0
	if dir != 0.0:
		position.x = clampf(position.x + dir * SPEED * delta, MIN_X, MAX_X)
		_facing = int(dir)
		sprite.flip_h = _facing < 0
		_walk_time += delta
		sprite.frame = 1 if int(_walk_time / WALK_FRAME_TIME) % 2 == 0 else 3
	else:
		_walk_time = 0.0
		sprite.frame = 0

class_name Gate
extends StaticBody2D
## 纯通路控制：监听 GameState 标记禁用/启用碰撞；夜纱可配置轻推回 8px。

@export var gate_id: StringName = &""
@export var open_flag: StringName = &""
@export var rect: Rect2 = Rect2()
@export var push_back_px: float = 0.0
@export var rig: Node = null

var _shape_node: CollisionShape2D
var _rect_shape: RectangleShape2D
var _bump_cd: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	position = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.5)
	_rect_shape = RectangleShape2D.new()
	_rect_shape.size = rect.size
	_shape_node = CollisionShape2D.new()
	_shape_node.name = "GateShape"
	_shape_node.shape = _rect_shape
	_shape_node.position = Vector2.ZERO
	add_child(_shape_node)
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	_apply_open(GameState.has_flag(open_flag), true)


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


func _on_flag_changed(id: StringName, _value: Variant) -> void:
	if id == open_flag:
		_apply_open(GameState.has_flag(open_flag), false)


func _apply_open(is_open: bool, immediate: bool) -> void:
	if _shape_node == null:
		return
	if immediate:
		_shape_node.disabled = is_open
		collision_layer = 0 if is_open else 1
	else:
		_shape_node.set_deferred("disabled", is_open)
		collision_layer = 0 if is_open else 1


func is_open() -> bool:
	return GameState.has_flag(open_flag)


func is_collision_disabled() -> bool:
	return _shape_node != null and _shape_node.disabled


func _physics_process(delta: float) -> void:
	_bump_cd = maxf(0.0, _bump_cd - delta)
	if push_back_px <= 0.0 or is_open() or _bump_cd > 0.0:
		return
	if GameState.ui_mode != GameState.UIMode.WORLD:
		return
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return
	var left_edge := rect.position.x
	var px: float = player.global_position.x
	if player.get_move_dir() > 0 and px >= left_edge - 12.0 and px < left_edge + rect.size.x:
		var target_x := left_edge - 10.0 - push_back_px
		player.global_position.x = target_x
		player.velocity.x = 0.0
		_bump_cd = 0.35
		print("[SLICE] event=gate_push_back gate=%s" % String(gate_id))
		if rig != null and rig.has_method("on_gate_bump"):
			rig.on_gate_bump(self)

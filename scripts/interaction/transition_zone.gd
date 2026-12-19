class_name TransitionZone
extends Node2D
## 走入式转场触发器：只在玩家从一侧跨过阈值时触发，避免出生点落在阈值内立刻回弹。

@export var zone_id: StringName = &""
@export var target_room_id: StringName = &""
@export var target_spawn_id: StringName = &""
@export var trigger_x: float = 1000.0
@export var direction: int = 1  # 1: 向右越过 trigger_x；-1: 向左越过
@export var required_flag: StringName = &""

var _armed: bool = false
var _armed_delay: float = 0.0


func _ready() -> void:
	_armed_delay = 0.25
	var player = SceneRouter.get_player()
	if player != null and is_instance_valid(player):
		_update_arm(player.global_position.x)


func _update_arm(px: float) -> void:
	if direction > 0:
		_armed = px < trigger_x - 4.0
	else:
		_armed = px > trigger_x + 4.0


func _physics_process(delta: float) -> void:
	if GameState.ui_mode != GameState.UIMode.WORLD:
		return
	if SceneRouter.is_transitioning():
		return
	if required_flag != &"" and not GameState.has_flag(required_flag):
		return
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return
	if _armed_delay > 0.0:
		_armed_delay -= delta
		_update_arm(player.global_position.x)
		return
	var px: float = player.global_position.x
	if not _armed:
		_update_arm(px)
		return
	if direction > 0 and px >= trigger_x:
		print("[SLICE] event=zone_trigger zone=%s" % String(zone_id))
		SceneRouter.go_to(target_room_id, target_spawn_id)
		_armed = false
	elif direction < 0 and px <= trigger_x:
		print("[SLICE] event=zone_trigger zone=%s" % String(zone_id))
		SceneRouter.go_to(target_room_id, target_spawn_id)
		_armed = false

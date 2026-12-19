class_name CameraRig
extends Node2D
## 相机装置：独立于 Player 的常驻 Camera2D；按 RoomDef 设置 FIXED/FOLLOW 与 limits（0..width）。

var camera: Camera2D
var _room_def: RoomDef
var _player: Node2D
var _shake_time: float = 0.0
var _shake_dur: float = 0.0
var _shake_amp: float = 0.0
var _shake_t: float = 0.0


func _ready() -> void:
	camera = Camera2D.new()
	camera.name = "Camera2D"
	camera.enabled = true
	camera.position_smoothing_enabled = false
	camera.ignore_rotation = true
	camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	add_child(camera)


func bind_player(player: Node2D) -> void:
	_player = player


func apply(room_def: RoomDef, player: Node2D = null) -> void:
	_room_def = room_def
	if player != null:
		_player = player
	if camera == null:
		return
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(round(room_def.width_px))
	camera.limit_bottom = 360
	camera.limit_smoothed = false
	camera.position_smoothing_enabled = false
	camera.offset = Vector2.ZERO
	camera.position = _desired_center()
	camera.make_current()


func _desired_center() -> Vector2:
	if _room_def == null:
		return Vector2(320, 180)
	if _room_def.is_follow():
		var half_w := 320.0
		var max_center := maxf(half_w, _room_def.width_px - half_w)
		var px := _room_def.width_px * 0.5
		if _player != null and is_instance_valid(_player):
			px = _player.global_position.x
		var cx := clampf(round(px), half_w, max_center)
		return Vector2(cx, _room_def.camera_y)
	return Vector2(320, 180)


func snap_to_player() -> void:
	if camera != null:
		camera.position = _desired_center()
		camera.reset_smoothing()


func _process(delta: float) -> void:
	if camera == null or _room_def == null:
		return
	camera.position = _desired_center()
	if _shake_dur > 0.0:
		_shake_time -= delta
		_shake_t += delta
		if _shake_time <= 0.0:
			_shake_dur = 0.0
			camera.offset = Vector2.ZERO
		else:
			var dir := 1.0 if int(_shake_t * 60.0) % 2 == 0 else -1.0
			camera.offset = Vector2(dir * _shake_amp, 0.0)


func shake(amp: float = 2.0, dur: float = 0.2) -> void:
	_shake_amp = amp
	_shake_dur = dur
	_shake_time = dur
	_shake_t = 0.0


func get_center() -> Vector2:
	return camera.position if camera != null else Vector2(320, 180)


func snapshot() -> Dictionary:
	return {
		"camera_pos": camera.position if camera else Vector2.ZERO,
		"limit_left": camera.limit_left if camera else 0,
		"limit_right": camera.limit_right if camera else 0,
		"limit_top": camera.limit_top if camera else 0,
		"limit_bottom": camera.limit_bottom if camera else 0,
		"follow": _room_def.is_follow() if _room_def else false,
		"width": _room_def.width_px if _room_def else 0.0,
	}

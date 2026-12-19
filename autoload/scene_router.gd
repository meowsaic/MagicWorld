extends Node
## SceneRouter —— 房间加载/卸载、Player 归还与 reparent、出生点、相机、转场、重开/退出。

signal transition_started
signal room_entered(room_id: StringName, spawn_id: StringName)
signal transition_finished

const ROOM_IDS: Array[StringName] = [&"common_room", &"corridor", &"hidden_passage", &"old_lamp_room"]

var _slice_root: Node = null
var _world_root: Node = null
var _room_slot: Node = null
var _player: Node = null
var _camera_rig: Node = null
var _fx_root: Node = null

var _room_defs: Dictionary = {}
var current_room_id: StringName = &""
var current_spawn_id: StringName = &""
var current_room: Node = null
var current_room_def: RoomDef = null
var transitioning: bool = false
var booted: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in ROOM_IDS:
		var path := "res://resources/rooms/%s.tres" % String(id)
		var res = load(path)
		if res is RoomDef:
			_room_defs[res.id] = res
		else:
			push_error("SceneRouter 无法加载 RoomDef: %s" % path)
	if not UIRoot.restart_requested.is_connected(_on_restart_requested):
		UIRoot.restart_requested.connect(_on_restart_requested)
	if not UIRoot.quit_requested.is_connected(quit_slice):
		UIRoot.quit_requested.connect(quit_slice)


func bind(slice_root: Node) -> void:
	_slice_root = slice_root
	_world_root = slice_root.get_node("WorldRoot")
	_room_slot = slice_root.get_node("WorldRoot/RoomSlot")
	_player = slice_root.get_node("WorldRoot/Player")
	_camera_rig = slice_root.get_node("WorldRoot/CameraRig")
	_fx_root = slice_root.get_node("WorldRoot/WorldFx")
	if _camera_rig != null and _camera_rig.has_method("bind_player"):
		_camera_rig.bind_player(_player)


func get_room_def(id: StringName) -> RoomDef:
	return _room_defs.get(id)


func get_player() -> Node:
	if _player == null or not is_instance_valid(_player):
		if _world_root != null and is_instance_valid(_world_root):
			_player = _world_root.get_node_or_null("Player")
	return _player


func get_fx_root() -> Node:
	return _fx_root if (_fx_root != null and is_instance_valid(_fx_root)) else null


func get_current_room() -> Node:
	return current_room if (current_room != null and is_instance_valid(current_room)) else null


func get_current_room_def() -> RoomDef:
	return current_room_def


func get_camera_rig() -> Node:
	return _camera_rig


func is_transitioning() -> bool:
	return transitioning


func _detach_player() -> void:
	var p := get_player()
	if p == null:
		return
	var parent := p.get_parent()
	if parent != null and parent != _world_root:
		parent.remove_child(p)
		_world_root.add_child(p)


func boot(room_id: StringName = &"common_room", spawn_id: StringName = &"start") -> void:
	if transitioning:
		return
	transitioning = true
	booted = false
	GameState.set_ui_mode(GameState.UIMode.TRANSITION)
	UIRoot.set_fade_alpha(1.0)
	await _enter_room(room_id, spawn_id)
	await get_tree().process_frame
	await UIRoot.fade_in(current_room_def.fade_in_s if current_room_def else 0.2)
	GameState.set_ui_mode(GameState.UIMode.WORLD)
	transitioning = false
	booted = true
	print("[SLICE] event=boot_done room=%s spawn=%s" % [String(room_id), String(spawn_id)])
	room_entered.emit(room_id, spawn_id)
	transition_finished.emit()


func go_to(room_id: StringName, spawn_id: StringName) -> void:
	if transitioning:
		return
	if not _room_defs.has(room_id):
		push_error("SceneRouter.go_to 未知房间: %s" % String(room_id))
		return
	transitioning = true
	GameState.set_ui_mode(GameState.UIMode.TRANSITION)
	SpellSystem.clear_orbs()
	transition_started.emit()
	var t0 := Time.get_ticks_msec()
	print("[SLICE] event=transition_start from=%s to=%s spawn=%s" % [String(current_room_id), String(room_id), String(spawn_id)])
	var def: RoomDef = _room_defs[room_id]
	await UIRoot.fade_out(def.fade_out_s)
	await _enter_room(room_id, spawn_id)
	await get_tree().process_frame
	await UIRoot.fade_in(def.fade_in_s)
	GameState.set_ui_mode(GameState.UIMode.WORLD)
	transitioning = false
	transition_finished.emit()
	print("[SLICE] event=transition_done room=%s spawn=%s ms=%d" % [String(room_id), String(spawn_id), Time.get_ticks_msec() - t0])


func _enter_room(room_id: StringName, spawn_id: StringName) -> void:
	var def: RoomDef = _room_defs.get(room_id)
	if def == null:
		push_error("未知 RoomDef: %s" % String(room_id))
		return
	# 1) 先归还 Player，再释放旧房间（R-3）
	_detach_player()
	if current_room != null and is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null
		await get_tree().process_frame
	# 2) 实例化新房间
	var packed := load(def.scene_path) as PackedScene
	if packed == null:
		push_error("无法加载房间场景: %s" % def.scene_path)
		return
	var room = packed.instantiate()
	room.name = "Room_%s" % String(room_id)
	room.set("room_id", def.id)
	_room_slot.add_child(room)
	current_room = room
	current_room_id = room_id
	current_spawn_id = spawn_id
	current_room_def = def
	GameState.current_room_id = room_id
	# 3) 重新挂载 Player 到房间 Layer4_角色
	var p = get_player()
	if p != null:
		var parent = p.get_parent()
		if parent != null:
			parent.remove_child(p)
		var slot = room.get("character_layer")
		if slot == null:
			slot = room
		slot.add_child(p)
		p.apply_room_config(def)
		var spawn: Vector2 = def.get_spawn(spawn_id)
		var facing := -1 if spawn.x > def.width_px * 0.5 else 1
		p.reset_for_spawn(spawn, facing)
	# 4) 相机
	if _camera_rig != null and _camera_rig.has_method("apply"):
		_camera_rig.apply(def, p)
	if _camera_rig != null and _camera_rig.has_method("snap_to_player"):
		_camera_rig.snap_to_player()
	print("[SLICE] event=room_enter room=%s spawn=%s player_x=%.0f" % [String(room_id), String(spawn_id), p.global_position.x if p != null else -1.0])
	room_entered.emit(room_id, spawn_id)


func restart_slice() -> void:
	if transitioning:
		return
	transitioning = true
	var t0 := Time.get_ticks_msec()
	get_tree().paused = false
	GameState.set_ui_mode(GameState.UIMode.TRANSITION)
	SpellSystem.clear_orbs()
	_detach_player()
	if current_room != null and is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null
		await get_tree().process_frame
	# 集中清场：Autoload 不会随 reload 重载
	GameState.reset_all()
	SpellSystem.reset()
	InteractionSystem.reset()
	UIRoot.reset_ui()
	var pp = get_player()
	if pp != null and pp.has_method("refresh_after_reset"):
		pp.refresh_after_reset()
	GameState.set_ui_mode(GameState.UIMode.TRANSITION)
	UIRoot.set_fade_alpha(1.0)
	await _enter_room(&"common_room", &"start")
	await get_tree().process_frame
	await UIRoot.fade_in(current_room_def.fade_in_s if current_room_def else 0.2)
	GameState.set_ui_mode(GameState.UIMode.WORLD)
	transitioning = false
	booted = true
	print("[SLICE] event=restart_done ms=%d" % (Time.get_ticks_msec() - t0))
	room_entered.emit(&"common_room", &"start")
	transition_finished.emit()


func _on_restart_requested() -> void:
	restart_slice()


func quit_slice() -> void:
	print("[SLICE] event=quit")
	get_tree().paused = false
	get_tree().quit(0)


func debug_snapshot() -> Dictionary:
	var p = get_player()
	var cam_snap: Dictionary = {}
	if _camera_rig != null and _camera_rig.has_method("snapshot"):
		cam_snap = _camera_rig.snapshot()
	return {
		"room_id": String(current_room_id),
		"spawn_id": String(current_spawn_id),
		"transitioning": transitioning,
		"booted": booted,
		"player_x": p.global_position.x if p != null else -1.0,
		"player_y": p.global_position.y if p != null else -1.0,
		"camera": cam_snap,
	}

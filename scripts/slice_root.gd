extends Node2D
## SliceRoot —— 垂直切片主场景：组装常驻节点（WorldRoot / Player / CameraRig / WorldFx），
## 绑定 SceneRouter，并分派自动化自测与截图模式。不写玩法规则。

var world_root: Node2D
var room_slot: Node2D
var player: SlicePlayer
var camera_rig: CameraRig
var world_fx: Node2D


func _ready() -> void:
	_build_runtime_nodes()
	SceneRouter.bind(self)
	var args := OS.get_cmdline_user_args()
	if _has_arg(args, "--slice-shots"):
		var dir := _get_arg(args, "--slice-shots")
		await SceneRouter.boot(&"common_room", &"start")
		var shots = load("res://tests/slice_shots.gd").new()
		add_child(shots)
		await shots.run(dir)
	elif args.has("--slice-selftest"):
		await SceneRouter.boot(&"common_room", &"start")
		var tester = load("res://tests/slice_acceptance.gd").new()
		add_child(tester)
		await tester.run(self)
	else:
		SceneRouter.boot(&"common_room", &"start")


func _build_runtime_nodes() -> void:
	world_root = Node2D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	room_slot = Node2D.new()
	room_slot.name = "RoomSlot"
	world_root.add_child(room_slot)

	player = SlicePlayer.new()
	player.name = "Player"
	player.position = Vector2(250, 294)
	world_root.add_child(player)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	world_root.add_child(camera_rig)

	world_fx = Node2D.new()
	world_fx.name = "WorldFx"
	world_fx.z_index = 25
	world_root.add_child(world_fx)


func _has_arg(args: PackedStringArray, key: String) -> bool:
	for a in args:
		if a == key or a.begins_with(key + "="):
			return true
	return false


func _get_arg(args: PackedStringArray, key: String) -> String:
	for i in args.size():
		if args[i] == key and i + 1 < args.size():
			return args[i + 1]
		if args[i].begins_with(key + "="):
			return args[i].substr(key.length() + 1)
	return ""

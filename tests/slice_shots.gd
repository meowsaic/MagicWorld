extends Node
## 实机关键截图脚本：`godot --path . -- --slice-shots=<dir>`
## 走真实阅读/施法/对话/结算流程，输出 1280×720 最近邻截图。
## 若在 Xvfb/虚拟显示下截到系统鼠标块，可先把指针移出窗口：xdotool mousemove 1350 1000

var _dir := ""


func run(dir: String) -> void:
	_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	var player = SceneRouter.get_player()
	await _frames(10)

	# 01 休息室：对象旁 [E] 读信提示
	player.global_position = Vector2(360, 294)
	player.set_facing(1)
	await _frames(10)
	await _shot("01_common_room.png")

	# 02 读信浮层（真实按 E 打开）
	await _tap_key(KEY_E)
	await _frames(8)
	await _shot("02_note_letter.png")
	await _tap_key(KEY_E)
	await _frames(4)

	# 走廊：解谜前（吊钩与坠落吊灯 + 青蓝呼吸 cue + 查看提示）
	GameState.set_flag(&"has_wand", true)
	await SceneRouter.go_to(&"corridor", &"from_common_room")
	player.global_position = Vector2(618, 294)
	player.set_facing(1)
	await _frames(12)
	await _shot("03_corridor_before.png")

	# 解谜后（吊灯悬挂、三烛重燃、暖光池）
	SpellSystem.select_spell(&"leviosa")
	await _frames(4)
	SpellSystem.try_cast(Vector2(676, 230))
	await _seconds(2.4)
	await _wait_toast_gone()
	player.global_position = Vector2(760, 294)
	player.set_facing(1)
	await _frames(12)
	await _shot("04_corridor_after.png")

	# 暗道：夜纱（冷蓝压暗 + 夜纱 3 点微光 + 空壁灯 + 查看提示）
	GameState.set_flag(&"tapestry_open", true)
	await SceneRouter.go_to(&"hidden_passage", &"from_corridor")
	player.global_position = Vector2(404, 294)
	player.set_facing(1)
	await _frames(14)
	await _shot("05_passage_veil.png")

	# 照明驱散夜纱 → 墙字显现 → 旧门与紫红三环
	SpellSystem.select_spell(&"lumos")
	await _frames(4)
	SpellSystem.try_cast(Vector2(496, 200))
	await _seconds(1.3)
	await _wait_toast_gone()
	player.global_position = Vector2(800, 294)
	player.set_facing(1)
	await _frames(12)
	await _shot("06_passage_gate.png")

	# 读墙字浮层（真实按 E）
	player.global_position = Vector2(650, 294)
	await _frames(8)
	await _tap_key(KEY_E)
	await _frames(8)
	await _shot("07_wall_clue_note.png")
	await _tap_key(KEY_E)
	await _frames(4)

	# 开锁后旧门开启、暖光漫入
	player.global_position = Vector2(880, 294)
	await _frames(6)
	SpellSystem.select_spell(&"alohomora")
	await _frames(4)
	SpellSystem.try_cast(Vector2(936, 214))
	await _seconds(1.3)
	await _wait_toast_gone()
	player.global_position = Vector2(846, 294)
	await _frames(8)
	await _shot("08_passage_gate_open.png")

	# 旧灯室：诺拉对话 → 点亮长明灯 → 灯架 8 盏 → 结算卡
	await SceneRouter.go_to(&"old_lamp_room", &"from_passage")
	player.global_position = Vector2(432, 294)
	player.set_facing(1)
	await _frames(12)
	await _tap_key(KEY_E)
	await _frames(8)
	for i in 12:
		if not UIRoot.dialogue_open:
			break
		await _tap_key(KEY_E)
		await _frames(3)
	await _frames(4)
	player.global_position = Vector2(512, 294)
	await _frames(8)
	SpellSystem.select_spell(&"lumos")
	await _frames(4)
	SpellSystem.try_cast(Vector2(530, 230))
	# 等待收尾动画：灯架全亮且结算卡尚未弹出时抓一张点亮态
	var guard := 0.0
	while not UIRoot.result_open and guard < 8.0:
		guard += 0.05
		await _seconds(0.05)
		if not UIRoot.result_open and GameState.has_flag(&"ending") and _all_shelf_lamps_lit():
			break
	await _frames(3)
	if not UIRoot.result_open:
		await _shot("09_old_lamp_room_lit.png")
	guard = 0.0
	while not UIRoot.result_open and guard < 8.0:
		guard += 0.1
		await _seconds(0.1)
	await _frames(10)
	await _shot("10_old_lamp_room_result.png")
	print("SHOTS_DONE dir=%s" % _dir)
	get_tree().quit(0)


func _all_shelf_lamps_lit() -> bool:
	var room = SceneRouter.get_current_room()
	if room == null:
		return false
	for i in range(1, 9):
		var n = room.get_node_or_null("YSort_World/Layer3_家具/ShelfLamp_%d" % i)
		if n == null or not n.visible:
			return false
	return true


func _wait_toast_gone() -> void:
	var t := 0.0
	while UIRoot.toast_timer > 0.0 and t < 4.0:
		await _seconds(0.1)
		t += 0.1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()


func _tap_key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	var ev2 := InputEventKey.new()
	ev2.keycode = code
	ev2.physical_keycode = code
	ev2.pressed = false
	get_viewport().push_input(ev2)
	await get_tree().process_frame


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_width() != 1280 or img.get_height() != 720:
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	var path := _dir.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT_SAVED path=%s size=%dx%d err=%d" % [path, img.get_width(), img.get_height(), err])

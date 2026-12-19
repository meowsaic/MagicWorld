extends Node2D
## 格兰芬多休息室测试场景主控：
## - 七层结构开关：F1 开关图层面板，1–7 切换对应图层，R 复位
## - 角色 A/D 移动由 PlaceholderCharacter 处理，摄像机固定单屏
## - 支持命令行自测与截图：`-- --selftest` / `-- --screenshot=<png> [--panel] [--demo-right]`

const LAYER_NODE_NAMES := ["背景", "建筑", "家具", "角色", "前景", "光效", "UI"]
const LAYER_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]
const START_FOOT_X := 232.0

@onready var character = $YSort_World/Layer4_角色/占位角色
@onready var character_sprite: Sprite2D = $YSort_World/Layer4_角色/占位角色/Sprite
@onready var ysort_world: Node2D = $YSort_World
@onready var camera: Camera2D = $Camera_固定单屏
@onready var _panel = $Layer7_UI/UI_Root/图层控制面板

var _layers: Array[Node] = []
var _layer_visible: Array[bool] = []
var _panel_open := false

var _test_pass := 0
var _test_fail := 0


func _ready() -> void:
	_layers = [
		$Layer1_背景,
		$Layer2_建筑,
		$YSort_World/Layer3_家具,
		$YSort_World/Layer4_角色,
		$Layer5_前景,
		$Layer6_光效,
		$Layer7_UI,
	]
	_layer_visible = []
	for layer in _layers:
		_layer_visible.append(layer.visible)
	_set_panel_open(false)
	_sync_panel()

	var args := OS.get_cmdline_user_args()
	if args.has("--selftest"):
		call_deferred("_run_selftest", args)
	else:
		var shot_path := _get_arg(args, "--screenshot")
		if shot_path != "":
			call_deferred("_run_screenshot", args, shot_path)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if key_event.echo:
		return
	var code := key_event.keycode
	if code == 0:
		code = key_event.physical_keycode
	if code == KEY_A or code == KEY_D:
		character.set_key(code, key_event.pressed)
		return
	if not key_event.pressed:
		return
	if code == KEY_F1:
		_set_panel_open(not _panel_open)
		return
	var digit_index := LAYER_KEYS.find(code)
	if digit_index >= 0:
		_set_layer_visible(digit_index, not _layer_visible[digit_index])
		return
	if code == KEY_R:
		reset_all()


func _set_panel_open(open: bool) -> void:
	_panel_open = open
	_panel.visible = open


func _set_layer_visible(index: int, is_visible: bool) -> void:
	_layers[index].visible = is_visible
	_layer_visible[index] = is_visible
	_sync_panel()


func _sync_panel() -> void:
	for i in _layers.size():
		_panel.set_layer_visible(i, _layer_visible[i])


func reset_all() -> void:
	for i in _layers.size():
		_layers[i].visible = true
		_layer_visible[i] = true
	_set_panel_open(false)
	character.reset()
	_sync_panel()


# ---------------------------------------------------------------------------
# 命令行：自测 / 截图
# ---------------------------------------------------------------------------

func _get_arg(args: PackedStringArray, key: String) -> String:
	for i in args.size():
		if args[i] == key and i + 1 < args.size():
			return args[i + 1]
		if args[i].begins_with(key + "="):
			return args[i].substr(key.length() + 1)
	return ""


func _send_key(keycode: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	get_viewport().push_input(ev)


func _tap_key(keycode: int) -> void:
	_send_key(keycode, true)
	_send_key(keycode, false)


func _capture_frame() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_width() != 1280 or img.get_height() != 720:
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	return img


func _run_screenshot(args: PackedStringArray, path: String) -> void:
	if args.has("--panel"):
		_set_panel_open(true)
	var only_layers := _get_arg(args, "--only-layers")
	if only_layers != "":
		var keep := only_layers.split(",")
		for i in 7:
			_set_layer_visible(i, keep.has(str(i + 1)))
	if args.has("--demo-right"):
		_send_key(KEY_D, true)
		for i in 70:
			await get_tree().physics_frame
		_send_key(KEY_D, false)
	for i in 6:
		await get_tree().process_frame
	var img := await _capture_frame()
	var err := img.save_png(path)
	print("SHOT_SAVED path=%s size=%dx%d err=%d char_x=%.1f panel=%s" % [path, img.get_width(), img.get_height(), err, character.position.x, str(_panel_open)])
	get_tree().quit(0 if err == OK else 1)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_test_pass += 1
		print("PASS  %s  %s" % [test_name, detail])
	else:
		_test_fail += 1
		print("FAIL  %s  %s" % [test_name, detail])


func _run_selftest(_args: PackedStringArray) -> void:
	for i in 3:
		await get_tree().process_frame

	print("=== MagicWorld 格兰芬多休息室 自测 (Godot %s) ===" % Engine.get_version_info().string)
	var win_size := get_window().size
	var visible_size := get_viewport().get_visible_rect().size
	_check("engine_version_4.3", Engine.get_version_info().major == 4 and Engine.get_version_info().minor == 3, Engine.get_version_info().string)
	_check("viewport_logical_640x360",
		int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 640 and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 360,
		"visible_rect=%s" % str(visible_size))
	_check("window_override_1280x720",
		int(ProjectSettings.get_setting("display/window/size/window_width_override")) == 1280 and int(ProjectSettings.get_setting("display/window/size/window_height_override")) == 720,
		"window_size=%s" % str(win_size))
	_check("actual_window_1280x720", win_size == Vector2i(1280, 720), "window_size=%s" % str(win_size))
	_check("stretch_mode_canvas_items", str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items", str(ProjectSettings.get_setting("display/window/stretch/mode")))
	_check("stretch_scale_mode_integer", str(ProjectSettings.get_setting("display/window/stretch/scale_mode")) == "integer", str(ProjectSettings.get_setting("display/window/stretch/scale_mode")))
	_check("stretch_aspect_keep", str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "keep", str(ProjectSettings.get_setting("display/window/stretch/aspect")))
	_check("texture_filter_nearest", int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0, "default_texture_filter=%s" % str(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")))
	_check("pixel_snap_transforms", bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel")), "snap_2d_transforms_to_pixel=true")
	_check("pixel_snap_vertices", bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel")), "snap_2d_vertices_to_pixel=true")

	_check("seven_layers_count", _layers.size() == 7, str(LAYER_NODE_NAMES))
	var layer_types_ok := true
	var layer_detail := ""
	for i in _layers.size():
		var layer := _layers[i]
		var expected_ok := (layer is CanvasLayer) if i == 6 else (layer is Node2D)
		layer_types_ok = layer_types_ok and expected_ok
		layer_detail += "%d:%s(%s) " % [i + 1, LAYER_NODE_NAMES[i], layer.get_class()]
	_check("seven_layer_node_types", layer_types_ok, layer_detail)

	var tile_checks := [
		["砖墙", $Layer2_建筑/TileMapLayer_砖墙],
		["木墙裙", $Layer2_建筑/TileMapLayer_木墙裙],
		["地面", $Layer2_建筑/TileMapLayer_地面],
		["地毯", $YSort_World/Layer3_家具/TileMapLayer_地毯],
	]
	for entry in tile_checks:
		var tm := entry[1] as TileMapLayer
		_check("tilemaplayer_%s" % entry[0], tm != null and tm.tile_set != null and tm.get_used_cells().size() > 0,
			"cells=%d tileset=%s pos=%s" % [tm.get_used_cells().size(), tm.tile_set.resource_path if tm.tile_set else "null", str(tm.position)])

	_check("ysort_world_enabled", ysort_world.y_sort_enabled, "YSort_World.y_sort_enabled=true")
	_check("ysort_furniture_layer_enabled", $YSort_World/Layer3_家具.y_sort_enabled, "Layer3_家具.y_sort_enabled=true")
	_check("ysort_character_layer_enabled", $YSort_World/Layer4_角色.y_sort_enabled, "Layer4_角色.y_sort_enabled=true")
	_check("camera_fixed_single_screen", camera.enabled and camera.position.is_equal_approx(Vector2(320, 180)) and not camera.position_smoothing_enabled and camera.get_parent() == self,
		"pos=%s zoom=%s parent=%s" % [str(camera.position), str(camera.zoom), camera.get_parent().name])

	var tex := character_sprite.texture
	var frame_w := int(tex.get_width() / character_sprite.hframes)
	var frame_h := int(tex.get_height() / character_sprite.vframes)
	_check("character_frame_32x48", frame_w == 32 and frame_h == 48, "frame=%dx%d hframes=%d vframes=%d" % [frame_w, frame_h, character_sprite.hframes, character_sprite.vframes])
	_check("character_start_foot_baseline_294", is_equal_approx(character.position.y, 294.0), "pos=%s" % str(character.position))

	# --- 图层面板 F1 / 1-7 / R / A-D 输入路径测试 ---
	_tap_key(KEY_F1)
	await get_tree().process_frame
	_check("F1_opens_layer_panel", _panel_open and _panel.visible, "panel_open=%s panel_visible=%s" % [str(_panel_open), str(_panel.visible)])
	_tap_key(KEY_F1)
	await get_tree().process_frame
	_check("F1_closes_layer_panel", not _panel_open and not _panel.visible, "panel_open=%s panel_visible=%s" % [str(_panel_open), str(_panel.visible)])

	for i in 7:
		_tap_key(LAYER_KEYS[i])
		await get_tree().process_frame
		var hidden_ok: bool = not _layers[i].visible
		_tap_key(LAYER_KEYS[i])
		await get_tree().process_frame
		var shown_ok: bool = _layers[i].visible
		_check("key_%d_toggles_layer_%s" % [i + 1, LAYER_NODE_NAMES[i]], hidden_ok and shown_ok, "hide=%s show=%s" % [str(hidden_ok), str(shown_ok)])

	var start_x: float = character.position.x
	_send_key(KEY_D, true)
	for i in 30:
		await get_tree().physics_frame
	_send_key(KEY_D, false)
	await get_tree().physics_frame
	var x_after_d: float = character.position.x
	_check("D_moves_right", x_after_d > start_x + 20.0, "x %.1f -> %.1f" % [start_x, x_after_d])
	_check("D_faces_right", character.get_facing() == 1 and not character_sprite.flip_h, "facing=%d flip_h=%s frame=%d" % [character.get_facing(), str(character_sprite.flip_h), character_sprite.frame])

	_send_key(KEY_A, true)
	for i in 30:
		await get_tree().physics_frame
	_send_key(KEY_A, false)
	await get_tree().physics_frame
	var x_after_a: float = character.position.x
	_check("A_moves_left", x_after_a < x_after_d - 20.0, "x %.1f -> %.1f" % [x_after_d, x_after_a])
	_check("A_faces_left", character.get_facing() == -1 and character_sprite.flip_h, "facing=%d flip_h=%s frame=%d" % [character.get_facing(), str(character_sprite.flip_h), character_sprite.frame])

	# R 复位：先关闭一个图层并打开面板，再验证复位
	_tap_key(KEY_2)
	_tap_key(KEY_F1)
	await get_tree().process_frame
	_tap_key(KEY_R)
	await get_tree().process_frame
	var all_visible := true
	for layer in _layers:
		all_visible = all_visible and layer.visible
	_check("R_resets_character_position", character.position.is_equal_approx(Vector2(START_FOOT_X, 294.0)) and character.get_facing() == 1,
		"pos=%s facing=%d" % [str(character.position), character.get_facing()])
	_check("R_resets_all_layers_and_panel", all_visible and not _panel_open and not _panel.visible, "all_visible=%s panel_open=%s" % [str(all_visible), str(_panel_open)])

	print("SELFTEST_RESULT pass=%d fail=%d" % [_test_pass, _test_fail])
	get_tree().quit(1 if _test_fail > 0 else 0)

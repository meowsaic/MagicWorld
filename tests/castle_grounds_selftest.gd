extends Node
## 城堡外场地自动化自测（Godot 4.8）。
## 运行：
##   godot --path . res://scenes/castle_grounds.tscn -- --castle-selftest
##   godot --path . res://scenes/castle_grounds.tscn -- --castle-selftest --shots-dir=screenshots/castle_grounds
## 覆盖：manifest / 7 层结构 / 贴图槽位 / A-D-方向键移动 / Camera2D limits 与平滑 /
##       5 个 Parallax2D 视差速率 / Y-sort 渲染遮挡（实机像素差分）/ 截图取证。

const EXPECTED_LAYER_IDS: Array[String] = [
	"l00_far_sky", "l01_mid_wall_bridge", "l02_ground", "l03_props",
	"l04_character", "l05_foreground", "l06_light_fog",
]
const PARALLAX_PLANES := {
	"ParallaxLayers/L00_FarSky/L00a_Sky": 0.05,
	"ParallaxLayers/L00_FarSky/L00b_FarCastle": 0.15,
	"ParallaxLayers/L01_MidWallBridge": 0.50,
	"ParallaxLayers/L05_Foreground": 1.25,
	"ParallaxLayers/L06_LightFog": 0.80,
}
const PARALLAX_NODE_KEYS := [
	"L00a_Sky", "L00b_FarCastle", "L01_MidWallBridge", "L05_Foreground", "L06_LightFog",
]

var _pass: int = 0
var _fail: int = 0
var _root
var _player
var _camera: Camera2D
var _shots_dir: String = ""
var _capture_size: Vector2i = Vector2i.ZERO


func run(root: Node, shots_dir: String = "") -> void:
	_root = root
	_player = _root.get_node("World_YSort/Player")
	_camera = _player.get_node("Camera2D") as Camera2D
	_shots_dir = shots_dir
	await _frames(6)
	print("=== 城堡外场地自测 (Godot %s · display=%s) ===" % [Engine.get_version_info().string, DisplayServer.get_name()])
	_test_structure()
	_test_slots_and_textures()
	await _test_movement()
	await _test_camera_and_parallax()
	await _test_ysort_render()
	await _capture_screenshots()
	print("CASTLE_GROUNDS_SELFTEST_RESULT pass=%d fail=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


# ---------------------------------------------------------------------------
# 断言与辅助
# ---------------------------------------------------------------------------
func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_pass += 1
		print("PASS  %s  %s" % [name, detail])
	else:
		_fail += 1
		print("FAIL  %s  %s" % [name, detail])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _approx(a: float, b: float, tol: float = 0.01) -> bool:
	return absf(a - b) <= tol


func _send_key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.device = -1
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _collect_slot_nodes(layer: Dictionary) -> Array:
	# 返回 [{slot, container, sprite, rig}]，容器用于读取节点
	var out: Array = []
	var containers: Array = []
	if str(layer.get("kind", "")) == "parallax_group":
		for plane in layer.get("planes", []):
			containers.append({
				"base": "%s/%s" % [str(layer.get("node", "")), str(plane.get("node", ""))],
				"slots": plane.get("slots", []),
			})
	else:
		containers.append({
			"base": str(layer.get("node", "")),
			"slots": layer.get("slots", []),
		})
	for c in containers:
		var base_node: Node = _root.get_node_or_null(str(c["base"]))
		for slot in c["slots"]:
			var node: Node = base_node.get_node_or_null(str(slot.get("node", ""))) if base_node != null else null
			var sprite: Sprite2D = null
			var rig: Node = null
			if node != null:
				if slot.has("glow"):
					rig = node
					sprite = node.get_node_or_null("Sprite") as Sprite2D
				elif node is Sprite2D:
					sprite = node as Sprite2D
			out.append({"slot": slot, "base": str(c["base"]), "node": node, "sprite": sprite, "rig": rig})
	return out


# ---------------------------------------------------------------------------
# 1. 结构 / 项目配置 / 层节点
# ---------------------------------------------------------------------------
func _test_structure() -> void:
	var manifest: Dictionary = _root.get_manifest()
	_check("manifest_loaded", not manifest.is_empty(), "keys=%d" % manifest.size())
	var layers: Array = manifest.get("layers", [])
	var ids: Array[String] = []
	for l in layers:
		ids.append(str(l.get("id", "")))
	_check("manifest_layer_count_7", layers.size() == 7, "layers=%s" % str(ids))
	_check("manifest_layer_ids", ids == EXPECTED_LAYER_IDS, str(ids))
	_check("manifest_load_errors_empty", _root.get_load_errors().is_empty(), str(_root.get_load_errors()))

	# 640×360 逻辑分辨率 / 1280×720 窗口 / integer 缩放 / nearest / 像素对齐
	_check("proj_viewport_640x360",
		int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 640
		and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 360)
	_check("proj_window_1280x720",
		int(ProjectSettings.get_setting("display/window/size/window_width_override")) == 1280
		and int(ProjectSettings.get_setting("display/window/size/window_height_override")) == 720)
	_check("proj_stretch_integer",
		str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items"
		and str(ProjectSettings.get_setting("display/window/stretch/scale_mode")) == "integer"
		and str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "keep")
	_check("proj_nearest_filter", int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0)
	_check("proj_pixel_snap",
		bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"))
		and bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel")))
	var vp_rect: Rect2 = _root.get_viewport().get_visible_rect()
	_check("runtime_logical_viewport_640x360", vp_rect.size.is_equal_approx(Vector2(640, 360)), str(vp_rect.size))
	var win_size := get_window().size
	if DisplayServer.get_name() != "headless":
		_check("runtime_window_1280x720", win_size == Vector2i(1280, 720), str(win_size))
	else:
		print("INFO  headless window_size=%s（实机窗口校验在带显示环境执行）" % str(win_size))

	# 视差层节点与 scroll_scale
	var speeds := {}
	for path in PARALLAX_PLANES:
		var p := _root.get_node_or_null(path) as Parallax2D
		var expected: float = float(PARALLAX_PLANES[path])
		_check("parallax_node_%s" % path.get_file(), p != null and _approx(p.scroll_scale.x, expected) and _approx(p.scroll_scale.y, expected),
			"scroll_scale=%s" % (str(p.scroll_scale) if p != null else "missing"))
		if p != null:
			speeds[snappedf(p.scroll_scale.x, 0.01)] = true
	_check("parallax_distinct_speeds_ge_5", speeds.size() >= 5, "speeds=%s" % str(speeds.keys()))
	var fog := _root.get_node_or_null("ParallaxLayers/L06_LightFog") as Parallax2D
	_check("fog_repeat_and_autoscroll",
		fog != null and _approx(fog.repeat_size.x, 1664.0) and fog.repeat_times >= 2 and fog.autoscroll.x > 0.0,
		"repeat_size=%s times=%d autoscroll=%s" % [str(fog.repeat_size), fog.repeat_times, str(fog.autoscroll)] if fog != null else "missing")

	# 地面层 / Y-sort 层 / 角色层
	var ground := _root.get_node_or_null("Ground") as Node2D
	_check("ground_layer", ground != null and ground.z_index == -10 and ground.get_child_count() == 4,
		"z=%d children=%d" % [ground.z_index if ground != null else 0, ground.get_child_count() if ground != null else 0])
	var ysort := _root.get_node_or_null("World_YSort") as Node2D
	_check("ysort_layer_enabled", ysort != null and ysort.y_sort_enabled, "y_sort_enabled=%s" % str(ysort.y_sort_enabled if ysort != null else false))
	_check("player_parent_is_ysort", _player != null and _player.get_parent() == ysort)
	var prop_layer: Dictionary = {}
	for l in layers:
		if str(l.get("id", "")) == "l03_props":
			prop_layer = l
	var prop_slots: Array = prop_layer.get("slots", [])
	var all_direct := true
	var front_props := 0
	var behind_props := 0
	for slot in prop_slots:
		var n := ysort.get_node_or_null(str(slot.get("node", ""))) if ysort != null else null
		if n == null or n.get_parent() != ysort:
			all_direct = false
			continue
		var py := float((slot.get("position", [0, 0]) as Array)[1])
		if py > 300.0:
			front_props += 1
		else:
			behind_props += 1
	_check("props_direct_children_of_ysort", all_direct and prop_slots.size() >= 20, "props=%d" % prop_slots.size())
	_check("ysort_front_and_behind_props", front_props >= 4 and behind_props >= 8, "front=%d behind=%d" % [front_props, behind_props])

	# 角色 32×48 / 相机 limits
	var spr := _player.get_node_or_null("Sprite") as Sprite2D
	var frame_w := (spr.texture.get_width() / spr.hframes) if (spr != null and spr.texture != null) else 0
	var frame_h := spr.texture.get_height() if (spr != null and spr.texture != null) else 0
	_check("player_frame_32x48", frame_w == 32 and frame_h == 48 and spr.hframes == 4,
		"frame=%dx%d hframes=%d tex=%s" % [frame_w, frame_h, spr.hframes if spr != null else -1, str(spr.texture.get_size()) if spr != null and spr.texture != null else "none"])
	_check("player_origin_foot_center", _player.position.is_equal_approx(Vector2(150, 300)), str(_player.position))
	_check("player_foot_collision", _player.get_node_or_null("FootShape") is CollisionShape2D)
	_check("camera_limits",
		_camera.limit_left == 0 and _camera.limit_top == 0 and _camera.limit_right == 1920 and _camera.limit_bottom == 360,
		"L=%d T=%d R=%d B=%d" % [_camera.limit_left, _camera.limit_top, _camera.limit_right, _camera.limit_bottom])
	_check("camera_smoothing_on", _camera.position_smoothing_enabled and _camera.position_smoothing_speed > 0.0,
		"speed=%.1f" % _camera.position_smoothing_speed)
	_check("camera_current", get_viewport().get_camera_2d() == _camera)

	# 场景内无 UI 节点；旧切片 Autoload UI 已屏蔽
	var ui_nodes := 0
	for n in _root.find_children("*", "", true, false):
		if n is CanvasLayer or n is Control:
			ui_nodes += 1
	_check("scene_has_no_ui_nodes", ui_nodes == 0, "canvas_or_control=%d" % ui_nodes)
	var legacy_ui := get_node_or_null("/root/UIRoot")
	if legacy_ui != null:
		var all_hidden := true
		for child in legacy_ui.get_children():
			if child is CanvasLayer and (child as CanvasLayer).visible:
				all_hidden = false
		_check("legacy_ui_overlay_suppressed",
			all_hidden and legacy_ui.process_mode == Node.PROCESS_MODE_DISABLED and not legacy_ui.is_processing_input(),
			"hidden=%s process_mode=%d input=%s" % [str(all_hidden), legacy_ui.process_mode, str(legacy_ui.is_processing_input())])


# ---------------------------------------------------------------------------
# 2. 贴图槽位：文件存在、尺寸与 manifest 一致、节点应用正确
# ---------------------------------------------------------------------------
func _test_slots_and_textures() -> void:
	var manifest: Dictionary = _root.get_manifest()
	var total_slots := 0
	var bad: Array[String] = []
	for layer in manifest.get("layers", []):
		var kind := str(layer.get("kind", ""))
		if kind == "character_ysort":
			var tex_path := "res://assets/castle_grounds/" + str(layer.get("file", ""))
			var char_sprite := _player.get_node_or_null("Sprite") as Sprite2D
			var tex := load(tex_path) as Texture2D
			total_slots += 1
			if tex == null or char_sprite == null or char_sprite.texture == null or char_sprite.texture.resource_path != tex_path:
				bad.append("character:%s" % tex_path)
			elif not tex.get_size().is_equal_approx(Vector2(128, 48)):
				bad.append("character_size:%s" % str(tex.get_size()))
			continue
		for e in _collect_slot_nodes(layer):
			total_slots += 1
			var slot: Dictionary = e["slot"]
			var sid := str(slot.get("id", "?"))
			var rel := str(slot.get("file", ""))
			var full := "res://assets/castle_grounds/" + rel
			if not FileAccess.file_exists(full):
				bad.append("%s:missing_file" % sid)
				continue
			var tex := load(full) as Texture2D
			var spr: Sprite2D = e["sprite"]
			if tex == null:
				bad.append("%s:load_failed" % sid)
				continue
			var want_size := Vector2(float((slot.get("size", [0, 0]) as Array)[0]), float((slot.get("size", [0, 0]) as Array)[1]))
			if not tex.get_size().is_equal_approx(want_size):
				bad.append("%s:size %s!=%s" % [sid, str(tex.get_size()), str(want_size)])
			if spr == null or spr.texture == null or spr.texture.resource_path != full:
				bad.append("%s:texture_not_applied" % sid)
				continue
			var want_pos := Vector2(float((slot.get("position", [0, 0]) as Array)[0]), float((slot.get("position", [0, 0]) as Array)[1]))
			var applied_pos: Vector2 = (e["rig"] as Node2D).position if e["rig"] != null else (e["node"] as Node2D).position
			if not applied_pos.is_equal_approx(want_pos):
				bad.append("%s:pos %s!=%s" % [sid, str(applied_pos), str(want_pos)])
			if bool(slot.get("flip_h", false)) != spr.flip_h:
				bad.append("%s:flip_h" % sid)
			match str(slot.get("origin", "top_left")):
				"bottom_center":
					if spr.centered or not spr.offset.is_equal_approx(Vector2(-want_size.x * 0.5, -want_size.y)):
						bad.append("%s:bottom_center_origin" % sid)
				"center":
					if not spr.centered or not spr.offset.is_equal_approx(Vector2.ZERO):
						bad.append("%s:center_origin" % sid)
				_:
					if spr.centered or not spr.offset.is_equal_approx(Vector2.ZERO):
						bad.append("%s:top_left_origin" % sid)
			if slot.has("glow") and e["rig"] != null:
				var glow := (e["rig"] as Node).get_node_or_null("Glow") as Sprite2D
				var mat := glow.material as CanvasItemMaterial if glow != null else null
				if glow == null or glow.texture == null or mat == null or mat.blend_mode != CanvasItemMaterial.BLEND_MODE_ADD:
					bad.append("%s:glow_setup" % sid)
	_check("slots_textures_ok", bad.is_empty() and total_slots >= 35, "slots=%d bad=%s" % [total_slots, str(bad)])


# ---------------------------------------------------------------------------
# 3. 移动：D/→ 右移、A/← 左移、行走动画、翻转、松键停下
# ---------------------------------------------------------------------------
func _psprite() -> Sprite2D:
	return _player.get_node("Sprite") as Sprite2D


func _test_movement() -> void:
	var x0: float = _player.position.x
	_send_key(KEY_D, true)
	var saw_walk := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500 and _player.position.x < x0 + 100.0:
		await get_tree().physics_frame
		if _player.get_walk_frame() != 0:
			saw_walk = true
	_send_key(KEY_D, false)
	await _phys(6)
	_check("move_D_right", _player.position.x > x0 + 65.0, "dx=%.1f" % (_player.position.x - x0))
	_check("walk_anim_frames", saw_walk)
	_check("facing_right", _player.get_facing() == 1 and not _psprite().flip_h)
	_check("idle_after_release", not _player.is_moving() and _player.get_walk_frame() == 0 and _approx(_player.velocity.x, 0.0), "vx=%.2f frame=%d" % [_player.velocity.x, _player.get_walk_frame()])
	_check("walk_line_y_fixed", _approx(_player.position.y, 300.0), "y=%.1f" % _player.position.y)

	# 方向键 ←
	var x1: float = _player.position.x
	_send_key(KEY_LEFT, true)
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 2500 and _player.position.x > x1 - 60.0:
		await get_tree().physics_frame
	_send_key(KEY_LEFT, false)
	await _phys(6)
	_check("move_ArrowLeft", _player.position.x < x1 - 30.0, "dx=%.1f" % (_player.position.x - x1))
	_check("facing_left_flip_h", _player.get_facing() == -1 and _psprite().flip_h)

	# A 键左移
	var x2: float = _player.position.x
	_send_key(KEY_A, true)
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 2500 and _player.position.x > x2 - 40.0:
		await get_tree().physics_frame
	_send_key(KEY_A, false)
	await _phys(6)
	_check("move_A_left", _player.position.x < x2 - 15.0, "dx=%.1f" % (_player.position.x - x2))

	# 方向键 → 右移
	var x3: float = _player.position.x
	_send_key(KEY_RIGHT, true)
	var t3 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t3 < 2500 and _player.position.x < x3 + 40.0:
		await get_tree().physics_frame
	_send_key(KEY_RIGHT, false)
	await _phys(6)
	_check("move_ArrowRight", _player.position.x > x3 + 15.0, "dx=%.1f" % (_player.position.x - x3))

	# 世界边界钳制
	_player.position = Vector2(1896.0, 300.0)
	_send_key(KEY_D, true)
	await _phys(24)
	_send_key(KEY_D, false)
	await _phys(4)
	_check("clamp_world_right", _player.position.x <= 1900.01, "x=%.2f" % _player.position.x)
	_player.position = Vector2(24.0, 300.0)
	_send_key(KEY_A, true)
	await _phys(24)
	_send_key(KEY_A, false)
	await _phys(4)
	_check("clamp_world_left", _player.position.x >= 19.99, "x=%.2f" % _player.position.x)


func _place_player(x: float) -> void:
	_player.position = Vector2(x, 300.0)
	await _phys(3)


func _wait_camera_center(target_x: float, tol: float = 0.5, timeout: float = 5.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 <= timeout:
		await get_tree().process_frame
		var c := _camera.get_screen_center_position()
		if absf(c.x - target_x) <= tol and absf(c.y - 180.0) <= tol:
			return true
	return false


# ---------------------------------------------------------------------------
# 4. 相机 limits / 跟随 + 视差速率
# ---------------------------------------------------------------------------
func _expected_parallax_x(p: Parallax2D, cam_left: float, scale: float) -> float:
	if p.repeat_size.x > 0.0:
		return cam_left - fposmod(cam_left * scale - p.scroll_offset.x, p.repeat_size.x)
	return cam_left * (1.0 - scale)


func _test_camera_and_parallax() -> void:
	# 起始：玩家 150，相机被左边界钳制在 center=320（视野 0..640）
	await _place_player(150.0)
	var settled := await _wait_camera_center(320.0, 0.4, 3.0)
	var c0 := _camera.get_screen_center_position()
	_check("camera_left_limit_start", settled and _approx(c0.x, 320.0, 0.6) and _approx(c0.y, 180.0, 0.6), "center=%s" % str(c0))
	var left0 := c0.x - 320.0
	var snap0 := _snapshot_parallax()
	_check_parallax_math("start", left0)

	# 跟随：玩家 480 → 相机中心 480（top-left = 160）
	await _place_player(480.0)
	var ok480 := await _wait_camera_center(480.0, 0.4, 5.0)
	var c1 := _camera.get_screen_center_position()
	_check("camera_follows_player", ok480 and _approx(c1.x, 480.0, 0.6), "center=%s" % str(c1))
	_check_parallax_math("x480", c1.x - 320.0)

	# 玩家 800 → 相机中心 800（top-left = 480），记录 X=480
	await _place_player(800.0)
	var ok800 := await _wait_camera_center(800.0, 0.4, 5.0)
	var c2 := _camera.get_screen_center_position()
	_check("camera_follows_player_mid", ok800 and _approx(c2.x, 800.0, 0.6), "center=%s" % str(c2))
	_check_parallax_math("x800", c2.x - 320.0)

	# 玩家 1600 → 相机中心 1600（top-left = 1280，接近右边界 1920）
	await _place_player(1600.0)
	var ok1600 := await _wait_camera_center(1600.0, 0.4, 5.0)
	var c3 := _camera.get_screen_center_position()
	_check("camera_follows_player_right", ok1600 and _approx(c3.x, 1600.0, 0.6), "center=%s" % str(c3))
	var left3 := c3.x - 320.0
	_check_parallax_math("x1600", left3)
	var snap3 := _snapshot_parallax()

	# 视差总位移（相对起点，X 从 0 → 1280）：各层速率不同
	var dx := left3 - left0
	var expected_shift := {
		"L00a_Sky": -dx * 0.05,
		"L00b_FarCastle": -dx * 0.15,
		"L01_MidWallBridge": -dx * 0.50,
		"L05_Foreground": -dx * 1.25,
	}
	for key in expected_shift:
		var node_delta: float = float(snap3[key]) - float(snap0[key])
		# 节点世界坐标位移 = 相机位移 + 屏幕有效位移
		var eff_shift := node_delta - dx
		var want: float = float(expected_shift[key])
		_check("parallax_shift_%s" % key, absf(eff_shift - want) <= 1.5 and absf(want) > 30.0,
			"cam_dx=%.1f screen_shift=%.1f expected=%.1f" % [dx, eff_shift, want])
	var fog := _root.get_node("ParallaxLayers/L06_LightFog") as Parallax2D
	var fog_delta: float = float(snap3["L06_LightFog"]) - float(snap0["L06_LightFog"])
	var fog_eff := fog_delta - dx
	# 可平铺层以 repeat_size.x 回绕：有效位移按模 1664 比较（含 6px/s 漂移）
	var fog_wrap := fposmod(fog_eff - (-dx * 0.80), fog.repeat_size.x)
	var fog_err := minf(fog_wrap, fog.repeat_size.x - fog_wrap)
	_check("parallax_shift_L06_LightFog", fog_err <= 40.0,
		"screen_shift=%.1f expected=%.1f mod1664_err=%.1f (含平铺回绕与漂移)" % [fog_eff, -dx * 0.80, fog_err])

	# 右边界：玩家 1900，相机中心最多 1600（视野 1280..1920）
	await _place_player(1900.0)
	var ok_right := await _wait_camera_center(1600.0, 0.4, 6.0)
	var cr := _camera.get_screen_center_position()
	_check("camera_right_limit_clamp", ok_right and _approx(cr.x, 1600.0, 0.6), "player_x=%.1f center=%s" % [_player.position.x, str(cr)])

	# 左边界：玩家 20，相机中心回到 320
	await _place_player(20.0)
	var ok_left := await _wait_camera_center(320.0, 0.4, 6.0)
	var cl := _camera.get_screen_center_position()
	_check("camera_left_limit_clamp", ok_left and _approx(cl.x, 320.0, 0.6), "player_x=%.1f center=%s" % [_player.position.x, str(cl)])


func _snapshot_parallax() -> Dictionary:
	var snap := {}
	for path in PARALLAX_PLANES:
		var p := _root.get_node(path) as Parallax2D
		snap[path.get_file()] = p.position.x
	return snap


func _check_parallax_math(tag: String, cam_left: float) -> void:
	var all_ok := true
	var detail := ""
	for path in PARALLAX_PLANES:
		var p := _root.get_node(path) as Parallax2D
		var s: float = float(PARALLAX_PLANES[path])
		var want := _expected_parallax_x(p, cam_left, s)
		var ok := absf(p.position.x - want) <= 1.6
		if not ok:
			all_ok = false
			detail += " %s pos=%.1f want=%.1f;" % [path.get_file(), p.position.x, want]
	_check("parallax_positions_%s" % tag, all_ok, "cam_left=%.1f %s" % [cam_left, detail])


# ---------------------------------------------------------------------------
# 5. Y-sort 渲染遮挡（实机像素差分；headless 跳过）
# ---------------------------------------------------------------------------
func _capture_image() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	return img


func _count_diff(a: Image, b: Image, rect: Rect2i) -> int:
	var n := 0
	var full := Rect2i(Vector2i.ZERO, a.get_size())
	var r := rect.intersection(full)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.03:
				n += 1
	return n


func _test_ysort_render() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP  ysort_render_pixels（headless 无像素输出，逻辑与截图在带显示环境验证）")
		return
	var fog := _root.get_node("ParallaxLayers/L06_LightFog") as Parallax2D
	var fog_autoscroll := fog.autoscroll
	fog.autoscroll = Vector2.ZERO

	# A) 前景路灯：玩家 x=196 站在路灯 01（脚底 y=322）后面 → 灯柱应画在角色之上
	await _place_player(196.0)
	await _wait_camera_center(320.0, 0.02, 4.0)
	await _frames(4)
	var img_front_with := await _capture_image()
	_capture_size = img_front_with.get_size()
	var px_scale := float(_capture_size.x) / 640.0
	var lamp01 := _root.get_node("World_YSort/Prop_lamppost_01") as Node2D
	lamp01.visible = false
	await _frames(3)
	var img_front_without := await _capture_image()
	lamp01.visible = true
	await _frames(2)
	# 角色世界 x 196 → 屏幕 x 196；灯柱世界 x 194..198、y 274..310；角色躯干 y 262..298
	var rect_front := Rect2i(int(193 * px_scale), int(262 * px_scale), int(7 * px_scale), int(40 * px_scale))
	var diff_front := _count_diff(img_front_with, img_front_without, rect_front)
	_check("ysort_front_lamppost_occludes_player", diff_front > 30,
		"diff_px=%d rect=%s capture=%s" % [diff_front, str(rect_front), str(_capture_size)])

	# B) 后景路灯：玩家 x=478 站在路灯 02（脚底 y=280）前面 → 角色应完全盖住灯柱重叠区
	await _place_player(478.0)
	var ok478 := await _wait_camera_center(478.0, 0.02, 5.0)
	await _frames(4)
	var cam_left := _camera.get_screen_center_position().x - 320.0
	var img_back_with := await _capture_image()
	var lamp02 := _root.get_node("World_YSort/Prop_lamppost_02") as Node2D
	lamp02.visible = false
	await _frames(3)
	var img_back_without := await _capture_image()
	lamp02.visible = true
	await _frames(2)
	# 灯柱世界 x 472..478、y 218..280；玩家角色 x 462..494、y 252..300 → 重叠核心 x 472..478, y 260..280
	var rx := int(round((472.0 - cam_left) * px_scale))
	var ry := int(round(260.0 * px_scale))
	var rect_back := Rect2i(rx, ry, int(6 * px_scale), int(20 * px_scale))
	var diff_back := _count_diff(img_back_with, img_back_without, rect_back)
	_check("ysort_back_lamppost_hidden_by_player", ok478 and diff_back <= 2,
		"diff_px=%d rect=%s cam_left=%.1f" % [diff_back, str(rect_back), cam_left])

	# C) 桥前栏杆：玩家 x=1088 在桥面（前栏杆脚底 y=328）后面 → 栏杆压住角色下半身
	await _place_player(1088.0)
	await _wait_camera_center(1088.0, 0.02, 6.0)
	await _frames(4)
	var img_rail_with := await _capture_image()
	var rail_front := _root.get_node("World_YSort/Prop_bridge_rail_front") as Node2D
	rail_front.visible = false
	await _frames(3)
	var img_rail_without := await _capture_image()
	rail_front.visible = true
	await _frames(2)
	# 相机 top-left=768；玩家屏幕 x=320；前栏杆世界 x 988..1188 → 屏幕 220..420；栏杆顶 y=286..328，角色 252..300
	var rail_rect := Rect2i(int((320 - 44) * px_scale), int(288 * px_scale), int(88 * px_scale), int(12 * px_scale))
	var diff_rail := _count_diff(img_rail_with, img_rail_without, rail_rect)
	_check("ysort_front_bridge_rail_occludes_player", diff_rail > 60, "diff_px=%d rect=%s" % [diff_rail, str(rail_rect)])

	fog.autoscroll = fog_autoscroll


# ---------------------------------------------------------------------------
# 6. 截图取证（--shots-dir 指定时）
# ---------------------------------------------------------------------------
func _save_shot(file_name: String) -> void:
	if _shots_dir == "":
		return
	var dir_abs := _shots_dir
	if dir_abs.begins_with("res://"):
		dir_abs = ProjectSettings.globalize_path(dir_abs)
	elif not dir_abs.is_absolute_path():
		dir_abs = ProjectSettings.globalize_path("res://").path_join(dir_abs)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var img := await _capture_image()
	_capture_size = img.get_size()
	var path := dir_abs.path_join(file_name)
	var err := img.save_png(path)
	if err == OK:
		print("SHOT  %s  %dx%d" % [path, img.get_width(), img.get_height()])
	else:
		_check("save_shot_%s" % file_name, false, "err=%d path=%s" % [err, path])


func _capture_screenshots() -> void:
	if _shots_dir == "":
		return
	if DisplayServer.get_name() == "headless":
		print("SKIP  screenshots（headless 无像素输出）")
		return
	var plan := [
		["01_start_left_limit_x150.png", 150.0, 320.0],
		["02_lamppost_front_occlusion_x196.png", 196.0, 320.0],
		["03_mid_x800.png", 800.0, 800.0],
		["04_bridge_front_rail_x1088.png", 1088.0, 1088.0],
		["05_gatehouse_x1730.png", 1730.0, 1600.0],
		["06_right_limit_x1900.png", 1900.0, 1600.0],
	]
	for item in plan:
		await _place_player(float(item[1]))
		var ok := await _wait_camera_center(float(item[2]), 0.25, 6.0)
		await _frames(4)
		print("INFO  shot %s cam_center=%s settled=%s" % [item[0], str(_camera.get_screen_center_position()), str(ok)])
		await _save_shot(str(item[0]))

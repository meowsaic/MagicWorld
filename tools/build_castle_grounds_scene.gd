extends SceneTree
## 构建脚本：读取 assets/castle_grounds/asset_manifest.json，生成独立场景 res://scenes/castle_grounds.tscn。
## 运行：godot --headless --path . --script res://tools/build_castle_grounds_scene.gd
## 说明：生成结果为显式节点树（Parallax2D / Ground / World_YSort(含道具与角色) / 前景 / 光雾），
##       运行时 castle_grounds.gd 会再次按同一份 manifest 套用参数与贴图；正式美术替换 PNG 即可。

const MANIFEST_PATH := "res://assets/castle_grounds/asset_manifest.json"
const ASSET_ROOT := "res://assets/castle_grounds/"
const OUT_SCENE := "res://scenes/castle_grounds.tscn"
const ROOT_SCRIPT := "res://scripts/castle_grounds/castle_grounds.gd"
const PLAYER_SCRIPT := "res://scripts/castle_grounds/player_placeholder.gd"

var _manifest: Dictionary = {}


func _init() -> void:
	var text := FileAccess.get_file_as_string(MANIFEST_PATH)
	_manifest = JSON.parse_string(text)
	if typeof(_manifest) != TYPE_DICTIONARY:
		push_error("Manifest 解析失败: %s" % MANIFEST_PATH)
		quit(1)
		return
	var root := _build_root()
	_set_owner_recursive(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("PackedScene.pack 失败: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, OUT_SCENE)
	if err != OK:
		push_error("保存场景失败: %s err=%d" % [OUT_SCENE, err])
		quit(1)
		return
	print("CASTLE_GROUNDS_SCENE_SAVED %s nodes=%d" % [OUT_SCENE, _count_nodes(root)])
	root.free()
	quit(0)


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n


func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_set_owner_recursive(c, owner)


func _basename(path: String) -> String:
	var parts := path.split("/")
	return parts[parts.size() - 1]


func _vec2(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO


func _build_root() -> Node2D:
	var root := Node2D.new()
	root.name = "CastleGrounds"
	root.set_script(load(ROOT_SCRIPT))

	var parallax_root := Node2D.new()
	parallax_root.name = "ParallaxLayers"
	root.add_child(parallax_root)

	var world: Dictionary = _manifest.get("world", {})
	for layer in _manifest.get("layers", []):
		var kind := str(layer.get("kind", ""))
		match kind:
			"parallax_group":
				var group := Node2D.new()
				group.name = _basename(str(layer.get("node", "ParallaxGroup")))
				parallax_root.add_child(group)
				for plane in layer.get("planes", []):
					var p := _make_parallax(plane)
					p.name = str(plane.get("node", "Plane"))
					group.add_child(p)
					_add_slots(p, plane.get("slots", []))
			"parallax2d":
				var p2 := _make_parallax(layer)
				p2.name = _basename(str(layer.get("node", "Parallax")))
				parallax_root.add_child(p2)
				_add_slots(p2, layer.get("slots", []))
			"world_ground":
				var g := Node2D.new()
				g.name = _basename(str(layer.get("node", "Ground")))
				g.z_index = int(layer.get("z_index", 0))
				root.add_child(g)
				_add_slots(g, layer.get("slots", []))
			"ysort_world":
				var w := Node2D.new()
				w.name = _basename(str(layer.get("node", "World_YSort")))
				w.z_index = int(layer.get("z_index", 0))
				w.y_sort_enabled = true
				root.add_child(w)
				_add_slots(w, layer.get("slots", []))
			"character_ysort":
				var container := root.get_node_or_null(str(layer.get("container", "World_YSort")))
				if container == null:
					push_error("找不到角色容器: %s" % str(layer.get("container", "")))
					continue
				_make_player(layer, container, world)
			_:
				push_error("未知层类型 kind=%s" % kind)
	return root


func _make_parallax(cfg: Dictionary) -> Parallax2D:
	var p := Parallax2D.new()
	p.scroll_scale = _vec2(cfg.get("scroll_scale", [1.0, 1.0]))
	p.repeat_size = _vec2(cfg.get("repeat_size", [0.0, 0.0]))
	p.repeat_times = maxi(1, int(cfg.get("repeat_times", 1)))
	p.autoscroll = _vec2(cfg.get("autoscroll", [0.0, 0.0]))
	p.z_index = int(cfg.get("z_index", 0))
	return p


func _apply_sprite_style(spr: Sprite2D, slot: Dictionary, tex: Texture2D) -> void:
	var size := _vec2(slot.get("size", [float(tex.get_width()), float(tex.get_height())]))
	spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.flip_h = bool(slot.get("flip_h", false))
	match str(slot.get("origin", "top_left")):
		"bottom_center":
			spr.centered = false
			spr.offset = Vector2(-size.x * 0.5, -size.y)
		"center":
			spr.centered = true
			spr.offset = Vector2.ZERO
		_:
			spr.centered = false
			spr.offset = Vector2.ZERO
	spr.position = _vec2(slot.get("position", [0.0, 0.0]))


func _add_slots(parent: Node, slots: Array) -> void:
	for slot in slots:
		var tex_path := ASSET_ROOT + str(slot.get("file", ""))
		var tex := load(tex_path) as Texture2D
		if tex == null:
			push_error("槽位贴图缺失: %s" % tex_path)
			continue
		if slot.has("glow"):
			# 灯具：Node2D 底座 + 本体 Sprite + 加色光晕 Glow
			var rig := Node2D.new()
			rig.name = _basename(str(slot.get("node", "Prop")))
			rig.position = _vec2(slot.get("position", [0.0, 0.0]))
			parent.add_child(rig)

			var body := Sprite2D.new()
			body.name = "Sprite"
			_apply_sprite_style(body, slot, tex)
			body.position = Vector2.ZERO
			rig.add_child(body)

			var glow_cfg: Dictionary = slot.get("glow", {})
			var glow_tex_path := ASSET_ROOT + str(glow_cfg.get("file", slot.get("file", "")))
			var glow_tex := load(glow_tex_path) as Texture2D
			if glow_tex != null:
				var glow := Sprite2D.new()
				glow.name = str(glow_cfg.get("node", "Glow"))
				glow.texture = glow_tex
				glow.centered = true
				glow.offset = Vector2.ZERO
				glow.position = _vec2(glow_cfg.get("position", [0.0, -57.0]))
				glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				if str(glow_cfg.get("blend", "")) == "add":
					var mat := CanvasItemMaterial.new()
					mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
					glow.material = mat
				rig.add_child(glow)
		else:
			var spr := Sprite2D.new()
			spr.name = _basename(str(slot.get("node", "Slot")))
			_apply_sprite_style(spr, slot, tex)
			parent.add_child(spr)


func _make_player(layer: Dictionary, parent: Node, world: Dictionary) -> void:
	var player := CharacterBody2D.new()
	player.name = _basename(str(layer.get("node", "Player")))
	player.set_script(load(PLAYER_SCRIPT))
	var start_arr: Array = layer.get("start", [150.0, 300.0])
	var start := Vector2(float(start_arr[0]), float(start_arr[1]))
	player.set("move_speed", float(layer.get("speed", 88.0)))
	player.set("min_x", float(layer.get("min_x", 20.0)))
	player.set("max_x", float(layer.get("max_x", 1900.0)))
	player.set("walk_line_y", float(layer.get("walk_line_y", start.y)))
	player.set("start_position", start)
	player.set("walk_frame_time", float(layer.get("walk_frame_time", 0.12)))
	player.set("frame_count", int(layer.get("frames", 4)))
	player.position = start
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	parent.add_child(player)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	var tex := load(ASSET_ROOT + str(layer.get("file", ""))) as Texture2D
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	var frame_size := _vec2(layer.get("frame_size", [32.0, 48.0]))
	sprite.offset = Vector2(-frame_size.x * 0.5, -frame_size.y)
	sprite.hframes = maxi(1, int(layer.get("frames", 4)))
	sprite.vframes = 1
	sprite.frame = 0
	player.add_child(sprite)

	var shape := CollisionShape2D.new()
	shape.name = "FootShape"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	player.add_child(shape)

	var limits: Dictionary = world.get("camera_limits", {})
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position = Vector2.ZERO
	cam.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	cam.ignore_rotation = true
	cam.enabled = true
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.limit_left = int(limits.get("left", 0))
	cam.limit_top = int(limits.get("top", 0))
	cam.limit_right = int(limits.get("right", 1920))
	cam.limit_bottom = int(limits.get("bottom", 360))
	cam.limit_smoothed = false
	player.add_child(cam)

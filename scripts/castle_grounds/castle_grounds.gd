extends Node2D
## 城堡外场地独立场景根（夜间占位分层版）。
## 职责：读取 asset_manifest.json，把每层视差参数与每个槽位贴图套用到场景节点；
## 独立运行时屏蔽旧垂直切片的全局 UI 叠层（不修改任何旧场景/旧脚本）。
## 自测入口：godot --path . res://scenes/castle_grounds.tscn -- --castle-selftest [--shots-dir=<dir>]

const MANIFEST_PATH := "res://assets/castle_grounds/asset_manifest.json"
const ASSET_ROOT := "res://assets/castle_grounds/"

@onready var _player: CharacterBody2D = $World_YSort/Player

var _manifest: Dictionary = {}
var _load_errors: PackedStringArray = []


func _ready() -> void:
	_suppress_legacy_overlays()
	_manifest = _load_manifest()
	_apply_manifest(_manifest)
	var args := OS.get_cmdline_user_args()
	if args.has("--castle-selftest"):
		var tester: Node = load("res://tests/castle_grounds_selftest.gd").new()
		add_child(tester)
		await tester.run(self, _get_arg(args, "--shots-dir"))


## 旧切片的 UIRoot 作为 Autoload 会随项目一起加载（准星/暂停菜单/隐藏鼠标）。
## 独立运行本场景时将其隐藏并停止输入处理；垂直切片主场景不受任何影响。
func _suppress_legacy_overlays() -> void:
	var ui := get_node_or_null("/root/UIRoot")
	if ui == null:
		return
	ui.set_process(false)
	ui.set_process_input(false)
	ui.set_process_unhandled_input(false)
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	for child in ui.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _load_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_error("城堡外场地: 找不到资产清单 %s" % MANIFEST_PATH)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("城堡外场地: 资产清单 JSON 解析失败 %s" % MANIFEST_PATH)
		return {}
	return parsed


func _apply_manifest(manifest: Dictionary) -> void:
	for layer in manifest.get("layers", []):
		var kind := str(layer.get("kind", ""))
		match kind:
			"parallax_group":
				var group_path := str(layer.get("node", ""))
				for plane in layer.get("planes", []):
					var plane_node := get_node_or_null("%s/%s" % [group_path, str(plane.get("node", ""))])
					_apply_parallax(plane_node, plane)
					_apply_slots(plane_node, plane.get("slots", []))
			"parallax2d":
				var p := get_node_or_null(str(layer.get("node", "")))
				_apply_parallax(p, layer)
				_apply_slots(p, layer.get("slots", []))
			"world_ground":
				var g := get_node_or_null(str(layer.get("node", "")))
				if g == null:
					_load_errors.append("缺少地面层节点 %s" % str(layer.get("node", "")))
					continue
				if g is CanvasItem:
					(g as CanvasItem).z_index = int(layer.get("z_index", 0))
				_apply_slots(g, layer.get("slots", []))
			"ysort_world":
				var w := get_node_or_null(str(layer.get("node", "")))
				if w == null:
					_load_errors.append("缺少 Y-sort 层节点 %s" % str(layer.get("node", "")))
					continue
				if w is CanvasItem:
					(w as CanvasItem).z_index = int(layer.get("z_index", 0))
				_apply_slots(w, layer.get("slots", []))
			"character_ysort":
				_apply_character(layer)
			_:
				_load_errors.append("未知层类型 kind=%s id=%s" % [kind, str(layer.get("id", ""))])


func _apply_parallax(node: Node, cfg: Dictionary) -> void:
	if node == null:
		_load_errors.append("缺少视差节点 %s" % str(cfg.get("node", "")))
		return
	if node is Parallax2D:
		var p := node as Parallax2D
		p.scroll_scale = _vec2(cfg.get("scroll_scale", [1.0, 1.0]))
		p.repeat_size = _vec2(cfg.get("repeat_size", [0.0, 0.0]))
		p.repeat_times = maxi(1, int(cfg.get("repeat_times", 1)))
		p.autoscroll = _vec2(cfg.get("autoscroll", [0.0, 0.0]))
	else:
		_load_errors.append("节点不是 Parallax2D: %s" % node.name)
	if node is CanvasItem:
		(node as CanvasItem).z_index = int(cfg.get("z_index", 0))


func _apply_slots(container: Node, slots: Array) -> void:
	if container == null:
		return
	for slot in slots:
		var rel := str(slot.get("node", ""))
		var node := container.get_node_or_null(rel)
		if node == null:
			_load_errors.append("缺少槽位节点 %s/%s" % [container.name, rel])
			continue
		var tex_path := ASSET_ROOT + str(slot.get("file", ""))
		var tex := load(tex_path) as Texture2D
		if tex == null:
			_load_errors.append("槽位贴图缺失 %s" % tex_path)
			continue
		var size := _vec2(slot.get("size", [float(tex.get_width()), float(tex.get_height())]))
		var pos := _vec2(slot.get("position", [0.0, 0.0]))
		var origin := str(slot.get("origin", "top_left"))
		var flip_h := bool(slot.get("flip_h", false))

		if slot.has("glow"):
			# 灯具：Node2D 底座 + Sprite 本体 + Glow 加色光晕
			var body := node.get_node_or_null("Sprite") as Sprite2D
			if body == null:
				_load_errors.append("灯具缺少 Sprite 子节点 %s/%s" % [container.name, rel])
				continue
			_style_sprite(body, tex, size, origin, flip_h)
			node.position = pos
			_apply_glow(node, slot.get("glow", {}), tex_path)
		elif node is Sprite2D:
			_style_sprite(node as Sprite2D, tex, size, origin, flip_h)
			node.position = pos
		else:
			_load_errors.append("槽位节点不是 Sprite2D: %s/%s" % [container.name, rel])


func _style_sprite(sprite: Sprite2D, tex: Texture2D, size: Vector2, origin: String, flip_h: bool) -> void:
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = flip_h
	match origin:
		"bottom_center":
			sprite.centered = false
			sprite.offset = Vector2(-size.x * 0.5, -size.y)
		"center":
			sprite.centered = true
			sprite.offset = Vector2.ZERO
		_:
			sprite.centered = false
			sprite.offset = Vector2.ZERO


func _apply_glow(rig: Node, glow_cfg: Dictionary, fallback_tex_path: String) -> void:
	var glow := rig.get_node_or_null(str(glow_cfg.get("node", "Glow"))) as Sprite2D
	if glow == null:
		_load_errors.append("灯具缺少光晕节点 %s/Glow" % rig.name)
		return
	var glow_tex_path := ASSET_ROOT + str(glow_cfg.get("file", "")) if glow_cfg.has("file") else fallback_tex_path
	var glow_tex := load(glow_tex_path) as Texture2D
	if glow_tex == null:
		_load_errors.append("光晕贴图缺失 %s" % glow_tex_path)
		return
	glow.texture = glow_tex
	glow.centered = true
	glow.offset = Vector2.ZERO
	glow.position = _vec2(glow_cfg.get("position", [0.0, -57.0]))
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if glow.material == null and str(glow_cfg.get("blend", "")) == "add":
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat


func _apply_character(layer: Dictionary) -> void:
	var player := get_node_or_null(str(layer.get("node", "")))
	if player == null:
		_load_errors.append("缺少角色节点 %s" % str(layer.get("node", "")))
		return
	var sprite := player.get_node_or_null("Sprite") as Sprite2D
	var tex_path := ASSET_ROOT + str(layer.get("file", ""))
	var tex := load(tex_path) as Texture2D
	if sprite == null or tex == null:
		_load_errors.append("角色精灵或贴图缺失 %s" % tex_path)
		return
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.hframes = maxi(1, int(layer.get("frames", 4)))
	sprite.vframes = 1
	sprite.frame = 0
	var frame_size := _vec2(layer.get("frame_size", [32.0, 48.0]))
	sprite.offset = Vector2(-frame_size.x * 0.5, -frame_size.y)
	if player.has_method("apply_config"):
		player.apply_config(layer)
	else:
		_load_errors.append("角色脚本缺少 apply_config: %s" % player.name)


func _vec2(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO


func _get_arg(args: PackedStringArray, key: String) -> String:
	for i in args.size():
		if args[i] == key and i + 1 < args.size():
			return args[i + 1]
		if args[i].begins_with(key + "="):
			return args[i].substr(key.length() + 1)
	return ""


# ---------------------------------------------------------------------------
# 供自测/调试读取
# ---------------------------------------------------------------------------

func get_manifest() -> Dictionary:
	return _manifest


func get_load_errors() -> PackedStringArray:
	return _load_errors


func get_player() -> CharacterBody2D:
	return _player

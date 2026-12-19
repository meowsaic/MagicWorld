extends SceneTree
## 构建脚本：生成 TileSet 资源与 res://scenes/gryffindor_common_room.tscn。
## 运行：godot --headless --path . --script res://tools/build_scene.gd

const PACK := "res://assets/gryffindor_v2_1/"
const GEN := "res://assets/generated/"
const TILESET_DIR := "res://resources/tilesets/"
const SCENE_PATH := "res://scenes/gryffindor_common_room.tscn"

const ROW_DEFS := [
	["1", "背景", "Background"],
	["2", "建筑", "Architecture"],
	["3", "家具", "Furniture"],
	["4", "角色", "Characters"],
	["5", "前景", "Foreground"],
	["6", "光效", "Lighting"],
	["7", "UI", "界面"],
]

const COLOR_GOLD := Color(0.909804, 0.756863, 0.439216)   # #e8c170
const COLOR_TEXT := Color(0.905882, 0.835294, 0.701961)   # #e7d5b3
const COLOR_MUTED := Color(0.505882, 0.592157, 0.592157)  # #819796
const COLOR_LINE := Color(0.223529, 0.290196, 0.313725)   # #394a50
const COLOR_ON := Color(0.458824, 0.635294, 0.262745)     # #75a743
const COLOR_NAVY := Color(0.0901961, 0.12549, 0.219608)   # #172038
const COLOR_AMBER := Color(0.870588, 0.619608, 0.254902)  # #de9e41

var _assets: Dictionary = {}


func _init() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PACK + "manifest.json"))
	for a in manifest["assets"]:
		_assets[str(a["id"])] = a

	var wall_tileset := _build_tileset("wall_tileset_pack16", PACK + "tiles/gryf_tileset_16x16.png", 4, 4)
	var floor_tileset := _build_tileset("floor_tileset_arc04", GEN + "arc04_floor_atlas_640x128.png", 40, 8)
	var rug_tileset := _build_tileset("rug_tileset_arc05", GEN + "arc05_rug_atlas_336x96.png", 21, 6)

	var root := _build_scene(wall_tileset, floor_tileset, rug_tileset)
	_set_owner_recursive(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("PackedScene.pack 失败: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, SCENE_PATH)
	if err != OK:
		push_error("保存场景失败: %d" % err)
		quit(1)
		return
	print("SCENE_SAVED %s nodes=%d" % [SCENE_PATH, _count_nodes(root)])
	root.free()
	quit(0)


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n


func _build_tileset(res_name: String, texture_path: String, cols: int, rows: int) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	var src := TileSetAtlasSource.new()
	src.texture = load(texture_path)
	src.texture_region_size = Vector2i(16, 16)
	for r in rows:
		for c in cols:
			src.create_tile(Vector2i(c, r))
	ts.add_source(src, 0)
	var path := TILESET_DIR + res_name + ".tres"
	var err := ResourceSaver.save(ts, path)
	if err != OK:
		push_error("保存 TileSet 失败: %s err=%d" % [path, err])
	return load(path) as TileSet


func _make_sprite(asset_id: String, node_name: String, parent: Node) -> Sprite2D:
	var a: Dictionary = _assets[asset_id]
	var spr := Sprite2D.new()
	spr.name = node_name
	spr.texture = load(PACK + str(a["file"]))
	spr.centered = false
	var apx: Array = a["anchor_px_in_image"]
	spr.offset = Vector2(-float(apx[0]), -float(apx[1]))
	var ac: Array = a["anchor_canvas"]
	spr.position = Vector2(float(ac[0]), float(ac[1]))
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(spr)
	return spr


func _make_child_sprite(asset_id: String, node_name: String, parent_sprite: Sprite2D, parent_asset_id: String) -> Sprite2D:
	var spr := _make_sprite(asset_id, node_name, parent_sprite)
	var pac: Array = _assets[parent_asset_id]["anchor_canvas"]
	var ac: Array = _assets[asset_id]["anchor_canvas"]
	spr.position = Vector2(float(ac[0]) - float(pac[0]), float(ac[1]) - float(pac[1]))
	return spr


func _make_tilemap_layer(node_name: String, tileset: TileSet, pos: Vector2) -> TileMapLayer:
	var tm := TileMapLayer.new()
	tm.name = node_name
	tm.tile_set = tileset
	tm.position = pos
	tm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return tm


func _build_scene(wall_tileset: TileSet, floor_tileset: TileSet, rug_tileset: TileSet) -> Node2D:
	var root := Node2D.new()
	root.name = "格兰芬多休息室"
	root.set_script(load("res://scripts/main.gd"))

	# ---------------- 01 背景 ----------------
	var layer1 := Node2D.new()
	layer1.name = "Layer1_背景"
	layer1.z_index = -30
	root.add_child(layer1)

	var sky := Sprite2D.new()
	sky.name = "夜空背景_640x360"
	sky.texture = load(GEN + "night_sky_bg_640x360.png")
	sky.centered = false
	sky.position = Vector2.ZERO
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer1.add_child(sky)
	_make_sprite("WIN-04", "WIN-04_月亮夜空", layer1)

	# ---------------- 02 建筑 ----------------
	var layer2 := Node2D.new()
	layer2.name = "Layer2_建筑"
	layer2.z_index = -20
	root.add_child(layer2)

	# 砖墙 TileMapLayer（资产包 gryf_tileset_16x16.png，40×14 格，确定性子集分布）
	var brick := _make_tilemap_layer("TileMapLayer_砖墙", wall_tileset, Vector2.ZERO)
	layer2.add_child(brick)
	_fill_brick_wall(brick)

	# 木墙裙 TileMapLayer（ARC-03 的 16px 模块瓦片：top + panel，40×2 格，y=212）
	var wainscot := _make_tilemap_layer("TileMapLayer_木墙裙", wall_tileset, Vector2(0, 212))
	layer2.add_child(wainscot)
	for c in 40:
		wainscot.set_cell(Vector2i(c, 0), 0, Vector2i(0, 2))
		wainscot.set_cell(Vector2i(c, 1), 0, Vector2i(1, 2))

	# 地面 TileMapLayer（ARC-04 地板图集，40×8 格，y=244）
	var floor_tm := _make_tilemap_layer("TileMapLayer_地面", floor_tileset, Vector2(0, 244))
	layer2.add_child(floor_tm)
	for r in 8:
		for c in 40:
			floor_tm.set_cell(Vector2i(c, r), 0, Vector2i(c, r))

	_make_sprite("WIN-03", "WIN-03_三联拱窗", layer2)
	_make_sprite("WIN-01", "WIN-01_左圆窗", layer2)
	_make_sprite("WIN-02", "WIN-02_右圆窗", layer2)
	_make_sprite("PROP-01", "PROP-01_左狮旗", layer2)
	_make_sprite("PROP-02", "PROP-02_中狮旗", layer2)
	_make_sprite("PROP-03", "PROP-03_右狮旗", layer2)

	# ---------------- Y-sort 世界（03 家具 + 04 角色 共用一个排序空间）----------------
	var world := Node2D.new()
	world.name = "YSort_World"
	world.y_sort_enabled = true
	root.add_child(world)

	var layer3 := Node2D.new()
	layer3.name = "Layer3_家具"
	layer3.y_sort_enabled = true
	world.add_child(layer3)

	# 地毯 TileMapLayer（ARC-05 地毯图集，21×6 格，原点与 ARC-05 placement 对齐）
	var rug_tm := _make_tilemap_layer("TileMapLayer_地毯", rug_tileset, Vector2(156, 263))
	layer3.add_child(rug_tm)
	for r in 6:
		for c in 21:
			rug_tm.set_cell(Vector2i(c, r), 0, Vector2i(c, r))

	# 壁炉组：FUR-01 本体（锚点即 Y-sort 脚底线 y=244）+ 子节点炉台/炉火
	var fireplace := _make_sprite("FUR-01", "FUR-01_壁炉主体", layer3)
	_make_child_sprite("FUR-02", "FUR-02_壁炉台", fireplace, "FUR-01")
	_make_child_sprite("FUR-03", "FUR-03_炉火", fireplace, "FUR-01")
	_make_sprite("ARC-06", "ARC-06_炉前石板", layer3)
	_make_sprite("FUR-04", "FUR-04_左书架", layer3)
	_make_sprite("FUR-05", "FUR-05_右书架", layer3)

	# 沙发 + 黑猫（猫叠于右坐垫，作为沙发子节点随沙发一起参与 Y-sort）
	var sofa := _make_sprite("FUR-07", "FUR-07_沙发", layer3)
	_make_child_sprite("PROP-26", "PROP-26_睡猫", sofa, "FUR-07")
	_make_sprite("FUR-10", "FUR-10_扶手椅", layer3)
	_make_sprite("FUR-13", "FUR-13_茶几", layer3)

	# ---------------- 04 角色 ----------------
	var layer4 := Node2D.new()
	layer4.name = "Layer4_角色"
	layer4.y_sort_enabled = true
	world.add_child(layer4)

	var character := Node2D.new()
	character.name = "占位角色"
	character.position = Vector2(232, 294)
	character.set_script(load("res://scripts/placeholder_character.gd"))
	layer4.add_child(character)

	var char_sprite := Sprite2D.new()
	char_sprite.name = "Sprite"
	char_sprite.texture = load(GEN + "placeholder_student_32x48_4f.png")
	char_sprite.centered = false
	char_sprite.offset = Vector2(-16, -48)
	char_sprite.hframes = 4
	char_sprite.vframes = 1
	char_sprite.frame = 0
	char_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	character.add_child(char_sprite)

	# ---------------- 05 前景 ----------------
	var layer5 := Node2D.new()
	layer5.name = "Layer5_前景"
	layer5.z_index = 20
	root.add_child(layer5)
	_make_sprite("PLANT-01", "PLANT-01_前景大叶盆栽", layer5)

	# ---------------- 06 光效 ----------------
	# 说明：资产包 FX-01/02 为二值 Alpha 的预混合不透明光带（manifest 注明勿 additive/screen）。
	# 若按 1–7 编号叠在角色之上，光带会完全遮挡角色；故渲染 z 置于建筑之上、家具/角色之下，
	# 既保留光带打在石墙/地板上的原貌，又保证角色可全程可见；编号与面板顺序仍按规格 1–7。
	var layer6 := Node2D.new()
	layer6.name = "Layer6_光效"
	layer6.z_index = -10
	root.add_child(layer6)
	_make_sprite("FX-01", "FX-01_右侧玫瑰窗光柱", layer6)
	_make_sprite("FX-02", "FX-02_中央月光柱", layer6)
	var fx3 := _make_sprite("FX-03", "FX-03_壁炉暖光分区参考_默认隐藏", layer6)
	fx3.visible = false
	fx3.set_meta("reference_only", true)

	# ---------------- 固定单屏相机 ----------------
	var cam := Camera2D.new()
	cam.name = "Camera_固定单屏"
	cam.position = Vector2(320, 180)
	cam.enabled = true
	cam.position_smoothing_enabled = false
	root.add_child(cam)

	# ---------------- 07 UI ----------------
	var layer7 := CanvasLayer.new()
	layer7.name = "Layer7_UI"
	layer7.layer = 10
	root.add_child(layer7)
	_build_ui(layer7)

	return root


func _fill_brick_wall(brick: TileMapLayer) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241219
	for r in 14:
		for c in 40:
			var cx := c * 16
			var warm := (cx >= 35 and cx <= 145 and r >= 9) or (cx >= 204 and cx <= 412 and r >= 10)
			var pick := 0
			if warm:
				var roll := rng.randf()
				pick = 4 if roll < 0.5 else (5 if roll < 0.7 else 3)
			else:
				var roll2 := rng.randf()
				if roll2 < 0.6:
					pick = 0
				elif roll2 < 0.8:
					pick = 3
				elif roll2 < 0.9:
					pick = 1
				else:
					pick = 2
			var atlas := Vector2i(pick % 4, 0) if pick < 4 else Vector2i(pick - 4, 1)
			brick.set_cell(Vector2i(c, r), 0, atlas)


func _make_label(text: String, font_size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_separator() -> ColorRect:
	var line := ColorRect.new()
	line.name = "分隔线"
	line.color = COLOR_LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _build_ui(layer7: CanvasLayer) -> void:
	var font: Font = load(GEN + "ui_font_cn.otf")

	var ui_root := Control.new()
	ui_root.name = "UI_Root"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer7.add_child(ui_root)

	# 底部操作提示条
	var hint_sb := StyleBoxFlat.new()
	hint_sb.bg_color = Color(COLOR_NAVY.r, COLOR_NAVY.g, COLOR_NAVY.b, 0.72)
	hint_sb.content_margin_left = 6
	hint_sb.content_margin_right = 6
	hint_sb.content_margin_top = 2
	hint_sb.content_margin_bottom = 2
	var hint := PanelContainer.new()
	hint.name = "操作提示"
	hint.add_theme_stylebox_override("panel", hint_sb)
	hint.anchor_left = 0.0
	hint.anchor_top = 1.0
	hint.anchor_right = 0.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 6
	hint.offset_top = -25
	hint.offset_right = 296
	hint.offset_bottom = -5
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hint)
	var hint_label := _make_label("A/D 移动　·　F1 图层面板　·　1–7 开关图层　·　R 复位", 9, Color(0.658824, 0.709804, 0.698039), font)
	hint_label.name = "HintLabel"
	hint.add_child(hint_label)

	# F1 图层控制面板
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(COLOR_NAVY.r, COLOR_NAVY.g, COLOR_NAVY.b, 0.92)
	panel_sb.border_color = COLOR_AMBER
	panel_sb.border_width_left = 1
	panel_sb.border_width_right = 1
	panel_sb.border_width_top = 1
	panel_sb.border_width_bottom = 1
	panel_sb.set_corner_radius_all(0)
	var panel := PanelContainer.new()
	panel.name = "图层控制面板"
	panel.add_theme_stylebox_override("panel", panel_sb)
	panel.set_script(load("res://scripts/layer_panel.gd"))
	panel.anchor_left = 1.0
	panel.anchor_top = 0.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -214
	panel.offset_top = 8
	panel.offset_right = -8
	panel.offset_bottom = 192
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(panel)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var title := _make_label("格兰芬多休息室", 12, COLOR_GOLD, font)
	title.name = "Title"
	vbox.add_child(title)

	var subtitle := _make_label("图层面板 · F1", 8, COLOR_MUTED, font)
	subtitle.name = "Subtitle"
	vbox.add_child(subtitle)

	var sep_top := _make_separator()
	vbox.add_child(sep_top)

	var rows := VBoxContainer.new()
	rows.name = "LayerRows"
	rows.add_theme_constant_override("separation", 1)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(rows)

	for i in ROW_DEFS.size():
		var def: Array = ROW_DEFS[i]
		var row := HBoxContainer.new()
		row.name = "Row%d" % (i + 1)
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(row)

		var name_label := _make_label("%s  %s  %s" % [def[0], def[1], def[2]], 10, COLOR_TEXT, font)
		name_label.name = "Name"
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var state_label := _make_label("开", 10, COLOR_ON, font)
		state_label.name = "State"
		state_label.custom_minimum_size = Vector2(18, 0)
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(state_label)

	var sep_bottom := _make_separator()
	vbox.add_child(sep_bottom)

	var footer := _make_label("1–7 开关图层 · R 复位 · F1 关闭", 8, COLOR_MUTED, font)
	footer.name = "Footer"
	vbox.add_child(footer)


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		_set_owner_recursive(child, owner_root)

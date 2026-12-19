extends RoomBase
## 第一段：休息室（640×360，固定相机）——安全区、读信、取杖、门防呆。

var _wand_sprite: Sprite2D
var _letter_sprite: Sprite2D
var _wand_cue: CueView
var _letter_cue: CueView
var _cat_cue: CueView
var _fire_cue: CueView


func _build() -> void:
	# ---------------- Layer1 背景 ----------------
	add_sprite(layer1_bg, GEN + "night_sky_bg_640x360.png", Vector2.ZERO, "夜空背景_640x360")
	add_sprite(layer1_bg, V21 + "windows/win04_gryf_moon_sky_59x56.png", Vector2(281, 32), "WIN-04_月亮夜空")

	# ---------------- Layer2 建筑 ----------------
	var brick := make_tile_layer("TileMapLayer_砖墙", WALL_TILESET)
	layer2_arch.add_child(brick)
	fill_wall_grid(brick, 40, 14, 20241219, "after_fire")
	var wainscot := make_tile_layer("TileMapLayer_木墙裙", WALL_TILESET, Vector2(0, 212))
	layer2_arch.add_child(wainscot)
	fill_wainscot(wainscot, 40)
	var floor_tm := make_tile_layer("TileMapLayer_地面", FLOOR_TILESET, Vector2(0, 244))
	layer2_arch.add_child(floor_tm)
	fill_floor_grid(floor_tm, 40)

	add_sprite(layer2_arch, V21 + "windows/win03_gryf_gothic_triptych_213x166.png", Vector2(204, 21), "WIN-03_三联拱窗")
	add_sprite(layer2_arch, V21 + "windows/win01_gryf_rose_window_left_91x91.png", Vector2(45, 41), "WIN-01_左圆窗")
	add_sprite(layer2_arch, V21 + "windows/win02_gryf_rose_window_right_91x91.png", Vector2(463, 41), "WIN-02_右圆窗")
	add_sprite(layer2_arch, V21 + "props/prop01_gryf_banner_left_50x49.png", Vector2(156, 16), "PROP-01_左狮旗")
	add_sprite(layer2_arch, V21 + "props/prop02_gryf_banner_middle_48x101.png", Vector2(410, 35), "PROP-02_中狮旗")
	add_sprite(layer2_arch, V21 + "props/prop03_gryf_banner_right_48x47.png", Vector2(566, 15), "PROP-03_右狮旗")
	# 右侧新增走廊门 E1 (580,132)-(636,244)
	add_sprite(layer2_arch, SLICE + "props/prop_door_oak_56x112.png", Vector2(580, 132), "Door_走廊门")

	# ---------------- Layer3 家具 ----------------
	var rug := make_tile_layer("TileMapLayer_地毯", RUG_TILESET, Vector2(156, 263))
	layer3_furniture.add_child(rug)
	for r in 6:
		for c in 21:
			rug.set_cell(Vector2i(c, r), 0, Vector2i(c, r))

	# 壁炉区（沿用 v2.1 坐标）
	add_sprite(layer3_furniture, V21 + "props/fur01_gryf_fireplace_body_113x118.png", Vector2(35, 127), "FUR-01_壁炉主体")
	add_sprite(layer3_furniture, V21 + "props/fur02_gryf_mantel_131x19.png", Vector2(25, 163), "FUR-02_壁炉台")
	add_sprite(layer3_furniture, V21 + "props/fur03_gryf_fire_52x25.png", Vector2(65, 217), "FUR-03_炉火")
	add_sprite(layer3_furniture, V21 + "tiles/arc06_gryf_hearth_109x15.png", Vector2(38, 241), "ARC-06_炉前石板")
	add_sprite(layer3_furniture, V21 + "props/fur04_gryf_bookcase_left_55x161.png", Vector2(150, 85), "FUR-04_左书架")
	add_sprite(layer3_furniture, V21 + "props/fur07_gryf_sofa_165x90.png", Vector2(238, 202), "FUR-07_沙发")
	add_sprite(layer3_furniture, V21 + "props/prop26_gryf_cat_sleeping_39x24.png", Vector2(326, 235), "PROP-26_睡猫")
	add_sprite(layer3_furniture, V21 + "props/fur10_gryf_armchair_85x93.png", Vector2(466, 197), "FUR-10_扶手椅")
	add_sprite(layer3_furniture, V21 + "props/fur13_gryf_coffee_table_113x43.png", Vector2(290, 270), "FUR-13_茶几")

	# 诺拉的信（茶几桌面）
	_letter_sprite = add_sprite(layer3_furniture, GEN_SLICE + "prop_letter_14x10.png", Vector2(360, 272), "Letter_诺拉的信")
	# 练习魔杖（壁炉台承物面）
	_wand_sprite = add_sprite(layer3_furniture, GEN_SLICE + "prop_wand_22x6.png", Vector2(84, 155), "Wand_练习魔杖")

	# ---------------- Layer6 光效 ----------------
	add_sprite(layer6_light, V21 + "light/fx01_gryf_beam_right_rose_200x296.png", Vector2(337, 64), "FX-01_右侧玫瑰窗光柱")
	add_sprite(layer6_light, V21 + "light/fx02_gryf_beam_center_moon_177x310.png", Vector2(148, 50), "FX-02_中央月光柱")

	# 常驻世界线索（暖白微光，2.4s 呼吸）
	_letter_cue = _make_spark(Vector2(367, 266), 2.4)
	_wand_cue = _make_spark(Vector2(95, 146), 2.4)
	_cat_cue = _make_spark(Vector2(345, 228), 2.6)
	_fire_cue = _make_spark(Vector2(90, 206), 2.0)

	# ---------------- 碰撞边界 ----------------
	add_boundary_walls(640.0)

	# ---------------- 交互物 ----------------
	make_interactable({
		"id": "common_note", "action": Interactable.Action.READ_NOTE,
		"prompt": "prompt.read_note", "x": 367.0, "radius": 48.0,
		"note_kind": "note", "anchor": Vector2(367, 244),
	})
	make_interactable({
		"id": "common_wand", "action": Interactable.Action.PICKUP_WAND,
		"prompt": "prompt.pick_wand", "x": 95.0, "radius": 48.0,
		"hide_prompt_flag": "has_wand", "disable_flag": "has_wand",
		"priority": 10.0, "anchor": Vector2(95, 138),
	})
	make_interactable({
		"id": "common_cat", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.pet_cat", "x": 340.0, "radius": 44.0,
		"inspect": "common.cat.inspect", "anchor": Vector2(345, 220),
	})
	make_interactable({
		"id": "common_fire", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.watch_fire", "x": 90.0, "radius": 48.0,
		"inspect": "common.fire.inspect", "anchor": Vector2(90, 126),
	})
	make_interactable({
		"id": "common_door", "action": Interactable.Action.TRANSITION,
		"prompt": "prompt.go_corridor", "x": 608.0, "radius": 56.0,
		"target_room": "corridor", "target_spawn": "from_common_room",
		"required_flag": "has_wand", "blocked_text": "common.door.no_wand",
		"anchor": Vector2(608, 116),
	})


func _make_spark(pos: Vector2, period: float) -> CueView:
	var cue := CueView.new()
	cue.mode = "spark"
	cue.cue_color = Color("#e7d5b3")
	cue.period_s = period
	cue.position = pos
	add_child(cue)
	return cue


func _on_room_flag_changed(id: StringName, value: Variant) -> void:
	if id == &"has_wand":
		_wand_sprite.visible = not bool(value)
		_wand_cue.visible = not bool(value)
	elif id == &"read_note":
		_letter_cue.visible = not bool(value)


func _apply_room_state() -> void:
	var has_wand := GameState.has_flag(&"has_wand")
	_wand_sprite.visible = not has_wand
	_wand_cue.visible = not has_wand
	_letter_cue.visible = not GameState.has_flag(&"read_note")

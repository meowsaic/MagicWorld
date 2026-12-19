extends RoomBase
## 第四段：旧灯室（640×360，固定相机）——诺拉对话、长明灯收尾、灯架 8 盏依次点亮、结算卡。

const SHELF_POS := Vector2(356, 150)
const SHELF_SLOTS := [
	Vector2(16, 40), Vector2(32, 40), Vector2(48, 40),
	Vector2(16, 73), Vector2(32, 73), Vector2(48, 73),
	Vector2(23, 106), Vector2(41, 106),
]

var _nora_root: Node2D
var _nora: FrameAnim
var _nora_idle_frames: Array = []
var _nora_talk_frames: Array = []
var _lamp_unlit: Sprite2D
var _lamp_lit: Sprite2D
var _shelf_unlit: Sprite2D
var _shelf_lamps: Array[Sprite2D] = []
var _warm_fx: Array[Node] = []
var _shelf_cue: CueView
var _target_cp4: SpellTarget
var _ending_playing: bool = false


func _build() -> void:
	# ---------------- Layer2 建筑 ----------------
	var brick := make_tile_layer("TileMapLayer_砖墙", WALL_TILESET)
	layer2_arch.add_child(brick)
	fill_wall_grid(brick, 40, 14, 20241222, "warm_mix")
	var wainscot := make_tile_layer("TileMapLayer_木墙裙", WALL_TILESET, Vector2(0, 212))
	layer2_arch.add_child(wainscot)
	fill_wainscot(wainscot, 40)
	var floor_tm := make_tile_layer("TileMapLayer_地面", FLOOR_TILESET, Vector2(0, 244))
	layer2_arch.add_child(floor_tm)
	fill_floor_grid(floor_tm, 40)
	add_sprite(layer2_arch, V21 + "windows/win01_gryf_rose_window_left_91x91.png", Vector2(275, 41), "WIN-01_高窗")
	add_sprite(layer2_arch, SLICE + "props/prop_door_oak_56x112.png", Vector2(24, 132), "Door_回暗道")

	# ---------------- Layer3 家具 / 角色 ----------------
	var rug := make_tile_layer("TileMapLayer_地毯", RUG_TILESET, Vector2(156, 263))
	layer3_furniture.add_child(rug)
	for r in 6:
		for c in 21:
			rug.set_cell(Vector2i(c, r), 0, Vector2i(c, r))

	add_sprite(layer3_furniture, V21 + "props/fur10_gryf_armchair_85x93.png", Vector2(108, 197), "FUR-10_扶手椅")
	add_sprite(layer3_furniture, V21 + "props/fur13_gryf_coffee_table_113x43.png", Vector2(224, 270), "FUR-13_工作台")
	# 工作台小烛（唯一暖色）
	add_anim(layer3_furniture, SliceFx.flame_frames(), Vector2(292, 252), 9.0, true, "Workbench_Candle")

	# 灯架柜 E14 + 8 盏小灯叠层（初始全灭）
	_shelf_unlit = add_sprite(layer3_furniture, SLICE + "props/prop_lamp_shelf_64x140.png", SHELF_POS, "LampShelf")
	var lamp_tex := load(SLICE + "props/prop_lamp_small_lit_10x12.png") as Texture2D
	for i in SHELF_SLOTS.size():
		var slot: Vector2 = SHELF_SLOTS[i]
		var spr := Sprite2D.new()
		spr.name = "ShelfLamp_%d" % (i + 1)
		spr.texture = lamp_tex
		spr.centered = false
		spr.position = Vector2(SHELF_POS.x + slot.x - 5.0, SHELF_POS.y + slot.y - 12.0)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.visible = false
		layer3_furniture.add_child(spr)
		_shelf_lamps.append(spr)
	_shelf_cue = CueView.new()
	_shelf_cue.mode = "spark"
	_shelf_cue.cue_color = Color("#e7d5b3")
	_shelf_cue.period_s = 2.4
	_shelf_cue.position = Vector2(388, 142)
	add_child(_shelf_cue)

	# 诺拉 E12（脚底 (450,294)，默认面向左；待机 4 帧 / 说话 2 帧）
	_nora_idle_frames = []
	for i in range(1, 5):
		_nora_idle_frames.append(SLICE + "characters/char_nora_idle_0%d_32x48.png" % i)
	_nora_talk_frames = [
		SLICE + "characters/char_nora_talk_01_32x48.png",
		SLICE + "characters/char_nora_talk_02_32x48.png",
	]
	_nora_root = Node2D.new()
	_nora_root.name = "Nora_Root"
	_nora_root.position = Vector2(450, 294)
	layer3_furniture.add_child(_nora_root)
	_nora = FrameAnim.new()
	_nora.name = "Nora"
	var idle_tex: Array = []
	for p in _nora_idle_frames:
		idle_tex.append(load(p) as Texture2D)
	_nora.centered = false
	_nora.position = Vector2(-16, -47)
	_nora.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_nora.setup(idle_tex, 8.0, true)
	_nora_root.add_child(_nora)

	# 长明灯 E13（暗 / 燃 两态）
	_lamp_unlit = add_sprite(layer3_furniture, SLICE + "props/prop_long_lamp_unlit_36x112.png", Vector2(512, 182), "LongLamp_Unlit")
	_lamp_lit = add_sprite(layer3_furniture, SLICE + "props/prop_long_lamp_lit_36x112.png", Vector2(512, 182), "LongLamp_Lit")
	_lamp_lit.visible = false

	# ---------------- Layer5 前景 ----------------
	add_sprite(layer5_fg, V21 + "foreground/plant01_gryf_foreground_plant_74x109.png", Vector2(566, 214), "PLANT-01_前景盆栽")

	# ---------------- Layer6 光效 ----------------
	# 初始：高窗冷月
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_cyan_128x64.png", Vector2(256, 264), "MoonPool")
	# 长明灯点亮后的暖光带（5 池 + 灯心光晕 + 工作台光晕，默认隐藏）
	var warm_defs := [
		[SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(500, 264)],
		[SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(388, 264)],
		[SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(276, 264)],
		[SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(164, 264)],
		[SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(60, 264)],
		[SLICE + "fx/fx_light_bands_gold_96x96.png", Vector2(482, 168)],
		[SLICE + "fx/fx_light_bands_gold_96x96.png", Vector2(232, 222)],
	]
	for i in warm_defs.size():
		var spr := add_sprite(layer6_light, str(warm_defs[i][0]), warm_defs[i][1], "Warm_%d" % i)
		spr.visible = false
		_warm_fx.append(spr)

	# ---------------- 碰撞 / 交互 / 目标 ----------------
	add_boundary_walls(640.0)

	make_interactable({
		"id": "old_lamp_door", "action": Interactable.Action.TRANSITION,
		"prompt": "prompt.back_passage", "x": 52.0, "radius": 56.0,
		"target_room": "hidden_passage", "target_spawn": "from_lamp_room",
		"anchor": Vector2(52, 116),
	})
	make_interactable({
		"id": "old_lamp_workbench", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 280.0, "radius": 42.0,
		"inspect": "old_lamp.workbench.inspect", "anchor": Vector2(280, 254),
	})
	make_interactable({
		"id": "old_lamp_shelf", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 388.0, "radius": 42.0,
		"inspect": "old_lamp.shelf.inspect", "anchor": Vector2(388, 138),
	})
	make_interactable({
		"id": "old_lamp_nora", "action": Interactable.Action.TALK,
		"prompt": "prompt.talk_nora", "x": 450.0, "radius": 48.0,
		"anchor": Vector2(450, 230),
	})
	_target_cp4 = make_target(&"cp4_long_lamp")


func _on_room_ready() -> void:
	if not UIRoot.dialogue_started.is_connected(_on_dialogue_started):
		UIRoot.dialogue_started.connect(_on_dialogue_started)
	if not UIRoot.dialogue_finished.is_connected(_on_dialogue_finished):
		UIRoot.dialogue_finished.connect(_on_dialogue_finished)


func _exit_tree() -> void:
	if UIRoot.dialogue_started.is_connected(_on_dialogue_started):
		UIRoot.dialogue_started.disconnect(_on_dialogue_started)
	if UIRoot.dialogue_finished.is_connected(_on_dialogue_finished):
		UIRoot.dialogue_finished.disconnect(_on_dialogue_finished)
	super._exit_tree()


func _set_nora_frames(paths: Array, fps: float) -> void:
	if _nora == null:
		return
	var texs: Array = []
	for p in paths:
		texs.append(load(str(p)) as Texture2D)
	_nora.setup(texs, fps, true)


func _on_dialogue_started() -> void:
	_set_nora_frames(_nora_talk_frames, 10.0)
	var player = SceneRouter.get_player()
	if player != null and is_instance_valid(player):
		_nora.flip_h = player.global_position.x > 450.0


func _on_dialogue_finished(_completed: bool) -> void:
	_set_nora_frames(_nora_idle_frames, 8.0)
	_nora.flip_h = false


func _apply_room_state() -> void:
	var ending := GameState.has_flag(&"ending")
	_lamp_unlit.visible = not ending
	_lamp_lit.visible = ending
	for lamp in _shelf_lamps:
		lamp.visible = ending
	for fx in _warm_fx:
		if is_instance_valid(fx):
			fx.visible = ending


# ---------------------------------------------------------------------------
# 长明灯收尾序列
# ---------------------------------------------------------------------------

func on_solve_started(target: SpellTarget, _spell: SpellDef) -> void:
	if target != null and target.target_def != null and target.target_def.id == &"cp4_long_lamp":
		_play_ending(target)


func _play_ending(target: SpellTarget) -> void:
	if _ending_playing:
		return
	_ending_playing = true
	_lamp_unlit.visible = false
	_lamp_lit.visible = true
	# 0.6s 暖光带从灯心逐级铺满全屋（硬边分 5 步，每步 0.12s）
	for i in 5:
		if not is_inside_tree():
			return
		var fx = _warm_fx[i] if i < _warm_fx.size() else null
		if fx != null and is_instance_valid(fx):
			fx.visible = true
		await get_tree().create_timer(0.12).timeout
	# 灯心与工作台光晕
	for i in range(5, _warm_fx.size()):
		var fx2 = _warm_fx[i]
		if is_instance_valid(fx2):
			fx2.visible = true
	# 灯架 8 盏小灯每 0.15s 依次亮起
	for i in _shelf_lamps.size():
		if not is_inside_tree():
			return
		_shelf_lamps[i].visible = true
		await get_tree().create_timer(0.15).timeout
	if not is_inside_tree():
		return
	# 诺拉收尾台词
	UIRoot.show_float_text(Vector2(450, 230), TextTable.t("dialogue.nora.finish"), 1.6)
	print("[SLICE] event=ending_sequence_lamps_done")
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	print("[SLICE] event=ending_sequence_done")
	_ending_playing = false
	if target != null and is_instance_valid(target):
		target.finish_solving()
	UIRoot.open_result(GameState.snapshot())


func on_target_failed(target: SpellTarget, spell: SpellDef, hit_point: Vector2, _line_key: String) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)
	if target != null and target.target_def != null and target.target_def.id == &"cp4_long_lamp" and spell != null:
		if spell.id == &"leviosa":
			_lamp_float()
		elif spell.id == &"alohomora":
			_shake_node(_lamp_unlit, 1.5)


func _lamp_float() -> void:
	var base_y := 182.0
	var tw := create_tween()
	tw.tween_property(_lamp_unlit, "position:y", base_y - 4.0, 0.1)
	tw.tween_property(_lamp_unlit, "position:y", base_y, 0.12)


func _shake_node(node: Node2D, amp: float) -> void:
	if node == null:
		return
	var base_x := node.position.x
	var tw := create_tween()
	tw.tween_property(node, "position:x", base_x + amp, 0.05)
	tw.tween_property(node, "position:x", base_x - amp, 0.05)
	tw.tween_property(node, "position:x", base_x, 0.05)

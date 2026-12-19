extends RoomBase
## 第三段：隐藏通道（1120×360，水平跟随，冷蓝压暗）——
## 卡点二「照明 · 夜纱」→ 墙字线索 → 卡点三「开锁 · 旧门」。

const DARK_SHADER := "res://scripts/fx/darkness.gdshader"

var _veil: Sprite2D
var _veil_tex_intact: Texture2D
var _veil_tex_dissolve: Texture2D
var _veil_tex_gone: Texture2D
var _veil_micro: CueView
var _sconce_empty: Sprite2D
var _sconce_lit: Sprite2D
var _sconce_cue: CueView
var _chalk_faint: Sprite2D
var _chalk_revealed: Sprite2D
var _gate_closed: Sprite2D
var _gate_open: Sprite2D
var _lockplate: Sprite2D
var _rings: FrameAnim
var _glove: Sprite2D
var _rack_cue: CueView
var _warm_pools: Array[Node] = []
var _exit_fx: Array[Node] = []
var _dark_layer: CanvasLayer
var _dark_rect: ColorRect
var _dark_mat: ShaderMaterial
var _target_cp2: SpellTarget
var _target_cp3: SpellTarget
var _animating: bool = false


func _build() -> void:
	# ---------------- Layer2 建筑 ----------------
	var brick := make_tile_layer("TileMapLayer_砖墙", WALL_TILESET)
	layer2_arch.add_child(brick)
	fill_wall_grid(brick, 70, 14, 20241221, "none")
	# 低矮粗石拱顶：y=96..112 一排横梁
	for c in 70:
		brick.set_cell(Vector2i(c, 6), 0, Vector2i(2 + (c % 2), 1))
	var floor_tm := make_tile_layer("TileMapLayer_地面", FLOOR_TILESET, Vector2(0, 244))
	layer2_arch.add_child(floor_tm)
	fill_floor_grid(floor_tm, 70)

	# 入口拱框（左端）
	_add_block(layer2_arch, Rect2(14, 124, 10, 120), Color("#394a50"))
	_add_block(layer2_arch, Rect2(52, 124, 10, 120), Color("#394a50"))
	_add_block(layer2_arch, Rect2(14, 112, 48, 14), Color("#577277"))
	_add_block(layer2_arch, Rect2(24, 130, 28, 116), Color("#1e1d39"))
	# 两根石柱（卡点二两侧）
	_add_pillar(layer2_arch, 432.0)
	_add_pillar(layer2_arch, 544.0)

	# 墙面刻字与粉笔线索
	add_sprite(layer2_arch, SLICE + "props/decal_carving_48x16.png", Vector2(380, 150), "Decal_Carving")
	_chalk_faint = add_sprite(layer2_arch, SLICE + "props/decal_chalk_clue_faint_160x56.png", Vector2(576, 152), "Decal_ChalkFaint")
	_chalk_revealed = add_sprite(layer2_arch, SLICE + "props/decal_chalk_clue_revealed_160x56.png", Vector2(576, 152), "Decal_ChalkRevealed")
	_chalk_revealed.visible = false

	# ---------------- Layer3 道具 ----------------
	# 旧灯架 E11
	add_sprite(layer3_furniture, SLICE + "props/prop_lamp_rack_32x56.png", Vector2(194, 238), "LampRack")
	_rack_cue = CueView.new()
	_rack_cue.mode = "spark"
	_rack_cue.cue_color = Color("#e7d5b3")
	_rack_cue.period_s = 2.4
	_rack_cue.position = Vector2(210, 228)
	add_child(_rack_cue)

	# 空壁灯 E7（空 / 燃 两态）
	_sconce_empty = add_sprite(layer3_furniture, SLICE + "props/prop_sconce_empty_24x44.png", Vector2(420, 150), "Sconce_Empty")
	_sconce_lit = add_sprite(layer3_furniture, SLICE + "props/prop_sconce_lit_24x44.png", Vector2(420, 150), "Sconce_Lit")
	_sconce_lit.visible = false
	_sconce_cue = CueView.new()
	_sconce_cue.mode = "target"
	_sconce_cue.cue_color = Color("#de9e41")
	_sconce_cue.icon_tex = load(UITheme.UI_DIR + "ui_spell_icon_lumos_12x12.png")
	_sconce_cue.period_s = 2.0
	_sconce_cue.position = Vector2(432, 172)
	add_child(_sconce_cue)

	# 夜纱 V7（Effects z=-5）
	_veil_tex_intact = load(SLICE + "fx/fx_night_veil_01_96x180.png")
	_veil_tex_dissolve = load(SLICE + "fx/fx_night_veil_02_96x180.png")
	_veil_tex_gone = load(SLICE + "fx/fx_night_veil_03_96x180.png")
	_veil = add_sprite(effects_root, SLICE + "fx/fx_night_veil_01_96x180.png", Vector2(448, 114), "NightVeil")
	_veil_micro = CueView.new()
	_veil_micro.mode = "microlights"
	_veil_micro.cue_color = Color("#e8c170")
	_veil_micro.position = Vector2(448, 114)
	effects_root.add_child(_veil_micro)

	# 旧门 E10（关 / 开 + 可分离锁牌 + 6 帧三环）
	_gate_closed = add_sprite(layer3_furniture, SLICE + "props/prop_old_gate_closed_64x162.png", Vector2(904, 132), "OldGate_Closed")
	_gate_open = add_sprite(layer3_furniture, SLICE + "props/prop_old_gate_open_64x162.png", Vector2(904, 132), "OldGate_Open")
	_gate_open.visible = false
	_lockplate = add_sprite(layer3_furniture, SLICE + "props/prop_old_gate_lockplate_28x36.png", Vector2(922, 196), "OldGate_Lockplate")
	var ring_frames: Array = []
	for i in range(1, 7):
		ring_frames.append(SLICE + "props/prop_old_gate_rings_0%d_28x36.png" % i)
	_rings = add_anim(layer3_furniture, ring_frames, Vector2(922, 196), 3.0, true, "OldGate_Rings")

	# 诺拉的手套 E17
	_glove = add_sprite(layer3_furniture, SLICE + "props/prop_glove_12x10.png", Vector2(824, 284), "Glove")

	# ---------------- Layer6 光效 ----------------
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(352, 264), "WarmPool_Passage_1")
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(480, 264), "WarmPool_Passage_2")
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(608, 264), "WarmPool_Passage_3")
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_96x96.png", Vector2(384, 124), "WarmHalo_Sconce")
	for node in layer6_light.get_children():
		if node is Sprite2D and str(node.name).begins_with("Warm"):
			node.visible = false
			_warm_pools.append(node)

	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(956, 264), "ExitPool_1")
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(1000, 264), "ExitPool_2")
	add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_96x96.png", Vector2(992, 152), "ExitHalo")
	for node in layer6_light.get_children():
		if node is Sprite2D and (str(node.name).begins_with("Exit")):
			node.visible = false
			_exit_fx.append(node)

	# ---------------- 暗场 Shader（CanvasLayer 2） ----------------
	_dark_layer = CanvasLayer.new()
	_dark_layer.name = "DarknessLayer"
	_dark_layer.layer = 2
	add_child(_dark_layer)
	_dark_rect = ColorRect.new()
	_dark_rect.name = "DarknessRect"
	_dark_rect.position = Vector2.ZERO
	_dark_rect.size = Vector2(640, 360)
	_dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark_mat = ShaderMaterial.new()
	_dark_mat.shader = load(DARK_SHADER) as Shader
	_dark_mat.set_shader_parameter("dark_strength", 0.65)
	_dark_mat.set_shader_parameter("warm_strength", 0.25)
	_dark_rect.material = _dark_mat
	_dark_layer.add_child(_dark_rect)

	# ---------------- 碰撞 / 门控 / 交互 / 目标 / 转场 ----------------
	add_boundary_walls(1120.0)
	make_gate(&"block_veil", &"cp2_veil", Rect2(440, 180, 112, 130), 8.0)
	make_gate(&"block_gate", &"cp3_gate", Rect2(900, 120, 72, 190))

	make_interactable({
		"id": "passage_lamp_rack", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 210.0, "radius": 46.0,
		"inspect": "passage.lamp_rack.inspect", "anchor": Vector2(210, 222),
	})
	make_interactable({
		"id": "passage_sconce", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 432.0, "radius": 26.0,
		"inspect": "passage.sconce.inspect", "solved_inspect": "passage.sconce.inspect_solved",
		"hide_prompt_flag": "cp2_veil", "anchor": Vector2(432, 134),
	})
	make_interactable({
		"id": "passage_wall_clue", "action": Interactable.Action.READ_NOTE,
		"prompt": "prompt.read_wall", "x": 656.0, "radius": 56.0,
		"note_kind": "wall_clue", "enable_flag": "cp2_veil",
		"prompt_show_flag": "cp2_veil", "anchor": Vector2(656, 144),
	})
	make_interactable({
		"id": "passage_glove", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 830.0, "radius": 40.0,
		"inspect": "passage.glove.inspect", "anchor": Vector2(830, 272),
	})
	make_interactable({
		"id": "passage_exit_door", "action": Interactable.Action.TRANSITION,
		"prompt": "prompt.enter_lamp_room", "x": 986.0, "radius": 56.0,
		"target_room": "old_lamp_room", "target_spawn": "from_passage",
		"required_flag": "cp3_gate", "blocked_text": "passage.exit.blocked",
		"enable_flag": "cp3_gate", "prompt_show_flag": "cp3_gate",
		"anchor": Vector2(986, 116),
	})

	_target_cp2 = make_target(&"cp2_veil")
	_target_cp3 = make_target(&"cp3_gate")

	make_surface(&"passage_sconce", Rect2(420, 150, 24, 44), {
		"lumos": "passage.sconce.fail.lumos",
	}, {"disable_flag": "cp2_veil", "float_anchor": Vector2(432, 136)})

	make_surface(&"passage_glove", Rect2(818, 278, 24, 18), {
		"leviosa": "passage.glove.not_lock",
		"alohomora": "passage.glove.not_lock",
	}, {"float_anchor": Vector2(830, 266)})

	make_zone(&"passage_exit_zone", &"old_lamp_room", &"from_passage", 1000.0, 1, &"cp3_gate")


func _add_block(parent: Node, rect: Rect2, color: Color) -> ColorRect:
	var cr := ColorRect.new()
	cr.position = rect.position
	cr.size = rect.size
	cr.color = color
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cr)
	return cr


func _add_pillar(parent: Node, x: float) -> void:
	_add_block(parent, Rect2(x, 118, 16, 126), Color("#394a50"))
	_add_block(parent, Rect2(x, 118, 1, 126), Color("#577277"))
	_add_block(parent, Rect2(x + 14, 118, 2, 126), Color("#202e37"))
	_add_block(parent, Rect2(x - 4, 108, 24, 12), Color("#577277"))
	_add_block(parent, Rect2(x - 4, 108, 24, 2), Color("#819796"))
	_add_block(parent, Rect2(x - 2, 232, 20, 12), Color("#202e37"))


# ---------------------------------------------------------------------------
# 状态恢复 & 暗场
# ---------------------------------------------------------------------------

func _apply_room_state() -> void:
	_apply_cp2_visual(GameState.has_flag(&"cp2_veil"))
	_apply_cp3_visual(GameState.has_flag(&"cp3_gate"))


func _apply_cp2_visual(solved: bool) -> void:
	_veil.visible = not solved
	_veil_micro.visible = not solved
	_sconce_empty.visible = not solved
	_sconce_lit.visible = solved
	_sconce_cue.visible = not solved
	_chalk_faint.visible = not solved
	_chalk_revealed.visible = solved
	_chalk_revealed.modulate = Color(1, 1, 1, 1)
	for p in _warm_pools:
		if is_instance_valid(p):
			p.visible = solved


func _apply_cp3_visual(solved: bool) -> void:
	_gate_closed.visible = not solved
	_gate_open.visible = solved
	_lockplate.visible = not solved
	_rings.visible = not solved
	for p in _exit_fx:
		if is_instance_valid(p):
			p.visible = solved
	if solved and _chalk_revealed.visible:
		_chalk_revealed.modulate = Color(0.72, 0.70, 0.80, 1.0)


func _process(_delta: float) -> void:
	if _dark_mat == null:
		return
	var player = SceneRouter.get_player()
	var cam_left := 0.0
	var rig = SceneRouter.get_camera_rig()
	if rig != null and rig.has_method("get_center"):
		cam_left = rig.get_center().x - 320.0
	var ps := Vector2(320, 180)
	if player != null and is_instance_valid(player):
		var world_center: Vector2 = player.global_position + Vector2(0, -24)
		ps = Vector2(round(world_center.x - cam_left), round(world_center.y))
	_dark_mat.set_shader_parameter("player_screen", ps)
	if GameState.has_flag(&"cp2_veil"):
		_dark_mat.set_shader_parameter("warm_rect", Vector4(360.0 - cam_left, 0.0, 400.0, 360.0))
	else:
		_dark_mat.set_shader_parameter("warm_rect", Vector4(-4000, -4000, 0, 0))
	if GameState.has_flag(&"cp3_gate"):
		_dark_mat.set_shader_parameter("exit_rect", Vector4(960.0 - cam_left, 0.0, 160.0, 360.0))
	else:
		_dark_mat.set_shader_parameter("exit_rect", Vector4(-4000, -4000, 0, 0))


# ---------------------------------------------------------------------------
# 卡点表现
# ---------------------------------------------------------------------------

func on_solve_started(target: SpellTarget, spell: SpellDef) -> void:
	if target == null or target.target_def == null:
		return
	if target.target_def.id == &"cp2_veil":
		_play_cp2_solve(target)
	elif target.target_def.id == &"cp3_gate":
		_play_cp3_solve(target)


func _play_cp2_solve(target: SpellTarget) -> void:
	if _animating:
		target.finish_solving()
		return
	_animating = true
	spawn_fx_at(SliceFx.lumos_burst_frames(), Vector2(496, 196), 12.0, false, true, 26)
	# 夜纱按硬边色阶分 3 帧退散（0.8s）
	_veil.texture = _veil_tex_dissolve
	_veil_micro.visible = false
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	_veil.texture = _veil_tex_gone
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	_veil.visible = false
	# 壁灯燃 + 墙字显形 + 区域提亮
	_sconce_empty.visible = false
	_sconce_lit.visible = true
	_sconce_cue.visible = false
	_chalk_faint.visible = false
	_chalk_revealed.visible = true
	for p in _warm_pools:
		if is_instance_valid(p):
			p.visible = true
	spawn_fx_at(SliceFx.lumos_burst_frames(), Vector2(432, 172), 12.0, false, true, 26)
	print("[SLICE] event=cp2_anim_done")
	_animating = false
	if target != null and is_instance_valid(target):
		target.finish_solving()


func _play_cp3_solve(target: SpellTarget) -> void:
	if _animating:
		target.finish_solving()
		return
	_animating = true
	spawn_fx_at(SliceFx.alohomora_rings_frames(), Vector2(936, 214), 12.0, false, true, 26)
	if SceneRouter.get_camera_rig() != null and SceneRouter.get_camera_rig().has_method("shake"):
		SceneRouter.get_camera_rig().shake(2.0, 0.2)
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	spawn_fx_at(SliceFx.alohomora_burst_frames(), Vector2(936, 214), 10.0, false, true, 27)
	_lockplate.visible = false
	_rings.visible = false
	_gate_closed.visible = false
	_gate_open.visible = true
	for p in _exit_fx:
		if is_instance_valid(p):
			p.visible = true
	if _chalk_revealed.visible:
		_chalk_revealed.modulate = Color(0.72, 0.70, 0.80, 1.0)
	await get_tree().create_timer(0.1).timeout
	if not is_inside_tree():
		return
	print("[SLICE] event=cp3_anim_done")
	_animating = false
	if target != null and is_instance_valid(target):
		target.finish_solving()


func on_target_failed(target: SpellTarget, spell: SpellDef, hit_point: Vector2, _line_key: String) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)
	if target == null or target.target_def == null or spell == null:
		return
	if target.target_def.id == &"cp2_veil":
		if spell.id == &"leviosa":
			_veil_lift()
		elif spell.id == &"alohomora":
			_veil_jolt()
	elif target.target_def.id == &"cp3_gate":
		if spell.id == &"lumos":
			spawn_fx_at(SliceFx.lumos_burst_frames(), hit_point, 12.0, false, true, 26)
		elif spell.id == &"leviosa":
			_shake_node(_lockplate, 2.0)


func _veil_lift() -> void:
	if not _veil.visible:
		return
	var base_y := 114.0
	var tw := create_tween()
	tw.tween_property(_veil, "position:y", base_y - 6.0, 0.12)
	tw.tween_property(_veil, "position:y", base_y, 0.14)


func _veil_jolt() -> void:
	if not _veil.visible:
		return
	var base_x := 448.0
	var tw := create_tween()
	tw.tween_property(_veil, "position:x", base_x + 2.0, 0.05)
	tw.tween_property(_veil, "position:x", base_x, 0.07)


func on_surface_action(surface: SpellSurface, spell: SpellDef, hit_point: Vector2) -> void:
	if surface == null or spell == null:
		return
	var fx_root = SceneRouter.get_fx_root()
	if surface.surface_id == &"passage_sconce" and spell.id == &"lumos":
		if fx_root != null:
			SliceFx.spawn_fizzle(fx_root, spell, hit_point)
		_flash_sconce()
	elif surface.surface_id == &"passage_glove":
		if fx_root != null:
			SliceFx.spawn_fizzle(fx_root, spell, hit_point)
		var base_y := _glove.position.y
		var tw := create_tween()
		tw.tween_property(_glove, "position:y", base_y - 2.0, 0.07)
		tw.tween_property(_glove, "position:y", base_y, 0.09)
	else:
		super.on_surface_action(surface, spell, hit_point)


func _flash_sconce() -> void:
	var base := _sconce_empty.modulate
	var tw := create_tween()
	tw.tween_property(_sconce_empty, "modulate", Color(1.45, 1.35, 1.05, 1.0), 0.08)
	tw.tween_property(_sconce_empty, "modulate", base, 0.16)


func on_gate_bump(gate: Gate) -> void:
	if gate != null and gate.gate_id == &"block_veil" and _veil.visible:
		var base_x := 448.0
		var tw := create_tween()
		tw.tween_property(_veil, "position:x", base_x + 1.0, 0.04)
		tw.tween_property(_veil, "position:x", base_x - 1.0, 0.04)
		tw.tween_property(_veil, "position:x", base_x, 0.04)


func _shake_node(node: Node2D, amp: float) -> void:
	if node == null:
		return
	var base_x := node.position.x
	var tw := create_tween()
	tw.tween_property(node, "position:x", base_x + amp, 0.05)
	tw.tween_property(node, "position:x", base_x - amp, 0.05)
	tw.tween_property(node, "position:x", base_x, 0.05)

extends RoomBase
## 第二段：走廊（960×360，水平跟随）——卡点一「悬浮 · 坠落的吊灯」，第三幅旧挂毯与暗门。

const TAPESTRY_POS := Vector2(864, 80)
const TAPESTRY_OPEN_POS := Vector2(800, 32)
const HUNG_POS := Vector2(644, 66)
const FALLEN_POS := Vector2(634, 184)
const CHANDELIER_CENTER := Vector2(676, 236)

var _fallen: Sprite2D
var _hung: Sprite2D
var _hook_cue: CueView
var _hook_glow: Sprite2D
var _tapestry: FrameAnim
var _tapestry_slide_tw: Tween
var _candle_flames: Array[FrameAnim] = []
var _warm_fx: Array[Node] = []
var _field_fx: FrameAnim
var _target_cp1: SpellTarget


func _build() -> void:
	# ---------------- Layer2 建筑 ----------------
	var brick := make_tile_layer("TileMapLayer_砖墙", WALL_TILESET)
	layer2_arch.add_child(brick)
	fill_wall_grid(brick, 60, 14, 20241220, "none")
	var wainscot := make_tile_layer("TileMapLayer_木墙裙", WALL_TILESET, Vector2(0, 212))
	layer2_arch.add_child(wainscot)
	fill_wainscot(wainscot, 60)
	var floor_tm := make_tile_layer("TileMapLayer_地面", FLOOR_TILESET, Vector2(0, 244))
	layer2_arch.add_child(floor_tm)
	fill_floor_grid(floor_tm, 60)

	# 两幅旧狮挂毯（中心 x=133 / 243，顶边 y=36）
	add_sprite(layer2_arch, V21 + "props/prop02_gryf_banner_middle_48x101.png", Vector2(109, 36), "Banner_旧挂毯_1")
	add_sprite(layer2_arch, V21 + "props/prop02_gryf_banner_middle_48x101.png", Vector2(219, 36), "Banner_旧挂毯_2", true)

	# 月光窗廊：WIN-03 居中 x=410 + WIN-04 满月
	add_sprite(layer2_arch, V21 + "windows/win03_gryf_gothic_triptych_213x166.png", Vector2(304, 21), "WIN-03_三联高拱窗")
	add_sprite(layer2_arch, V21 + "windows/win04_gryf_moon_sky_59x56.png", Vector2(381, 30), "WIN-04_满月")

	# 左端回程门 E1 (16,132)-(72,244)
	add_sprite(layer2_arch, SLICE + "props/prop_door_oak_56x112.png", Vector2(16, 132), "Door_回休息室")

	# 第三幅旧挂毯后的暗拱 E3（先画拱门，挂毯在 Layer3 盖在前面）
	add_sprite(layer2_arch, SLICE + "props/prop_arch_hidden_56x132.png", Vector2(868, 162), "Arch_隐藏暗拱")

	# ---------------- Layer3 家具 / 道具 ----------------
	# 天花吊钩 E6 + 青蓝呼吸高亮
	add_sprite(layer3_furniture, SLICE + "props/prop_ceiling_hook_20x24.png", Vector2(666, 48), "CeilingHook")
	_hook_glow = add_sprite(layer3_furniture, SLICE + "props/prop_ceiling_hook_glow_20x24.png", Vector2(666, 48), "CeilingHookGlow")

	# 坠落吊灯 E4（地面态）与悬挂态 E5
	_fallen = add_sprite(layer3_furniture, SLICE + "props/prop_chandelier_fallen_84x110.png", FALLEN_POS, "Chandelier_Fallen")
	_hung = add_sprite(layer3_furniture, SLICE + "props/prop_chandelier_hung_64x112.png", HUNG_POS, "Chandelier_Hung")
	_hung.visible = false

	# 第三幅旧挂毯（原创「灯与星」纹样，2 帧轻摆 2fps）
	_tapestry = add_anim(layer3_furniture, [
		SLICE + "props/prop_tapestry_old_sway_01_64x208.png",
		SLICE + "props/prop_tapestry_old_sway_02_64x208.png",
	], TAPESTRY_POS, 2.0, true, "Tapestry_Third")

	# ---------------- Layer6 光效 ----------------
	add_sprite(layer6_light, V21 + "light/fx02_gryf_beam_center_moon_177x310.png", Vector2(249, 49), "FX-02_走廊月光柱")
	# 吊灯三烛重燃后的暖光池 + 浮尘（默认隐藏）
	var pool := add_sprite(layer6_light, SLICE + "fx/fx_light_bands_gold_128x64.png", Vector2(612, 260), "WarmPool_Chandelier")
	pool.visible = false
	_warm_fx.append(pool)
	var motes := add_anim(layer6_light, [
		SLICE + "fx/fx_dust_motes_gold_01_64x24.png",
		SLICE + "fx/fx_dust_motes_gold_02_64x24.png",
	], Vector2(644, 214), 4.0, true, "WarmDust_Chandelier", 0, true)
	motes.visible = false
	_warm_fx.append(motes)

	# 三根烛焰 V6（挂在吊灯悬挂态，点亮后显示）
	var flame_paths := SliceFx.flame_frames()
	for i in 3:
		var tp: Vector2 = [Vector2(671, 80), Vector2(653, 98), Vector2(689, 98)][i]
		var fl := add_anim(layer3_furniture, flame_paths, tp, 9.0, true, "ChandelierFlame_%d" % i, 0, true)
		fl.visible = false
		_candle_flames.append(fl)

	# 吊钩青蓝呼吸 cue
	_hook_cue = CueView.new()
	_hook_cue.mode = "target"
	_hook_cue.cue_color = Color("#73bed3")
	_hook_cue.icon_tex = load(UITheme.UI_DIR + "ui_spell_icon_leviosa_12x12.png")
	_hook_cue.period_s = 2.0
	_hook_cue.position = Vector2(676, 64)
	layer3_furniture.add_child(_hook_cue)

	# ---------------- 碰撞 / 门控 ----------------
	add_boundary_walls(960.0)
	make_gate(&"block_chandelier", &"cp1_chandelier", Rect2(630, 180, 94, 130))

	# ---------------- 交互物 / 目标 / 响应面 / 转场 ----------------
	make_interactable({
		"id": "corridor_door_return", "action": Interactable.Action.TRANSITION,
		"prompt": "prompt.back_common", "x": 44.0, "radius": 56.0,
		"target_room": "common_room", "target_spawn": "from_corridor",
		"anchor": Vector2(44, 116),
	})
	make_interactable({
		"id": "corridor_hook", "action": Interactable.Action.INSPECT,
		"prompt": "prompt.inspect", "x": 676.0, "radius": 64.0,
		"inspect": "corridor.hook.inspect", "solved_inspect": "corridor.hook.inspect_solved",
		"hide_prompt_flag": "cp1_chandelier", "anchor": Vector2(676, 44),
	})
	make_interactable({
		"id": "corridor_tapestry", "action": Interactable.Action.UNLOCK_TAPESTRY,
		"prompt": "prompt.unlock_tapestry", "x": 896.0, "radius": 56.0,
		"required_flag": "cp1_chandelier", "anchor": Vector2(896, 72),
		"target_room": "hidden_passage", "target_spawn": "from_corridor",
	})
	_target_cp1 = make_target(&"cp1_chandelier")
	make_surface(&"corridor_tapestry", Rect2(864, 80, 64, 208), {
		"leviosa": "corridor.tapestry.fail_leviosa",
	}, {"disable_flag": "tapestry_open", "float_anchor": Vector2(896, 70)})
	make_zone(&"corridor_tapestry_enter", &"hidden_passage", &"from_corridor", 896.0, 1, &"tapestry_open")


# ---------------------------------------------------------------------------
# 状态恢复
# ---------------------------------------------------------------------------

func _apply_room_state() -> void:
	var cp1 := GameState.has_flag(&"cp1_chandelier")
	_fallen.visible = not cp1
	_hung.visible = cp1
	_hung.position = HUNG_POS if cp1 else Vector2(HUNG_POS.x, 186)
	for fl in _candle_flames:
		fl.visible = cp1
	for fx in _warm_fx:
		fx.visible = cp1
	_hook_glow.visible = not cp1
	_hook_cue.visible = not cp1
	var tap_open := GameState.has_flag(&"tapestry_open")
	_tapestry.position = TAPESTRY_OPEN_POS if tap_open else TAPESTRY_POS
	var tap_it := get_interactable(&"corridor_tapestry")
	if tap_it != null:
		tap_it.prompt_verb_key = "prompt.enter_passage" if tap_open else "prompt.unlock_tapestry"


func _on_room_flag_changed(id: StringName, value: Variant) -> void:
	if id == &"tapestry_open" and bool(value):
		var tap_it := get_interactable(&"corridor_tapestry")
		if tap_it != null:
			tap_it.prompt_verb_key = "prompt.enter_passage"
		if _tapestry_slide_tw != null and _tapestry_slide_tw.is_valid():
			_tapestry_slide_tw.kill()
		_tapestry_slide_tw = create_tween()
		_tapestry_slide_tw.tween_property(_tapestry, "position", TAPESTRY_OPEN_POS, 0.4)


# ---------------------------------------------------------------------------
# 卡点一表现
# ---------------------------------------------------------------------------

func on_solve_started(target: SpellTarget, spell: SpellDef) -> void:
	if target != null and target.target_def != null and target.target_def.id == &"cp1_chandelier":
		_play_cp1_solve(target, spell)


func _play_cp1_solve(target: SpellTarget, _spell: SpellDef) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null:
		_field_fx = SliceFx.spawn_frames(fx_root, SliceFx.leviosa_field_frames(), Vector2(676, 226), 8.0, true, false, 26, true)
		if _field_fx:
			_field_fx.name = "LeviosaField"
	# 0.2s 抖动
	var base_x := FALLEN_POS.x
	var tw := create_tween()
	tw.tween_property(_fallen, "position:x", base_x + 2.0, 0.05)
	tw.tween_property(_fallen, "position:x", base_x - 2.0, 0.05)
	tw.tween_property(_fallen, "position:x", base_x + 1.0, 0.05)
	tw.tween_property(_fallen, "position:x", base_x, 0.05)
	await tw.finished
	if not is_inside_tree():
		return
	# 切悬挂态并沿链条上升 1.2s
	_fallen.visible = false
	_hung.visible = true
	_hung.position = Vector2(HUNG_POS.x, 186.0)
	var rise := create_tween()
	rise.tween_property(_hung, "position", HUNG_POS, 1.2)
	if SceneRouter.get_camera_rig() != null and SceneRouter.get_camera_rig().has_method("shake"):
		SceneRouter.get_camera_rig().shake(2.0, 0.2)
	await rise.finished
	if not is_inside_tree():
		return
	if _field_fx != null and is_instance_valid(_field_fx):
		_field_fx.queue_free()
		_field_fx = null
	# 三烛依次点燃 + 暖光池
	for i in _candle_flames.size():
		var fl: FrameAnim = _candle_flames[i]
		fl.visible = true
		if i < _candle_flames.size() - 1:
			await get_tree().create_timer(0.08).timeout
	for fx in _warm_fx:
		if is_instance_valid(fx):
			fx.visible = true
	_hook_glow.visible = false
	_hook_cue.visible = false
	print("[SLICE] event=cp1_anim_done")
	if target != null and is_instance_valid(target):
		target.finish_solving()


func on_target_failed(target: SpellTarget, spell: SpellDef, hit_point: Vector2, line_key: String) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)
	if target != null and target.target_def != null and target.target_def.id == &"cp1_chandelier":
		if spell != null and spell.id == &"lumos":
			spawn_fx_at(SliceFx.lumos_burst_frames(), hit_point, 12.0, false, true, 26)
		elif spell != null and spell.id == &"alohomora":
			_shake_node(_fallen, 2.0)


func on_target_poked(target: SpellTarget, spell: SpellDef, hit_point: Vector2) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)
	if spell != null and spell.id == &"leviosa":
		_wobble_hung()


func on_surface_action(surface: SpellSurface, spell: SpellDef, hit_point: Vector2) -> void:
	if surface != null and surface.surface_id == &"corridor_tapestry" and spell != null and spell.id == &"leviosa":
		var fx_root = SceneRouter.get_fx_root()
		if fx_root != null:
			SliceFx.spawn_fizzle(fx_root, spell, hit_point)
		var tw := create_tween()
		var base := _tapestry.position
		tw.tween_property(_tapestry, "position", base + Vector2(0, 4), 0.1)
		tw.tween_property(_tapestry, "position", base, 0.15)
	else:
		super.on_surface_action(surface, spell, hit_point)


func _shake_node(node: Node2D, amp: float) -> void:
	if node == null:
		return
	var base_x := node.position.x
	var tw := create_tween()
	tw.tween_property(node, "position:x", base_x + amp, 0.05)
	tw.tween_property(node, "position:x", base_x - amp, 0.05)
	tw.tween_property(node, "position:x", base_x, 0.05)


func _wobble_hung() -> void:
	if not _hung.visible:
		return
	var base_y := _hung.position.y
	var tw := create_tween()
	tw.tween_property(_hung, "position:y", base_y + 2.0, 0.07)
	tw.tween_property(_hung, "position:y", base_y, 0.09)

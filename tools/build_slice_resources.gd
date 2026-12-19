extends SceneTree
## 生成垂直切片的数据资源（SpellDef / SpellCatalog / SpellTargetDef / RoomDef）。
## 运行：godot --headless --path . --script res://tools/build_slice_resources.gd
## 生成后可独立编辑 .tres，无需修改逻辑代码。

const SPELL_DIR := "res://resources/spells/"
const TARGET_DIR := "res://resources/targets/"
const ROOM_DIR := "res://resources/rooms/"
const UI := "res://assets/slice_v1/ui/"

const COL_LUMOS_MAIN := Color("#de9e41")
const COL_LUMOS_SOFT := Color("#e8c170")
const COL_LUMOS_DARK := Color("#be772b")
const COL_LEVIOSA_MAIN := Color("#73bed3")
const COL_LEVIOSA_SOFT := Color("#a4dddb")
const COL_LEVIOSA_DARK := Color("#3c5e8b")
const COL_ALOHOMORA_MAIN := Color("#c65197")
const COL_ALOHOMORA_SOFT := Color("#a23e8c")
const COL_ALOHOMORA_DARK := Color("#7a367b")


func _init() -> void:
	var ok := true
	ok = _build_spells() and ok
	ok = _build_targets() and ok
	ok = _build_rooms() and ok
	print("SLICE_RESOURCES_BUILT ok=%s" % str(ok))
	quit(0 if ok else 1)


func _save(res: Resource, path: String) -> bool:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("保存失败 %s err=%d" % [path, err])
		return false
	print("SAVED %s" % path)
	return true


func _build_spells() -> bool:
	var lumos := SpellDef.new()
	lumos.id = &"lumos"
	lumos.internal_codename = "Lumos"
	lumos.display_name_key = "spell.lumos.name"
	lumos.caption_key = "spell.lumos.caption"
	lumos.color_main = COL_LUMOS_MAIN
	lumos.color_soft = COL_LUMOS_SOFT
	lumos.color_dark = COL_LUMOS_DARK
	lumos.icon = load(UI + "ui_spell_icon_lumos_12x12.png")
	lumos.target_tags = [&"light", &"reveal_dark"] as Array[StringName]
	lumos.orb_speed = 420.0
	lumos.range_px = 260.0
	lumos.windup_s = 0.15
	lumos.cooldown_s = 0.45
	lumos.hit_fx_key = &"fx_lumos_burst"
	lumos.fizzle_fx_key = &"fx_fizzle"
	lumos.orb_color_key = "gold"
	lumos.miss_text_key = ""
	lumos.ring_slot = 0
	lumos.show_in_ring = true

	var leviosa := SpellDef.new()
	leviosa.id = &"leviosa"
	leviosa.internal_codename = "Leviosa"
	leviosa.display_name_key = "spell.leviosa.name"
	leviosa.caption_key = "spell.leviosa.caption"
	leviosa.color_main = COL_LEVIOSA_MAIN
	leviosa.color_soft = COL_LEVIOSA_SOFT
	leviosa.color_dark = COL_LEVIOSA_DARK
	leviosa.icon = load(UI + "ui_spell_icon_leviosa_12x12.png")
	leviosa.target_tags = [&"lift", &"heavy"] as Array[StringName]
	leviosa.hit_fx_key = &"fx_leviosa_field"
	leviosa.fizzle_fx_key = &"fx_fizzle"
	leviosa.orb_color_key = "cyan"
	leviosa.miss_text_key = "spell.miss_not_liftable"
	leviosa.ring_slot = 1

	var alohomora := SpellDef.new()
	alohomora.id = &"alohomora"
	alohomora.internal_codename = "Alohomora"
	alohomora.display_name_key = "spell.alohomora.name"
	alohomora.caption_key = "spell.alohomora.caption"
	alohomora.color_main = COL_ALOHOMORA_MAIN
	alohomora.color_soft = COL_ALOHOMORA_SOFT
	alohomora.color_dark = COL_ALOHOMORA_DARK
	alohomora.icon = load(UI + "ui_spell_icon_alohomora_12x12.png")
	alohomora.target_tags = [&"unlock", &"sealed"] as Array[StringName]
	alohomora.hit_fx_key = &"fx_alohomora_rings"
	alohomora.fizzle_fx_key = &"fx_fizzle"
	alohomora.orb_color_key = "magenta"
	alohomora.miss_text_key = "spell.miss_no_lock"
	alohomora.ring_slot = 2

	var ok := true
	ok = _save(lumos, SPELL_DIR + "lumos.tres") and ok
	ok = _save(leviosa, SPELL_DIR + "leviosa.tres") and ok
	ok = _save(alohomora, SPELL_DIR + "alohomora.tres") and ok

	var catalog := SpellCatalog.new()
	# 重新从磁盘加载，使目录引用独立的 .tres 文件（数据可单独修改）
	catalog.spells = [
		load(SPELL_DIR + "lumos.tres") as SpellDef,
		load(SPELL_DIR + "leviosa.tres") as SpellDef,
		load(SPELL_DIR + "alohomora.tres") as SpellDef,
	] as Array[SpellDef]
	catalog.ring_order = [&"lumos", &"leviosa", &"alohomora"] as Array[StringName]
	ok = _save(catalog, SPELL_DIR + "spells_catalog.tres") and ok
	return ok


func _build_targets() -> bool:
	var ok := true

	var cp1 := SpellTargetDef.new()
	cp1.id = &"cp1_chandelier"
	cp1.room_id = &"corridor"
	cp1.hit_rect = Rect2(626, 180, 100, 116)
	cp1.accepted_spell_id = &"leviosa"
	cp1.required_tags = [&"lift"] as Array[StringName]
	cp1.solved_flag = &"cp1_chandelier"
	cp1.cue_color = COL_LEVIOSA_MAIN
	cp1.cue_icon = load(UI + "ui_spell_icon_leviosa_12x12.png")
	cp1.cue_pos = Vector2(676, 236)
	cp1.float_anchor = Vector2(676, 176)
	cp1.prompt_anchor = Vector2(676, 176)
	cp1.interact_x = 676.0
	cp1.inspect_radius_px = 58.0
	cp1.interact_priority = 4.0
	cp1.inspect_text_key = "target.cp1_chandelier.inspect"
	cp1.solved_inspect_text_key = "target.cp1_chandelier.inspect_solved"
	cp1.fail_text_keys = {
		"lumos": "target.cp1_chandelier.fail.lumos",
		"alohomora": "target.cp1_chandelier.fail.alohomora",
	}
	cp1.solved_lines = {"leviosa": "target.cp1_chandelier.solved.leviosa"}
	cp1.default_fail_text_key = ""
	cp1.retry_nudge_after = 3
	cp1.max_nudge = 2
	ok = _save(cp1, TARGET_DIR + "cp1_chandelier.tres") and ok

	var cp2 := SpellTargetDef.new()
	cp2.id = &"cp2_veil"
	cp2.room_id = &"hidden_passage"
	cp2.hit_rect = Rect2(440, 110, 112, 186)
	cp2.accepted_spell_id = &"lumos"
	cp2.required_tags = [&"light"] as Array[StringName]
	cp2.solved_flag = &"cp2_veil"
	cp2.inert_when_solved = true
	cp2.cue_color = COL_LUMOS_MAIN
	cp2.cue_icon = load(UI + "ui_spell_icon_lumos_12x12.png")
	cp2.cue_pos = Vector2(496, 204)
	cp2.float_anchor = Vector2(496, 104)
	cp2.prompt_anchor = Vector2(496, 104)
	cp2.interact_x = 460.0
	cp2.inspect_radius_px = 56.0
	cp2.inspect_text_key = "target.cp2_veil.inspect"
	cp2.solved_inspect_text_key = "target.cp2_veil.inspect_solved"
	cp2.fail_text_keys = {
		"leviosa": "target.cp2_veil.fail.leviosa",
		"alohomora": "target.cp2_veil.fail.alohomora",
	}
	cp2.default_fail_text_key = ""
	ok = _save(cp2, TARGET_DIR + "cp2_veil.tres") and ok

	var cp3 := SpellTargetDef.new()
	cp3.id = &"cp3_gate"
	cp3.room_id = &"hidden_passage"
	cp3.hit_rect = Rect2(900, 128, 72, 168)
	cp3.accepted_spell_id = &"alohomora"
	cp3.required_tags = [&"unlock"] as Array[StringName]
	cp3.solved_flag = &"cp3_gate"
	cp3.inert_when_solved = true
	cp3.cue_color = COL_ALOHOMORA_MAIN
	cp3.cue_icon = load(UI + "ui_spell_icon_alohomora_12x12.png")
	cp3.cue_pos = Vector2(936, 214)
	cp3.float_anchor = Vector2(936, 122)
	cp3.prompt_anchor = Vector2(936, 112)
	cp3.interact_x = 908.0
	cp3.inspect_radius_px = 56.0
	cp3.inspect_text_key = "target.cp3_gate.inspect"
	cp3.solved_inspect_text_key = "target.cp3_gate.inspect_solved"
	cp3.fail_text_keys = {
		"lumos": "target.cp3_gate.fail.lumos",
		"leviosa": "target.cp3_gate.fail.leviosa",
	}
	cp3.default_fail_text_key = ""
	ok = _save(cp3, TARGET_DIR + "cp3_gate.tres") and ok

	var cp4 := SpellTargetDef.new()
	cp4.id = &"cp4_long_lamp"
	cp4.room_id = &"old_lamp_room"
	cp4.hit_rect = Rect2(508, 182, 44, 112)
	cp4.accepted_spell_id = &"lumos"
	cp4.required_tags = [&"light"] as Array[StringName]
	cp4.requires_flag = &"talked_nora"
	cp4.solved_flag = &"ending"
	cp4.locks_input_on_solve = true
	cp4.inert_when_solved = true
	cp4.cue_color = COL_LUMOS_MAIN
	cp4.cue_icon = load(UI + "ui_spell_icon_lumos_12x12.png")
	cp4.cue_pos = Vector2(530, 206)
	cp4.float_anchor = Vector2(530, 170)
	cp4.prompt_anchor = Vector2(530, 160)
	cp4.interact_x = 530.0
	cp4.inspect_radius_px = 48.0
	cp4.inspect_text_key = "target.cp4_long_lamp.inspect"
	cp4.blocked_inspect_text_key = "target.cp4_long_lamp.blocked_inspect"
	cp4.solved_inspect_text_key = "target.cp4_long_lamp.inspect_solved"
	cp4.fail_text_keys = {
		"leviosa": "target.cp4_long_lamp.fail.leviosa",
		"alohomora": "target.cp4_long_lamp.fail.alohomora",
	}
	cp4.default_fail_text_key = ""
	ok = _save(cp4, TARGET_DIR + "cp4_long_lamp.tres") and ok

	return ok


func _build_rooms() -> bool:
	var ok := true

	var common := RoomDef.new()
	common.id = &"common_room"
	common.scene_path = "res://scenes/rooms/room_common_room.tscn"
	common.width_px = 640.0
	common.camera_mode = &"fixed"
	common.walk_speed = 76.0
	common.spawns = {"start": Vector2(250, 294), "from_corridor": Vector2(560, 294)}
	common.ambient = &"normal"
	common.fade_out_s = 0.20
	common.fade_in_s = 0.20
	ok = _save(common, ROOM_DIR + "common_room.tres") and ok

	var corridor := RoomDef.new()
	corridor.id = &"corridor"
	corridor.scene_path = "res://scenes/rooms/room_corridor.tscn"
	corridor.width_px = 960.0
	corridor.camera_mode = &"follow"
	corridor.walk_speed = 76.0
	corridor.spawns = {"from_common_room": Vector2(88, 294), "from_passage": Vector2(896, 294)}
	corridor.ambient = &"normal"
	ok = _save(corridor, ROOM_DIR + "corridor.tres") and ok

	var passage := RoomDef.new()
	passage.id = &"hidden_passage"
	passage.scene_path = "res://scenes/rooms/room_hidden_passage.tscn"
	passage.width_px = 1120.0
	passage.camera_mode = &"follow"
	passage.walk_speed = 76.0
	passage.spawns = {"from_corridor": Vector2(72, 294), "from_lamp_room": Vector2(1040, 294)}
	passage.ambient = &"dark"
	ok = _save(passage, ROOM_DIR + "hidden_passage.tres") and ok

	var lamp := RoomDef.new()
	lamp.id = &"old_lamp_room"
	lamp.scene_path = "res://scenes/rooms/room_old_lamp_room.tscn"
	lamp.width_px = 640.0
	lamp.camera_mode = &"fixed"
	lamp.walk_speed = 76.0
	lamp.spawns = {"from_passage": Vector2(64, 294)}
	lamp.ambient = &"normal"
	ok = _save(lamp, ROOM_DIR + "old_lamp_room.tres") and ok

	return ok

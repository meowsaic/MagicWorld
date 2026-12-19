class_name DebugLayer
extends Control
## F3 调试面板（仅开发版）：坐标、状态标记、当前目标、计时与错误计数。


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(_delta: float) -> void:
	if UIRoot.debug_visible:
		queue_redraw()


func _draw() -> void:
	if not UIRoot.debug_visible:
		return
	var r := Rect2(6, 6, 368, 130)
	UITheme.draw_panel(self, r, UITheme.COL_BG, UITheme.COL_BORDER, 1)
	var room := SceneRouter.debug_snapshot()
	var player = SceneRouter.get_player()
	var px := 0.0
	var py := 0.0
	var facing := 0
	if player != null and is_instance_valid(player):
		px = player.global_position.x
		py = player.global_position.y
		facing = player.get_facing()
	var cam: Dictionary = room.get("camera", {})
	var cam_x: float = float(cam.get("camera_pos", Vector2.ZERO).x) if cam.has("camera_pos") else 0.0
	var scroll := cam_x - 320.0
	var mode_names := ["WORLD", "NOTE", "DIALOGUE", "PAUSE", "RESULT", "TRANSITION"]
	var mode_str: String = mode_names[clampi(GameState.ui_mode, 0, mode_names.size() - 1)]
	var ss: Dictionary = SpellSystem.debug_snapshot()
	var inter: Dictionary = InteractionSystem.debug_snapshot()
	var elapsed := int(GameState.elapsed_s)
	var err_bits: Array = []
	for tid in GameState.target_runtime.keys():
		var st: Dictionary = GameState.target_runtime[tid]
		err_bits.append("%s:%d/%d" % [String(tid).substr(0, 3), int(st.get("streak", 0)), int(st.get("nudge_count", 0))])
	var lines: Array = [
		"room=%s cam_x=%.0f scroll=%.0f fps=%d" % [str(room.get("room_id", "")), cam_x, scroll, int(Engine.get_frames_per_second())],
		"player=(%.0f, %.0f) facing=%d mode=%s ring=%d moving=%d" % [px, py, facing, mode_str, 1 if UIRoot.ring_open else 0, 1 if (player != null and player.is_moving()) else 0],
		"spell=%s cd=%.2f windup=%d has_wand=%d" % [str(ss.get("current", "")), float(ss.get("cooldown", 0.0)), 1 if ss.get("windup_active", false) else 0, 1 if GameState.has_flag(&"has_wand") else 0],
		"flags: wand=%d note=%d cp1=%d cp2=%d cp3=%d talk=%d end=%d wall=%d tap=%d" % [
			1 if GameState.has_flag(&"has_wand") else 0,
			1 if GameState.has_flag(&"read_note") else 0,
			1 if GameState.has_flag(&"cp1_chandelier") else 0,
			1 if GameState.has_flag(&"cp2_veil") else 0,
			1 if GameState.has_flag(&"cp3_gate") else 0,
			1 if GameState.has_flag(&"talked_nora") else 0,
			1 if GameState.has_flag(&"ending") else 0,
			1 if GameState.has_flag(&"read_wall_clue") else 0,
			1 if GameState.has_flag(&"tapestry_open") else 0,
		],
		"targets=%s hover=%d" % [str(ss.get("targets", [])), int(ss.get("pointer_state", 0))],
		"interact=%s dist=%.0f prompt=%s" % [str(inter.get("current", "-")), absf(px - 0.0), str(inter.get("prompt_text", ""))],
		"stats: t=%02d:%02d casts=%d wrong=%d clues=%d/2" % [elapsed / 60, elapsed % 60, GameState.cast_count, GameState.wrong_cast, GameState.clues_count()],
		"errors: %s" % (" ".join(err_bits) if not err_bits.is_empty() else "-"),
		"F3 关闭调试",
	]
	var y := r.position.y + 6.0
	for ln in lines:
		UITheme.draw_text(self, Vector2(r.position.x + 8, y), str(ln), 12, UITheme.COL_TEXT)
		y += 14.0

class_name OverlayLayer
extends Control
## 覆盖层绘制：读信浮层（羊皮纸）、诺拉对话条、暂停页、结算卡。所有面板 100% 不透明。


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(_delta: float) -> void:
	# 始终重绘，保证浮层关闭后上一帧内容被清空
	queue_redraw()


func _draw() -> void:
	if UIRoot.note_open:
		_draw_note()
	if UIRoot.dialogue_open:
		_draw_dialogue()
	if UIRoot.pause_open:
		_draw_pause()
	if UIRoot.result_open:
		_draw_result()


# ---------------------------------------------------------------------------
# 读信 / 墙字浮层（320×160 羊皮纸）
# ---------------------------------------------------------------------------

func _draw_note() -> void:
	var r := Rect2(160, 100, 320, 160)
	draw_rect(Rect2(r.position + Vector2(2, 2), r.size), UITheme.COL_BG_DEEP)
	UITheme.draw_panel(self, r, UITheme.COL_PARCHMENT, UITheme.COL_WINE, 2)
	# 内描边
	var inner := Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 1), Color("#c09473"))
	draw_rect(Rect2(inner.position.x, inner.end.y - 1, inner.size.x, 1), Color("#c09473"))
	draw_rect(Rect2(inner.position.x, inner.position.y, 1, inner.size.y), Color("#c09473"))
	draw_rect(Rect2(inner.end.x - 1, inner.position.y, 1, inner.size.y), Color("#c09473"))

	var wax := UITheme.tex("ui_wax_seal_16x16.png")
	if wax:
		draw_texture(wax, Vector2(r.end.x - 26, r.position.y + 8))

	var kind: String = UIRoot.note_kind
	var title := TextTable.t("note.title") if kind == "note" else TextTable.t("clue.wall.title")
	UITheme.draw_text(self, Vector2(r.position.x + 16, r.position.y + 10), title, 12, UITheme.COL_INK)
	draw_rect(Rect2(r.position.x + 16, r.position.y + 26, 120, 1), Color("#c09473"))

	var x := r.position.x + 16.0
	var y := r.position.y + 34.0
	var max_w := 288.0
	var lh := 15.0
	if kind == "note":
		var rows: Array = [
			["note.line1", UITheme.COL_INK],
			["note.line2", UITheme.COL_INK],
			["note.line3", UITheme.COL_INK],
			["note.lumos", Color("#be772b")],
			["note.leviosa", Color("#3c5e8b")],
			["note.alohomora", Color("#7a367b")],
			["note.sign", UITheme.COL_INK],
		]
		for row in rows:
			var text := TextTable.t(str(row[0]))
			var lines := UITheme.wrap_text(text, max_w, 12)
			for ln in lines:
				UITheme.draw_text(self, Vector2(x, y), str(ln), 12, row[1])
				y += lh
	else:
		var rows2: Array = [
			["clue.wall.line1", UITheme.COL_INK],
			["clue.wall.line2", UITheme.COL_INK],
			["clue.wall.hint", Color("#7a367b")],
		]
		for row in rows2:
			var text := TextTable.t(str(row[0]))
			var lines := UITheme.wrap_text(text, max_w, 12)
			for ln in lines:
				UITheme.draw_text(self, Vector2(x, y), str(ln), 12, row[1])
				y += lh
		var marker := UITheme.tex("ui_clue_marker_16x16.png")
		if marker:
			draw_texture(marker, Vector2(r.position.x + 16, y + 2))

	var hint := TextTable.t("note.close_hint") if kind == "note" else TextTable.t("clue.wall.close_hint")
	var hw := UITheme.text_width(hint, 12)
	UITheme.draw_text(self, Vector2(r.end.x - 10 - hw, r.end.y - 18), hint, 12, Color("#577277"))


# ---------------------------------------------------------------------------
# 诺拉对话条（360×64 底部居中）
# ---------------------------------------------------------------------------

func _draw_dialogue() -> void:
	var r := Rect2(140, 288, 360, 64)
	var bg := UITheme.tex("ui_dialogue_bar_empty_360x64.png")
	if bg:
		draw_texture_rect(bg, r, false)
	else:
		UITheme.draw_panel(self, r, UITheme.COL_BG, UITheme.COL_BORDER, 1)
	var plate := UITheme.tex("ui_nameplate_nora_48x14.png")
	if plate:
		draw_texture(plate, Vector2(152, 293))
	else:
		UITheme.draw_panel(self, Rect2(152, 293, 48, 14), UITheme.COL_BG, UITheme.COL_GOLD, 1)
		UITheme.draw_text(self, Vector2(160, 294), UIRoot.dialogue_speaker, 12, UITheme.COL_GOLD)

	if UIRoot.dialogue_lines.is_empty():
		return
	var idx: int = clampi(UIRoot.dialogue_index, 0, UIRoot.dialogue_lines.size() - 1)
	var full: String = str(UIRoot.dialogue_lines[idx])
	var lines := UITheme.wrap_text(full, 328.0, 12)
	var revealed := int(floor(UIRoot.dialogue_char_progress))
	var consumed := 0
	var ty := 312.0
	for ln in lines:
		var s := str(ln)
		var remain := revealed - consumed
		var show := s
		if remain <= 0:
			show = ""
		elif remain < s.length():
			show = s.substr(0, remain)
		consumed += s.length()
		if show != "":
			UITheme.draw_text(self, Vector2(156, ty), show, 12, UITheme.COL_TEXT)
		ty += 15.0
	var hint := TextTable.t("dialogue.hint")
	var hw := UITheme.text_width(hint, 12)
	UITheme.draw_text(self, Vector2(r.end.x - 10 - hw, r.end.y - 14), hint, 12, UITheme.COL_TEXT_DIM)


# ---------------------------------------------------------------------------
# 暂停页（320×200）
# ---------------------------------------------------------------------------

func _draw_pause() -> void:
	var r := Rect2(160, 80, 320, 200)
	UITheme.draw_panel(self, r, UITheme.COL_BG, UITheme.COL_BORDER, 1)
	UITheme.draw_text(self, Vector2(r.position.x + 12, r.position.y + 7), TextTable.t("pause.title"), 12, UITheme.COL_GOLD)
	var ch := TextTable.t("pause.continue_hint")
	UITheme.draw_text(self, Vector2(r.end.x - 12 - UITheme.text_width(ch, 12), r.position.y + 7), ch, 12, UITheme.COL_TEXT_DIM)
	draw_rect(Rect2(r.position.x + 10, r.position.y + 22, r.size.x - 20, 1), UITheme.COL_BORDER)

	# 当前目标
	UITheme.draw_text(self, Vector2(r.position.x + 12, r.position.y + 25), TextTable.t("pause.objective_label"), 12, UITheme.COL_TEXT_DIM)
	UITheme.draw_wrapped(self, Vector2(r.position.x + 12, r.position.y + 38), GameState.get_objective_text(), r.size.x - 24, 12, UITheme.COL_ACCENT, 13.0)

	# 已获线索
	var clue_label := TextTable.fmt("pause.clues_label", [GameState.clues_count()])
	UITheme.draw_text(self, Vector2(r.position.x + 12, r.position.y + 54), clue_label, 12, UITheme.COL_TEXT_DIM)
	var cr_note: Rect2 = UIRoot.get_pause_clue_rect("note")
	var cr_wall: Rect2 = UIRoot.get_pause_clue_rect("wall")
	_draw_clue_box(cr_note, "pause.clue_note", GameState.has_flag(&"read_note"))
	_draw_clue_box(cr_wall, "pause.clue_wall", GameState.has_flag(&"read_wall_clue"))
	draw_rect(Rect2(r.position.x + 10, r.position.y + 88, r.size.x - 20, 1), UITheme.COL_BORDER)

	# 左列：操作
	var lx := r.position.x + 12.0
	UITheme.draw_text(self, Vector2(lx, r.position.y + 92), TextTable.t("pause.controls_label"), 12, UITheme.COL_GOLD)
	UITheme.draw_text(self, Vector2(lx, r.position.y + 106), TextTable.t("pause.controls1"), 12, UITheme.COL_TEXT)
	UITheme.draw_text(self, Vector2(lx, r.position.y + 118), TextTable.t("pause.controls2"), 12, UITheme.COL_TEXT)
	UITheme.draw_text(self, Vector2(lx, r.position.y + 130), TextTable.t("pause.controls3"), 12, UITheme.COL_TEXT)

	# 右列：三咒语表（图标 + 名称 + 一句作用）
	var rx := r.position.x + 150.0
	UITheme.draw_text(self, Vector2(rx, r.position.y + 92), TextTable.t("pause.spells_label"), 12, UITheme.COL_GOLD)
	var sy := r.position.y + 105.0
	for sid in SpellSystem.get_ring_order():
		var def := SpellSystem.get_spell(sid)
		if def == null:
			continue
		if def.icon:
			draw_texture(def.icon, Vector2(rx, sy))
		UITheme.draw_text(self, Vector2(rx + 16, sy), def.get_display_name(), 12, def.color_soft)
		UITheme.draw_text(self, Vector2(rx, sy + 11), def.get_caption(), 12, UITheme.COL_TEXT)
		sy += 19.0

	# 按钮
	var b_cont: Rect2 = UIRoot.get_pause_button_rect("continue")
	var b_res: Rect2 = UIRoot.get_pause_button_rect("restart")
	_draw_button(b_cont, TextTable.t("pause.continue"), UITheme.COL_BORDER)
	var res_text := TextTable.t("pause.restart_confirm") if UIRoot.pause_confirm_restart else TextTable.t("pause.restart")
	_draw_button(b_res, res_text, UITheme.COL_GOLD if UIRoot.pause_confirm_restart else UITheme.COL_BORDER)


func _draw_clue_box(rect: Rect2, name_key: String, unlocked: bool) -> void:
	UITheme.draw_panel(self, rect, UITheme.COL_BG, UITheme.COL_GOLD if unlocked else UITheme.COL_BORDER, 1)
	var text := TextTable.t(name_key) if unlocked else TextTable.t("pause.clue_locked")
	var tw := UITheme.text_width(text, 12)
	UITheme.draw_text(self, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + 3), text, 12, UITheme.COL_TEXT if unlocked else UITheme.COL_TEXT_DIM)


func _draw_button(rect: Rect2, text: String, border: Color) -> void:
	UITheme.draw_panel(self, rect, Color("#1e2b46"), border, 1)
	var tw := UITheme.text_width(text, 12)
	UITheme.draw_text(self, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + (rect.size.y - 12) * 0.5 - 1), text, 12, UITheme.COL_ACCENT)


# ---------------------------------------------------------------------------
# 结算卡（320×180）
# ---------------------------------------------------------------------------

func _draw_result() -> void:
	var r := Rect2(160, 90, 320, 180)
	UITheme.draw_panel(self, r, UITheme.COL_BG, UITheme.COL_BORDER, 1)
	# 顶部金色强调线
	draw_rect(Rect2(r.position.x + 10, r.position.y + 4, r.size.x - 20, 1), UITheme.COL_GOLD)

	var title := TextTable.t("result.title")
	var tw := UITheme.text_width(title, 12)
	UITheme.draw_text(self, Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + 12), title, 12, UITheme.COL_GOLD)
	var sub := TextTable.t("result.subtitle")
	var sw := UITheme.text_width(sub, 12)
	UITheme.draw_text(self, Vector2(r.position.x + (r.size.x - sw) * 0.5, r.position.y + 28), sub, 12, UITheme.COL_TEXT)
	draw_rect(Rect2(r.position.x + 10, r.position.y + 44, r.size.x - 20, 1), UITheme.COL_BORDER)

	var sy := r.position.y + 50.0
	for sid in SpellSystem.get_ring_order():
		var def := SpellSystem.get_spell(sid)
		if def == null:
			continue
		if def.icon:
			draw_texture(def.icon, Vector2(r.position.x + 24, sy))
		UITheme.draw_text(self, Vector2(r.position.x + 42, sy), def.get_display_name(), 12, def.color_soft)
		UITheme.draw_text(self, Vector2(r.position.x + 84, sy), def.get_caption(), 12, UITheme.COL_TEXT)
		sy += 16.0

	var elapsed := int(round(float(UIRoot.result_stats.get("elapsed_s", 0.0))))
	var mm := elapsed / 60
	var ss := elapsed % 60
	var time_str := "%02d:%02d" % [mm, ss]
	var stats := TextTable.fmt("result.stats", [time_str, int(UIRoot.result_stats.get("cast_count", 0)), int(UIRoot.result_stats.get("wrong_cast", 0)), int(UIRoot.result_stats.get("clues", 0))])
	var stw := UITheme.text_width(stats, 12)
	UITheme.draw_text(self, Vector2(r.position.x + (r.size.x - stw) * 0.5, r.position.y + 102), stats, 12, UITheme.COL_TEXT)
	draw_rect(Rect2(r.position.x + 10, r.position.y + 120, r.size.x - 20, 1), UITheme.COL_BORDER)

	var b_res: Rect2 = UIRoot.get_result_button_rect("restart")
	var b_quit: Rect2 = UIRoot.get_result_button_rect("quit")
	_draw_button(b_res, TextTable.t("result.restart"), UITheme.COL_GOLD if UIRoot.result_focus == 0 else UITheme.COL_BORDER)
	_draw_button(b_quit, TextTable.t("result.quit"), UITheme.COL_GOLD if UIRoot.result_focus == 1 else UITheme.COL_BORDER)

	var hint := TextTable.t("result.hint")
	var hw := UITheme.text_width(hint, 12)
	UITheme.draw_text(self, Vector2(r.position.x + (r.size.x - hw) * 0.5, r.position.y + 158), hint, 12, UITheme.COL_TEXT_DIM)

class_name HudLayer
extends Control
## 无 HUD 世界内的常驻/瞬态元素：像素准星（3 态）、环形咒语页、首次拾杖提示、咒语切换标签。
## 无常驻血条/任务条/技能栏。

const CROSSHAIR := {
	0: "ui_crosshair_normal_13x13.png",
	1: "ui_crosshair_target_13x13.png",
	2: "ui_crosshair_far_13x13.png",
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var mouse_pos := get_viewport().get_mouse_position() if get_viewport() else Vector2(320, 180)
	_draw_crosshair(mouse_pos)
	_draw_first_hint()
	_draw_toast()
	_draw_ring()


func _draw_crosshair(mouse_pos: Vector2) -> void:
	var state: int = UIRoot.pointer_state
	var tex_name: String = CROSSHAIR.get(state, CROSSHAIR[0])
	var tex := UITheme.tex(tex_name)
	if tex:
		draw_texture(tex, Vector2(round(mouse_pos.x) - 6, round(mouse_pos.y) - 6))


func _draw_first_hint() -> void:
	if UIRoot.first_hint_timer <= 0.0:
		return
	var w := 344.0
	var h := 38.0
	var x := (640.0 - w) * 0.5
	var y := 360.0 - h - 6.0
	UITheme.draw_panel(self, Rect2(x, y, w, h), UITheme.COL_BG, UITheme.COL_BORDER, 1)
	var l1 := TextTable.t("hint.first_cast.line1")
	var l2 := TextTable.t("hint.first_cast.line2")
	var w1 := UITheme.text_width(l1, 12)
	var w2 := UITheme.text_width(l2, 12)
	UITheme.draw_text(self, Vector2(x + (w - w1) * 0.5, y + 5), l1, 12, UITheme.COL_ACCENT)
	UITheme.draw_text(self, Vector2(x + (w - w2) * 0.5, y + 20), l2, 12, UITheme.COL_GOLD)


func _draw_toast() -> void:
	if UIRoot.toast_timer <= 0.0 or UIRoot.toast_def == null:
		return
	var def: SpellDef = UIRoot.toast_def
	var text := def.get_display_name()
	if UIRoot.toast_first:
		text = "%s：%s" % [def.get_display_name(), def.get_caption()]
	var w := 24.0 + UITheme.text_width(text, 12) + 8.0
	var h := 18.0
	var screen := UIRoot.world_to_screen(UIRoot.toast_anchor_world)
	var x := clampf(screen.x - w * 0.5, 4.0, 640.0 - w - 4.0)
	var y := clampf(screen.y - 30.0, 4.0, 356.0)
	UITheme.draw_panel(self, Rect2(x, y, w, h), UITheme.COL_BG, UITheme.COL_BORDER, 1)
	if def.icon:
		draw_texture(def.icon, Vector2(x + 5, y + 3))
	UITheme.draw_text(self, Vector2(x + 20, y + 3), text, 12, def.color_soft)


func _slot_texture(id: StringName) -> Texture2D:
	return UITheme.tex("ui_spell_slot_24x24.png")


func _draw_ring() -> void:
	if not UIRoot.ring_open:
		return
	var centers: Dictionary = UIRoot.get_ring_slot_centers()
	var selected_tex := UITheme.tex("ui_spell_slot_selected_24x24.png")
	var normal_tex := UITheme.tex("ui_spell_slot_24x24.png")
	var hovered_def: SpellDef = null
	for id in SpellSystem.get_ring_order():
		if not centers.has(id):
			continue
		var def := SpellSystem.get_spell(id)
		if def == null:
			continue
		var c: Vector2 = centers[id]
		var hovered: bool = UIRoot.ring_hover_id == id
		var selected: bool = SpellSystem.current_id == id
		if hovered:
			hovered_def = def
		var slot_pos := Vector2(round(c.x - 12.0), round(c.y - 12.0))
		if hovered:
			# 槽位放大 1px 并高亮
			UITheme.draw_panel(self, Rect2(slot_pos.x - 1, slot_pos.y - 1, 26, 26), UITheme.COL_BG, def.color_soft, 1)
			if selected_tex:
				draw_texture_rect(selected_tex, Rect2(slot_pos.x, slot_pos.y, 24, 24), false)
		else:
			if selected_tex and selected:
				draw_texture_rect(selected_tex, Rect2(slot_pos.x, slot_pos.y, 24, 24), false)
			elif normal_tex:
				draw_texture(normal_tex, slot_pos)
		if selected:
			# 当前已选咒语槽带暖白角标
			var cc := UITheme.COL_ACCENT
			draw_rect(Rect2(slot_pos.x - 3, slot_pos.y - 3, 6, 1), cc)
			draw_rect(Rect2(slot_pos.x - 3, slot_pos.y - 3, 1, 6), cc)
			draw_rect(Rect2(slot_pos.x + 21, slot_pos.y - 3, 6, 1), cc)
			draw_rect(Rect2(slot_pos.x + 26, slot_pos.y - 3, 1, 6), cc)
		if def.icon:
			draw_texture(def.icon, Vector2(round(c.x - 6.0), round(c.y - 6.0)))
		var nm := def.get_display_name()
		var nw := UITheme.text_width(nm, 12)
		UITheme.draw_text(self, Vector2(c.x - nw * 0.5, c.y + 14.0), nm, 12, def.color_soft if (hovered or selected) else UITheme.COL_TEXT)

	# 说明行：悬停槽位优先，否则显示当前咒语
	var info_def: SpellDef = hovered_def
	if info_def == null:
		info_def = SpellSystem.get_current_spell()
	if info_def != null:
		var info := "%s：%s" % [info_def.get_display_name(), info_def.get_caption()]
		var iw := UITheme.text_width(info, 12) + 12.0
		var ix := clampf(UIRoot.ring_center.x - iw * 0.5, 4.0, 640.0 - iw - 4.0)
		var iy := clampf(UIRoot.ring_center.y + 56.0, 4.0, 360.0 - 20.0)
		UITheme.draw_panel(self, Rect2(ix, iy, iw, 18), UITheme.COL_BG, UITheme.COL_BORDER, 1)
		UITheme.draw_text(self, Vector2(ix + 6, iy + 3), info, 12, UITheme.COL_ACCENT)
	var hint := TextTable.t("ring.hint")
	var hw := UITheme.text_width(hint, 12) + 12.0
	var hx := clampf(UIRoot.ring_center.x - hw * 0.5, 4.0, 640.0 - hw - 4.0)
	var hy := clampf(UIRoot.ring_center.y + 78.0, 4.0, 360.0 - 18.0)
	UITheme.draw_text(self, Vector2(hx + 6, hy), hint, 12, UITheme.COL_TEXT_DIM)

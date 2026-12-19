class_name WorldPromptLayer
extends Control
## 世界锚定提示层：对象旁 [E] 提示条（四角角标 + 键帽 + 文字）与查看/失败浮字条。

var _prompt_text: String = ""
var _prompt_anchor: Vector2 = Vector2.ZERO
var _has_prompt: bool = false
var _floats: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func set_prompt(text: String, anchor_world: Vector2) -> void:
	_prompt_text = text
	_prompt_anchor = anchor_world
	_has_prompt = text != ""
	queue_redraw()


func clear_prompt() -> void:
	_has_prompt = false
	_prompt_text = ""
	queue_redraw()


func show_float(world_pos: Vector2, text: String, duration: float = 1.8) -> void:
	if text == "":
		return
	# 同锚点后到覆盖先到
	for i in range(_floats.size() - 1, -1, -1):
		var f: Dictionary = _floats[i]
		if f.world_pos.distance_to(world_pos) < 2.0:
			_floats.remove_at(i)
	_floats.append({"world_pos": world_pos, "text": text, "left": duration, "dur": duration})
	if _floats.size() > 4:
		_floats.pop_front()
	queue_redraw()


func toggle_float(world_pos: Vector2, text: String, duration: float = 2.8) -> void:
	for i in range(_floats.size() - 1, -1, -1):
		var f: Dictionary = _floats[i]
		if f.world_pos.distance_to(world_pos) < 2.0 and str(f.text) == text:
			_floats.remove_at(i)
			queue_redraw()
			return
	show_float(world_pos, text, duration)


func clear_all() -> void:
	_floats.clear()
	clear_prompt()


func get_floats() -> Array:
	return _floats.duplicate(true)


func get_last_float_text() -> String:
	if _floats.is_empty():
		return ""
	return str(_floats[_floats.size() - 1].text)


func get_prompt_text() -> String:
	return _prompt_text if _has_prompt else ""


func _process(delta: float) -> void:
	if not _floats.is_empty():
		for i in range(_floats.size() - 1, -1, -1):
			var f: Dictionary = _floats[i]
			f.left = float(f.left) - delta
			if float(f.left) <= 0.0:
				_floats.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if _has_prompt:
		_draw_prompt()
	for f in _floats:
		_draw_float(f)


func _draw_prompt() -> void:
	var screen := UIRoot.world_to_screen(_prompt_anchor)
	# 四角 1px 暖白角标（8px 角）围绕对象锚点
	var box := Rect2(screen.x - 14, screen.y - 14, 28, 28)
	var c := UITheme.COL_TEXT
	for corner in [
		[box.position, Vector2(1, 1)],
		[Vector2(box.end.x - 1, box.position.y), Vector2(-1, 1)],
		[Vector2(box.position.x, box.end.y - 1), Vector2(1, -1)],
		[box.end - Vector2(1, 1), Vector2(-1, -1)],
	]:
		var p: Vector2 = corner[0]
		var s: Vector2 = corner[1]
		draw_rect(Rect2(p.x if s.x > 0 else p.x - 7, p.y, 8, 1), c)
		draw_rect(Rect2(p.x, p.y if s.y > 0 else p.y - 7, 1, 8), c)

	# 提示条：深蓝底 + 键帽 E + 暖白字
	var label := _prompt_text
	var bar_w := maxf(48.0, 20.0 + UITheme.text_width(label, 12) + 8.0)
	var bar_h := 16.0
	var bx := clampf(screen.x - bar_w * 0.5, 4.0, 640.0 - bar_w - 4.0)
	var by := clampf(screen.y + 18.0, 4.0, 360.0 - bar_h - 4.0)
	UITheme.draw_panel(self, Rect2(bx, by, bar_w, bar_h), UITheme.COL_BG, UITheme.COL_BORDER, 1)
	# 12×12 键帽：深蓝底 + 冷灰 1px 边 + 暖白 E（与 U2 素材同规格）
	UITheme.draw_panel(self, Rect2(bx + 4, by + 2, 12, 12), Color("#253a5e"), Color("#577277"), 1)
	var ew := UITheme.text_width("E", 12)
	UITheme.draw_text(self, Vector2(bx + 4 + (12.0 - ew) * 0.5, by + 2), "E", 12, UITheme.COL_ACCENT)
	UITheme.draw_text(self, Vector2(bx + 19, by + 2), label, 12, UITheme.COL_TEXT)


func _draw_float(f: Dictionary) -> void:
	var screen := UIRoot.world_to_screen(f.world_pos)
	var max_text_w := 176.0
	var lines := UITheme.wrap_text(str(f.text), max_text_w, 12)
	var line_h := 14.0
	var box_w := 0.0
	for ln in lines:
		box_w = maxf(box_w, UITheme.text_width(str(ln), 12))
	box_w = clampf(box_w + 16.0, 96.0, 192.0)
	var box_h := maxf(24.0, lines.size() * line_h + 10.0)
	var x := clampf(screen.x - box_w * 0.5, 4.0, 640.0 - box_w - 4.0)
	var y := clampf(screen.y - box_h - 4.0, 4.0, 360.0 - box_h - 4.0)
	UITheme.draw_panel(self, Rect2(x, y, box_w, box_h), UITheme.COL_BG, UITheme.COL_BORDER, 1)
	draw_rect(Rect2(x, y, box_w, 1), Color(0.90, 0.84, 0.70, 0.55))
	var ty := y + 5.0
	for ln in lines:
		var lw := UITheme.text_width(str(ln), 12)
		UITheme.draw_text(self, Vector2(x + (box_w - lw) * 0.5, ty), str(ln), 12, UITheme.COL_TEXT)
		ty += line_h

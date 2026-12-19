class_name UITheme
extends RefCounted
## 切片 UI 统一主题：不透明深蓝面板 + 暖白文字 + 1px 冷灰边；OFL 中文像素字体（关闭抗锯齿）。

const FONT_PATH := "res://assets/fonts/fusion-pixel-12px-proportional-zh_hans.ttf"
const COL_BG := Color("#172038")
const COL_BG_DEEP := Color("#10141f")
const COL_BORDER := Color("#394a50")
const COL_TEXT := Color("#e7d5b3")
const COL_TEXT_DIM := Color("#a8b5b2")
const COL_ACCENT := Color("#ebede9")
const COL_GOLD := Color("#e8c170")
const COL_CYAN := Color("#73bed3")
const COL_MAGENTA := Color("#c65197")
const COL_PARCHMENT := Color("#e7d5b3")
const COL_INK := Color("#172038")
const COL_WINE := Color("#752438")

const UI_DIR := "res://assets/slice_v1/ui/"

static var _font: Font = null
static var _nine_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

const ALL_UI_TEXTURES := [
	"ui_crosshair_normal_13x13.png", "ui_crosshair_target_13x13.png", "ui_crosshair_far_13x13.png",
	"ui_prompt_keycap_e_12x12.png", "ui_target_marker_24x24.png", "ui_spell_slot_24x24.png",
	"ui_spell_slot_selected_24x24.png", "ui_spell_icon_lumos_12x12.png", "ui_spell_icon_leviosa_12x12.png",
	"ui_spell_icon_alohomora_12x12.png", "ui_wax_seal_16x16.png", "ui_dialogue_bar_empty_360x64.png",
	"ui_dialogue_bar_360x64.png", "ui_nameplate_nora_48x14.png", "ui_clue_marker_16x16.png",
	"ui_letter_overlay_320x160.png", "ui_pause_overlay_320x200.png", "ui_result_card_320x180.png",
	"ui_prompt_bar_frame_48x16.png", "ui_text_bar_empty_160x32.png", "ui_spell_ring_page_160x128.png",
]


static func preload_ui_textures() -> void:
	for n in ALL_UI_TEXTURES:
		tex(n)


static func tex(file_name: String) -> Texture2D:
	if not _tex_cache.has(file_name):
		_tex_cache[file_name] = load(UI_DIR + file_name) as Texture2D
	return _tex_cache[file_name]


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH) as Font
	return _font


static func text_width(text: String, size: int = 12) -> float:
	return font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func draw_text(ci: CanvasItem, pos: Vector2, text: String, size: int = 12, color: Color = COL_TEXT, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := font()
	var baseline := pos.y + f.get_ascent(size)
	ci.draw_string(f, Vector2(round(pos.x), round(baseline)), text, align, width, size, color)


static func draw_panel(ci: CanvasItem, rect: Rect2, bg: Color = COL_BG, border: Color = COL_BORDER, bw: int = 1) -> void:
	ci.draw_rect(rect, bg)
	if bw > 0:
		var r := rect
		ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, bw), border)
		ci.draw_rect(Rect2(r.position.x, r.position.y + r.size.y - bw, r.size.x, bw), border)
		ci.draw_rect(Rect2(r.position.x, r.position.y, bw, r.size.y), border)
		ci.draw_rect(Rect2(r.position.x + r.size.x - bw, r.position.y, bw, r.size.y), border)


static func draw_panel_highlight(ci: CanvasItem, rect: Rect2, border: Color) -> void:
	draw_panel(ci, rect, COL_BG, border, 1)


static func wrap_text(text: String, max_width: float, size: int = 12) -> Array:
	var lines: Array = []
	var f := font()
	for para in text.split("\n"):
		var cur := ""
		for i in para.length():
			var ch := para[i]
			var test := cur + ch
			if cur != "" and f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
				lines.append(cur)
				cur = ch
			else:
				cur = test
		lines.append(cur)
	return lines


static func draw_wrapped(ci: CanvasItem, pos: Vector2, text: String, max_width: float, size: int = 12, color: Color = COL_TEXT, line_height: float = 14.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var lines := wrap_text(text, max_width, size)
	var y := pos.y
	for ln in lines:
		draw_text(ci, Vector2(pos.x, y), str(ln), size, color, max_width, align)
		y += line_height
	return y


static func get_stylebox(tex_name: String, margin: int = 8) -> StyleBoxTexture:
	var key := "%s_%d" % [tex_name, margin]
	if _nine_cache.has(key):
		return _nine_cache[key]
	var sb := StyleBoxTexture.new()
	sb.texture = load(UI_DIR + tex_name) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	_nine_cache[key] = sb
	return sb


static func draw_spell_row(ci: CanvasItem, pos: Vector2, spell_id: String, color: Color, show_caption: bool = true, text_color: Color = COL_TEXT) -> float:
	## 画图标 + 名称 + 一句作用，返回占用宽度。
	var icon := tex("ui_spell_icon_%s_12x12.png" % spell_id)
	if icon:
		ci.draw_texture(icon, Vector2(round(pos.x), round(pos.y)))
	var x := pos.x + 16.0
	draw_text(ci, Vector2(x, pos.y), TextTable.spell_name(spell_id), 12, color)
	x += text_width(TextTable.spell_name(spell_id), 12) + 6.0
	if show_caption:
		draw_text(ci, Vector2(x, pos.y), TextTable.spell_caption(spell_id), 12, text_color)
		x += text_width(TextTable.spell_caption(spell_id), 12)
	return x - pos.x

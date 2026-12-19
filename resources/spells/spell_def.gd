class_name SpellDef
extends Resource
## 单个咒语的数据定义（照明 / 悬浮 / 开锁）。数值与文案键均可在 .tres 中修改。

@export var id: StringName = &""
@export var internal_codename: String = ""
@export var display_name_key: String = ""
@export var caption_key: String = ""
@export var color_main: Color = Color.WHITE
@export var color_soft: Color = Color.WHITE
@export var color_dark: Color = Color.WHITE
@export var icon: Texture2D
@export var target_tags: Array[StringName] = []
@export var orb_speed: float = 420.0
@export var range_px: float = 260.0
@export var windup_s: float = 0.15
@export var cooldown_s: float = 0.45
@export var hit_fx_key: StringName = &""
@export var fizzle_fx_key: StringName = &""
@export var orb_color_key: String = "gold"
@export var miss_text_key: String = ""
@export var ring_slot: int = 0
@export var show_in_ring: bool = true
@export var cast_sfx_key: String = ""
@export var hit_sfx_key: String = ""
@export var max_hits: int = 1


func get_display_name() -> String:
	return TextTable.t(display_name_key)


func get_caption() -> String:
	return TextTable.t(caption_key)


func has_tag(tag: StringName) -> bool:
	return target_tags.has(tag)


func covers_tags(tags: Array) -> bool:
	for tag in tags:
		if not target_tags.has(StringName(tag)):
			return false
	return true

class_name TextTable
extends RefCounted
## 统一文案表：全部界面文本来自 res://resources/text/zh_cn.json。
## display_mode = "internal"（默认，内部代号）或 "public"（对外原创命名）。

const TABLE_PATH := "res://resources/text/zh_cn.json"

static var display_mode := "internal"
static var _data: Dictionary = {}
static var _loaded := false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var raw := FileAccess.get_file_as_string(TABLE_PATH)
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		_data = parsed
	else:
		push_error("TextTable 加载失败: %s" % TABLE_PATH)


static func has_key(key: String) -> bool:
	_ensure_loaded()
	return _data.has(key)


static func t(key: String) -> String:
	_ensure_loaded()
	if display_mode == "public" and _data.has(key + "_public"):
		return str(_data[key + "_public"])
	if _data.has(key):
		return str(_data[key])
	push_warning("TextTable 缺少键: %s" % key)
	return key


static func arr(key: String) -> Array:
	_ensure_loaded()
	var v = _data.get(key, [])
	if v is Array:
		return v
	return [str(v)]


static func fmt(key: String, args: Array) -> String:
	var s := t(key)
	var out := s
	for a in args:
		var idx := out.find("%")
		if idx < 0:
			break
		# 支持 %s / %d
		out = out.substr(0, idx) + str(a) + out.substr(idx + 2)
	return out


static func spell_name(spell_id: String) -> String:
	return t("spell.%s.name" % spell_id)


static func spell_caption(spell_id: String) -> String:
	return t("spell.%s.caption" % spell_id)

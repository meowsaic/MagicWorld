class_name SliceFx
extends RefCounted
## 切片运行时特效工具：按资产路径加载帧序列并生成一次性播放器。

const SLICE_FX := "res://assets/slice_v1/fx/"

static func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D


static func spawn_frames(parent: Node, frame_paths: Array, pos: Vector2, fps: float, loop: bool = false, auto_free: bool = true, z: int = 27, centered: bool = true) -> FrameAnim:
	if parent == null or not is_instance_valid(parent):
		return null
	var node := FrameAnim.new()
	var textures: Array = []
	for p in frame_paths:
		textures.append(_tex(str(p)))
	node.centered = centered
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = pos
	node.z_index = z
	node.auto_free = auto_free
	node.setup(textures, fps, loop)
	parent.add_child(node)
	return node


static func spawn_orb_frames(paths: Array, pos: Vector2, z: int = 27, centered: bool = true) -> FrameAnim:
	var node := FrameAnim.new()
	var textures: Array = []
	for p in paths:
		textures.append(_tex(str(p)))
	node.centered = centered
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = pos
	node.z_index = z
	node.auto_free = false
	node.setup(textures, 12.0, true)
	return node


static func spell_color_key(spell: SpellDef) -> String:
	if spell == null:
		return "gold"
	return spell.orb_color_key


static func fizzle_frames(color_key: String) -> Array:
	return [
		SLICE_FX + "fx_fizzle_%s_01_24x24.png" % color_key,
		SLICE_FX + "fx_fizzle_%s_02_24x24.png" % color_key,
		SLICE_FX + "fx_fizzle_%s_03_24x24.png" % color_key,
	]


static func orb_frames(color_key: String) -> Array:
	return [
		SLICE_FX + "fx_spell_orb_%s_01_16x16.png" % color_key,
		SLICE_FX + "fx_spell_orb_%s_02_16x16.png" % color_key,
		SLICE_FX + "fx_spell_orb_%s_03_16x16.png" % color_key,
	]


static func trail_frames(color_key: String) -> Array:
	return [
		SLICE_FX + "fx_spell_orb_trail_%s_01_8x8.png" % color_key,
		SLICE_FX + "fx_spell_orb_trail_%s_02_8x8.png" % color_key,
		SLICE_FX + "fx_spell_orb_trail_%s_03_8x8.png" % color_key,
	]


static func flame_frames() -> Array:
	return [
		SLICE_FX + "fx_candle_flame_01_8x10.png",
		SLICE_FX + "fx_candle_flame_02_8x10.png",
		SLICE_FX + "fx_candle_flame_03_8x10.png",
	]


static func lumos_burst_frames() -> Array:
	return [
		SLICE_FX + "fx_lumos_burst_01_64x64.png",
		SLICE_FX + "fx_lumos_burst_02_64x64.png",
		SLICE_FX + "fx_lumos_burst_03_64x64.png",
		SLICE_FX + "fx_lumos_burst_04_64x64.png",
	]


static func leviosa_field_frames() -> Array:
	return [
		SLICE_FX + "fx_leviosa_field_01_96x112.png",
		SLICE_FX + "fx_leviosa_field_02_96x112.png",
		SLICE_FX + "fx_leviosa_field_03_96x112.png",
		SLICE_FX + "fx_leviosa_field_04_96x112.png",
	]


static func alohomora_rings_frames() -> Array:
	return [
		SLICE_FX + "fx_alohomora_rings_01_40x40.png",
		SLICE_FX + "fx_alohomora_rings_02_40x40.png",
		SLICE_FX + "fx_alohomora_rings_03_40x40.png",
		SLICE_FX + "fx_alohomora_rings_04_40x40.png",
		SLICE_FX + "fx_alohomora_rings_05_40x40.png",
		SLICE_FX + "fx_alohomora_rings_06_40x40.png",
	]


static func alohomora_burst_frames() -> Array:
	return [
		SLICE_FX + "fx_alohomora_burst_01_48x48.png",
		SLICE_FX + "fx_alohomora_burst_02_48x48.png",
		SLICE_FX + "fx_alohomora_burst_03_48x48.png",
	]


static func spawn_fizzle(parent: Node, spell: SpellDef, pos: Vector2) -> void:
	var key := spell_color_key(spell)
	var fx := spawn_frames(parent, fizzle_frames(key), pos, 12.0, false, true, 27)
	if fx:
		fx.name = "Fizzle"


static func spawn_lumos_wall_glow(parent: Node, pos: Vector2) -> void:
	## 照明打空/打墙：40px 小光晕停留 0.6s 后熄灭（无文本、无副作用）。
	if parent == null or not is_instance_valid(parent):
		return
	var halo := Sprite2D.new()
	halo.texture = _tex(SLICE_FX + "fx_light_bands_gold_96x96.png")
	halo.centered = true
	halo.position = pos
	halo.z_index = 27
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(halo)
	var tw := halo.create_tween()
	tw.tween_interval(0.6)
	tw.tween_callback(halo.queue_free)

class_name OrbVisual
extends Node2D
## 咒语光球视觉：16×16 三帧旋转 + 3 点拖尾（V1，按咒语换色）。

var _orb: FrameAnim
var _trails: Array[FrameAnim] = []
var _history: Array[Vector2] = []
var _trail_max: int = 10


func setup(spell: SpellDef) -> void:
	z_index = 27
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var key := SliceFx.spell_color_key(spell)
	var trail_tex: Array = []
	for p in SliceFx.trail_frames(key):
		trail_tex.append(load(str(p)))
	for i in 3:
		var tr := FrameAnim.new()
		tr.centered = true
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.setup(trail_tex, 12.0, true, i)
		tr.z_index = -1
		tr.modulate = Color(1, 1, 1, 0.85)
		add_child(tr)
		_trails.append(tr)
	_orb = FrameAnim.new()
	_orb.centered = true
	_orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var orb_tex: Array = []
	for p in SliceFx.orb_frames(key):
		orb_tex.append(load(str(p)))
	_orb.setup(orb_tex, 12.0, true)
	add_child(_orb)
	_history.append(position)


func set_orb_position(p: Vector2) -> void:
	position = p
	_history.append(p)
	while _history.size() > _trail_max:
		_history.pop_front()
	_update_trails()


func _update_trails() -> void:
	var offs := [3, 6, 9]
	for i in _trails.size():
		var idx := maxi(0, _history.size() - 1 - offs[i])
		var p := _history[idx]
		_trails[i].global_position = p
		_trails[i].visible = _history.size() > offs[i]

class_name CueView
extends Node2D
## 常驻世界线索（不是 UI）：目标的三色 + 图标 + 2s 呼吸脉动；普通可交互物的暖白闪点。
## mode: target / spark / microlights

@export var mode: String = "target"
@export var cue_color: Color = Color("#e7d5b3")
@export var period_s: float = 2.0
@export var icon_tex: Texture2D
@export var marker_tex: Texture2D
@export var proximity_boost: bool = false
@export var nudge_boost: bool = false

var _t: float = 0.0
var _marker: Sprite2D
var _icon: Sprite2D
var _micro_offsets: Array = [Vector2(24, 66), Vector2(48, 106), Vector2(72, 76)]


func _ready() -> void:
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if mode == "target":
		if marker_tex == null:
			marker_tex = load("res://assets/slice_v1/ui/ui_target_marker_24x24.png")
		_marker = Sprite2D.new()
		_marker.texture = marker_tex
		_marker.centered = true
		_marker.modulate = cue_color
		add_child(_marker)
		if icon_tex != null:
			_icon = Sprite2D.new()
			_icon.texture = icon_tex
			_icon.centered = true
			_icon.position = Vector2(0, -24)
			add_child(_icon)
	else:
		_marker = null
		_icon = null


func set_icon(tex: Texture2D) -> void:
	icon_tex = tex
	if mode == "target" and _ready_done():
		_icon.texture = tex


func _ready_done() -> bool:
	return _marker != null


func set_proximity(boost: bool) -> void:
	proximity_boost = boost


func apply_nudge() -> void:
	nudge_boost = true


func _process(delta: float) -> void:
	_t += delta
	if mode == "target":
		var speed := 1.0
		if proximity_boost:
			speed *= 1.25
		if nudge_boost:
			speed *= 1.5
		var phase := _t * TAU / maxf(0.05, period_s) * speed
		var wave := 0.5 + 0.5 * sin(phase)
		var min_a := 0.40
		if proximity_boost:
			min_a = 0.55
		if nudge_boost:
			min_a = 0.65
		var a := lerpf(min_a, 1.0, wave)
		if _marker:
			_marker.modulate = Color(cue_color.r, cue_color.g, cue_color.b, a)
			var s := 1.0 + (0.12 if nudge_boost else 0.0) * wave
			_marker.scale = Vector2(s, s)
		if _icon:
			_icon.modulate = Color(1, 1, 1, lerpf(0.7, 1.0, wave))
	elif mode == "spark":
		queue_redraw()
	elif mode == "microlights":
		queue_redraw()


func _draw() -> void:
	if mode == "spark":
		var wave := 0.5 + 0.5 * sin(_t * TAU / maxf(0.05, period_s))
		var a := lerpf(0.45, 1.0, wave)
		var c := Color(cue_color.r, cue_color.g, cue_color.b, a)
		# 4px 小星点：中心 2x2 + 四向 1px 闪点
		draw_rect(Rect2(-1, -1, 2, 2), c)
		draw_rect(Rect2(-3, 0, 1, 1), c)
		draw_rect(Rect2(2, 0, 1, 1), c)
		draw_rect(Rect2(0, -3, 1, 1), c)
		draw_rect(Rect2(0, 2, 1, 1), c)
	elif mode == "microlights":
		# 3 点暖金 1px 微光按 1.2s 间隔依次明灭（硬切，无渐变）
		for i in _micro_offsets.size():
			var phase := fmod(_t + float(i) * 0.4, 1.2)
			if phase < 0.36:
				var p: Vector2 = _micro_offsets[i]
				draw_rect(Rect2(p.x - 1, p.y - 1, 2, 2), cue_color)
				draw_rect(Rect2(p.x - 2, p.y - 2, 4, 4), Color(cue_color.r, cue_color.g, cue_color.b, 1.0) if phase < 0.12 else Color(cue_color.r, cue_color.g, cue_color.b, 0.0))

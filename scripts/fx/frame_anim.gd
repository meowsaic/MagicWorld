class_name FrameAnim
extends Sprite2D
## 逐帧动画精灵：帧来自独立 PNG 文件数组（水平/状态分文件），保持 centered=false 或居中。
## 不写死帧数，由场景/资源传入。

var frames: Array[Texture2D] = []
var fps: float = 8.0
var loop: bool = true
var playing: bool = true
var auto_free: bool = false
var _time: float = 0.0
var _index: int = 0


func setup(frame_textures: Array, target_fps: float, should_loop: bool = true, start_index: int = 0) -> void:
	frames = []
	for t in frame_textures:
		if t is Texture2D:
			frames.append(t)
	fps = maxf(0.01, target_fps)
	loop = should_loop
	playing = true
	_time = 0.0
	_index = clampi(start_index, 0, maxi(0, frames.size() - 1))
	if frames.size() > 0:
		texture = frames[_index]


func set_frame_index(i: int) -> void:
	if frames.is_empty():
		return
	_index = clampi(i, 0, frames.size() - 1)
	texture = frames[_index]


func _process(delta: float) -> void:
	if not playing or frames.size() <= 1:
		return
	_time += delta
	var step := int(_time * fps)
	if step <= 0:
		return
	if loop:
		var ni := (_index + step) % frames.size()
		_time = fmod(_time, 1.0 / fps)
		if ni != _index:
			_index = ni
			texture = frames[_index]
	else:
		if _index + step >= frames.size():
			_index = frames.size() - 1
			texture = frames[_index]
			playing = false
			if auto_free:
				queue_free()
		else:
			_index += step
			_time = fmod(_time, 1.0 / fps)
			texture = frames[_index]

extends Node
## InteractionSystem —— 可交互物注册表、最近可选判定、E 分发、提示刷新。

signal prompt_changed(node_or_null: Node, prompt_text: String, anchor_world: Vector2)

var _items: Array = []
var _current: Node = null
var _last_prompt_text: String = ""
var _last_anchor: Vector2 = Vector2(-9999, -9999)
var _has_emitted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process_unhandled_input(true)


func register(node: Node) -> void:
	if node == null or _items.has(node):
		return
	_items.append(node)


func unregister(node: Node) -> void:
	if node == null:
		return
	_items.erase(node)
	if _current == node:
		_current = null
		_emit_prompt(null, "", Vector2.ZERO)


func reset() -> void:
	_items.clear()
	_current = null
	_last_prompt_text = ""
	_last_anchor = Vector2(-9999, -9999)
	_has_emitted = false
	prompt_changed.emit(null, "", Vector2.ZERO)


func get_current() -> Node:
	return _current


func _emit_prompt(node: Node, text: String, anchor: Vector2) -> void:
	if _has_emitted and ((node == null and _current == null) and text == _last_prompt_text and anchor.is_equal_approx(_last_anchor)):
		return
	_last_prompt_text = text
	_last_anchor = anchor
	_has_emitted = true
	prompt_changed.emit(node, text, anchor)


func _physics_process(_delta: float) -> void:
	if GameState.ui_mode != GameState.UIMode.WORLD or SceneRouter.is_transitioning():
		if _current != null or _last_prompt_text != "":
			_current = null
			_emit_prompt(null, "", Vector2.ZERO)
		return
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return
	var px: float = player.global_position.x
	var best: Node = null
	var best_score: float = 1e9
	for it in _items:
		if it == null or not is_instance_valid(it) or not it.is_inside_tree():
			continue
		if not it.can_interact():
			continue
		var dist: float = it.get_distance_x(px)
		if dist > it.get_radius_px():
			continue
		var score: float = dist - float(it.get_priority())
		if not it.is_prompt_visible():
			score += 30.0
		if it == _current:
			score -= 0.01
		if score < best_score:
			best_score = score
			best = it

	if best != _current:
		_current = best
	if _current == null:
		if _last_prompt_text != "" or not _has_emitted:
			_emit_prompt(null, "", Vector2.ZERO)
		return
	var text: String = ""
	if _current.is_prompt_visible():
		text = _current.get_prompt()
	_emit_prompt(_current, text, _current.get_prompt_anchor())


func try_interact() -> bool:
	if _current == null or not is_instance_valid(_current):
		return false
	if not _current.can_interact():
		return false
	print("[SLICE] event=interact id=%s" % String(_current.interact_id))
	_current.interact(SceneRouter.get_player())
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("interact"):
		if GameState.ui_mode == GameState.UIMode.WORLD and not UIRoot.is_ring_open():
			if try_interact():
				get_viewport().set_input_as_handled()


func debug_snapshot() -> Dictionary:
	var cur_id := ""
	if _current != null and is_instance_valid(_current):
		cur_id = String(_current.interact_id)
	return {
		"item_count": _items.size(),
		"current": cur_id,
		"prompt_text": _last_prompt_text,
		"anchor": _last_anchor,
	}

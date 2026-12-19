extends SceneTree
## 一次性工具：向 project.godot 写入切片所需的 InputMap 动作。
## 运行：godot --headless --path . --script res://tools/add_input_map.gd


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.physical_keycode = code
	return ev


func _mouse(btn: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.device = -1
	ev.button_index = btn
	return ev


func _set_action(name: String, events: Array) -> void:
	ProjectSettings.set_setting("input/" + name, {"deadzone": 0.5, "events": events})


func _init() -> void:
	_set_action("move_left", [_key(KEY_A), _key(KEY_LEFT)])
	_set_action("move_right", [_key(KEY_D), _key(KEY_RIGHT)])
	_set_action("interact", [_key(KEY_E)])
	_set_action("cast", [_mouse(MOUSE_BUTTON_LEFT)])
	_set_action("spell_wheel_hold", [_mouse(MOUSE_BUTTON_RIGHT), _key(KEY_TAB)])
	_set_action("spell_1", [_key(KEY_1)])
	_set_action("spell_2", [_key(KEY_2)])
	_set_action("spell_3", [_key(KEY_3)])
	_set_action("spell_next", [_mouse(MOUSE_BUTTON_WHEEL_DOWN)])
	_set_action("spell_prev", [_mouse(MOUSE_BUTTON_WHEEL_UP)])
	_set_action("pause", [_key(KEY_ESCAPE)])
	_set_action("debug_toggle", [_key(KEY_F3)])
	_set_action("dev_layer_panel", [_key(KEY_F1)])
	var err := ProjectSettings.save()
	print("INPUT_MAP_SAVED err=%d" % err)
	quit(0 if err == OK else 1)

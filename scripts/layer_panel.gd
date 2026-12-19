extends PanelContainer
## F1 图层控制面板：显示 7 个图层的开关状态（按键 1–7 切换）。

const COLOR_ON := Color(0.458824, 0.635294, 0.262745)   # #75a743
const COLOR_OFF := Color(0.811765, 0.341176, 0.235294) # #cf573c
const NAME_ON := Color(0.905882, 0.835294, 0.701961)   # #e7d5b3
const NAME_OFF := Color(0.341176, 0.447059, 0.462745)  # #577277

@onready var _rows: VBoxContainer = $Margin/VBox/LayerRows


func set_layer_visible(index: int, is_visible: bool) -> void:
	if index < 0 or index >= _rows.get_child_count():
		return
	var row := _rows.get_child(index)
	var name_label := row.get_child(0) as Label
	var state_label := row.get_child(1) as Label
	state_label.text = "开" if is_visible else "关"
	state_label.add_theme_color_override("font_color", COLOR_ON if is_visible else COLOR_OFF)
	name_label.add_theme_color_override("font_color", NAME_ON if is_visible else NAME_OFF)

class_name SlicePlayer
extends CharacterBody2D
## 切片玩家：只沿地面走线水平移动，20×12 脚底碰撞，32×48 占位学生精灵 + 杖尖咒语色微光。

const CHAR_TEXTURE := "res://assets/generated/placeholder_student_32x48_4f.png"
const WALK_FRAME_TIME := 0.12
const WAND_TIP_OFFSET := Vector2(0.0, -26.0)

var _sprite: Sprite2D
var _glow: ColorRect
var _facing: int = 1
var _left: bool = false
var _right: bool = false
var _walk_time: float = 0.0
var _speed: float = 76.0
var _walk_line_y: float = 294.0
var _cast_flash_left: float = 0.0
var _glow_blink: float = 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_build_nodes()
	if not SpellSystem.spell_selected.is_connected(_on_spell_selected):
		SpellSystem.spell_selected.connect(_on_spell_selected)
	if not SpellSystem.cast_started.is_connected(_on_cast_started):
		SpellSystem.cast_started.connect(_on_cast_started)
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	if not GameState.ui_mode_changed.is_connected(_on_ui_mode_changed):
		GameState.ui_mode_changed.connect(_on_ui_mode_changed)
	_refresh_glow_color()
	_refresh_glow_visibility()


func _build_nodes() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.texture = load(CHAR_TEXTURE)
	_sprite.centered = false
	_sprite.offset = Vector2(-16, -48)
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	var shape := CollisionShape2D.new()
	shape.name = "FootShape"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 12)
	shape.shape = rect
	shape.position = Vector2(0, -6)
	add_child(shape)

	# 杖尖咒语色 4px 微光（不是 HUD，而是角色表现）
	_glow = ColorRect.new()
	_glow.name = "WandTipGlow"
	_glow.size = Vector2(4, 4)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.color = SpellSystem.get_current_spell().color_main if SpellSystem.get_current_spell() else Color("#e8c170")
	add_child(_glow)
	_update_glow_position()


func apply_room_config(room_def: RoomDef) -> void:
	if room_def == null:
		return
	_speed = room_def.walk_speed
	_walk_line_y = room_def.walk_line_y


func reset_for_spawn(spawn_pos: Vector2, facing: int = 1) -> void:
	global_position = Vector2(round(spawn_pos.x), spawn_pos.y)
	velocity = Vector2.ZERO
	_left = false
	_right = false
	_walk_time = 0.0
	_cast_flash_left = 0.0
	set_facing(facing)
	_sprite.frame = 0
	_update_glow_position()


func set_facing(dir: int) -> void:
	if dir == 0:
		return
	_facing = 1 if dir > 0 else -1
	if _sprite:
		_sprite.flip_h = _facing < 0
	_update_glow_position()


func get_facing() -> int:
	return _facing


func is_moving() -> bool:
	return velocity.x != 0.0


func get_move_dir() -> int:
	if not GameState.can_control_world() or UIRoot.is_ring_open():
		return 0
	return (1 if _right else 0) - (1 if _left else 0)


func get_wand_tip() -> Vector2:
	return global_position + Vector2(_facing * 14.0, WAND_TIP_OFFSET.y)


func _update_glow_position() -> void:
	if _glow == null:
		return
	var tip := Vector2(_facing * 14.0, WAND_TIP_OFFSET.y)
	_glow.position = Vector2(round(tip.x - 2.0), round(tip.y - 2.0))


func _refresh_glow_color() -> void:
	if _glow == null:
		return
	var s := SpellSystem.get_current_spell()
	if s:
		_glow.color = s.color_main


func _refresh_glow_visibility() -> void:
	if _glow == null:
		return
	_glow.visible = GameState.has_flag(&"has_wand")


func _on_spell_selected(_def: SpellDef, _first_time: bool) -> void:
	_refresh_glow_color()
	_refresh_glow_visibility()


func _on_cast_started(_def: SpellDef, _aim: Vector2) -> void:
	_cast_flash_left = 0.3
	_refresh_glow_color()


func _on_flag_changed(id: StringName, _value: Variant) -> void:
	if id == &"has_wand":
		_refresh_glow_visibility()


func _on_ui_mode_changed(mode: int) -> void:
	if mode != GameState.UIMode.WORLD:
		_left = false
		_right = false
		velocity = Vector2.ZERO


func refresh_after_reset() -> void:
	clear_move_keys()
	_cast_flash_left = 0.0
	velocity = Vector2.ZERO
	_refresh_glow_color()
	_refresh_glow_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if not GameState.can_control_world():
		return
	if event.is_action("move_left") and event is InputEventKey:
		_left = event.pressed
		get_viewport().set_input_as_handled()
	elif event.is_action("move_right") and event is InputEventKey:
		_right = event.pressed
		get_viewport().set_input_as_handled()


func clear_move_keys() -> void:
	_left = false
	_right = false


func _physics_process(delta: float) -> void:
	_cast_flash_left = maxf(0.0, _cast_flash_left - delta)
	_glow_blink += delta
	_update_glow_visual()

	if not GameState.can_control_world():
		_left = false
		_right = false
		velocity = Vector2.ZERO
		_animate(0.0, delta)
		return

	if UIRoot.is_ring_open():
		velocity = Vector2.ZERO
		_animate(0.0, delta)
		return

	var dir := 0.0
	if _left:
		dir -= 1.0
	if _right:
		dir += 1.0

	if dir != 0.0:
		velocity = Vector2(dir * _speed, 0.0)
		move_and_slide()
		position.y = _walk_line_y
		if dir != float(_facing):
			set_facing(int(dir))
	else:
		velocity = Vector2.ZERO
	_animate(dir, delta)


func _animate(dir: float, delta: float) -> void:
	if _sprite == null:
		return
	if dir != 0.0:
		_walk_time += delta
		_sprite.frame = 1 if int(_walk_time / WALK_FRAME_TIME) % 2 == 0 else 3
	else:
		_walk_time = 0.0
		_sprite.frame = 0


func _update_glow_visual() -> void:
	if _glow == null:
		return
	_glow.visible = GameState.has_flag(&"has_wand")
	var s := SpellSystem.get_current_spell()
	if s:
		var base: Color = s.color_main
		if _cast_flash_left > 0.0:
			_glow.color = s.color_soft
			_glow.size = Vector2(6, 6)
			_glow.position = Vector2(_facing * 14.0 - 3.0, WAND_TIP_OFFSET.y - 3.0)
		else:
			var on := int(_glow_blink / 0.28) % 2 == 0
			_glow.color = base if on else Color(base.r, base.g, base.b, 0.55)
			_glow.size = Vector2(4, 4)
			_glow.position = Vector2(round(_facing * 14.0 - 2.0), round(WAND_TIP_OFFSET.y - 2.0))

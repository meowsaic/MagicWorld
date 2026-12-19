class_name RoomBase
extends Node2D
## 房间基类：按技术设计七层结构创建节点，提供瓦片/精灵/动画/交互物/目标/门/响应面/转场工厂。
## 房间不保存跨房状态：每次进入 _ready 时读取 GameState 标记恢复外观与碰撞。

const SLICE := "res://assets/slice_v1/"
const V21 := "res://assets/gryffindor_v2_1/"
const GEN := "res://assets/generated/"
const GEN_SLICE := "res://assets/generated_slice/"
const WALL_TILESET := "res://resources/tilesets/wall_tileset_pack16.tres"
const FLOOR_TILESET := "res://resources/tilesets/floor_tileset_arc04.tres"
const RUG_TILESET := "res://resources/tilesets/rug_tileset_arc05.tres"

@export var room_id: StringName = &""
var room_def: RoomDef = null

var layer1_bg: Node2D
var layer2_arch: Node2D
var collision_root: StaticBody2D
var ysort_world: Node2D
var layer3_furniture: Node2D
var character_layer: Node2D
var layer5_fg: Node2D
var layer6_light: Node2D
var effects_root: Node2D
var interactables_root: Node2D
var targets_root: Node2D
var transitions_root: Node2D

var _interactable_nodes: Dictionary = {}


func _ready() -> void:
	room_def = SceneRouter.get_room_def(room_id)
	if room_def == null:
		room_def = load("res://resources/rooms/%s.tres" % String(room_id)) as RoomDef
	_init_layers()
	_build()
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	_apply_room_state()
	_on_room_ready()


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


func _init_layers() -> void:
	layer1_bg = Node2D.new()
	layer1_bg.name = "Layer1_背景"
	layer1_bg.z_index = -30
	add_child(layer1_bg)

	layer2_arch = Node2D.new()
	layer2_arch.name = "Layer2_建筑"
	layer2_arch.z_index = -20
	add_child(layer2_arch)

	collision_root = StaticBody2D.new()
	collision_root.name = "Collision"
	collision_root.collision_layer = 1
	collision_root.collision_mask = 0
	add_child(collision_root)

	ysort_world = Node2D.new()
	ysort_world.name = "YSort_World"
	ysort_world.y_sort_enabled = true
	add_child(ysort_world)

	layer3_furniture = Node2D.new()
	layer3_furniture.name = "Layer3_家具"
	layer3_furniture.y_sort_enabled = true
	ysort_world.add_child(layer3_furniture)

	character_layer = Node2D.new()
	character_layer.name = "Layer4_角色"
	character_layer.y_sort_enabled = true
	ysort_world.add_child(character_layer)

	layer5_fg = Node2D.new()
	layer5_fg.name = "Layer5_前景"
	layer5_fg.z_index = 20
	add_child(layer5_fg)

	layer6_light = Node2D.new()
	layer6_light.name = "Layer6_光效"
	layer6_light.z_index = -10
	add_child(layer6_light)

	effects_root = Node2D.new()
	effects_root.name = "Effects"
	effects_root.z_index = -5
	add_child(effects_root)

	interactables_root = Node2D.new()
	interactables_root.name = "Interactables"
	add_child(interactables_root)

	targets_root = Node2D.new()
	targets_root.name = "SpellTargets"
	add_child(targets_root)

	transitions_root = Node2D.new()
	transitions_root.name = "Transitions"
	add_child(transitions_root)


# --- 子类实现 ---
func _build() -> void:
	pass


func _apply_room_state() -> void:
	pass


func _on_room_ready() -> void:
	pass


func _on_room_flag_changed(_id: StringName, _value: Variant) -> void:
	pass


func _on_flag_changed(id: StringName, value: Variant) -> void:
	_on_room_flag_changed(id, value)


# ---------------------------------------------------------------------------
# 构建辅助
# ---------------------------------------------------------------------------

func add_sprite(parent: Node, tex_path: String, top_left: Vector2, node_name: String = "", flip_h: bool = false, z: int = 0) -> Sprite2D:
	var spr := Sprite2D.new()
	if node_name != "":
		spr.name = node_name
	spr.texture = load(tex_path) as Texture2D
	spr.centered = false
	spr.position = Vector2(round(top_left.x), round(top_left.y))
	spr.flip_h = flip_h
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if z != 0:
		spr.z_index = z
	parent.add_child(spr)
	return spr


func add_anim(parent: Node, frame_paths: Array, top_left: Vector2, fps: float, loop: bool = true, node_name: String = "", z: int = 0, play: bool = true) -> FrameAnim:
	var node := FrameAnim.new()
	if node_name != "":
		node.name = node_name
	var textures: Array = []
	for p in frame_paths:
		textures.append(load(str(p)) as Texture2D)
	node.centered = false
	node.position = Vector2(round(top_left.x), round(top_left.y))
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.z_index = z
	node.setup(textures, fps, loop)
	node.playing = play
	parent.add_child(node)
	return node


func make_tile_layer(node_name: String, tileset_path: String, pos: Vector2 = Vector2.ZERO) -> TileMapLayer:
	var tm := TileMapLayer.new()
	tm.name = node_name
	tm.tile_set = load(tileset_path) as TileSet
	tm.position = pos
	tm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return tm


func fill_wall_grid(tm: TileMapLayer, cols: int, rows: int, seed_value: int, warm_mode: String = "none") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for r in rows:
		for c in cols:
			var warm := false
			if warm_mode == "after_fire":
				var cx := c * 16
				warm = (cx >= 35 and cx <= 145 and r >= 9) or (cx >= 204 and cx <= 412 and r >= 10)
			elif warm_mode == "warm_mix":
				warm = rng.randf() < 0.82
			var idx := 0
			if warm:
				var roll := rng.randf()
				if warm_mode == "warm_mix":
					idx = 4 if roll < 0.7 else 5
				else:
					idx = 4 if roll < 0.5 else (5 if roll < 0.7 else 3)
			else:
				var roll2 := rng.randf()
				if roll2 < 0.6:
					idx = 0
				elif roll2 < 0.8:
					idx = 3
				elif roll2 < 0.9:
					idx = 1
				else:
					idx = 2
			var atlas := Vector2i(idx % 4, 0) if idx < 4 else Vector2i(idx - 4, 1)
			tm.set_cell(Vector2i(c, r), 0, atlas)


func fill_floor_grid(tm: TileMapLayer, cols: int) -> void:
	for r in 8:
		for c in cols:
			tm.set_cell(Vector2i(c, r), 0, Vector2i(c % 40, r))


func fill_wainscot(tm: TileMapLayer, cols: int) -> void:
	for c in cols:
		tm.set_cell(Vector2i(c, 0), 0, Vector2i(0, 2))
		tm.set_cell(Vector2i(c, 1), 0, Vector2i(1, 2))


func add_boundary_walls(width: float) -> void:
	var left := CollisionShape2D.new()
	left.name = "LeftWall"
	var lshape := RectangleShape2D.new()
	lshape.size = Vector2(20, 360)
	left.shape = lshape
	left.position = Vector2(0, 180)
	collision_root.add_child(left)
	var right := CollisionShape2D.new()
	right.name = "RightWall"
	var rshape := RectangleShape2D.new()
	rshape.size = Vector2(20, 360)
	right.shape = rshape
	right.position = Vector2(width, 180)
	collision_root.add_child(right)


func make_interactable(cfg: Dictionary) -> Interactable:
	var it := Interactable.new()
	it.name = str(cfg.get("id", "Interactable"))
	it.interact_id = StringName(cfg.get("id", ""))
	it.action = cfg.get("action", Interactable.Action.INSPECT)
	it.prompt_verb_key = str(cfg.get("prompt", "prompt.inspect"))
	it.inspect_text_key = str(cfg.get("inspect", ""))
	it.solved_inspect_text_key = str(cfg.get("solved_inspect", ""))
	it.blocked_text_key = str(cfg.get("blocked_text", ""))
	it.radius_px = float(cfg.get("radius", 48.0))
	it.required_flag = StringName(cfg.get("required_flag", ""))
	it.hide_prompt_when_flag = StringName(cfg.get("hide_prompt_flag", ""))
	it.prompt_show_flag = StringName(cfg.get("prompt_show_flag", ""))
	it.disable_when_flag = StringName(cfg.get("disable_flag", ""))
	it.enable_flag = StringName(cfg.get("enable_flag", ""))
	it.target_room_id = StringName(cfg.get("target_room", ""))
	it.target_spawn_id = StringName(cfg.get("target_spawn", ""))
	it.note_kind = str(cfg.get("note_kind", "note"))
	it.priority_bias = float(cfg.get("priority", 0.0))
	var ax: float = float(cfg.get("x", 0.0))
	it.position = Vector2(ax, 294.0)
	if cfg.has("anchor"):
		it.use_anchor_world = true
		it.anchor_world = cfg["anchor"]
	interactables_root.add_child(it)
	_interactable_nodes[it.interact_id] = it
	return it


func get_interactable(id: StringName) -> Interactable:
	return _interactable_nodes.get(id)


func make_target(def_id: StringName) -> SpellTarget:
	var path := "res://resources/targets/%s.tres" % String(def_id)
	var def := load(path) as SpellTargetDef
	if def == null:
		push_error("无法加载 SpellTargetDef: %s" % path)
		return null
	var t := SpellTarget.new()
	t.name = "Target_%s" % String(def_id)
	t.interact_id = def_id
	t.target_def = def
	t.rig = self
	t.position = Vector2(def.interact_x, 294.0)
	targets_root.add_child(t)
	return t


func make_gate(gate_id: StringName, open_flag: StringName, rect: Rect2, push_back_px: float = 0.0) -> Gate:
	var g := Gate.new()
	g.name = "Gate_%s" % String(gate_id)
	g.gate_id = gate_id
	g.open_flag = open_flag
	g.rect = rect
	g.push_back_px = push_back_px
	g.rig = self
	add_child(g)
	return g


func make_surface(surface_id: StringName, rect: Rect2, lines: Dictionary, opts: Dictionary = {}) -> SpellSurface:
	var s := SpellSurface.new()
	s.name = "Surface_%s" % String(surface_id)
	s.surface_id = surface_id
	s.hit_rect = rect
	s.lines = lines
	s.disable_flag = StringName(opts.get("disable_flag", ""))
	s.active_flag = StringName(opts.get("active_flag", ""))
	s.rig = self
	if opts.has("float_anchor"):
		s.use_float_anchor = true
		s.float_anchor = opts["float_anchor"]
	add_child(s)
	return s


func make_zone(zone_id: StringName, target_room: StringName, target_spawn: StringName, trigger_x: float, direction: int = 1, required_flag: StringName = &"") -> TransitionZone:
	var z := TransitionZone.new()
	z.name = "Zone_%s" % String(zone_id)
	z.zone_id = zone_id
	z.target_room_id = target_room
	z.target_spawn_id = target_spawn
	z.trigger_x = trigger_x
	z.direction = direction
	z.required_flag = required_flag
	transitions_root.add_child(z)
	return z


func slice_path(rel: String) -> String:
	return SLICE + rel


# ---------------------------------------------------------------------------
# 反馈钩子（供 SpellTarget / SpellSurface / Gate 调用）
# ---------------------------------------------------------------------------

func on_solve_started(_target: SpellTarget, _spell: SpellDef) -> void:
	pass


func on_target_failed(_target: SpellTarget, spell: SpellDef, hit_point: Vector2, _line_key: String) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)


func on_target_poked(_target: SpellTarget, spell: SpellDef, hit_point: Vector2) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)


func on_target_nudged(_target: SpellTarget) -> void:
	pass


func on_surface_action(_surface: SpellSurface, spell: SpellDef, hit_point: Vector2) -> void:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root != null and spell != null:
		SliceFx.spawn_fizzle(fx_root, spell, hit_point)


func on_gate_bump(_gate: Gate) -> void:
	pass


func spawn_fx_at(frames: Array, pos: Vector2, fps: float, loop: bool = false, auto_free: bool = true, z: int = 27) -> FrameAnim:
	var fx_root = SceneRouter.get_fx_root()
	if fx_root == null:
		return null
	return SliceFx.spawn_frames(fx_root, frames, pos, fps, loop, auto_free, z, true)

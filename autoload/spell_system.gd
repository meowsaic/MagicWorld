extends Node
## SpellSystem —— 咒语目录、选咒、冷却/前摇、光球模拟、命中分发、目标/响应面注册表。

signal spell_selected(def: SpellDef, first_time: bool)
signal cast_started(def: SpellDef, aim: Vector2)
signal cast_fired(def: SpellDef, origin: Vector2)
signal target_hit(target: Node, def: SpellDef)
signal surface_hit(surface: Node, def: SpellDef)
signal miss(def: SpellDef, pos: Vector2, target_or_null: Node, text_key: String)
signal pointer_state_changed(state: int)

enum PointerState { NORMAL, TARGET_IN_RANGE, TARGET_OUT_OF_RANGE }

const CATALOG_PATH := "res://resources/spells/spells_catalog.tres"

var catalog: SpellCatalog
var current_id: StringName = &""
var pointer_state: int = PointerState.NORMAL

var _spells: Dictionary = {}
var _ring_order: Array[StringName] = []
var _targets: Array = []
var _surfaces: Array = []
var _orbs: Array = []

var _cooldown_left: float = 0.0
var _windup_left: float = 0.0
var _pending: Dictionary = {"active": false}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_load_catalog()


func _load_catalog() -> void:
	catalog = load(CATALOG_PATH) as SpellCatalog
	if catalog == null:
		push_error("SpellSystem 无法加载 %s" % CATALOG_PATH)
		return
	for s in catalog.spells:
		if s != null:
			_spells[s.id] = s
	_ring_order = catalog.ring_order.duplicate()
	if _ring_order.is_empty() and catalog.spells.size() > 0:
		for s in catalog.spells:
			_ring_order.append(s.id)
	if _ring_order.size() > 0:
		current_id = _ring_order[0]


func get_current_spell() -> SpellDef:
	return _spells.get(current_id)


func get_spell(id: StringName) -> SpellDef:
	return _spells.get(id)


func get_ring_order() -> Array[StringName]:
	return _ring_order


func get_catalog() -> SpellCatalog:
	return catalog


func select_spell(id: StringName) -> bool:
	if not GameState.has_flag(&"has_wand"):
		return false
	var def: SpellDef = _spells.get(id)
	if def == null:
		return false
	if id == current_id and GameState.seen_spell_tips.has(id):
		return false
	if id != current_id or not GameState.seen_spell_tips.has(id):
		current_id = id
	var first := GameState.mark_spell_tip_seen(id)
	print("[SLICE] event=spell_selected spell=%s first=%s" % [String(id), str(first)])
	spell_selected.emit(def, first)
	return true


func cycle_spell(step: int) -> bool:
	if _ring_order.is_empty():
		return false
	var idx := _ring_order.find(current_id)
	if idx < 0:
		idx = 0
	var n := _ring_order.size()
	var next_idx := ((idx + step) % n + n) % n
	return select_spell(_ring_order[next_idx])


# ---------------------------------------------------------------------------
# 注册表
# ---------------------------------------------------------------------------

func register_target(target: Node) -> void:
	if target != null and not _targets.has(target):
		_targets.append(target)


func unregister_target(target: Node) -> void:
	_targets.erase(target)


func register_surface(surface: Node) -> void:
	if surface != null and not _surfaces.has(surface):
		_surfaces.append(surface)


func unregister_surface(surface: Node) -> void:
	_surfaces.erase(surface)


func get_targets() -> Array:
	_targets = _targets.filter(func(t): return t != null and is_instance_valid(t))
	return _targets.duplicate()


func get_surfaces() -> Array:
	_surfaces = _surfaces.filter(func(s): return s != null and is_instance_valid(s))
	return _surfaces.duplicate()


# ---------------------------------------------------------------------------
# 指针 / 命中
# ---------------------------------------------------------------------------

func update_pointer(mouse_world: Vector2, wand_tip: Vector2) -> void:
	var new_state := PointerState.NORMAL
	var spell := get_current_spell()
	if spell != null and GameState.has_flag(&"has_wand") and GameState.ui_mode == GameState.UIMode.WORLD:
		var in_any := false
		var in_range := false
		for t in _targets:
			if t == null or not is_instance_valid(t):
				continue
			if not t.is_pointer_target():
				continue
			if t.get_hit_rect().has_point(mouse_world):
				in_any = true
				if wand_tip.distance_to(mouse_world) <= spell.range_px:
					in_range = true
		if in_range:
			new_state = PointerState.TARGET_IN_RANGE
		elif in_any:
			new_state = PointerState.TARGET_OUT_OF_RANGE
	if new_state != pointer_state:
		pointer_state = new_state
		pointer_state_changed.emit(pointer_state)


func _process(_delta: float) -> void:
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return
	var vp := get_viewport()
	if vp == null:
		return
	var mouse_screen := vp.get_mouse_position()
	var mouse_world: Vector2 = vp.get_canvas_transform().affine_inverse() * mouse_screen
	update_pointer(mouse_world, player.get_wand_tip())


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if GameState.ui_mode != GameState.UIMode.WORLD:
			return
		if UIRoot.is_ring_open():
			return
		if GameState.has_flag(&"has_wand"):
			var aim := screen_to_world(event.position)
			if try_cast(aim):
				get_viewport().set_input_as_handled()


func try_cast(aim_world: Vector2) -> bool:
	if not GameState.can_cast():
		return false
	if UIRoot.is_ring_open():
		return false
	if SceneRouter.is_transitioning():
		return false
	if _cooldown_left > 0.0 or bool(_pending.get("active", false)):
		return false
	var spell := get_current_spell()
	if spell == null:
		return false
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return false
	GameState.record_cast()
	_cooldown_left = spell.cooldown_s
	_windup_left = spell.windup_s
	_pending = {"active": true, "spell": spell, "aim": aim_world}
	var facing := 1 if aim_world.x >= player.global_position.x else -1
	player.set_facing(facing)
	print("[SLICE] event=cast_start spell=%s aim=%s" % [String(spell.id), str(aim_world)])
	cast_started.emit(spell, aim_world)
	if spell.windup_s <= 0.0:
		_fire_pending()
	return true


func _fire_pending() -> void:
	if not bool(_pending.get("active", false)):
		return
	var spell: SpellDef = _pending.spell
	var aim: Vector2 = _pending.aim
	_pending = {"active": false}
	var player = SceneRouter.get_player()
	if player == null or not is_instance_valid(player):
		return
	var origin: Vector2 = player.get_wand_tip()
	var delta_vec := aim - origin
	var dist := delta_vec.length()
	var dir := Vector2(player.get_facing(), 0)
	var max_dist := spell.range_px
	var truncated := false
	if dist > 0.5:
		dir = delta_vec / dist
		if dist > spell.range_px:
			truncated = true
			max_dist = spell.range_px
		else:
			max_dist = dist
	var fx_root = SceneRouter.get_fx_root()
	if fx_root == null:
		return
	var visual := OrbVisual.new()
	visual.name = "SpellOrb"
	fx_root.add_child(visual)
	visual.setup(spell)
	visual.set_orb_position(origin)
	_orbs.append({
		"spell": spell,
		"origin": origin,
		"aim": aim,
		"pos": origin,
		"dir": dir,
		"remaining": max_dist,
		"total": max_dist,
		"truncated": truncated,
		"visual": visual,
		"skipped_surfaces": [],
	})
	print("[SLICE] event=cast_fired spell=%s origin=%s" % [String(spell.id), str(origin)])
	cast_fired.emit(spell, origin)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if GameState.ui_mode != GameState.UIMode.WORLD:
		if bool(_pending.get("active", false)):
			_pending = {"active": false}
	else:
		if bool(_pending.get("active", false)):
			_windup_left -= delta
			if _windup_left <= 0.0:
				_fire_pending()
	_update_orbs(delta)


static func _seg_rect(from: Vector2, to: Vector2, rect: Rect2) -> Variant:
	var d := to - from
	var tmin := 0.0
	var tmax := 1.0
	var rmin := rect.position
	var rmax := rect.end
	# X axis
	if absf(d.x) < 1e-6:
		if from.x < rmin.x or from.x > rmax.x:
			return null
	else:
		var t1 := (rmin.x - from.x) / d.x
		var t2 := (rmax.x - from.x) / d.x
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return null
	# Y axis
	if absf(d.y) < 1e-6:
		if from.y < rmin.y or from.y > rmax.y:
			return null
	else:
		var t1 := (rmin.y - from.y) / d.y
		var t2 := (rmax.y - from.y) / d.y
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return null
	return from + d * tmin


func _update_orbs(delta: float) -> void:
	if _orbs.is_empty():
		return
	var keep: Array = []
	for orb in _orbs:
		var done := false
		var spell: SpellDef = orb.spell
		var from: Vector2 = orb.pos
		var step := minf(float(orb.remaining), spell.orb_speed * delta)
		var to: Vector2 = from + orb.dir * step
		var best_dist := 1e20
		var best_kind := ""
		var best_obj: Node = null
		var best_point := Vector2.ZERO

		for t in _targets:
			if t == null or not is_instance_valid(t):
				continue
			if not t.is_active_hit_target():
				continue
			var res = _seg_rect(from, to, t.get_hit_rect())
			if res != null:
				var p: Vector2 = res
				var dist := from.distance_to(p)
				if dist < best_dist:
					best_dist = dist
					best_kind = "target"
					best_obj = t
					best_point = p
		for s in _surfaces:
			if s == null or not is_instance_valid(s):
				continue
			if orb.skipped_surfaces.has(s.get_instance_id()):
				continue
			if not s.handles_spell(spell):
				continue
			var res2 = _seg_rect(from, to, s.hit_rect)
			if res2 != null:
				var p2: Vector2 = res2
				var dist2 := from.distance_to(p2)
				if dist2 < best_dist:
					best_dist = dist2
					best_kind = "surface"
					best_obj = s
					best_point = p2

		if best_kind == "target":
			if orb.visual != null and is_instance_valid(orb.visual):
				orb.visual.set_orb_position(best_point)
				orb.visual.queue_free()
			target_hit.emit(best_obj, spell)
			print("[SLICE] event=orb_hit target=%s spell=%s" % [String(best_obj.get("interact_id")), String(spell.id)])
			best_obj.handle_spell(spell, best_point)
			done = true
		elif best_kind == "surface":
			if orb.visual != null and is_instance_valid(orb.visual):
				orb.visual.set_orb_position(best_point)
				orb.visual.queue_free()
			surface_hit.emit(best_obj, spell)
			var handled: bool = best_obj.handle_spell(spell, best_point)
			if handled:
				done = true
			else:
				orb.skipped_surfaces.append(best_obj.get_instance_id())
				orb.pos = to
				orb.remaining -= step
				if orb.visual != null and is_instance_valid(orb.visual):
					orb.visual.set_orb_position(to)
		else:
			orb.pos = to
			orb.remaining -= step
			if orb.visual != null and is_instance_valid(orb.visual):
				orb.visual.set_orb_position(to)
			if orb.remaining <= 0.0001:
				_finish_miss(orb)
				done = true
		if not done:
			keep.append(orb)
	_orbs = keep


func _finish_miss(orb: Dictionary) -> void:
	var spell: SpellDef = orb.spell
	if orb.visual != null and is_instance_valid(orb.visual):
		orb.visual.queue_free()
	var end_pos: Vector2 = orb.pos
	var aim: Vector2 = orb.aim
	var aimed_target: Node = null
	for t in _targets:
		if t == null or not is_instance_valid(t):
			continue
		if not t.is_active_hit_target():
			continue
		if t.get_hit_rect().has_point(aim):
			aimed_target = t
			break
	var is_far := bool(orb.truncated) and aim.distance_to(orb.origin) > spell.range_px
	var text_key := ""
	if aimed_target != null and is_far:
		var tk: String = aimed_target.target_def.out_of_range_text_key
		if tk != "":
			text_key = tk
	else:
		text_key = spell.miss_text_key
	if text_key != "":
		UIRoot.show_float_text(end_pos + Vector2(0, -16), TextTable.t(text_key), 1.8)
	var fx_root = SceneRouter.get_fx_root()
	if spell.id == &"lumos" and not is_far:
		SliceFx.spawn_lumos_wall_glow(fx_root, end_pos)
	else:
		SliceFx.spawn_fizzle(fx_root, spell, end_pos)
	print("[SLICE] event=miss spell=%s pos=%s text=%s" % [String(spell.id), str(end_pos), text_key])
	miss.emit(spell, end_pos, aimed_target, text_key)


func clear_orbs() -> void:
	for orb in _orbs:
		if orb.visual != null and is_instance_valid(orb.visual):
			orb.visual.queue_free()
	_orbs.clear()
	_pending = {"active": false}
	_windup_left = 0.0


func reset() -> void:
	clear_orbs()
	_cooldown_left = 0.0
	_targets.clear()
	_surfaces.clear()
	if _ring_order.size() > 0:
		current_id = _ring_order[0]
	pointer_state = PointerState.NORMAL
	pointer_state_changed.emit(pointer_state)


func get_cooldown_left() -> float:
	return _cooldown_left


func is_busy() -> bool:
	return bool(_pending.get("active", false))


func debug_snapshot() -> Dictionary:
	var target_ids: Array = []
	for t in _targets:
		if t != null and is_instance_valid(t) and t.target_def != null:
			target_ids.append(String(t.target_def.id))
	var surface_ids: Array = []
	for s in _surfaces:
		if s != null and is_instance_valid(s):
			surface_ids.append(String(s.surface_id))
	return {
		"current": String(current_id),
		"cooldown": _cooldown_left,
		"windup_active": bool(_pending.get("active", false)),
		"orb_count": _orbs.size(),
		"targets": target_ids,
		"surfaces": surface_ids,
		"pointer_state": pointer_state,
		"range_px": get_current_spell().range_px if get_current_spell() else 0.0,
	}

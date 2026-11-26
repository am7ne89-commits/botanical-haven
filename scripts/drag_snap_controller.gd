extends Node3D
## Room editing: select, drag, rotate and remove everything placed in the room.
## Objects in the "draggable" group can be picked; their other group sets how
## they are placed:
##   (none)          plant: on the floor or on top of furniture/shelves
##   "furniture"     stands on the floor and carries the plants on top of it
##   "rug"           lies on the floor; plants and furniture can go over it
##   "wall_mounted"  hangs on the back or left wall and faces the room
##   "ceiling_hung"  hangs from a ceiling beam; R changes how low it hangs
##
## Play mode vs decoration mode: everything placed is fixed during normal
## play. A click only uses the object (interact(): a lamp, a station) or,
## on a plant, shows its care panel; nothing is lifted, turned, sold or
## recoloured. Moving, turning, storing and painting happen only in the
## decoration mode (decorate_mode: the catalogue drawer open or the
## "Réaménager" button, DecorateMode); new items dragged from the catalogue
## are placed as before.
##
## Controls (decoration mode): left-drag to move, R or right-click to turn 90°, Delete to put
## the selected object back in the menu (or drop it onto the menu). A quick
## click without moving calls interact() on objects that have it (lamps,
## screens, frames). In watering mode, clicking a plant waters it.

signal object_picked(object: Node3D)
signal object_dropped(object: Node3D)
signal object_rotated(object: Node3D)
signal object_removed(object: Node3D)
## The held object moved to a new grid cell.
signal target_moved(object: Node3D)
## A fixed piece of furniture was grabbed in decorate mode (it doesn't move).
signal locked_touched(object: Node3D)
signal object_interacted(object: Node)
signal plant_watered(plant: Node3D)
signal watering_mode_changed(active: bool)
## A care tool was used on a plant ("prune" or "mist"; watering has its own signal).
signal plant_tool_used(plant: Node3D, tool: String)
signal tool_changed(tool: String)
## Objects put back in the inventory (the removed one and anything on it).
signal objects_stored(nodes: Array)
signal layout_changed

enum Kind { PLANT, FURNITURE, RUG, WALL, CEILING }

const QUARTER_TURN := PI / 2.0
const ON_TOP_EPSILON := 0.05
## A press shorter than this, without moving, counts as a click.
const CLICK_TIME := 0.3
## The structural furniture is fixed in place (stable navigation, a
## realistic room): the reception counter, the director's desk, the
## waiting sofa, the big workbenches and the cauldrons. They still react to
## a click; only potted plants, hanging plants and small decorations move.
const LOCKED_SCENES := ["/desk.tscn", "/manager_desk.tscn", "/lounge.tscn", "/botanist_table.tscn", "/care_station.tscn",
	"/wizard_station.tscn", "/potting_table.tscn", "/cauldron.tscn", "/hero_copper_cauldron.tscn", "/herb_mortar_station.tscn", "/director_office.tscn"]


static func is_locked(object: Node) -> bool:
	if object == null:
		return false
	if object.has_meta("locked"):
		return bool(object.get_meta("locked"))
	var path: String = object.scene_file_path
	for suffix in LOCKED_SCENES:
		if path.ends_with(suffix):
			return true
	return false


var _hint: Label


## The hover indicator: a hand cursor and the name of what is under the
## mouse ("· clic" for stations), hidden while a window is open.
func _hover_hint(object: Node3D, person: Node, mouse: Vector2) -> void:
	if _hint == null:
		var layer := CanvasLayer.new()
		layer.layer = 11
		add_child(layer)
		_hint = Label.new()
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint.add_theme_font_size_override("font_size", 13)
		_hint.add_theme_color_override("font_color", Color(1.0, 0.97, 0.9))
		_hint.add_theme_color_override("font_outline_color", Color(0.2, 0.13, 0.08))
		_hint.add_theme_constant_override("outline_size", 6)
		layer.add_child(_hint)
	var text := ""
	if not bool(Engine.get_meta("modal_open", false)):
		if person:
			var info = person.get("info")
			var who := ""
			if info is Dictionary:
				who = str(info.get("name", info.get("who", "")))
			text = (tr(who) if who != "" else tr("Client")) + " · " + tr("clic")
		elif object and not decorate_mode:
			var item := Catalog.by_scene(object.scene_file_path)
			text = tr(str(item.get("name", ""))) + (" · " + tr("clic") if object.has_method("interact") or Interactable.of(object) else "")
	_hint.visible = text != ""
	_hint.text = text
	_hint.position = mouse + Vector2(18, 14)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if text != "" else Input.CURSOR_ARROW)


## A click in play mode: a plant shows its care panel (selected, never
## lifted), anything with an action uses it; furniture stays where it is.
func _play_click(object: Node3D, screen_pos: Vector2) -> void:
	# A charm prepared at the Enchantment Altar goes to the plant clicked.
	if Engine.has_meta("pending_spell"):
		var altar := instance_from_id(int(Engine.get_meta("pending_spell"))) as Node
		if altar and is_instance_valid(altar) and object and Catalog.is_plant(object):
			altar.cast_on(object)
			return
	if object == null:
		_select(null)
		var target := _interactive_under(screen_pos)
		if target:
			target.interact()
			object_interacted.emit(target)
		return
	_select(object if Catalog.is_plant(object) else null)
	if object.has_method("interact"):
		object.interact()
		object_interacted.emit(object)
	elif Interactable.of(object):
		Interactable.of(object).interact()
		object_interacted.emit(object)


## A fixed piece answers a click (as a quick click on a movable one does).
func _click_locked(object: Node3D) -> void:
	if decorate_mode:
		_wiggle(object)
		locked_touched.emit(object)
		var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
		if ui and ui.has_method("show_message"):
			ui.show_message(tr("Ce meuble est fixé : seules les plantes et les petites décorations se déplacent."))
		return
	if object.has_method("interact"):
		object.interact()
		object_interacted.emit(object)
	elif Interactable.of(object):
		Interactable.of(object).interact()
		object_interacted.emit(object)
const BACK_WALL := 0
const LEFT_WALL := 1

@export var grid_size := 0.5
## Vertical snapping step for wall decorations.
@export var wall_height_step := 0.25
## Physics layers checked when clicking to pick an object.
@export_flags_3d_physics var pick_mask := 2
## Physics layers plants can be placed on (floor, table, shelf tops).
@export_flags_3d_physics var surface_mask := 1
## Floor rectangle on X/Z; objects are kept fully inside it. Set by the room builder.
@export var room_min := Vector2(-3, -3)
@export var room_max := Vector2(3, 3)
## How high the object floats while held, for a little "lifted" feel.
@export var lift_height := 0.15
@export var follow_speed := 18.0
@export var plant_parent: Node3D
@export var furniture_parent: Node3D
## Dropping an object over this control puts it back in the menu.
@export var cancel_area: Control
## Shown under the selected object.
@export var selection_ring: Node3D

## Wall areas nothing can be hung on (the window): [wall, Rect2(along, height)].
## "along" is X on the back wall and Z on the left wall.
var blocked_wall_areas := [[LEFT_WALL, Rect2(-0.45, 0.9, 1.9, 1.45)]]
var selected: Node3D
## Decorate mode (HUD button): clicks only select and move things; nothing
## reacts (no panels open), and the grid is finer.
var decorate_mode := false
## X positions of the ceiling beams and the height of their underside.
var beam_xs: Array = []
var beam_bottom := 2.85
## Height of the walls wall pieces hang on (low on the rooftop).
var wall_height := 3.0
## Care tool in hand: "" (none), "water", "prune" or "mist". While a tool is
## in hand, clicking a plant uses it instead of picking the plant up.
var tool := "":
	set(value):
		if tool != value:
			tool = value
			tool_changed.emit(value)
			watering_mode_changed.emit(value != "")
## True while any care tool is in hand (setting it true picks the watering can).
var watering_mode: bool:
	get:
		return tool != ""
	set(value):
		tool = "water" if value else ""

var _held: Node3D
var _hover_tick := 0.0
var _held_is_new := false
var _target := Vector3.ZERO
var _target_valid := false
var _carried: Array[Node3D] = []
var _active_tweens := 0
var _press_time := 0
var _moved := false


## True while something is moving, so the layout shouldn't be saved yet.
func is_busy() -> bool:
	return _held != null or _active_tweens > 0


func _unhandled_input(event: InputEvent) -> void:
	# A modal window is open (UIManager): the room behind it takes no clicks.
	if bool(Engine.get_meta("modal_open", false)) and event is InputEventMouseButton and not _held:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and not _held:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if watering_mode:
				var plant := _object_under(event.position)
				# Enchanted water on a resonance geode charges it.
				if tool == "water" and plant and plant.has_method("water") and plant.is_in_group("resonance_geode"):
					plant.water()
					get_viewport().set_input_as_handled()
					return
				if tool == "paint":
					# The brush paints pots and painted furniture alike.
					if plant and Tint.can_tint(plant):
						plant_tool_used.emit(plant, tool)
				elif plant and plant.has_node("Pot"):
					if tool == "water":
						plant_watered.emit(plant)
					else:
						plant_tool_used.emit(plant, tool)
				get_viewport().set_input_as_handled()
				return
			# A customer first: their click box wins over the furniture behind.
			if not decorate_mode:
				var person := _customer_under(event.position)
				if person:
					person.interact()
					object_interacted.emit(person)
					get_viewport().set_input_as_handled()
					return
			var object := _object_under(event.position)
			if object and is_locked(object):
				_click_locked(object)
				get_viewport().set_input_as_handled()
				return
			# Play mode: the room is fixed, a click only uses what it hits.
			if not decorate_mode:
				_play_click(object, event.position)
				get_viewport().set_input_as_handled()
				return
			_select(object)
			if object:
				_begin_hold(object, false)
			elif not decorate_mode:
				# Things that aren't movable but react to a click (string lights).
				var target := _interactive_under(event.position)
				if target:
					target.interact()
					object_interacted.emit(target)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and watering_mode:
			watering_mode = false
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and decorate_mode:
			var object := _object_under(event.position)
			if object:
				_select(object)
				rotate_object(object, event.shift_pressed)
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and watering_mode:
		watering_mode = false
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (decorate_mode or _held):
		var object := _held if _held else selected
		if not is_instance_valid(object):
			return
		match event.keycode:
			KEY_R:
				# 45° steps; Shift+R a quarter turn.
				if event.shift_pressed or _kind(object) in [Kind.WALL, Kind.CEILING]:
					rotate_object(object, false)
				else:
					_turn_fine(object, 1, 45.0)
				get_viewport().set_input_as_handled()
			KEY_DELETE, KEY_BACKSPACE:
				if is_locked(object):
					_wiggle(object)
					locked_touched.emit(object)
				else:
					remove_object(object)
				get_viewport().set_input_as_handled()


## Motion and release are read in _input so a drag that started on the
## menu (which keeps mouse focus) still reaches the 3D scene.
func _input(event: InputEvent) -> void:
	if not _held:
		return
	if event is InputEventMouseMotion:
		_update_target(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		rotate_object(_held, event.shift_pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Free 360° rotation while carrying: the wheel turns by 15°.
		if _kind(_held) in [Kind.PLANT, Kind.FURNITURE, Kind.RUG]:
			_turn_fine(_held, 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, 45.0)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drop(event.position)


func _process(delta: float) -> void:
	_hover_tick -= delta
	if _hover_tick <= 0.0:
		_hover_tick = 0.06
		var mouse := get_viewport().get_mouse_position()
		var hovered: Node3D = null if _held else _object_under(mouse)
		# In play mode only what can be used lights up: stations, lamps,
		# plants (and people), with a hand cursor and its name by the mouse.
		var person: Node = null
		if not decorate_mode and not _held and not watering_mode:
			person = _customer_under(mouse)
			if hovered and not (hovered.has_method("interact") or Interactable.of(hovered) or Catalog.is_plant(hovered)):
				hovered = null
		PlacementGhost.hover(self, hovered)
		_hover_hint(hovered, person, mouse)
	if _held:
		var goal := _target + _lift_direction(_held) * lift_height
		_held.global_position = _held.global_position.lerp(goal, clampf(follow_speed * delta, 0.0, 1.0))
	_update_selection_ring()


## Called by the menu: creates a new object and puts it in the hand.
func start_spawn_drag(scene: PackedScene) -> Node3D:
	if _held or scene == null:
		return null
	var object := scene.instantiate() as Node3D
	var is_plant := _kind(object) in [Kind.PLANT, Kind.CEILING]
	var parent := plant_parent if is_plant else furniture_parent
	(parent if parent else self).add_child(object)
	object.set_meta("turns", 0)
	_select(object)
	_begin_hold(object, true)
	object.visible = false
	_update_target(get_viewport().get_mouse_position())
	return object


## Turns an object a quarter turn. Furniture takes its plants with it and is
## nudged back inside the room if its new footprint needs it. Wall pieces
## always face the room, so they just give a little shake.
func rotate_object(object: Node3D, fine := false) -> void:
	# One quarter turn at a time, so rapid presses can't lose carried plants.
	if not is_instance_valid(object) or object.has_meta("_turning"):
		return
	if is_locked(object):
		_wiggle(object)
		locked_touched.emit(object)
		return
	var kind := _kind(object)
	if kind == Kind.WALL:
		_wiggle(object)
		return
	if kind == Kind.CEILING:
		# Hanging plants don't turn; R lets them down lower (or back up).
		if object.has_method("cycle_level"):
			object.cycle_level()
			object_rotated.emit(object)
			layout_changed.emit()
		return
	if fine and kind in [Kind.PLANT, Kind.FURNITURE, Kind.RUG]:
		_turn_fine(object)
		return
	var turns := int(object.get_meta("turns", 0)) + 1
	var carried: Array[Node3D] = []
	var new_pos := object.global_position
	if kind != Kind.PLANT:
		var is_held := object == _held
		carried = _carried if is_held else _pick_up_on_top(object)
		object.set_meta("turns", turns)
		new_pos = _snap_floor_object(object, _target if is_held else object.global_position)
		if not _is_free(object, new_pos, carried):
			object.set_meta("turns", turns - 1)
			if not is_held:
				_put_down(carried)
			_wiggle(object)
			return
		if is_held:
			_target = new_pos
			new_pos = object.global_position
		for plant in carried:
			plant.set_meta("turns", int(plant.get_meta("turns", 0)) + 1)
	else:
		object.set_meta("turns", turns)

	object_rotated.emit(object)
	_active_tweens += 1
	object.set_meta("_turning", true)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(object, "rotation:y", turns * QUARTER_TURN + deg_to_rad(float(object.get_meta("yaw", 0.0))), 0.3)
	if object != _held and kind != Kind.PLANT:
		tween.tween_property(object, "global_position", new_pos, 0.3)
	tween.chain().tween_callback(func():
		_active_tweens -= 1
		object.remove_meta("_turning")
		if object != _held:
			_put_down(carried)
		layout_changed.emit()
	)


## Takes an object (and whatever stands on it) out of the room, back to the menu.
func remove_object(object: Node3D) -> void:
	if not is_instance_valid(object):
		return
	var on_top: Array[Node3D] = []
	if object == _held:
		on_top = _carried.duplicate()
		_carried.clear()
		_held = null
	elif _kind(object) != Kind.PLANT:
		on_top = _pick_up_on_top(object)
	if selected == object or on_top.has(selected):
		_select(null)
	object_removed.emit(object)
	objects_stored.emit([object] + on_top)
	for node in [object] + on_top:
		node.remove_from_group("draggable")
		if node is CollisionObject3D:
			node.collision_layer = 0
	_active_tweens += 1
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(object, "scale", Vector3.ONE * 0.01, 0.2)
	tween.tween_callback(func():
		_active_tweens -= 1
		object.queue_free()
		layout_changed.emit()
	)


func _kind(object: Node) -> Kind:
	if object.is_in_group("ceiling_hung"):
		return Kind.CEILING
	if object.is_in_group("wall_mounted"):
		return Kind.WALL
	if object.is_in_group("rug"):
		return Kind.RUG
	if object.is_in_group("furniture"):
		return Kind.FURNITURE
	return Kind.PLANT


func _begin_hold(object: Node3D, is_new: bool) -> void:
	_held = object
	_held_is_new = is_new
	_target = object.global_position
	_target_valid = not is_new
	_press_time = Time.get_ticks_msec()
	_moved = false
	_carried.clear()
	if _kind(object) != Kind.PLANT:
		_carried = _pick_up_on_top(object)
	object_picked.emit(object)


func _update_target(screen_pos: Vector2) -> void:
	var kind := _kind(_held)
	var candidate: Vector3
	var wall := -1
	if kind == Kind.WALL:
		# The rooftop parapet is too low for most wall pieces.
		if _footprint(_held).y + 0.3 > wall_height:
			return
		var hit := _wall_point(screen_pos)
		if hit.is_empty():
			return
		wall = hit.wall
		candidate = _snap_wall_object(_held, hit.point, wall)
	elif kind == Kind.CEILING:
		var point = _height_point(screen_pos, beam_bottom - 0.7)
		if point == null:
			return
		candidate = _snap_ceiling(point)
	else:
		var hit := _floor_point(screen_pos, kind == Kind.PLANT)
		if hit.is_empty():
			return
		if kind == Kind.PLANT:
			candidate = _snap_plant(hit.point, hit.probe)
		else:
			candidate = _snap_floor_object(_held, hit.point)
	if not _is_free(_held, candidate, _carried, wall):
		PlacementGhost.show_at(self, _held, candidate, false, _footprint(_held))
		return
	PlacementGhost.show_at(self, _held, candidate, true, _footprint(_held))
	if wall >= 0:
		_face_wall(_held, wall)
	if _target_valid and not candidate.is_equal_approx(_target):
		_moved = true
		target_moved.emit(_held)
	_target = candidate
	if not _target_valid:
		_target_valid = true
		_held.visible = true
		_held.global_position = _target + _lift_direction(_held) * lift_height


func _drop(screen_pos: Vector2) -> void:
	PlacementGhost.hide_ghost(self)
	var object := _held
	if not _target_valid or (cancel_area and cancel_area.get_global_rect().has_point(screen_pos)):
		remove_object(object)
		return
	_held = null
	object.global_position = _target
	_put_down(_carried)
	_carried.clear()
	object_dropped.emit(object)
	var quick := Time.get_ticks_msec() - _press_time < CLICK_TIME * 1000.0
	if _held_is_new or _moved or not quick:
		_pop(object)
	if not _held_is_new and not _moved and quick and not decorate_mode:
		if object.has_method("interact"):
			object.interact()
			object_interacted.emit(object)
		elif Interactable.of(object):
			Interactable.of(object).interact()
			object_interacted.emit(object)
	layout_changed.emit()


func _select(object: Node3D) -> void:
	if object:
		EventBus.object_selected.emit(object)
	selected = object
	if selection_ring:
		selection_ring.visible = object != null


func _update_selection_ring() -> void:
	if selection_ring == null:
		return
	if not is_instance_valid(selected):
		selection_ring.visible = false
		return
	var footprint := _footprint(selected)
	var pulse := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.005)
	var radius := maxf(footprint.x, footprint.y) * 0.7 * pulse
	if _kind(selected) == Kind.WALL:
		radius = footprint.x * 0.7 * pulse
	selection_ring.global_position = selected.global_position + Vector3.UP * 0.02
	selection_ring.scale = Vector3(radius, 1.0, radius)


## Held objects float up, except wall pieces which come off the wall a bit.
func _lift_direction(object: Node3D) -> Vector3:
	if _kind(object) == Kind.CEILING:
		return Vector3.DOWN
	if _kind(object) == Kind.WALL:
		return object.global_basis.z
	return Vector3.UP


## Plants resting on a piece of furniture or a shelf become its children so
## they move and turn with it.
func _pick_up_on_top(carrier: Node3D) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for other in get_tree().get_nodes_in_group("draggable"):
		if other == carrier or not other is Node3D or _kind(other) != Kind.PLANT:
			continue
		var p: Vector3 = other.global_position
		var hit := _raycast(p + Vector3.UP * 0.05, p + Vector3.DOWN * 0.1, surface_mask)
		if not hit.is_empty() and hit.collider == carrier:
			other.reparent(carrier)
			result.append(other)
	return result


func _put_down(plants: Array[Node3D]) -> void:
	for plant in plants:
		if not is_instance_valid(plant):
			continue
		plant.reparent(plant_parent if plant_parent else self)
		var p := plant.global_position
		plant.global_position = Vector3(snappedf(p.x, grid_size), p.y, snappedf(p.z, grid_size))


## Plants snap to a grid cell, then drop from just above the surface the
## mouse is on, so a plant can sit on the floor under a wall shelf.
func _snap_plant(point: Vector3, probe_height: float) -> Vector3:
	var x := _snap_axis(point.x, grid_size * 0.5, 0)
	var z := _snap_axis(point.z, grid_size * 0.5, 1)
	var hit := _raycast(Vector3(x, probe_height, z), Vector3(x, -1.0, z), surface_mask)
	var y: float = 0.0 if hit.is_empty() else hit.position.y
	return Vector3(x, y, z)


func _snap_floor_object(object: Node3D, point: Vector3) -> Vector3:
	var half := _footprint(object) * 0.5
	return Vector3(_snap_axis(point.x, half.x, 0), 0.0, _snap_axis(point.z, half.y, 1))


## Hanging plants go under the nearest beam, on a grid cell along it.
func _snap_ceiling(point: Vector3) -> Vector3:
	var x := _snap_axis(point.x, grid_size * 0.5, 0)
	var best := INF
	for beam_x in beam_xs:
		if absf(point.x - beam_x) < best:
			best = absf(point.x - beam_x)
			x = beam_x
	return Vector3(x, beam_bottom, _snap_axis(point.z, grid_size * 0.5, 1))


## Wall pieces snap along the wall on the grid and in height by smaller steps.
## Their origin sits on the wall surface, at the bottom of the piece.
func _snap_wall_object(object: Node3D, point: Vector3, wall: int) -> Vector3:
	var size := _footprint(object)
	var along := _snap_axis(point.x if wall == BACK_WALL else point.z, size.x * 0.5, 0 if wall == BACK_WALL else 1)
	var top := floorf((wall_height - size.y) / wall_height_step) * wall_height_step
	var height := clampf(snappedf(point.y - size.y * 0.5, wall_height_step), wall_height_step * 2.0, top)
	if wall == BACK_WALL:
		return Vector3(along, height, room_min.y)
	return Vector3(room_min.x, height, along)


func _face_wall(object: Node3D, wall: int) -> void:
	# The back wall faces +Z (no turn), the left wall +X (one quarter turn).
	var old := int(object.get_meta("turns", 0))
	if old == wall:
		return
	object.set_meta("turns", wall)
	object.rotation.y = wall * QUARTER_TURN
	for plant in _carried:
		plant.set_meta("turns", int(plant.get_meta("turns", 0)) + wall - old)


## Snaps to the grid and keeps the object inside the room. axis 0 is X, 1 is Z.
func _snap_axis(value: float, half_extent: float, axis: int) -> float:
	var lo := ceilf((room_min[axis] + half_extent) / grid_size - 0.001) * grid_size
	var hi := floorf((room_max[axis] - half_extent) / grid_size + 0.001) * grid_size
	return clampf(snappedf(value, grid_size), lo, hi)


## False if the spot is taken. Plants can't share a cell or stand on the
## floor inside furniture; furniture can't overlap furniture or floor plants;
## rugs only avoid other rugs; wall pieces avoid each other and the window.
func _is_free(object: Node3D, pos: Vector3, ignore: Array[Node3D], wall := -1) -> bool:
	var kind := _kind(object)
	var size := _footprint(object)
	if kind == Kind.WALL:
		var rect := _wall_rect(pos, size, wall)
		for area in blocked_wall_areas:
			if area[0] == wall and rect.intersects(area[1]):
				return false
	for other in get_tree().get_nodes_in_group("draggable"):
		if other == object or not other is Node3D or ignore.has(other):
			continue
		var other_kind := _kind(other)
		var p: Vector3 = other.global_position
		match kind:
			Kind.PLANT:
				if other_kind == Kind.PLANT and is_equal_approx(p.x, pos.x) and is_equal_approx(p.z, pos.z) \
						and absf(p.y - pos.y) < 0.3:
					return false
				if other_kind == Kind.FURNITURE and pos.y < ON_TOP_EPSILON \
						and _rects_overlap(pos, size, p, _footprint(other)):
					return false
			Kind.FURNITURE:
				var blocks := other_kind == Kind.FURNITURE or (other_kind == Kind.PLANT and p.y < ON_TOP_EPSILON)
				if blocks and _rects_overlap(pos, size, p, _footprint(other)):
					return false
			Kind.RUG:
				if other_kind == Kind.RUG and _rects_overlap(pos, size, p, _footprint(other)):
					return false
			Kind.CEILING:
				if other_kind == Kind.CEILING and is_equal_approx(p.x, pos.x) and is_equal_approx(p.z, pos.z):
					return false
			Kind.WALL:
				var other_wall := posmod(int(other.get_meta("turns", 0)), 2)
				if other_kind == Kind.WALL and other_wall == wall \
						and _wall_rect(pos, size, wall).intersects(_wall_rect(p, _footprint(other), other_wall)):
					return false
	return true


func _rects_overlap(a: Vector3, a_size: Vector2, b: Vector3, b_size: Vector2) -> bool:
	return absf(a.x - b.x) * 2.0 < a_size.x + b_size.x - 0.01 \
		and absf(a.z - b.z) * 2.0 < a_size.y + b_size.y - 0.01


func _wall_rect(pos: Vector3, size: Vector2, wall: int) -> Rect2:
	var along := pos.x if wall == BACK_WALL else pos.z
	return Rect2(along - size.x * 0.5 + 0.005, pos.y + 0.005, size.x - 0.01, size.y - 0.01)


## Width (X) and depth (Z) on the floor, taking quarter turns into account.
## For wall pieces: width along the wall and height.
func _footprint(object: Node3D) -> Vector2:
	var size: Vector2 = object.get_meta("footprint", Vector2(0.5, 0.5))
	if _kind(object) != Kind.WALL and posmod(int(object.get_meta("turns", 0)), 2) == 1:
		return Vector2(size.y, size.x)
	return size


## Small objects (potted plants, small decorations) sit exactly on what is
## under them: on a table, a shelf or the floor, never floating above it or
## sunk into it. Called when a room is (re)built.
func settle_small_objects() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not node.is_inside_tree() or node == _held or is_locked(node):
			continue
		if _kind(node) != Kind.PLANT:
			continue
		var at: Vector3 = node.global_position
		var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 0.06, at.z), Vector3(at.x, -1.0, at.z), surface_mask)
		if node is CollisionObject3D:
			query.exclude = [node.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var ground: float = 0.0 if hit.is_empty() else float(hit.position.y)
		if absf(at.y - ground) > 0.03:
			node.global_position = Vector3(at.x, ground, at.z)


func _wiggle(object: Node3D) -> void:
	var base := object.rotation.y
	var tween := create_tween()
	tween.tween_property(object, "rotation:y", base + 0.12, 0.06)
	tween.tween_property(object, "rotation:y", base - 0.12, 0.08)
	tween.tween_property(object, "rotation:y", base, 0.06)


func _object_under(screen_pos: Vector2) -> Node3D:
	var result := _pick_hit(screen_pos)
	return null if result.is_empty() else _find_draggable(result.collider)


## The click/hover ray, on the interaction layer only (pick_mask = layer 2:
## stations, plants, pots, crates; never walls, glass, beams or sunbeams).
## A big piece of furniture has a tall box that also covers what stands on
## it: when the ray first meets such a box and, within PICK_DEPTH behind,
## a smaller interactive thing (a plant, a pot, a potion on the table), the
## smaller one wins, so the click lands on what the eye is pointing at.
const PICK_DEPTH := 0.9
const BIG_FOOTPRINT := 0.9


func _pick_hit(screen_pos: Vector2) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 1000.0
	var query := PhysicsRayQueryParameters3D.create(from, to, pick_mask)
	var space := get_world_3d().direct_space_state
	var first := {}
	var skip: Array[RID] = []
	for attempt in 4:
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		if first.is_empty():
			first = hit
			var piece := _find_draggable(hit.collider)
			if piece == null or not _is_big(piece):
				return hit
		elif from.distance_to(hit.position) - from.distance_to(first.position) > PICK_DEPTH:
			break
		else:
			var piece := _find_draggable(hit.collider)
			if piece == null or not _is_big(piece):
				return hit
		skip.append(hit.rid)
	return first


func _is_big(object: Node3D) -> bool:
	if Catalog.is_plant(object):
		return false
	var size := _footprint(object)
	return maxf(size.x, size.y) >= BIG_FOOTPRINT


## The person (customer, visitor, staff) whose click box is under the
## mouse, or null.
func _customer_under(screen_pos: Vector2) -> Node:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * 1000.0, 16)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var node: Node = hit.collider
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node if node and node.is_in_group("people") else null


## A clickable object that isn't draggable, such as the string lights.
func _interactive_under(screen_pos: Vector2) -> Node:
	var result := _pick_hit(screen_pos)
	var node: Node = null if result.is_empty() else result.collider
	while node != null and not node.has_method("interact"):
		node = node.get_parent()
	return node


## Walks up from the clicked collider to the node tagged "draggable".
func _find_draggable(node: Node) -> Node3D:
	while node != null:
		if node is Node3D and node.is_in_group("draggable"):
			return node
		node = node.get_parent()
	return null


## Point under the mouse on the floor, or on a placeable surface when
## use_surfaces is set. "probe" is where a plant's drop-down check starts.
## Point under the mouse on a horizontal plane at the given height.
func _height_point(screen_pos: Vector2, height: float):
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	return Plane(Vector3.UP, height).intersects_ray(camera.project_ray_origin(screen_pos), camera.project_ray_normal(screen_pos))


func _floor_point(screen_pos: Vector2, use_surfaces: bool) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if use_surfaces:
		var hit := _raycast(from, from + dir * 1000.0, surface_mask)
		if not hit.is_empty():
			# Pointing at the top of something: stay on it. Pointing at its
			# side: drop from high up so the plant lands on top.
			var probe: float = hit.position.y + 0.3 if hit.normal.y > 0.7 else 20.0
			return {"point": hit.position, "probe": probe}
	var p = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	return {} if p == null else {"point": p, "probe": 0.3}


## Point under the mouse on the back or left wall. Over the floor, the
## closest wall is used at the current height.
func _wall_point(screen_pos: Vector2) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var best := {}
	var best_distance := INF
	for wall in [BACK_WALL, LEFT_WALL]:
		var normal := Vector3(0, 0, 1) if wall == BACK_WALL else Vector3(1, 0, 0)
		var p = Plane(normal, room_min.y if wall == BACK_WALL else room_min.x).intersects_ray(from, dir)
		if p == null:
			continue
		var along: float = p.x if wall == BACK_WALL else p.z
		var lo: float = room_min.x if wall == BACK_WALL else room_min.y
		var hi: float = room_max.x if wall == BACK_WALL else room_max.y
		if along < lo or along > hi or p.y < 0.0 or p.y > wall_height:
			continue
		var distance := from.distance_to(p)
		if distance < best_distance:
			best_distance = distance
			best = {"point": p, "wall": wall}
	if best.is_empty():
		var p = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
		if p == null:
			return {}
		var nearest := BACK_WALL if p.z - room_min.y < p.x - room_min.x else LEFT_WALL
		var height := _target.y + _footprint(_held).y * 0.5
		best = {"point": Vector3(p.x, height, p.z), "wall": nearest}
	return best


func _raycast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return get_world_3d().direct_space_state.intersect_ray(query)


## Squash-and-stretch bounce plus a small puff of dust where it lands.
func _pop(object: Node3D) -> void:
	var base := float(object.get_meta("growth_scale", 1.0))
	object.scale = Vector3(1.14, 0.84, 1.14) * base
	var tween := object.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(object, "scale", Vector3.ONE * base, 0.55)
	if _kind(object) in [Kind.WALL, Kind.CEILING]:
		return
	var puff := GPUParticles3D.new()
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = maxf(_footprint(object).x, _footprint(object).y) * 0.45
	process.emission_ring_inner_radius = process.emission_ring_radius * 0.8
	process.emission_ring_height = 0.02
	process.direction = Vector3(0, 1, 0)
	process.spread = 70.0
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 0.8
	process.gravity = Vector3(0, -0.6, 0)
	process.scale_min = 0.6
	process.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = curve
	process.scale_curve = scale_curve
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(0.98, 0.95, 0.88, 0.7)
	var dot := SphereMesh.new()
	dot.radius = 0.04
	dot.height = 0.08
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = material
	puff.process_material = process
	puff.draw_pass_1 = dot
	puff.amount = 14
	puff.lifetime = 0.45
	puff.one_shot = true
	puff.explosiveness = 0.9
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.global_position = object.global_position + Vector3.UP * 0.03
	puff.emitting = true
	get_tree().create_timer(1.0).timeout.connect(puff.queue_free)


## Free 360° rotation, 15° at a time (Shift+R, Shift+right-click or the
## mouse wheel while carrying), on top of the quarter turns.
func _turn_fine(object: Node3D, direction := 1, step := 15.0) -> void:
	if object.has_meta("_turning"):
		return
	var yaw := fposmod(float(object.get_meta("yaw", 0.0)) + step * direction, 360.0)
	object.set_meta("yaw", yaw)
	object_rotated.emit(object)
	_active_tweens += 1
	object.set_meta("_turning", true)
	var target := int(object.get_meta("turns", 0)) * QUARTER_TURN + deg_to_rad(yaw)
	# Take the short way round when wrapping past 360°.
	var current := object.rotation.y
	target = current + wrapf(target - current, -PI, PI)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(object, "rotation:y", target, 0.15)
	tween.tween_callback(func():
		_active_tweens -= 1
		object.remove_meta("_turning")
		layout_changed.emit()
	)


## Everything the controller announces also goes out on the EventBus.
func _enter_tree() -> void:
	add_to_group("drag_controller")
	object_dropped.connect(EventBus.object_placed.emit)
	object_rotated.connect(EventBus.object_rotated.emit)
	object_removed.connect(EventBus.object_removed.emit)
	object_interacted.connect(EventBus.object_interacted.emit)

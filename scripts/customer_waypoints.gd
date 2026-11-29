class_name CustomerWaypoints
extends Node3D
## The customers' walking network in the shop: Marker3D points rebuilt
## with the room (and when the furniture changes):
##   DoorOutside, DoorInside   the way in and out
##   Service                   in front of the counter, where orders are taken
##   Queue_0..2                the line behind the service spot
##   Browse_0..n               free spots facing the plants on display
## and a coarse walkable grid (0.5 m cells, free of furniture) that routes
## every walk around the furniture (A*, then smoothed by line of sight), so
## nobody walks through a sofa or into another piece.
## CustomerWaypoints.of(tree) finds (or makes) the shop's network.

const CELL := 0.5
const CLEARANCE := 0.28
## Furniture, walls and fixtures (not people, not plants).
const BLOCK_MASK := 1
## Clickable props (plants, lamps): they block only when standing on the floor.
const PROP_MASK := 2
## At least 1.2 m between people in the queue.
const QUEUE_SPACING := 1.2

var room_builder: Node3D
var _cells := {}
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _dirty := true
var _rebuild_at := 0


static func of(tree: SceneTree) -> CustomerWaypoints:
	var found := tree.get_first_node_in_group("customer_waypoints")
	if found:
		return found as CustomerWaypoints
	var scene := tree.current_scene
	if scene == null:
		return null
	var builder := scene.find_child("RoomBuilder", true, false) as Node3D
	if builder == null:
		return null
	var net := CustomerWaypoints.new()
	net.name = "CustomerWaypoints"
	net.room_builder = builder
	scene.add_child(net)
	return net


func _ready() -> void:
	add_to_group("customer_waypoints")
	if room_builder and room_builder.has_signal("room_changed"):
		room_builder.room_changed.connect(mark_dirty)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller and controller.has_signal("layout_changed"):
		controller.layout_changed.connect(mark_dirty)


func mark_dirty() -> void:
	_dirty = true
	_rebuild_at = Time.get_ticks_msec() + 400


func _ensure() -> void:
	if _dirty and Time.get_ticks_msec() >= _rebuild_at:
		_dirty = false
		rebuild()


# -------------------------------------------------------------- markers ----

func marker(marker_name: String) -> Vector3:
	_ensure()
	var m := get_node_or_null(marker_name) as Marker3D
	return m.global_position if m else Vector3.INF


func browse_points() -> Array:
	_ensure()
	var out := []
	for child in get_children():
		if child is Marker3D and child.name.begins_with("Browse_"):
			out.append(child)
	return out


func _set_marker(marker_name: String, at: Vector3, look := Vector3.INF) -> Marker3D:
	var m := get_node_or_null(marker_name) as Marker3D
	if m == null:
		m = Marker3D.new()
		m.name = marker_name
		add_child(m)
	m.global_position = Vector3(at.x, 0.0, at.z)
	if look != Vector3.INF and Vector2(look.x - at.x, look.z - at.z).length() > 0.01:
		m.rotation.y = atan2(look.x - at.x, look.z - at.z)
	return m


func rebuild() -> void:
	if room_builder == null or not is_inside_tree():
		return
	_build_grid()
	var door: Dictionary = room_builder.get("door")
	if not door.is_empty():
		_set_marker("DoorOutside", door.outside)
		_set_marker("DoorInside", _nearest_free(door.inside))
	var counters := get_tree().get_nodes_in_group("draggable").filter(func(n): return n is Node3D and n.scene_file_path.ends_with("/desk.tscn"))
	if not counters.is_empty():
		var desk: Node3D = counters[0]
		var cc := get_tree().get_first_node_in_group("counter_customers")
		var service: Vector3 = cc._service_spot() if cc and cc.has_method("_service_spot") else desk.global_position + desk.global_basis.z * -1.0
		service = _nearest_free(service)
		_set_marker("Service", service, desk.global_position)
		var away := (service - desk.global_position)
		away.y = 0
		away = away.normalized() if away.length() > 0.01 else Vector3.BACK
		for i in 3:
			_set_marker("Queue_%d" % i, _nearest_free(service + away * QUEUE_SPACING * (i + 1)), service)
	for child in get_children():
		if child is Marker3D and child.name.begins_with("Browse_"):
			child.queue_free()
	var k := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if k >= 10:
			break
		if node is Node3D and Catalog.is_plant(node) and node.is_inside_tree() and node.global_position.y < 1.6 and _inside(node.global_position):
			var spot := _nearest_free(node.global_position, 1.2, 0.6)
			if spot != Vector3.INF:
				var m := _set_marker("Browse_%d" % k, spot, node.global_position)
				m.name = "Browse_%d" % k
				m.set_meta("plant", node)
				k += 1


func _inside(p: Vector3) -> bool:
	return p.x > room_builder.x_min and p.x < room_builder.x_max() and p.z > room_builder.z_min and p.z < room_builder.z_max()


# ----------------------------------------------------------------- grid ----

func _build_grid() -> void:
	_cells.clear()
	_origin = Vector2(room_builder.x_min, room_builder.z_min)
	_size = Vector2i(ceili(float(room_builder.width) / CELL), ceili(float(room_builder.depth) / CELL))
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = CLEARANCE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = BLOCK_MASK | PROP_MASK
	for x in _size.x:
		for z in _size.y:
			var p := _cell_pos(Vector2i(x, z))
			query.transform = Transform3D(Basis(), p + Vector3(0, 0.45, 0))
			var hits := space.intersect_shape(query, 6)
			var blocked := false
			for hit in hits:
				if _blocks(hit.collider):
					blocked = true
					break
			if not blocked:
				_cells[Vector2i(x, z)] = true


func _cell_pos(c: Vector2i) -> Vector3:
	return Vector3(_origin.x + (c.x + 0.5) * CELL, 0.0, _origin.y + (c.y + 0.5) * CELL)


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x - _origin.x) / CELL), 0, maxi(_size.x - 1, 0)), clampi(int((p.z - _origin.y) / CELL), 0, maxi(_size.y - 1, 0)))


## The free walking spot closest to `p` (within `radius`), or INF; with
## `min_dist`, no closer than that (to stand in front of something).
func _nearest_free(p: Vector3, radius := 2.5, min_dist := 0.0) -> Vector3:
	if not _inside(p) and _cells.is_empty():
		return p
	var best := Vector3.INF
	var best_d := INF
	var c := _cell_of(p)
	var reach := ceili(radius / CELL)
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell := c + Vector2i(dx, dz)
			if not _cells.has(cell):
				continue
			var q := _cell_pos(cell)
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < min_dist or d > radius:
				continue
			if d < best_d:
				best_d = d
				best = q
	if best == Vector3.INF and min_dist == 0.0:
		return p
	return best


# ---------------------------------------------------------------- paths ----

## A walk from `from` to `to` around the furniture: A* on the free cells,
## then the corners only (line of sight). Points outside the room (the
## street) are joined straight.
func path(from: Vector3, to: Vector3) -> Array:
	# Step 1: the baked NavigationMesh (ShopNavigation) once it is ready; the
	# grid below stays as the fallback. Points outside the walkable area (the
	# street beyond the door) are reached in a straight line from its edge.
	var nav := get_tree().get_first_node_in_group("shop_navigation")
	if nav and nav.ready_for_paths():
		var points: PackedVector3Array = nav.path(from, to)
		if points.size() >= 2:
			var out := []
			for i in range(1, points.size()):
				out.append(Vector3(points[i].x, 0.0, points[i].z))
			if Vector2(out[-1].x - to.x, out[-1].z - to.z).length() > 0.25:
				out.append(to)
			return out
	_ensure()
	if _cells.is_empty() or _clear(from, to):
		return [to]
	var start := _cell_of(from)
	var goal := _cell_of(to)
	if not _cells.has(start):
		start = _cell_of(_nearest_free(from))
	if not _cells.has(goal):
		goal = _cell_of(_nearest_free(to))
	var open := [start]
	var came := {}
	var g := {start: 0.0}
	var f := {start: Vector2(goal - start).length()}
	var guard := 0
	while not open.is_empty() and guard < 4000:
		guard += 1
		var best_i := 0
		for i in open.size():
			if float(f.get(open[i], INF)) < float(f.get(open[best_i], INF)):
				best_i = i
		var cur: Vector2i = open[best_i]
		open.remove_at(best_i)
		if cur == goal:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n: Vector2i = cur + d
			if not _cells.has(n):
				continue
			# No cutting a corner between two blocked cells.
			if d.x != 0 and d.y != 0 and (not _cells.has(cur + Vector2i(d.x, 0)) or not _cells.has(cur + Vector2i(0, d.y))):
				continue
			var cost := float(g[cur]) + Vector2(d).length()
			if cost < float(g.get(n, INF)):
				came[n] = cur
				g[n] = cost
				f[n] = cost + Vector2(goal - n).length()
				if not open.has(n):
					open.append(n)
	if not came.has(goal) and goal != start:
		return [to]
	var cells := [goal]
	while cells[0] != start:
		cells.push_front(came[cells[0]])
	# Smooth: keep only the corners that line of sight needs.
	var points := []
	var anchor := from
	for i in range(1, cells.size()):
		var p := _cell_pos(cells[i])
		if not _clear(anchor, p):
			var prev := _cell_pos(cells[i - 1])
			points.append(prev)
			anchor = prev
	points.append(to)
	return points


## What stands in the way of a walk: furniture, walls and fixtures (layer
## 1), and the big pieces standing on the floor that are only clickable
## (layer 2): floor plants, floor lamps, crates. Not people, not rugs, not
## the small things on tables or hung on walls and beams.
func _blocks(c: Object) -> bool:
	if c == null or not (c is CollisionObject3D):
		return false
	var body := c as CollisionObject3D
	if body.is_in_group("people") or body.is_in_group("rug") or body.is_in_group("ceiling_hung") or body.is_in_group("wall_mounted"):
		return false
	if body.collision_layer & BLOCK_MASK:
		return true
	return body.is_in_group("draggable") and (body as Node3D).global_position.y < 0.1


## True when nothing blocks the straight walk between two points.
func _clear(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for lateral in [-CLEARANCE * 0.7, 0.0, CLEARANCE * 0.7]:
		var dir := Vector3(b.x - a.x, 0, b.z - a.z)
		if dir.length() < 0.05:
			return true
		var side: Vector3 = Vector3.UP.cross(dir.normalized()) * float(lateral)
		var query := PhysicsRayQueryParameters3D.create(Vector3(a.x, 0.45, a.z) + side, Vector3(b.x, 0.45, b.z) + side, BLOCK_MASK | PROP_MASK)
		var skip: Array[RID] = []
		for i in 4:
			query.exclude = skip
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			if _blocks(hit.collider):
				return false
			skip.append(hit.rid)
	return true

extends NavigationRegion3D
## Real walkable area of the shop (Step 1): a NavigationMesh baked from the
## room's static collisions, so every walk wraps around the furniture.
##   - Obstacles: everything on layer 1 (furniture, counters, tables,
##     planters, the floor slab) plus the fixed parts of a Blender-built room
##     (walls, hearth, gallery posts and stairs, the interactive stations),
##     given trimesh collisions on their own layer (NAV_LAYER) here.
##   - Agent: radius 0.45 m, height 1.7 m: paths keep a body's width from
##     every edge. People (layer 2) are not obstacles: they avoid each other
##     with RVO (NavigationAgent3D in CustomerFSM).
##   - Baked on a thread a moment after the room is built, then again
##     (debounced) whenever the furniture moves (layout_changed).
## CustomerWaypoints.path() uses it once ready (ready_for_paths()).
## Added by RoomBuilder with every room.

const NAV_LAYER := 256
const AGENT_RADIUS := 0.45
const AGENT_HEIGHT := 1.7
## The fixed parts of a Blender room that people must walk around.
const ROOM_OBSTACLES := ["Room_stone", "Room_hearth", "Room_oak", "Interact_", "StoneBase", "StonePlanter", "PottingTable", "PlanterPlant"]
const FIRST_BAKE := 2.5
const REBAKE := 1.2

var room_builder: Node3D
var _baked := false
var _pending := false
var _timer: Timer


func _ready() -> void:
	name = "ShopNavigation"
	add_to_group("shop_navigation")
	var mesh := NavigationMesh.new()
	mesh.agent_radius = AGENT_RADIUS
	mesh.agent_height = AGENT_HEIGHT
	mesh.agent_max_climb = 0.2
	mesh.agent_max_slope = 30.0
	# Same cell size as the navigation map's (0.25 m), so they line up.
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1 | NAV_LAYER
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = "nav_source"
	if room_builder:
		var x0: float = room_builder.x_min
		var z0: float = room_builder.z_min
		mesh.filter_baking_aabb = AABB(Vector3(x0 - 0.5, -0.5, z0 - 0.5), Vector3(room_builder.width + 1.0, 3.0, room_builder.depth + 1.0))
	navigation_mesh = mesh
	bake_finished.connect(_on_baked)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_bake)
	add_child(_timer)
	_add_room_obstacles.call_deferred()
	_timer.start(FIRST_BAKE)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller and controller.has_signal("layout_changed"):
		# This region may be out of the tree (the room rebuilt meanwhile).
		controller.layout_changed.connect(func():
			if is_inside_tree() and _timer.is_inside_tree():
				_timer.start(REBAKE))


func ready_for_paths() -> bool:
	return _baked and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0


## The shortest walkable path from one point to another (empty if none).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not ready_for_paths():
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)


## Trimesh collisions (NAV_LAYER only: clicks and the camera ignore them) on
## the fixed parts of a Blender room: walls, hearth, gallery posts, stairs.
func _add_room_obstacles() -> void:
	# The room may have been rebuilt meanwhile: this region is then out of
	# the tree, waiting to be freed (no tree, no transforms).
	if room_builder == null or not is_inside_tree() or not room_builder.is_inside_tree():
		return
	room_builder.add_to_group("nav_source")
	var scene := get_tree().current_scene
	if scene:
		# The furniture and plants placed in the room are parsed too.
		for node in get_tree().get_nodes_in_group("draggable"):
			if node.get_parent() and not node.get_parent().is_in_group("nav_source"):
				node.get_parent().add_to_group("nav_source")
	var room := room_builder.get_node_or_null("BlenderRoom")
	if room == null:
		return
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		var wanted := false
		for prefix in ROOM_OBSTACLES:
			wanted = wanted or String(instance.name).begins_with(prefix)
		if not wanted or instance.mesh == null or instance.has_node("NavObstacle"):
			continue
		var body := StaticBody3D.new()
		body.name = "NavObstacle"
		body.collision_layer = NAV_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = instance.mesh.create_trimesh_shape()
		body.add_child(shape)
		instance.add_child(body)


func _bake() -> void:
	if not is_inside_tree():
		return
	if is_baking():
		_pending = true
		return
	bake_navigation_mesh(true)


func _on_baked() -> void:
	_baked = true
	if _pending:
		_pending = false
		_timer.start(REBAKE)
	get_tree().call_group("customer_waypoints", "mark_dirty")

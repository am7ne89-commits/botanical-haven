extends Node3D
## Fixed dressing of the map's other rooms, so none of them looks empty
## (models from assets/models, placed in fractions of the room's floor):
##   nursery (Pépinière)       a moon fountain island in the middle, hanging
##                             ferns and ivy overhead, an alchemy corner with
##                             the copper alembic, glowing elixirs and a
##                             lantern, pots and soil bags by the door;
##   balcony (Balcon ensoleillé)  flower planters in the corners, a tea
##                             cart with stools, a potting table, lanterns,
##                             a vine trellis and pot stacks;
##   client loft (Loft client) a woven rug, an armchair and a low table, a
##                             wooden bench, a carved bookcase, a lamp, and three
##                             glowing Placement Zones where the client's
##                             decoration goes;
##   office (Bureau d'accueil) the delivery crate tidied beside the counter.
## The pieces have box collisions on layer 1 (people walk round them and
## nothing can be dropped inside them), no shadows for the small ones.
## Added by RoomBuilder with every room.

const RING_SHADER := preload("res://shaders/dew_ring.gdshader")
## [model, u, v, yaw (degrees), height (m), y (m), solid]
const LAYOUTS := {
	"nursery": [
		["res://assets/models/furniture/moon_fountain.glb", 0.5, 0.5, 0.0, 1.3, 0.0, true],
		["res://assets/models/furniture/hanging_boston_fern.glb", 0.3, 0.3, 0.0, 0.8, 1.9, false],
		["res://assets/models/furniture/hanging_ivy.glb", 0.7, 0.3, 40.0, 0.8, 1.9, false],
		["res://assets/models/furniture/hanging_boston_fern.glb", 0.7, 0.7, 90.0, 0.8, 1.9, false],
		["res://assets/models/furniture/hanging_ivy.glb", 0.3, 0.7, 200.0, 0.8, 1.9, false],
		["res://assets/models/furniture/copper_alembic.glb", 0.88, 0.86, -135.0, 1.1, 0.0, true],
		["res://assets/models/props/elixir_growth.glb", 0.8, 0.93, 0.0, 0.22, 0.0, false],
		["res://assets/models/props/elixir_harmony.glb", 0.84, 0.95, 0.0, 0.22, 0.0, false],
		["res://assets/models/props/elixir_stars.glb", 0.94, 0.78, 0.0, 0.22, 0.0, false],
		["res://assets/models/furniture/amber_lantern.glb", 0.95, 0.94, 0.0, 0.5, 0.0, false],
		["res://assets/models/props/terracotta_pot_stack.glb", 0.1, 0.9, 30.0, 0.6, 0.0, true],
		["res://assets/models/props/soil_bags.glb", 0.18, 0.94, 0.0, 0.45, 0.0, true],
	],
	"balcony": [
		["res://assets/models/furniture/flower_bush.glb", 0.08, 0.08, 0.0, 0.9, 0.0, true],
		["res://assets/models/furniture/flower_bush.glb", 0.92, 0.08, 90.0, 0.9, 0.0, true],
		["res://assets/models/furniture/flower_bush.glb", 0.08, 0.92, 180.0, 0.9, 0.0, true],
		["res://assets/models/furniture/tea_cart.glb", 0.3, 0.72, 90.0, 0.9, 0.0, true],
		["res://assets/models/furniture/wooden_stool.glb", 0.2, 0.72, 0.0, 0.45, 0.0, true],
		["res://assets/models/furniture/wooden_stool.glb", 0.4, 0.72, 0.0, 0.45, 0.0, true],
		["res://assets/models/furniture/potting_table.glb", 0.72, 0.15, 0.0, 0.9, 0.0, true],
		["res://assets/models/furniture/vine_trellis.glb", 0.5, 0.05, 0.0, 1.8, 0.0, true],
		["res://assets/models/furniture/glass_lantern.glb", 0.05, 0.5, 0.0, 0.45, 0.0, false],
		["res://assets/models/furniture/glass_lantern.glb", 0.95, 0.5, 0.0, 0.45, 0.0, false],
		["res://assets/models/props/terracotta_pot_stack.glb", 0.9, 0.9, 0.0, 0.6, 0.0, true],
		["res://assets/models/furniture/terracotta_pot.glb", 0.82, 0.93, 0.0, 0.35, 0.0, true],
	],
	"client": [
		["res://assets/models/furniture/rug.gltf", 0.5, 0.55, 0.0, 0.05, 0.0, false],
		["res://assets/models/furniture/armchair.gltf", 0.22, 0.28, 30.0, 0.9, 0.0, true],
		["res://assets/models/furniture/pond_bench.glb", 0.5, 0.5, 0.0, 0.45, 0.0, true],
		["res://assets/models/furniture/bookcase_carved.glb", 0.9, 0.1, -45.0, 1.9, 0.0, true],
		["res://assets/models/furniture/lamp.gltf", 0.1, 0.1, 0.0, 1.4, 0.0, true],
	],
}
## Highlighted Placement Zones in the client's loft: [u, v, size (m)].
const ZONES := [[0.3, 0.75, 1.2], [0.72, 0.72, 1.2], [0.72, 0.38, 1.0]]

var room_builder: Node3D
## The loft's default view (wider lens, a little higher).
const LOFT_FOV := 92.0
const LOFT_PITCH := 52.0


func _ready() -> void:
	name = "ZoneDressing"
	_dress.call_deferred()


func _role() -> String:
	var save := get_tree().get_first_node_in_group("room_save")
	if save == null:
		return ""
	return str(save.zone_info(save.current_zone).get("role", ""))


func _dress() -> void:
	if room_builder == null or not is_inside_tree():
		return
	var role := _role()
	var save_node := get_tree().get_first_node_in_group("room_save")
	_frame_camera(role == "client" and save_node != null and str(save_node.current_zone) == "loft")
	if role == "office":
		_tidy_crate.call_deferred()
		return
	# Garage & Livraison: the garage, its truck and manifest desk (Garage).
	if role == "garage":
		var garage: Node3D = preload("res://scripts/garage.gd").new()
		garage.set("room_builder", room_builder)
		add_child(garage)
		return
	var save := get_tree().get_first_node_in_group("room_save")
	# Only the client's loft gets the apartment (not the patio or rooftop jobs).
	if role == "client" and save and str(save.current_zone) != "loft":
		return
	for entry in LAYOUTS.get(role, []):
		_place(entry)
	if role == "client":
		for zone in ZONES:
			_placement_zone(float(zone[0]), float(zone[1]), float(zone[2]))


func _at(u: float, v: float) -> Vector3:
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	return Vector3(x0 + u * float(room_builder.width), 0.0, z0 + v * float(room_builder.depth))


func _place(entry: Array) -> void:
	var path := str(entry[0])
	if not ResourceLoader.exists(path):
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = "Dress_" + path.get_file().get_basename()
	add_child(holder)
	holder.add_child(model)
	# Scaled to the wanted height, standing on its own base, centred.
	var box := ModelLibrary._bounds(model)
	var wanted := float(entry[4])
	var fit := 1.0
	if box.size.y > 0.01:
		fit = wanted / box.size.y
	if path.ends_with("rug.gltf") and box.size.x > 0.01:
		fit = 2.6 / box.size.x
	model.scale = Vector3.ONE * fit
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * fit
	holder.global_position = _at(float(entry[1]), float(entry[2])) + Vector3(0, float(entry[5]), 0)
	holder.rotation.y = deg_to_rad(float(entry[3]))
	var small := wanted < 0.7
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		if small or float(entry[5]) > 0.5:
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bool(entry[6]):
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var cube := BoxShape3D.new()
		cube.size = box.size * fit
		shape.shape = cube
		shape.position = Vector3(0, box.size.y * fit * 0.5, 0)
		body.add_child(shape)
		holder.add_child(body)


## The client's loft is small: its default view widens the lens, looks
## down a little more and aims at the middle of the rug, so the rug, the
## furniture and the three Placement Zones are in view from the start.
## Every other room keeps the usual lens.
func _frame_camera(loft: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.get("interior_fov") == null:
		return
	if not loft:
		camera.set("interior_fov", 75.0)
		return
	camera.set("interior_fov", LOFT_FOV)
	camera.set("_target_pitch", LOFT_PITCH)
	var middle := _at(0.5, 0.55)
	camera.set("_target_pivot", Vector3(middle.x, 0.6, middle.z))


## A softly glowing square on the floor with its label.
func _placement_zone(u: float, v: float, size: float) -> void:
	var zone := MeshInstance3D.new()
	zone.name = "PlacementZone"
	var quad := PlaneMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.45, 0.85, 0.55, 0.22)
	quad.material = material
	zone.mesh = quad
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zone)
	zone.global_position = _at(u, v) + Vector3(0, 0.02, 0)
	var edge := MeshInstance3D.new()
	var ring := PlaneMesh.new()
	ring.size = Vector2(size * 1.25, size * 1.25)
	var glow := ShaderMaterial.new()
	glow.shader = RING_SHADER
	glow.set_shader_parameter("color", Color(0.5, 1.0, 0.6, 0.9))
	glow.set_shader_parameter("progress", 0.72)
	glow.set_shader_parameter("width", 0.05)
	ring.material = glow
	edge.mesh = ring
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(edge)
	edge.position.y = 0.005
	var pulse := zone.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(material, "albedo_color:a", 0.36, 1.2)
	pulse.tween_property(material, "albedo_color:a", 0.18, 1.2)
	var label := Label3D.new()
	label.text = tr("Zone de placement")
	label.font_size = 36
	label.pixel_size = 0.004
	label.outline_size = 8
	label.modulate = Color("#F6EFE2")
	label.outline_modulate = Color("#3E6B48")
	label.rotation_degrees.x = -90.0
	label.position = Vector3(0, 0.02, size * 0.5 + 0.12)
	zone.add_child(label)


## The office's delivery crate, if it stands far from the counter, goes
## neatly beside it (on the side away from the door when there is room).
func _tidy_crate() -> void:
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	var crate := get_tree().get_first_node_in_group("delivery_crate") as Node3D
	if desk == null or crate == null:
		return
	if crate.global_position.distance_to(desk.global_position) < 2.4:
		return
	var best := Vector3.INF
	for side in [1.0, -1.0]:
		var spot: Vector3 = desk.global_position + desk.global_basis.x.normalized() * 1.25 * side
		spot.y = crate.global_position.y
		var clear := true
		for node in get_tree().get_nodes_in_group("draggable"):
			if node != crate and node != desk and node is Node3D and (node as Node3D).global_position.distance_to(spot) < 0.7:
				clear = false
		if clear:
			best = spot
			break
	if best != Vector3.INF:
		crate.global_position = best
		crate.rotation.y = desk.rotation.y

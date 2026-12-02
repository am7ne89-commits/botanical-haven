extends Node3D
## Builds the current zone from its type and size. The back-left corner
## stays fixed; buying an extension pushes it out towards the open sides.
##   loft        two walls with tall steel-framed windows, sunbeams, wood beams
##   greenhouse  glass walls on a low brick base, black steel beams, full light
##   rooftop     open-air deck with a parapet and railing, a wooden pergola to
##               hang plants from and the city skyline behind
##   patio       Japanese courtyard: shoji screens, dark wood eaves and beams
## Closed rooms (loft, greenhouse) are fully enclosed: four solid walls, a
## solid ceiling (double-sided), opaque stained / frosted glass, and the
## camera inside (camera_rig interior mode). The cutaway code below stays
## available (CUTAWAY) but is off: no wall is ever hidden.

signal room_changed

const WALL_HEIGHT := 3.6
const WALL_THICKNESS := 0.2
## Tall cathedral bays, almost touching: a great glass wall on the side.
const WINDOW_WIDTH := 2.2
const WINDOW_BOTTOM := 0.35
const WINDOW_TOP := 3.25
const WINDOW_SPACING := 2.45
const BEAM_SPACING := 2.0
## Hanging plants hook onto the underside of the beams at this height.
const BEAM_BOTTOM := 2.85
const MAX_SIZE := 26.0
const EXTENSION_STEP := 1.0
## Direction of the sunlight (matches the SunLight node).
const SKYLINE_SHADER := preload("res://shaders/skyline.gdshader")
const STAINED_GLASS := preload("res://shaders/stained_glass.gdshader")
## Height of a wall cut away in front of the camera.
const LOW_WALL := 0.55
## Cut the walls facing the camera? Off: the rooms are closed, seen from inside.
const CUTAWAY := false
## Outward normals of the walls: 0 back, 1 left, 2 front, 3 right.
const WALL_NORMALS := [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)]
const SUN_BASIS := Basis(Vector3(0.886484, -0.443242, 0.132973), Vector3(0.438338, 0.896402, 0.065751), Vector3(-0.14834, 0, 0.988936))

@export var controller: Node3D
@export var camera: Camera3D
@export var floor_material: Material
@export var wall_material: Material
@export var glass_material: Material
@export var shaft_material: Material
@export var dust_process: ParticleProcessMaterial
@export var dust_mesh: Mesh
@export var width := 8.5
@export var depth := 8.5

var x_min := -3.0
var z_min := -3.0
## Each window: {"wall": 0 back / 1 left, "along": centre along the wall,
## "center": world centre, "basis": faces into the room, "size": Vector2}.
var windows: Array[Dictionary] = []
var beam_xs: Array[float] = []
var extensions := 0
## "loft", "greenhouse" or "rooftop".
var zone_type := "loft"
## Used on the rooftop; the weather tints it for day and night.
var skyline_material: ShaderMaterial
## The loft's front door: {"inside": Vector3, "outside": Vector3}, empty elsewhere.
var door := {}
var _door_pivot: Node3D

var _frame_material: StandardMaterial3D
var _stained_material: ShaderMaterial
## Parts that follow the cutaway: [node, walls (Array of wall indices), low (bool)].
var _cut_parts: Array = []
## Which walls are cut away right now.
var _cut: Array = [false, false, false, false]
var _cut_timer := 0.0
var _ghost_beams: StandardMaterial3D
## The conservatory's glass, brightened in the evening like the stained glass.
var _frosted_materials: Array = []
var _evening := 0.0
var _beam_material: StandardMaterial3D
var _baseboard_material: StandardMaterial3D


func _ready() -> void:
	_frame_material = StandardMaterial3D.new()
	_frame_material.albedo_color = Color(0.13, 0.13, 0.14)
	_frame_material.metallic = 0.5
	_frame_material.roughness = 0.45
	_beam_material = StandardMaterial3D.new()
	# Warm oak (#896860).
	_beam_material.albedo_color = Color(0.537, 0.408, 0.376)
	_beam_material.roughness = 0.6
	_beam_material.metallic_specular = 0.5
	_baseboard_material = StandardMaterial3D.new()
	_baseboard_material.albedo_color = Color(0.98, 0.95, 0.9)
	skyline_material = ShaderMaterial.new()
	skyline_material.shader = SKYLINE_SHADER
	_stained_material = ShaderMaterial.new()
	_stained_material.shader = STAINED_GLASS
	_stained_material.set_shader_parameter("glow", 0.95)
	build()


func x_max() -> float:
	return x_min + width


func z_max() -> float:
	return z_min + depth


func area() -> float:
	return width * depth


func can_extend() -> bool:
	return width < MAX_SIZE or depth < MAX_SIZE


func extension_price() -> int:
	return 250 + extensions * 100


## Adds a metre on the shorter side (width first when equal).
func extend() -> void:
	if not can_extend():
		return
	if (width <= depth and width < MAX_SIZE) or depth >= MAX_SIZE:
		width += EXTENSION_STEP
	else:
		depth += EXTENSION_STEP
	extensions += 1
	build()


## Switches to another zone type and size in one rebuild.
func set_zone(type: String, new_width: float, new_depth: float, new_extensions: int) -> void:
	zone_type = type
	set_size(new_width, new_depth, new_extensions)


## Plants need light: the greenhouse and the rooftop are bright everywhere.
func is_bright_everywhere() -> bool:
	return zone_type != "loft"


func set_size(new_width: float, new_depth: float, new_extensions: int) -> void:
	width = clampf(new_width, 6.0, MAX_SIZE)
	depth = clampf(new_depth, 6.0, MAX_SIZE)
	extensions = new_extensions
	build()


## 0.4 far from any window, up to 1.0 right next to one.
func window_light_at(pos: Vector3) -> float:
	if is_bright_everywhere():
		return 1.0
	var best := 0.4
	for window in windows:
		var c: Vector3 = window.center
		var d := Vector2(pos.x - c.x, pos.z - c.z).length()
		best = maxf(best, clampf(1.15 - d / 6.0, 0.4, 1.0))
	return best


## Rooms modelled in Blender (complete .glb scenes in the game's own
## coordinates): when the file is there and the room has its designed size,
## it replaces the walls, floor, ceiling, beams and dressing built here.
## The enlarged shop (24 x 18 m, cathedral glass roof, mezzanine:
## tools/build_room_xl.py) and the original 12 x 14 room for older sizes.
const BLENDER_ROOMS := {
	"office": {"path": "res://assets/models/room_front_office_xl.glb", "size": Vector2(24, 18)},
	"office_small": {"path": "res://assets/models/room_front_office_hq.glb", "size": Vector2(12, 14)},
	"nursery": {"path": "res://assets/models/room_nursery.glb", "size": Vector2(10, 8)},
}
## The role of the Blender room in use ("" when the room is built in code).
var blender_room := ""


func _blender_room_for(role: String) -> String:
	for key in [role, role + "_small"]:
		if not BLENDER_ROOMS.has(key):
			continue
		var info: Dictionary = BLENDER_ROOMS[key]
		if not ResourceLoader.exists(info.path):
			continue
		var size: Vector2 = info.size
		if is_equal_approx(width, size.x) and is_equal_approx(depth, size.y) and is_equal_approx(x_min, -3.0) and is_equal_approx(z_min, -3.0):
			if key == role and role == "office":
				print("🏛️ Grande boutique 24 x 18 m : verrière cathédrale, mezzanine et escalier")
			return key
	return ""


## The Blender room: its scene, a floor to stand on, the game's data
## (windows, door, beams) and a collider with a click action on every
## Interact_* and Plant_Slot_* part; lights in its lanterns.
func _build_blender_room(role: String) -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(width, 0.1, depth)
	shape.shape = slab
	shape.position.y = -0.05
	body.add_child(shape)
	add_child(body)
	body.position = Vector3(x_min + width * 0.5, 0, z_min + depth * 0.5)
	if zone_type == "greenhouse":
		for wall in 4:
			var length := width if wall % 2 == 0 else depth
			var along := (x_min if wall % 2 == 0 else z_min) + length * 0.5
			var glass_height := WALL_HEIGHT - 0.4
			var line: float = [z_min, x_min, z_max(), x_max()][wall]
			var center := Vector3(along, 0.4 + glass_height * 0.5, line) if wall % 2 == 0 else Vector3(line, 0.4 + glass_height * 0.5, along)
			var basis: Basis = [Basis(), Basis(Vector3.UP, PI / 2.0), Basis(Vector3.UP, PI), Basis(Vector3.UP, -PI / 2.0)][wall]
			windows.append({"wall": wall, "along": along, "center": center, "basis": basis, "size": Vector2(length, glass_height), "panel": true})
	else:
		_compute_windows()
		# Golden sunbeam meshes through the stained-glass windows (light
		# shafts: far cheaper than volumetric fog).
		for window in windows:
			if int(window.wall) == 1:
				_build_sunbeam(window)
		var along := z_max() - 1.0
		door = {"along": along, "inside": Vector3(x_min + 0.9, 0, along), "outside": Vector3(x_min - 1.6, 0, along)}
	var x := x_min + 1.0
	while x <= x_max() - 0.4:
		beam_xs.append(x)
		x += BEAM_SPACING
	var scene := load(BLENDER_ROOMS[role].path) as PackedScene
	if scene == null:
		return
	var room := scene.instantiate() as Node3D
	room.name = "BlenderRoom"
	add_child(room)
	# Real finishes on its floor, walls, stone and beams (RoomLook).
	RoomLook.dress(room)
	# Fake sunbeams through the big shop's cathedral glass roof.
	if role == "office":
		var beams: Node3D = preload("res://scripts/skylight_sunbeams.gd").new()
		beams.set("room_builder", self)
		add_child(beams)
		# Phase 4: oak and iron roof trusses, brass trims along the aisles.
		var architecture: Node3D = preload("res://scripts/greenhouse_architecture.gd").new()
		architecture.set("room_builder", self)
		add_child(architecture)
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(mesh.name)
		if part_name.begins_with("Interact_") or part_name.begins_with("Plant_Slot_"):
			_make_clickable(mesh, part_name.trim_prefix("Interact_"))
		elif part_name.begins_with("Lantern"):
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 0.7
			light.omni_range = 4.5
			light.shadow_enabled = false
			mesh.add_child(light)
			light.position = mesh.get_aabb().get_center()
		if part_name.begins_with("Interact_Door"):
			var sign := Label3D.new()
			sign.text = tr("Pépinière") if part_name == "Interact_Door_Nursery" else tr("Bureau d'accueil")
			sign.font_size = 40
			sign.pixel_size = 0.004
			sign.modulate = Color(1.0, 0.92, 0.7)
			sign.outline_size = 8
			sign.outline_modulate = Color(0.25, 0.15, 0.08)
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mesh.add_child(sign)
			sign.position = mesh.get_aabb().get_center() + Vector3(0, mesh.get_aabb().size.y * 0.5 + 0.35, 0)
	# Gameplay pieces the room still needs: the post owl's perch.
	if role.begins_with("office"):
		var dressing := Node3D.new()
		dressing.name = "Dressing"
		add_child(dressing)
		RoomDressing._owl_perch(self, dressing)


## A collision shape from the mesh itself and the click action of its name.
func _make_clickable(mesh: MeshInstance3D, action: String) -> void:
	var body := StaticBody3D.new()
	body.set_script(preload("res://scripts/objects/room_interactable.gd"))
	body.action = action
	body.name = "Click_" + action
	var shape := CollisionShape3D.new()
	shape.shape = mesh.mesh.create_convex_shape(true, true) if mesh.mesh else BoxShape3D.new()
	body.add_child(shape)
	mesh.add_child(body)


func build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	windows.clear()
	beam_xs.clear()
	_cut_parts.clear()
	_cut = [false, false, false, false]
	_ghost_beams = null
	_frosted_materials.clear()
	door = {}
	_door_pivot = null
	# Phase 4: soft contact shadows under the pots, tables and stations.
	var contact_shadows := preload("res://scripts/contact_shadows.gd").new()
	contact_shadows.name = "ContactShadows"
	add_child(contact_shadows)
	# Phase 5: pollen in the sunbeams, fireflies, steam (AtmosphereParticles).
	var atmosphere: Node = preload("res://scripts/atmosphere_particles.gd").new()
	atmosphere.name = "AtmosphereParticles"
	add_child(atmosphere)
	# Release fix: nothing standing inside something else (LayoutTidy).
	var tidy: Node = preload("res://scripts/layout_tidy.gd").new()
	tidy.name = "LayoutTidy"
	tidy.set("room_builder", self)
	add_child(tidy)
	# Step 1: the baked walkable area, around every piece of furniture.
	var navigation: NavigationRegion3D = preload("res://scripts/shop_navigation.gd").new()
	navigation.set("room_builder", self)
	add_child(navigation)
	# Feature 3: the Moss-Wisp familiar (awake from 50 % harmony).
	add_child(preload("res://scripts/moss_wisp.gd").new())
	# Botanical magic: the blooming plants' auras and the Crystal Resonator.
	add_child(preload("res://scripts/plant_auras.gd").new())
	add_child(preload("res://scripts/crystal_resonator.gd").new())
	# Mystery clients' riddles and the illustrated Field Compendium (key K).
	add_child(preload("res://scripts/field_compendium.gd").new())
	# Singing, grumpy and levitating plants.
	add_child(preload("res://scripts/living_plants.gd").new())
	# Glowing energy links between complementary plants on a table.
	add_child(preload("res://scripts/energy_links.gd").new())
	# Shadow-Spore outbreaks to purify with magic.
	add_child(preload("res://scripts/shadow_outbreak.gd").new())
	# The Magical Menagerie: the adopted creatures living and working here.
	add_child(preload("res://scripts/menagerie.gd").new())
	# The other rooms of the map dressed (nursery, balcony, client loft).
	var dressing: Node3D = preload("res://scripts/zone_dressing.gd").new()
	dressing.set("room_builder", self)
	add_child(dressing)
	var room_save_node := get_tree().get_first_node_in_group("room_save") if is_inside_tree() else null
	var room_role := str(room_save_node.zone_info(room_save_node.current_zone).get("role", "")) if room_save_node else ""
	blender_room = _blender_room_for(room_role)
	if blender_room != "":
		_build_blender_room(blender_room)
	else:
		_build_floor()
	match zone_type if blender_room == "" else "blender":
		"blender":
			pass
		"greenhouse":
			_build_greenhouse()
		"rooftop":
			_build_rooftop()
		"patio":
			_build_patio()
		_:
			_compute_windows()
			_build_walls()
			for window in windows:
				_build_window(window)
			_build_door()
			_build_trim()
			# Its own material: the beams turn to a faint ghost in the cutaway view.
			_ghost_beams = _beam_material.duplicate()
			_build_beams(_ghost_beams)
			_build_ceiling()
			_build_low_walls(_beam_material)
			for node in get_children():
				if node.name.begins_with("Beam"):
					JungleDecor.fade_near_camera(node)
	# Urban Jungle evening charm: string lights over the windows, glass
	# lanterns on the sills (their lights wake up with the evening).
	if zone_type == "loft" or blender_room != "":
		_dress_windows()
	# Lived-in detail for the room (RoomDressing), unless it comes from Blender.
	if blender_room == "":
		RoomDressing.dress(self, room_role)
	_update_controller()
	if camera and camera.has_method("set_room"):
		# Aim a little below the floor so the room sits above the inventory bar.
		# Aim a little behind the room's centre so the neighbourhood behind
		# it shows above the walls.
		# The game opens on the whole shop (no close-up glide by the front
		# door, which showed the street's buildings for a moment).
		# Closed rooms are seen from inside, under the ceiling.
		if camera.has_method("set_interior"):
			camera.set_interior(zone_type in ["loft", "greenhouse"], AABB(Vector3(x_min, 0, z_min), Vector3(width, WALL_HEIGHT, depth)))
		camera.set_room(Vector3(x_min + width * 0.5 - 0.8, -0.2, z_min + depth * 0.5 - 0.8), maxf(width, depth))
	_cut_timer = 0.0
	_update_cutaway(true)
	room_changed.emit()


# ---------------------------------------------------------------- cutaway --

## Marks a part as belonging to walls: hidden while any of them is cut
## away (or, for a low wall, shown only then).
func _tag(node: Node3D, walls: Array, low := false) -> void:
	_cut_parts.append([node, walls, low])


const GARLAND_SCENE := "res://scenes/decor/fairy_lights.tscn"
const LANTERN_SCENE := "res://scenes/decor/glass_lantern.tscn"


## String lights hung just above the windows of the sunny (left) wall and
## of the back wall, a glass lantern on every other sill. Fixtures, not
## furniture: out of the catalogue, never saved or moved, hidden with their
## wall in the cutaway view.
func _dress_windows() -> void:
	if not ResourceLoader.exists(GARLAND_SCENE):
		return
	var garlands := 0
	var lanterns := 0
	for window in windows:
		var wall := int(window.wall)
		if window.get("panel", false) or garlands >= 6:
			continue
		var inward: Vector3 = window.basis.z
		var top: Vector3 = Vector3(window.center.x, WINDOW_TOP - 0.05, window.center.z) + inward * 0.16
		_fixture(GARLAND_SCENE, "fairy_lights", Transform3D(window.basis, top), wall)
		garlands += 1
		if garlands % 2 == 1 and lanterns < 3:
			var sill: Vector3 = Vector3(window.center.x, WINDOW_BOTTOM, window.center.z) + inward * 0.14 + window.basis.x * 0.7
			_fixture(LANTERN_SCENE, "glass_lantern", Transform3D(window.basis, sill), wall)
			lanterns += 1


func _fixture(path: String, id: String, where: Transform3D, wall: int) -> void:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	for group in ["draggable", "furniture"]:
		if node.is_in_group(group):
			node.remove_from_group(group)
	node.name = "Ambience_" + id
	add_child(node)
	node.transform = where
	ModelLibrary.apply(node, id, node.get_meta("footprint", Vector2.ZERO))
	_tag(node, [wall])


## Evening (0 day .. 1 night): the stained glass and the conservatory glass
## glow warmer, like lamplight behind them (AmbienceDirector); the sunbeams
## and their golden dust fade as the sun goes down.
func set_evening(amount: float) -> void:
	_evening = amount
	if shaft_material is ShaderMaterial:
		if not shaft_material.has_meta("_day_intensity"):
			shaft_material.set_meta("_day_intensity", shaft_material.get_shader_parameter("intensity") if shaft_material.get_shader_parameter("intensity") != null else 0.22)
		shaft_material.set_shader_parameter("intensity", float(shaft_material.get_meta("_day_intensity")) * (1.0 - 0.9 * amount))
	for dust in get_tree().get_nodes_in_group("dust_motes"):
		dust.emitting = amount < 0.6
	if _stained_material:
		_stained_material.set_shader_parameter("glow", 0.95 * (1.0 + 0.6 * amount))
	for material in _frosted_materials:
		material.set_shader_parameter("glow", 0.75 * (1.0 + 0.8 * amount))


## The day's event colours the stained and conservatory glass.
var _event_tint := Color.WHITE


func set_event_tint(tint: Color) -> void:
	_event_tint = tint
	if _stained_material:
		_stained_material.set_shader_parameter("tint", tint)
	for material in _frosted_materials:
		material.set_shader_parameter("tint", tint)


## Lets other nodes (the weather's view behind a window) follow a wall's cutaway.
func follow_wall(node: Node3D, wall: int) -> void:
	_tag(node, [wall])
	node.visible = not bool(_cut[wall])


func _process(delta: float) -> void:
	_cut_timer -= delta
	if _cut_timer <= 0.0:
		_cut_timer = 0.12
		_update_cutaway()


## A wall is cut when the camera looks at its outer face.
func _update_cutaway(force := false) -> void:
	if _cut_parts.is_empty() or camera == null or not camera.is_inside_tree():
		return
	var to_camera := camera.global_basis.z
	to_camera.y = 0.0
	if to_camera.length() < 0.001:
		return
	to_camera = to_camera.normalized()
	var cut: Array = []
	for wall in 4:
		cut.append(CUTAWAY and to_camera.dot(WALL_NORMALS[wall]) > 0.2)
	if cut == _cut and not force:
		return
	_cut = cut
	# Seen from outside (a wall cut away), the ceiling beams are only a faint
	# outline, so they never draw lines across the room.
	if _ghost_beams:
		var outside := cut.has(true)
		_ghost_beams.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if outside else BaseMaterial3D.TRANSPARENCY_DISABLED
		_ghost_beams.albedo_color.a = 0.18 if outside else 1.0
	for part in _cut_parts:
		var node: Node3D = part[0]
		if not is_instance_valid(node):
			continue
		var any_cut := false
		for wall in part[1]:
			any_cut = any_cut or bool(cut[wall])
		node.visible = any_cut if part[2] else not any_cut


## Low walls with a wooden cap, shown in place of the walls cut away.
func _build_low_walls(cap: Material) -> void:
	var t := WALL_THICKNESS
	var specs := [
		[Vector3(width + t, LOW_WALL, t), Vector3(x_min + width * 0.5 - t * 0.5, LOW_WALL * 0.5, z_min - t * 0.5)],
		[Vector3(t, LOW_WALL, depth), Vector3(x_min - t * 0.5, LOW_WALL * 0.5, z_min + depth * 0.5)],
		[Vector3(width + t * 2.0, LOW_WALL, t), Vector3(x_min + width * 0.5, LOW_WALL * 0.5, z_max() + t * 0.5)],
		[Vector3(t, LOW_WALL, depth + t), Vector3(x_max() + t * 0.5, LOW_WALL * 0.5, z_min + depth * 0.5 - t * 0.5)],
	]
	for wall in 4:
		var size: Vector3 = specs[wall][0]
		var at: Vector3 = specs[wall][1]
		var low := _box("LowWall", size, at, wall_material)
		var top := _box("LowWallCap", Vector3(size.x + 0.06, 0.06, size.z + 0.06), Vector3(at.x, LOW_WALL + 0.03, at.z), cap)
		for node in [low, top]:
			node.visible = false
			_tag(node, [wall], true)


## The loft's ceiling: warm wooden planks with a crown moulding along the
## walls, solid from both sides.
func _build_ceiling() -> void:
	var planks := StandardMaterial3D.new()
	planks.albedo_color = Color(0.72, 0.55, 0.4)
	planks.roughness = 0.75
	planks.cull_mode = BaseMaterial3D.CULL_DISABLED
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.flip_faces = true
	plane.material = planks
	var ceiling := MeshInstance3D.new()
	ceiling.name = "Ceiling"
	ceiling.mesh = plane
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ceiling)
	ceiling.position = Vector3(x_min + width * 0.5, WALL_HEIGHT - 0.02, z_min + depth * 0.5)
	# Plank joints, one every 40 cm (thin dark strips, also one-way).
	var joint := StandardMaterial3D.new()
	joint.albedo_color = Color(0.45, 0.32, 0.22)
	joint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.02, depth)
	strip.flip_faces = true
	strip.material = joint
	var x := x_min + 0.4
	while x < x_max() - 0.1:
		var line := MeshInstance3D.new()
		line.name = "CeilingJoint"
		line.mesh = strip
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
		line.position = Vector3(x, WALL_HEIGHT - 0.03, z_min + depth * 0.5)
		x += 0.4
	# Crown moulding along each wall, cut away with its wall.
	var crowns := [
		[Vector3(width, 0.14, 0.08), Vector3(x_min + width * 0.5, WALL_HEIGHT - 0.09, z_min + 0.04)],
		[Vector3(0.08, 0.14, depth), Vector3(x_min + 0.04, WALL_HEIGHT - 0.09, z_min + depth * 0.5)],
		[Vector3(width, 0.14, 0.08), Vector3(x_min + width * 0.5, WALL_HEIGHT - 0.09, z_max() - 0.04)],
		[Vector3(0.08, 0.14, depth), Vector3(x_max() - 0.04, WALL_HEIGHT - 0.09, z_min + depth * 0.5)],
	]
	for wall in 4:
		_tag(_box("Crown", crowns[wall][0], crowns[wall][1], _baseboard_material), [wall])


func _compute_windows() -> void:
	# Left wall: a bay where the original window was, then every few metres.
	var z := 0.5
	while z + WINDOW_WIDTH * 0.5 + 0.3 <= z_max():
		# No window in the front door's bay (the door is a metre from the front).
		if absf(z - (z_max() - 1.0)) >= 1.9:
			_add_window(1, z)
		z += WINDOW_SPACING
	# Back wall: bays to the right of the original furniture area (further
	# right in a big loft, leaving brick for the living wall).
	var x := 4.0 if width < 10.0 else x_min + 8.6
	while x + WINDOW_WIDTH * 0.5 + 0.3 <= x_max():
		_add_window(0, x)
		x += WINDOW_SPACING
	# The front and right walls that close the room: two tall windows each.
	for t in [0.3, 0.7]:
		_add_window(2, x_min + width * t)
		_add_window(3, z_min + depth * t)


func _add_window(wall: int, along: float) -> void:
	var height := (WINDOW_BOTTOM + WINDOW_TOP) * 0.5
	# 0 back, 1 left, 2 front, 3 right; the frame always sits inside the wall.
	var center: Vector3 = [Vector3(along, height, z_min), Vector3(x_min, height, along),
		Vector3(along, height, z_max()), Vector3(x_max(), height, along)][wall]
	var basis: Basis = [Basis(), Basis(Vector3.UP, PI / 2.0), Basis(Vector3.UP, PI), Basis(Vector3.UP, -PI / 2.0)][wall]
	windows.append({"wall": wall, "along": along, "center": center, "basis": basis,
		"size": Vector2(WINDOW_WIDTH, WINDOW_TOP - WINDOW_BOTTOM)})


func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = 1
	body.collision_mask = 0
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.material = floor_material
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.1, depth)
	shape.shape = box
	shape.position.y = -0.05
	body.add_child(shape)
	add_child(body)
	body.position = Vector3(x_min + width * 0.5, 0, z_min + depth * 0.5)


func _build_walls() -> void:
	var back := _wall_box("WallBack", Vector3(width + WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS),
		Vector3(x_min + width * 0.5 - WALL_THICKNESS * 0.5, WALL_HEIGHT * 0.5, z_min - WALL_THICKNESS * 0.5))
	var left := _wall_box("WallLeft", Vector3(WALL_THICKNESS, WALL_HEIGHT, depth),
		Vector3(x_min - WALL_THICKNESS * 0.5, WALL_HEIGHT * 0.5, z_min + depth * 0.5))
	# The room is closed: front and right walls too.
	var front := _wall_box("WallFront", Vector3(width + WALL_THICKNESS * 2.0, WALL_HEIGHT, WALL_THICKNESS),
		Vector3(x_min + width * 0.5, WALL_HEIGHT * 0.5, z_max() + WALL_THICKNESS * 0.5))
	var right := _wall_box("WallRight", Vector3(WALL_THICKNESS, WALL_HEIGHT, depth + WALL_THICKNESS),
		Vector3(x_max() + WALL_THICKNESS * 0.5, WALL_HEIGHT * 0.5, z_min + depth * 0.5 - WALL_THICKNESS * 0.5))
	for pair in [[back, 0], [left, 1], [front, 2], [right, 3]]:
		_tag(pair[0], [pair[1]])
	_box("BaseboardFront", Vector3(width, 0.12, 0.03), Vector3(x_min + width * 0.5, 0.06, z_max() - 0.015), _baseboard_material)
	_box("BaseboardRight", Vector3(0.03, 0.12, depth), Vector3(x_max() - 0.015, 0.06, z_min + depth * 0.5), _baseboard_material)
	for window in windows:
		var wall: CSGBox3D = [back, left, front, right][window.wall]
		var hole := CSGBox3D.new()
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.size = Vector3(window.size.x, window.size.y, 0.6) if window.wall % 2 == 0 else Vector3(0.6, window.size.y, window.size.x)
		wall.add_child(hole)
		hole.global_position = window.center
	_box("BaseboardBack", Vector3(width, 0.12, 0.03), Vector3(x_min + width * 0.5, 0.06, z_min + 0.015), _baseboard_material)
	_box("BaseboardLeft", Vector3(0.03, 0.12, depth), Vector3(x_min + 0.015, 0.06, z_min + depth * 0.5), _baseboard_material)


func _wall_box(wall_name: String, size: Vector3, pos: Vector3) -> CSGBox3D:
	var wall := CSGBox3D.new()
	wall.name = wall_name
	wall.size = size
	wall.material = wall_material
	add_child(wall)
	wall.position = pos
	return wall


## Black steel window: outer frame, two mullions, two transoms, glass, and a
## sunbeam with floating dust for the windows the sun shines through.
func _build_window(window: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "Window"
	add_child(node)
	node.transform = Transform3D(window.basis, window.center)
	_tag(node, [window.wall])
	var w: float = window.size.x
	var h: float = window.size.y
	var t := 0.06
	for part in [
		[Vector3(w + t, t, 0.12), Vector3(0, h * 0.5, -0.08)],
		[Vector3(w + t, t, 0.12), Vector3(0, -h * 0.5, -0.08)],
		[Vector3(t, h, 0.12), Vector3(-w * 0.5, 0, -0.08)],
		[Vector3(t, h, 0.12), Vector3(w * 0.5, 0, -0.08)],
		[Vector3(0.035, h, 0.06), Vector3(-w / 6.0, 0, -0.1)],
		[Vector3(0.035, h, 0.06), Vector3(w / 6.0, 0, -0.1)],
		[Vector3(w, 0.035, 0.06), Vector3(0, h / 6.0, -0.1)],
		[Vector3(w, 0.035, 0.06), Vector3(0, -h / 6.0, -0.1)],
	]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = _frame_material
		mesh.mesh = box
		node.add_child(mesh)
		mesh.position = part[1]
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h)
	# The loft: warm stained glass, glowing with sunlight (no void outside).
	quad.material = _stained_material if zone_type == "loft" and _stained_material else glass_material
	glass.mesh = quad
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glass)
	glass.position = Vector3(0, 0, -0.1)

	if window.wall == 1:
		_build_sunbeam(window)


func _build_sunbeam(window: Dictionary) -> void:
	var c: Vector3 = window.center
	var length := c.y / 0.4432
	var beam := Node3D.new()
	beam.name = "SunBeam"
	add_child(beam)
	beam.transform = Transform3D(SUN_BASIS, c + SUN_BASIS.x * length * 0.5)
	_tag(beam, [window.wall])
	for i in 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(length + 0.2, 1.8)
		quad.material = shaft_material
		var shaft := MeshInstance3D.new()
		shaft.mesh = quad
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.add_child(shaft)
		if i == 1:
			shaft.rotation.x = PI / 2.0
	if dust_process and dust_mesh:
		var dust := GPUParticles3D.new()
		dust.add_to_group("dust_motes")
		dust.amount = 140
		dust.lifetime = 7.0
		dust.preprocess = 7.0
		dust.process_material = dust_process
		dust.draw_pass_1 = dust_mesh
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.visibility_aabb = AABB(Vector3(-2.4, -1.4, -1.4), Vector3(4.8, 2.8, 2.8))
		beam.add_child(dust)


func _build_beams(material: Material) -> void:
	var x := x_min + 1.0
	# The loft stays open (no ceiling): slender exposed wooden beams with
	# ivy trailing from them, thin enough to keep the 3/4 view clear.
	var open := zone_type == "loft"
	var size := Vector3(0.08, 0.1, depth + WALL_THICKNESS) if open else Vector3(0.16, 0.22, depth + WALL_THICKNESS)
	while x <= x_max() - 0.4:
		var beam := _box("Beam", size, Vector3(x, BEAM_BOTTOM + size.y * 0.5, z_min + depth * 0.5 - WALL_THICKNESS * 0.5), material)
		# No sun shadow: long beam shadows drew dark stripes across the floor.
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if open:
			_trail_ivy(beam, size)
		beam_xs.append(x)
		x += BEAM_SPACING


## Ivy strands hanging from a beam: every leaf of the beam in one MultiMesh
## (a single draw call), swaying with the shared foliage shader-free tween.
func _trail_ivy(beam: MeshInstance3D, size: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(beam.position.x * 100.0)
	var leaf := SphereMesh.new()
	leaf.radius = 0.035
	leaf.height = 0.07
	leaf.radial_segments = 6
	leaf.rings = 3
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.36, 0.55, 0.3)
	green.roughness = 0.5
	green.vertex_color_use_as_albedo = true
	leaf.material = green
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = leaf
	var transforms := []
	var strands := 7
	for s in strands:
		var z := -size.z * 0.42 + rng.randf() * size.z * 0.84
		var length := rng.randi_range(4, 11)
		for k in length:
			var t := Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(1.0, 0.35, 1.5)),
				Vector3(rng.randf_range(-0.04, 0.04) + sin(k * 0.7) * 0.03, -size.y * 0.5 - k * 0.06, z + rng.randf_range(-0.03, 0.03)))
			transforms.append(t)
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, Color(0.36, 0.55, 0.3).lerp(Color(0.5, 0.68, 0.36), rng.randf()))
	var ivy := MultiMeshInstance3D.new()
	ivy.name = "Ivy"
	ivy.multimesh = multimesh
	ivy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(ivy)


## A greenhouse glass roof over the loft: a gable along X, its ridge over
## the middle of the room, warm oak rafters and purlins, and faintly tinted
## panes. Nothing casts a shadow (the sun still pours in) and nothing
## collides (clicks go through to the room).
## In the usual bird's-eye view the roof is a faint ghost (so it never hides
## the room or draws lines across it); in the free view it is solid oak and
## clear glass.
var _roof_oak: StandardMaterial3D
var _roof_glass: StandardMaterial3D


func _set_roof_solid(solid: bool) -> void:
	if _roof_oak:
		_roof_oak.albedo_color.a = 1.0 if solid else 0.16
		_roof_oak.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if solid else BaseMaterial3D.TRANSPARENCY_ALPHA
	if _roof_glass:
		_roof_glass.albedo_color.a = 0.2 if solid else 0.035


func _build_glass_roof() -> void:
	var rise := 1.3
	var top := WALL_HEIGHT
	var ridge_z := z_min + depth * 0.5
	var half := depth * 0.5
	var slope := Vector2(half, rise).length()
	var angle := atan2(rise, half)
	var oak := StandardMaterial3D.new()
	oak.albedo_color = Color(0.537, 0.408, 0.376)
	oak.roughness = 0.55
	oak.metallic_specular = 0.5
	_roof_oak = oak
	var glass := StandardMaterial3D.new()
	_roof_glass = glass
	glass.albedo_color = Color(0.92, 0.97, 1.0, 0.07)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.25
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof := Node3D.new()
	roof.name = "GlassRoof"
	add_child(roof)
	for side in [-1, 1]:
		var mid_z: float = ridge_z + side * half * 0.5
		var tilt: float = -side * angle
		# The glass of this side.
		var pane := MeshInstance3D.new()
		var quad := BoxMesh.new()
		quad.size = Vector3(width + WALL_THICKNESS, 0.01, slope)
		pane.mesh = quad
		pane.material_override = glass
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.position = Vector3(x_min + width * 0.5, top + rise * 0.5, mid_z)
		pane.rotation.x = tilt
		roof.add_child(pane)
		# Rafters, one every two metres.
		var x := x_min
		while x <= x_max() + 0.01:
			var rafter := _roof_beam(roof, Vector3(0.07, 0.09, slope + 0.05), Vector3(x, top + rise * 0.5, mid_z), oak)
			rafter.rotation.x = tilt
			x += 3.0
		# One purlin halfway up the slope, and the eaves.
		for t in [0.0, 0.5]:
			var z: float = ridge_z + side * half * (1.0 - t)
			var y: float = top + rise * t
			_roof_beam(roof, Vector3(width + WALL_THICKNESS, 0.06, 0.07), Vector3(x_min + width * 0.5, y, z), oak)
	_roof_beam(roof, Vector3(width + WALL_THICKNESS, 0.1, 0.1), Vector3(x_min + width * 0.5, top + rise, ridge_z), oak)
	_set_roof_solid(true)


func _roof_beam(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


func _box(box_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = box_name
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	mesh.mesh = box
	add_child(mesh)
	mesh.position = pos
	return mesh


func _update_controller() -> void:
	if controller == null:
		return
	controller.room_min = Vector2(x_min, z_min)
	controller.room_max = Vector2(x_max(), z_max())
	controller.beam_xs = beam_xs.duplicate()
	controller.beam_bottom = BEAM_BOTTOM
	controller.wall_height = {"rooftop": 1.0, "patio": 2.4}.get(zone_type, WALL_HEIGHT)
	var blocked := []
	for window in windows:
		if window.get("panel", false):
			continue
		var size: Vector2 = window.size
		blocked.append([window.wall, Rect2(window.along - size.x * 0.5 - 0.1, WINDOW_BOTTOM - 0.1, size.x + 0.2, size.y + 0.2)])
	if not door.is_empty():
		blocked.append([1, Rect2(door.along - 0.7, 0.0, 1.4, 2.4)])
	controller.blocked_wall_areas = blocked


## Glass walls on a low brick base, a steel grid, black steel beams. Each
## glass wall is also a "window" for the weather (sky and rain behind it).
func _build_greenhouse() -> void:
	var knee := 0.4
	_wall_box("BaseBack", Vector3(width + WALL_THICKNESS, knee, WALL_THICKNESS),
		Vector3(x_min + width * 0.5 - WALL_THICKNESS * 0.5, knee * 0.5, z_min - WALL_THICKNESS * 0.5))
	_wall_box("BaseLeft", Vector3(WALL_THICKNESS, knee, depth),
		Vector3(x_min - WALL_THICKNESS * 0.5, knee * 0.5, z_min + depth * 0.5))
	# Four walls: the front and right ones too (cut away to their brick
	# base when the camera looks through them).
	_wall_box("BaseFront", Vector3(width + WALL_THICKNESS * 2.0, knee, WALL_THICKNESS),
		Vector3(x_min + width * 0.5, knee * 0.5, z_max() + WALL_THICKNESS * 0.5))
	_wall_box("BaseRight", Vector3(WALL_THICKNESS, knee, depth + WALL_THICKNESS),
		Vector3(x_max() + WALL_THICKNESS * 0.5, knee * 0.5, z_min + depth * 0.5 - WALL_THICKNESS * 0.5))
	var glass_height := WALL_HEIGHT - knee
	for wall in 4:
		var length := width if wall % 2 == 0 else depth
		var along := (x_min if wall % 2 == 0 else z_min) + length * 0.5
		var line: float = [z_min, x_min, z_max(), x_max()][wall]
		var center := Vector3(along, knee + glass_height * 0.5, line) if wall % 2 == 0 else Vector3(line, knee + glass_height * 0.5, along)
		var basis: Basis = [Basis(), Basis(Vector3.UP, PI / 2.0), Basis(Vector3.UP, PI), Basis(Vector3.UP, -PI / 2.0)][wall]
		windows.append({"wall": wall, "along": along, "center": center, "basis": basis,
			"size": Vector2(length, glass_height), "panel": true})
		var node := Node3D.new()
		node.name = "GlassWall"
		add_child(node)
		node.transform = Transform3D(basis, center)
		_tag(node, [wall])
		var quad := QuadMesh.new()
		quad.size = Vector2(length, glass_height)
		# Frosted conservatory glass, warm with sunlight: no view of the
		# void outside, panes about 80 cm wide.
		var frosted := ShaderMaterial.new()
		frosted.shader = STAINED_GLASS
		frosted.set_shader_parameter("gold", Color(1.0, 0.95, 0.8))
		frosted.set_shader_parameter("amber", Color(0.96, 0.9, 0.72))
		frosted.set_shader_parameter("rose", Color(0.92, 0.96, 0.86))
		frosted.set_shader_parameter("leaf", Color(0.72, 0.86, 0.62))
		frosted.set_shader_parameter("panes", Vector2(length / 1.6, glass_height / 1.6))
		frosted.set_shader_parameter("glow", 0.75)
		quad.material = frosted
		frosted.set_shader_parameter("tint", _event_tint)
		_frosted_materials.append(frosted)
		var glass := MeshInstance3D.new()
		glass.mesh = quad
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(glass)
		glass.position.z = -0.05
		# Steel grid: posts every metre, two transoms, top and bottom rails.
		var u := -length * 0.5
		while u <= length * 0.5 + 0.01:
			_grid_bar(node, Vector3(0.05, glass_height, 0.08), Vector3(u, 0, -0.05))
			u += 1.0
		for v in [-glass_height * 0.5, -glass_height * 0.5 + 1.0, -glass_height * 0.5 + 1.8, glass_height * 0.5]:
			_grid_bar(node, Vector3(length, 0.05, 0.08), Vector3(0, v, -0.05))
	# Like the loft's: the steel beams fade to an outline seen from outside.
	_ghost_beams = _frame_material.duplicate()
	_build_beams(_ghost_beams)
	# A frosted glass roof over the conservatory (solid, glowing softly).
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.96, 0.95, 0.85)
	roof.emission_enabled = true
	roof.emission = Color(1.0, 0.92, 0.7)
	roof.emission_energy_multiplier = 0.35
	roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.flip_faces = true
	plane.material = roof
	var glass_roof := MeshInstance3D.new()
	glass_roof.name = "GlassCeiling"
	glass_roof.mesh = plane
	glass_roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass_roof)
	glass_roof.position = Vector3(x_min + width * 0.5, WALL_HEIGHT, z_min + depth * 0.5)


## Open-air deck: low parapet with a steel railing, a wooden pergola
## (posts and beams to hang plants from) and the city skyline far behind.
func _build_rooftop() -> void:
	var parapet := 0.9
	_wall_box("ParapetBack", Vector3(width + WALL_THICKNESS, parapet, WALL_THICKNESS),
		Vector3(x_min + width * 0.5 - WALL_THICKNESS * 0.5, parapet * 0.5, z_min - WALL_THICKNESS * 0.5))
	_wall_box("ParapetLeft", Vector3(WALL_THICKNESS, parapet, depth),
		Vector3(x_min - WALL_THICKNESS * 0.5, parapet * 0.5, z_min + depth * 0.5))
	_box("RailBack", Vector3(width + WALL_THICKNESS, 0.04, 0.06), Vector3(x_min + width * 0.5 - 0.1, 1.15, z_min - 0.1), _frame_material)
	_box("RailLeft", Vector3(0.06, 0.04, depth), Vector3(x_min - 0.1, 1.15, z_min + depth * 0.5), _frame_material)
	var u := x_min
	while u <= x_max():
		_box("RailPost", Vector3(0.03, 0.27, 0.03), Vector3(u, 1.03, z_min - 0.1), _frame_material)
		u += 0.5
	u = z_min
	while u <= z_max():
		_box("RailPost", Vector3(0.03, 0.27, 0.03), Vector3(x_min - 0.1, 1.03, u), _frame_material)
		u += 0.5
	_build_beams(_beam_material)
	for x in beam_xs:
		for z in [z_min - 0.06, z_max() + 0.06]:
			_box("PergolaPost", Vector3(0.14, BEAM_BOTTOM + 0.22, 0.14), Vector3(x, (BEAM_BOTTOM + 0.22) * 0.5, z), _beam_material)
	_box("PergolaBack", Vector3(width, 0.18, 0.14), Vector3(x_min + width * 0.5, BEAM_BOTTOM + 0.11, z_min - 0.06), _beam_material)
	# Side beam on its own posts, so the string lights have something to hang from.
	_box("PergolaLeft", Vector3(0.14, 0.18, depth), Vector3(x_min - 0.06, BEAM_BOTTOM + 0.11, z_min + depth * 0.5), _beam_material)
	for z in [z_min - 0.06, z_max() + 0.06]:
		_box("PergolaPost", Vector3(0.14, BEAM_BOTTOM + 0.22, 0.14), Vector3(x_min - 0.06, (BEAM_BOTTOM + 0.22) * 0.5, z), _beam_material)
	_build_skyline()


func _build_skyline() -> void:
	for wall in 2:
		var length := (width if wall == 0 else depth) + 50.0
		var quad := QuadMesh.new()
		quad.size = Vector2(length, 16)
		var mesh := MeshInstance3D.new()
		mesh.name = "Skyline"
		mesh.mesh = quad
		mesh.material_override = skyline_material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		if wall == 0:
			mesh.transform = Transform3D(Basis(), Vector3(x_min + width * 0.5, 2.0, z_min - 12.0))
		else:
			mesh.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x_min - 12.0, 2.0, z_min + depth * 0.5))


func _grid_bar(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _frame_material
	mesh.mesh = box
	parent.add_child(mesh)
	mesh.position = pos


## Japanese courtyard: shoji screens (paper panels in a dark wooden lattice)
## along both walls, a deep eave on top, and dark beams to hang plants from.
func _build_patio() -> void:
	var height := 2.4
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.14)
	wood.roughness = 0.8
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.97, 0.94, 0.86)
	paper.roughness = 1.0
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.95, 0.85)
	paper.emission_energy_multiplier = 0.12
	for wall in 2:
		var length := width if wall == 0 else depth
		var along := (x_min if wall == 0 else z_min) + length * 0.5
		var center := Vector3(along, height * 0.5, z_min - 0.05) if wall == 0 else Vector3(x_min - 0.05, height * 0.5, along)
		var node := Node3D.new()
		node.name = "Shoji"
		add_child(node)
		node.transform = Transform3D(Basis() if wall == 0 else Basis(Vector3.UP, PI / 2.0), center)
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(length, height - 0.2)
		quad.material = paper
		panel.mesh = quad
		node.add_child(panel)
		panel.position = Vector3(0, 0.1, 0)
		_grid_bar_material(node, Vector3(length, 0.2, 0.08), Vector3(0, -height * 0.5 + 0.1, 0.02), wood)
		_grid_bar_material(node, Vector3(length, 0.08, 0.1), Vector3(0, height * 0.5, 0.02), wood)
		var bars := int(length / 0.3)
		for i in bars + 1:
			# Heavy post every 1.8 m, thin lattice bars in between.
			var heavy := i % 6 == 0
			var u := -length * 0.5 + i * 0.3
			_grid_bar_material(node, Vector3(0.08 if heavy else 0.025, height, 0.06 if heavy else 0.03), Vector3(u, 0, 0.03), wood)
		var v := -height * 0.5 + 0.5
		while v < height * 0.5:
			_grid_bar_material(node, Vector3(length, 0.025, 0.03), Vector3(0, v, 0.03), wood)
			v += 0.4
	# Deep eave above the screens, then the beams.
	_box("Eave", Vector3(width + 0.6, 0.08, 0.7), Vector3(x_min + width * 0.5, height + 0.1, z_min + 0.2), _beam_material)
	_box("EaveLeft", Vector3(0.7, 0.08, depth), Vector3(x_min + 0.2, height + 0.1, z_min + depth * 0.5), _beam_material)
	_build_beams(wood)


func _grid_bar_material(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	mesh.mesh = box
	parent.add_child(mesh)
	mesh.position = pos


## Glazed front door in the left wall, near the open side. Visitors come in
## through it; it swings open and closes behind them.
func _build_door() -> void:
	var along := z_max() - 1.0
	var left := get_node_or_null("WallLeft") as CSGBox3D
	if left == null:
		return
	var hole := CSGBox3D.new()
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	hole.size = Vector3(0.6, 2.2, 1.1)
	left.add_child(hole)
	hole.global_position = Vector3(x_min - 0.1, 1.1, along)
	_tag(_box("DoorFrameTop", Vector3(0.24, 0.08, 1.2), Vector3(x_min - 0.1, 2.24, along), _frame_material), [1])
	_tag(_box("DoorFrameA", Vector3(0.24, 2.24, 0.06), Vector3(x_min - 0.1, 1.12, along - 0.58), _frame_material), [1])
	_tag(_box("DoorFrameB", Vector3(0.24, 2.24, 0.06), Vector3(x_min - 0.1, 1.12, along + 0.58), _frame_material), [1])
	_door_pivot = Node3D.new()
	_door_pivot.name = "Door"
	add_child(_door_pivot)
	_tag(_door_pivot, [1])
	_door_pivot.position = Vector3(x_min - 0.1, 0, along - 0.55)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.3, 0.2)
	wood.roughness = 0.8
	var leaf := Node3D.new()
	_door_pivot.add_child(leaf)
	for part in [[Vector3(0.05, 2.15, 0.1), Vector3(0, 1.075, 0.05)], [Vector3(0.05, 2.15, 0.1), Vector3(0, 1.075, 1.05)],
			[Vector3(0.05, 0.12, 1.1), Vector3(0, 2.1, 0.55)], [Vector3(0.05, 0.9, 1.1), Vector3(0, 0.45, 0.55)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = wood
		mesh.mesh = box
		leaf.add_child(mesh)
		mesh.position = part[1]
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.92, 1.1)
	quad.material = _stained_material if _stained_material else glass_material
	glass.mesh = quad
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(glass)
	glass.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 1.48, 0.55))
	var handle := MeshInstance3D.new()
	var knob := SphereMesh.new()
	knob.radius = 0.035
	knob.height = 0.07
	knob.material = _frame_material
	handle.mesh = knob
	leaf.add_child(handle)
	handle.position = Vector3(0.05, 1.0, 0.95)
	door = {"along": along, "inside": Vector3(x_min + 0.9, 0, along), "outside": Vector3(x_min - 1.6, 0, along)}


func open_door() -> void:
	if _door_pivot == null:
		return
	var tween := _door_pivot.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_door_pivot, "rotation:y", 1.45, 0.6)
	tween.tween_interval(3.0)
	tween.tween_property(_door_pivot, "rotation:y", 0.0, 0.8)


## Modern black steel trim along the top of the walls and in the corner,
## framing the loft like one big glass-and-steel bay.
func _build_trim() -> void:
	_tag(_box("TrimBack", Vector3(width + 0.3, 0.1, 0.3), Vector3(x_min + width * 0.5 - 0.15, WALL_HEIGHT + 0.05, z_min - 0.1), _frame_material), [0])
	_tag(_box("TrimLeft", Vector3(0.3, 0.1, depth), Vector3(x_min - 0.1, WALL_HEIGHT + 0.05, z_min + depth * 0.5), _frame_material), [1])
	_tag(_box("CornerPost", Vector3(0.14, WALL_HEIGHT, 0.14), Vector3(x_min + 0.03, WALL_HEIGHT * 0.5, z_min + 0.03), _frame_material), [0, 1])
	_tag(_box("EndPostBack", Vector3(0.12, WALL_HEIGHT + 0.1, 0.3), Vector3(x_max() - 0.06, WALL_HEIGHT * 0.5, z_min - 0.1), _frame_material), [0, 3])
	_tag(_box("EndPostLeft", Vector3(0.3, WALL_HEIGHT + 0.1, 0.12), Vector3(x_min - 0.1, WALL_HEIGHT * 0.5, z_max() - 0.06), _frame_material), [1, 2])
	if zone_type == "loft":
		_tag(_box("TrimFront", Vector3(width + 0.4, 0.1, 0.3), Vector3(x_min + width * 0.5, WALL_HEIGHT + 0.05, z_max() + 0.1), _frame_material), [2])
		_tag(_box("TrimRight", Vector3(0.3, 0.1, depth + 0.4), Vector3(x_max() + 0.1, WALL_HEIGHT + 0.05, z_min + depth * 0.5), _frame_material), [3])
		_tag(_box("CornerPostFront", Vector3(0.14, WALL_HEIGHT, 0.14), Vector3(x_max() - 0.03, WALL_HEIGHT * 0.5, z_max() - 0.03), _frame_material), [2, 3])

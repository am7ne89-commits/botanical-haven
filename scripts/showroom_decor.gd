extends Node3D
## The front office as a high-end showroom: a backlit "Botanical Haven"
## sign on the wall above the counter, modern pendant lamps, golden spots
## aimed at the two biggest plants, and pothos trailing from the ceiling.
## The first time, the room also gets a dark varnished parquet and white
## brick walls (the player can still restyle it with ⚙). Built once per
## visit, re-aimed when furniture moves; nothing runs every frame.

const WALL_TOP := 3.0
const GOLD := Color(1.0, 0.8, 0.45)

@export var room_save: Node
@export var room_builder: Node3D
@export var style: Node

var _spots: Array[SpotLight3D] = []


func _ready() -> void:
	if room_save:
		room_save.zone_changed.connect(func(_z): rebuild.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): rebuild.call_deferred())
	EventBus.object_placed.connect(func(_o): _aim_spots.call_deferred())
	EventBus.object_removed.connect(func(_o): _aim_spots.call_deferred())
	rebuild.call_deferred()


func _in_office() -> bool:
	return room_save != null and str(room_save.zone_info(room_save.current_zone).get("role", "")) == "office"


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_spots.clear()
	if not _in_office() or room_builder == null:
		return
	_restyle_once()
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	var width: float = room_builder.width
	var depth: float = room_builder.depth
	# The big glowing wall sign is gone: the room stays uncluttered.
	for i in 3:
		_pendant(Vector3(x0 + width * (0.3 + i * 0.2), 0, z0 + depth * 0.45))
	for i in 4:
		_hanging_pothos(Vector3(x0 + width * (0.18 + i * 0.22), WALL_TOP, z0 + 0.35 + (i % 2) * 0.3))
	for i in 2:
		var spot := SpotLight3D.new()
		spot.light_color = GOLD
		spot.light_energy = 2.4
		spot.spot_range = 4.0
		spot.spot_angle = 22.0
		spot.spot_attenuation = 0.6
		spot.shadow_enabled = false
		add_child(spot)
		_spots.append(spot)
		# A small brass can on the ceiling for each spot.
		_add(_cylinder(0.06, 0.09, 0.14), _metal(GOLD.darkened(0.2)), Vector3.ZERO, spot)
	_aim_spots()
	JungleDecor.fade_near_camera(self)


## Dark varnished parquet and white bricks, applied once (then the player's).
func _restyle_once() -> void:
	if style == null or bool(GameSettings.get_value("showroom_styled", false)):
		return
	GameSettings.set_value("showroom_styled", true)
	style.set_floor(3)
	style.set_wallpaper(3)
	style.set_walls(0)


## The two biggest plants in the room each get a golden spot from above.
func _aim_spots() -> void:
	if _spots.is_empty():
		return
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			plants.append(node)
	plants.sort_custom(func(a, b): return Catalog.by_scene(a.scene_file_path).get("price", 0) > Catalog.by_scene(b.scene_file_path).get("price", 0))
	for i in _spots.size():
		var spot := _spots[i]
		if i >= plants.size():
			spot.visible = false
			continue
		var target: Vector3 = plants[i].global_position + Vector3(0, 0.6, 0)
		spot.visible = true
		spot.global_position = Vector3(target.x + 0.4, WALL_TOP - 0.05, target.z + 0.4)
		spot.look_at(target, Vector3.UP)


## A dark wood board with "Botanical Haven" in glowing letters, lit from
## behind, on the back wall above the counter.
func _build_sign(x0: float, z0: float, width: float) -> void:
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	var x := desk.global_position.x if desk else x0 + width * 0.5
	var at := Vector3(clampf(x, x0 + 1.4, x0 + width - 1.4), 2.45, z0 + 0.06)
	var board := _add(_box(Vector3(2.3, 0.62, 0.05)), _matte(Color(0.2, 0.14, 0.1)), at)
	board.name = "SignBoard"
	# The halo on the wall behind the board.
	var halo_material := StandardMaterial3D.new()
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.albedo_color = Color(1.0, 0.82, 0.5, 0.35)
	var halo := QuadMesh.new()
	halo.size = Vector2(2.7, 0.95)
	_add(halo, halo_material, at + Vector3(0, 0, -0.03))
	var title := Label3D.new()
	title.text = "Botanical Haven"
	title.font_size = 96
	title.pixel_size = 0.004
	title.modulate = Color(1.6, 1.3, 0.85)
	title.outline_size = 0
	title.position = at + Vector3(0, 0.04, 0.03)
	add_child(title)
	var tagline := Label3D.new()
	tagline.text = "· urban jungle ·"
	tagline.font_size = 36
	tagline.pixel_size = 0.004
	tagline.modulate = Color(0.95, 0.85, 0.6)
	tagline.position = at + Vector3(0, -0.2, 0.03)
	add_child(tagline)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.78, 0.45)
	glow.light_energy = 1.2
	glow.omni_range = 2.4
	glow.position = at + Vector3(0, 0, 0.35)
	add_child(glow)


## A modern pendant: a thin cord, a black-and-brass cone shade and a warm bulb.
func _pendant(floor_spot: Vector3) -> void:
	var drop := 0.75
	var top := Vector3(floor_spot.x, WALL_TOP, floor_spot.z)
	var cord := _cylinder(0.006, 0.006, drop)
	_add(cord, _matte(Color(0.1, 0.1, 0.1)), top - Vector3(0, drop * 0.5, 0))
	var shade := _cylinder(0.05, 0.18, 0.2)
	_add(shade, _metal(Color(0.12, 0.12, 0.13)), top - Vector3(0, drop + 0.08, 0))
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color(1, 0.92, 0.75)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1, 0.8, 0.5)
	bulb_material.emission_energy_multiplier = 3.0
	var bulb := SphereMesh.new()
	bulb.radius = 0.06
	bulb.height = 0.12
	_add(bulb, bulb_material, top - Vector3(0, drop + 0.2, 0))
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.82, 0.55)
	light.light_energy = 0.7
	light.omni_range = 2.6
	light.position = top - Vector3(0, drop + 0.3, 0)
	add_child(light)


## A pothos strand trailing from the ceiling: leaf clusters along a vine.
func _hanging_pothos(anchor: Vector3) -> void:
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.3, 0.55, 0.28)
	leaf.roughness = 0.45
	leaf.backlight_enabled = true
	leaf.backlight = Color(0.25, 0.4, 0.15)
	var length := randi_range(5, 8)
	for i in length:
		var at := anchor - Vector3(sin(i * 0.9) * 0.05, 0.12 + i * 0.13, cos(i * 0.7) * 0.04)
		var clump := SphereMesh.new()
		clump.radius = 0.075 - i * 0.004
		clump.height = clump.radius * 1.6
		clump.radial_segments = 8
		clump.rings = 4
		var mesh := _add(clump, leaf, at)
		mesh.scale = Vector3(1.3, 0.8, 0.7)


func _add(mesh: Mesh, material: Material, at: Vector3, parent: Node = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(instance)
	instance.position = at
	return instance


func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 12
	return cylinder


func _matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material


func _metal(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.8
	material.roughness = 0.3
	return material

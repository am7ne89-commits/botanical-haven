extends Node3D
## The world around the room, so it never floats in an empty void: a
## ground that runs to the horizon (where it melts into the fog), a stone
## base under the room, and a backdrop that suits the zone:
##   loft / office / living room   a city courtyard: paving, trees in
##                                 planters, hedges, street lamps, buildings
##   greenhouse                    a garden: lawn, trees, flower bushes
##   rooftop                       a roof terrace: gravel, vents, a water
##                                 tank, and the city's rooftops around
##   patio                         a Japanese garden: raked gravel, bamboo,
##                                 maples, a stone wall
## Backdrop pieces stay behind and beside the room so they never hide it
## from the camera. At night the windows and street lamps light up and
## fireflies drift over the gardens; by day golden pollen floats in the sun;
## in the rain the ground gets wet (see set_night / set_rain, called by
## Weather). Foliage uses foliage.gdshader (wind, translucency, colour
## variation) and grass is thousands of blades in MultiMeshes. Loft-type
## rooms get ivy trailing along the tops of their walls.

const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const BUILDING_SHADER := preload("res://shaders/building.gdshader")
const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
## Height of the room's walls (RoomBuilder.WALL_HEIGHT).
const WALL_TOP := 3.6
## The camera looks at the room from this side (+X, +Z).
const CAMERA_SIDE := Vector2(0.7071, 0.7071)

@export var room_builder: Node3D
## How far the ground reaches; the fog hides its edge.
@export var ground_size := 160.0

var _ground_material: ShaderMaterial
var _building_materials: Array[ShaderMaterial] = []
var _lamp_materials: Array[StandardMaterial3D] = []
var _night := 0.0
var _rng := RandomNumberGenerator.new()
var _materials := {}
var _foliage := {}
## 0 spring, 1 summer, 2 autumn, 3 winter.
var _season := 1
var _weather_snow := 0.0
var _pollen: GPUParticles3D
var _fireflies: GPUParticles3D
## Where trees stand, so grass can gather around their feet.
var _tree_spots: Array[Vector3] = []


func _ready() -> void:
	add_to_group("surroundings")
	EventBus.season_changed.connect(set_season)
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = GROUND_SHADER
	if room_builder:
		room_builder.room_changed.connect(rebuild)
	rebuild.call_deferred()


func set_night(amount: float) -> void:
	_night = amount
	for material in _building_materials:
		material.set_shader_parameter("night", amount)
	for material in _lamp_materials:
		material.emission_energy_multiplier = 0.2 + amount * 4.0
	if _pollen:
		_pollen.amount_ratio = clampf(1.0 - amount * 1.5, 0.0, 1.0)
	if _fireflies:
		_fireflies.amount_ratio = clampf(amount * 1.2 - 0.2, 0.0, 1.0)
		_fireflies.visible = amount > 0.2


## Snow settles on the ground around the room (always a little in winter).
func set_snow(amount: float) -> void:
	_weather_snow = amount
	_ground_material.set_shader_parameter("snow", maxf(amount, 0.55 if _season == 3 else 0.0))


## Spring blossoms, deep summer green, autumn reds and golds, pale winter.
func set_season(season: int) -> void:
	_season = season
	for material in _foliage.values():
		_tint_for_season(material)
	set_snow(_weather_snow)


func _tint_for_season(material: ShaderMaterial) -> void:
	if not material.has_meta("_base"):
		material.set_meta("_base", material.get_shader_parameter("base_color"))
		material.set_meta("_tip", material.get_shader_parameter("tip_color"))
	var base: Color = material.get_meta("_base")
	var tip: Color = material.get_meta("_tip")
	match _season:
		0:
			base = base.lightened(0.12)
			tip = tip.lerp(Color(0.98, 0.72, 0.82), 0.45)
		2:
			base = base.lerp(Color(0.72, 0.36, 0.16), 0.65)
			tip = tip.lerp(Color(0.95, 0.7, 0.25), 0.7)
		3:
			base = base.lerp(Color(0.55, 0.58, 0.55), 0.55)
			tip = tip.lerp(Color(0.92, 0.94, 0.96), 0.6)
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("tip_color", tip)


func set_rain(amount: float) -> void:
	_ground_material.set_shader_parameter("wet", amount)
	# Overcast: no drifting cloud shadows, no pollen.
	_ground_material.set_shader_parameter("clouds", 0.7 * (1.0 - amount))
	if _pollen and amount > 0.5:
		_pollen.amount_ratio = 0.0


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_building_materials.clear()
	_lamp_materials.clear()
	_tree_spots.clear()
	_pollen = null
	_fireflies = null
	if room_builder == null:
		return
	var type: String = room_builder.zone_type
	var center := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	var half := Vector2(room_builder.width, room_builder.depth) * 0.5
	# The same zone always gets the same backdrop.
	_rng.seed = hash(type)
	_build_ground(type, center)
	_build_base(type, center, half)
	match type:
		"greenhouse":
			_build_garden(center, half)
		"rooftop":
			_build_roof(center, half)
		"patio":
			_build_japanese_garden(center, half)
		_:
			_build_courtyard(center, half)
	if not type in ["greenhouse", "rooftop", "patio"]:
		_build_ivy()
	_build_ambient_life(center, half)
	set_night(_night)


# ---------------------------------------------------------------- ground ----

func _build_ground(type: String, center: Vector3) -> void:
	var settings := {
		"loft": [0, Color(0.66, 0.6, 0.55), Color(0.46, 0.42, 0.39), Color(0.42, 0.58, 0.33), 0.45, 0.75],
		"greenhouse": [2, Color(0.6, 0.56, 0.48), Color(0.5, 0.46, 0.4), Color(0.42, 0.6, 0.32), 0.0, 1.0],
		"rooftop": [1, Color(0.58, 0.57, 0.56), Color(0.44, 0.43, 0.42), Color(0.46, 0.56, 0.36), 0.15, 1.0],
		"patio": [1, Color(0.84, 0.82, 0.76), Color(0.7, 0.68, 0.62), Color(0.36, 0.52, 0.3), 0.3, 1.0],
	}
	var s: Array = settings.get(type, settings.loft)
	_ground_material.set_shader_parameter("pattern", s[0])
	_ground_material.set_shader_parameter("paving_color", s[1])
	_ground_material.set_shader_parameter("joint_color", s[2])
	_ground_material.set_shader_parameter("grass_color", s[3])
	_ground_material.set_shader_parameter("grass_amount", s[4])
	_ground_material.set_shader_parameter("slab_size", s[5])
	_ground_material.set_shader_parameter("room_center", center)
	if room_builder:
		_ground_material.set_shader_parameter("room_half", Vector2(room_builder.width, room_builder.depth) * 0.5)
	var plane := PlaneMesh.new()
	plane.size = Vector2(ground_size, ground_size)
	plane.material = _ground_material
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.position = Vector3(center.x, -0.16, center.z)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


## A stone plinth under the room, a little wider than it.
func _build_base(type: String, center: Vector3, half: Vector2) -> void:
	var color := Color(0.62, 0.58, 0.54) if type != "greenhouse" else Color(0.55, 0.42, 0.34)
	# Its top sits 2 cm under the floor: level with it, the stone and the
	# parquet fought for the same depth and the plinth showed through.
	_box(Vector3(half.x * 2.0 + 0.5, 0.16, half.y * 2.0 + 0.5), Vector3(center.x, -0.1, center.z), color, 0.9)


# ------------------------------------------------------------- backdrops ----

func _build_courtyard(center: Vector3, half: Vector2) -> void:
	# Hedges along the back and left, past the walls.
	_hedge(Vector3(center.x, 0, center.z - half.y - 2.2), Vector3(half.x * 2.0 + 5.0, 0.9, 0.7))
	_hedge(Vector3(center.x - half.x - 2.2, 0, center.z), Vector3(0.7, 0.9, half.y * 2.0 + 5.0))
	for i in 12:
		var spot := _ring_spot(center, half, 3.0, 8.0, 0.2)
		_tree(spot, _rng.randf_range(0.8, 1.3), Color(0.38, 0.55, 0.32).lerp(Color(0.55, 0.62, 0.3), _rng.randf()), true)
	for i in 4:
		_street_lamp(_ring_spot(center, half, 2.6, 6.0, 0.6))
	_front_garden(center, half, [Color(0.95, 0.62, 0.55), Color(0.98, 0.86, 0.5), Color(1, 0.97, 0.94)])
	_build_city(center, half, 5.5, 14.0, Vector2(6.0, 16.0), 16)
	_build_city(center, half, 16.0, 30.0, Vector2(10.0, 24.0), 10)
	_grass_around_trees(1.4, 220)
	_grass_ring(center, half, 0.35, 1.6, 1600, Color(0.22, 0.34, 0.17), Color(0.58, 0.72, 0.34), 0.22)
	_flowers(center, half, 0.4, 6.0, 160, [Color(0.98, 0.95, 0.9), Color(0.98, 0.85, 0.4), Color(0.95, 0.55, 0.6)])


func _build_garden(center: Vector3, half: Vector2) -> void:
	for i in 18:
		_tree(_ring_spot(center, half, 2.5, 10.0, 0.35), _rng.randf_range(0.9, 1.6), Color(0.34, 0.52, 0.3).lerp(Color(0.5, 0.62, 0.32), _rng.randf()), false)
	var flowers := [Color(0.95, 0.6, 0.7), Color(0.98, 0.85, 0.45), Color(0.75, 0.6, 0.9), Color(1, 0.98, 0.95)]
	_front_garden(center, half, [Color(0.95, 0.6, 0.7), Color(0.75, 0.6, 0.9)])
	for i in 22:
		var spot := _ring_spot(center, half, 1.6, 9.0, 0.8)
		_bush(spot, _rng.randf_range(0.35, 0.6), flowers[_rng.randi() % flowers.size()])
	_build_city(center, half, 12.0, 26.0, Vector2(5.0, 12.0), 10)
	_grass_ring(center, half, 0.35, 12.0, 7000, Color(0.2, 0.34, 0.15), Color(0.56, 0.74, 0.32), 0.28)
	_flowers(center, half, 0.6, 10.0, 420, [Color(0.95, 0.6, 0.7), Color(0.98, 0.85, 0.45), Color(0.75, 0.6, 0.9), Color(1, 0.98, 0.95)])


func _build_roof(center: Vector3, half: Vector2) -> void:
	# Low parapet around the roof, at a distance.
	var reach := Vector2(half.x + 4.0, half.y + 4.0)
	var parapet := Color(0.7, 0.66, 0.62)
	_box(Vector3(reach.x * 2.0, 0.8, 0.3), Vector3(center.x, 0.4, center.z - reach.y), parapet, 0.9)
	_box(Vector3(0.3, 0.8, reach.y * 2.0), Vector3(center.x - reach.x, 0.4, center.z), parapet, 0.9)
	# Vents, a skylight and a water tank on the roof.
	for i in 5:
		var spot := _ring_spot(center, half, 1.6, 3.5, 0.0)
		_box(Vector3(0.6, _rng.randf_range(0.5, 1.1), 0.6), spot + Vector3(0, 0.4, 0), Color(0.75, 0.75, 0.74), 0.5)
	var tank := _back_spot(center, half, 2.8)
	_cylinder(0.9, 2.0, tank + Vector3(0, 2.2, 0), Color(0.52, 0.38, 0.3))
	for leg in [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, 0.6)]:
		_box(Vector3(0.12, 1.2, 0.12), tank + leg + Vector3(0, 0.6, 0), Color(0.3, 0.28, 0.27), 0.7)
	for i in 6:
		_bush(_ring_spot(center, half, 1.4, 3.2, 0.5), _rng.randf_range(0.35, 0.55), Color(0.42, 0.58, 0.36))
	_front_garden(center, half, [Color(0.98, 0.86, 0.5)])
	# Other rooftops all around: the terrace is high up in the city.
	_build_city(center, half, 5.0, 12.0, Vector2(3.0, 12.0), 14)
	_build_city(center, half, 12.0, 30.0, Vector2(8.0, 22.0), 14)
	# Weeds poking out between the roof's gravel.
	_grass_ring(center, half, 0.3, 4.0, 420, Color(0.28, 0.34, 0.2), Color(0.6, 0.66, 0.36), 0.16)


func _build_japanese_garden(center: Vector3, half: Vector2) -> void:
	var wall := Color(0.86, 0.83, 0.76)
	var roof := Color(0.3, 0.3, 0.32)
	var reach := Vector2(half.x + 4.5, half.y + 4.5)
	_box(Vector3(reach.x * 2.0, 1.6, 0.35), Vector3(center.x, 0.8, center.z - reach.y), wall, 0.95)
	_box(Vector3(reach.x * 2.0 + 0.4, 0.15, 0.7), Vector3(center.x, 1.65, center.z - reach.y), roof, 0.6)
	_box(Vector3(0.35, 1.6, reach.y * 2.0), Vector3(center.x - reach.x, 0.8, center.z), wall, 0.95)
	_box(Vector3(0.7, 0.15, reach.y * 2.0 + 0.4), Vector3(center.x - reach.x, 1.65, center.z), roof, 0.6)
	for i in 6:
		var spot := _ring_spot(center, half, 1.8, 4.0, 0.3)
		for j in _rng.randi_range(5, 9):
			var offset := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
			var height := _rng.randf_range(2.2, 4.2)
			_cylinder(0.05, height, spot + offset + Vector3(0, height * 0.5, 0), Color(0.45, 0.62, 0.32))
			_leafy(_rng.randf_range(0.22, 0.34), spot + offset + Vector3(0, height, 0), Color(0.42, 0.62, 0.3), Vector3(1.2, 0.7, 1.2))
	for i in 5:
		var red := Color(0.82, 0.32, 0.22).lerp(Color(0.92, 0.55, 0.25), _rng.randf())
		_tree(_ring_spot(center, half, 5.0, 10.0, 0.0), _rng.randf_range(0.8, 1.1), red, false)
	for i in 8:
		var spot := _ring_spot(center, half, 1.2, 4.0, 0.7)
		_sphere(_rng.randf_range(0.2, 0.4), spot + Vector3(0, 0.1, 0), Color(0.55, 0.55, 0.52), Vector3(1.3, 0.6, 1.0))
	_build_city(center, half, 9.0, 24.0, Vector2(5.0, 11.0), 10)
	# Moss cushions in the raked gravel.
	_grass_ring(center, half, 0.5, 5.0, 900, Color(0.16, 0.28, 0.14), Color(0.36, 0.52, 0.26), 0.07)


## A crowd of buildings behind the room, fading into the fog.
func _build_city(center: Vector3, half: Vector2, near: float, far: float, heights: Vector2, count: int) -> void:
	var palette := [Color(0.85, 0.76, 0.66), Color(0.78, 0.68, 0.62), Color(0.72, 0.74, 0.7),
		Color(0.88, 0.82, 0.72), Color(0.66, 0.6, 0.58), Color(0.8, 0.7, 0.58)]
	for i in count:
		var spot := _ring_spot(center, half, near, far, -0.15)
		var size := Vector3(_rng.randf_range(3.5, 7.0), _rng.randf_range(heights.x, heights.y), _rng.randf_range(3.5, 7.0))
		var material := ShaderMaterial.new()
		material.shader = BUILDING_SHADER
		material.set_shader_parameter("facade_color", palette[_rng.randi() % palette.size()])
		material.set_shader_parameter("seed", _rng.randf() * 100.0)
		_building_materials.append(material)
		var box := BoxMesh.new()
		box.size = size
		box.material = material
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.position = spot + Vector3(0, size.y * 0.5 - 0.16, 0)
		add_child(mesh)
		# A roof edge.
		_box(Vector3(size.x + 0.2, 0.2, size.z + 0.2), mesh.position + Vector3(0, size.y * 0.5, 0), Color(0.45, 0.4, 0.38), 0.8)


## Low flower beds and bushes on the camera's side of the room: they fill
## the foreground without hiding anything.
func _front_garden(center: Vector3, half: Vector2, flowers: Array) -> void:
	for i in 10:
		var spot := _front_spot(center, half, 1.6, 7.0)
		_bush(spot, _rng.randf_range(0.25, 0.45), flowers[_rng.randi() % flowers.size()])
	for i in 2:
		var bed := _front_spot(center, half, 2.4, 5.0)
		_box(Vector3(2.2, 0.3, 0.8), bed + Vector3(0, 0.15, 0), Color(0.5, 0.4, 0.33), 0.9)
		for k in 5:
			_sphere(0.16, bed + Vector3(-0.8 + k * 0.4, 0.42, _rng.randf_range(-0.15, 0.15)), flowers[_rng.randi() % flowers.size()])


func _front_spot(center: Vector3, half: Vector2, near: float, far: float) -> Vector3:
	for attempt in 40:
		var angle := _rng.randf() * TAU
		var dir := Vector2(cos(angle), sin(angle))
		if dir.dot(CAMERA_SIDE) < 0.5:
			continue
		var reach := absf(dir.x) * half.x + absf(dir.y) * half.y
		return center + Vector3(dir.x, 0, dir.y) * (reach + _rng.randf_range(near, far))
	return center + Vector3(half.x + near, 0, half.y + near)


# ---------------------------------------------------------------- pieces ----

func _tree(spot: Vector3, scale_by: float, leaves: Color, planter: bool) -> void:
	var height := 1.6 * scale_by
	if planter:
		_box(Vector3(1.0, 0.45, 1.0), spot + Vector3(0, 0.22, 0), Color(0.55, 0.5, 0.46), 0.9)
	_tree_spots.append(spot)
	_trunk(0.07 * scale_by, 0.13 * scale_by, height, spot + Vector3(0, height * 0.5, 0))
	# A dense, uneven crown: a big core, lumps around it, a few stray tufts.
	var crown := spot + Vector3(0, height + 0.45 * scale_by, 0)
	_leafy(0.78 * scale_by, crown, leaves * 0.86, Vector3(1.1, 0.85, 1.1))
	for k in 6:
		var angle := k * TAU / 6.0 + _rng.randf_range(-0.4, 0.4)
		var offset := Vector3(cos(angle) * 0.55, _rng.randf_range(-0.2, 0.45), sin(angle) * 0.55) * scale_by
		_leafy(_rng.randf_range(0.38, 0.58) * scale_by, crown + offset, leaves * _rng.randf_range(0.92, 1.1), Vector3(1.0, 0.8, 1.0))
	_leafy(0.42 * scale_by, crown + Vector3(0, 0.55, 0) * scale_by, leaves * 1.08, Vector3(1.0, 0.75, 1.0))


func _bush(spot: Vector3, radius: float, flowers: Color) -> void:
	_leafy(radius, spot + Vector3(0, radius * 0.7, 0), Color(0.34, 0.52, 0.3), Vector3(1.15, 0.85, 1.15))
	for k in 4:
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1), _rng.randf_range(-1, 1)).normalized()
		_sphere(radius * 0.22, spot + Vector3(0, radius * 0.7, 0) + dir * radius * 0.9, flowers)


func _hedge(position_at: Vector3, size: Vector3) -> void:
	# A clipped hedge: a leafy box with soft, uneven tufts along its top.
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 8
	box.subdivide_depth = 8
	box.subdivide_height = 3
	_add_mesh(box, position_at + Vector3(0, size.y * 0.5, 0), _foliage_material(Color(0.3, 0.46, 0.27), 0.006))
	var length := maxf(size.x, size.z)
	var along := Vector3(1, 0, 0) if size.x > size.z else Vector3(0, 0, 1)
	var tufts := int(length / 0.6)
	for k in tufts:
		var at := position_at + along * (-length * 0.5 + (k + 0.5) * length / tufts) + Vector3(0, size.y, 0)
		_leafy(_rng.randf_range(0.28, 0.4), at, Color(0.32, 0.5, 0.28), Vector3(1.2, 0.5, 1.2))


func _street_lamp(spot: Vector3) -> void:
	_cylinder(0.05, 2.6, spot + Vector3(0, 1.3, 0), Color(0.2, 0.2, 0.22))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.93, 0.78)
	glow.emission_enabled = true
	glow.emission = Color(1, 0.8, 0.5)
	_lamp_materials.append(glow)
	var bulb := SphereMesh.new()
	bulb.radius = 0.16
	bulb.height = 0.32
	bulb.material = glow
	var mesh := MeshInstance3D.new()
	mesh.mesh = bulb
	mesh.position = spot + Vector3(0, 2.7, 0)
	add_child(mesh)


## A point around the room: between `near` and `far` from its edge, and
## facing the camera no more than `front` (dot product): -1 behind only,
## 1 anywhere. The space right in front of the room stays clear.
func _ring_spot(center: Vector3, half: Vector2, near: float, far: float, front: float) -> Vector3:
	for attempt in 40:
		var angle := _rng.randf() * TAU
		var dir := Vector2(cos(angle), sin(angle))
		if dir.dot(CAMERA_SIDE) > front:
			continue
		var reach := absf(dir.x) * half.x + absf(dir.y) * half.y
		var distance := reach + _rng.randf_range(near, far)
		return center + Vector3(dir.x, 0, dir.y) * distance
	return center + Vector3(-half.x - near, 0, -half.y - near)


func _back_spot(center: Vector3, half: Vector2, gap: float) -> Vector3:
	return center + Vector3(-half.x - gap * 0.3, 0, -half.y - gap)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [color.to_html(), roughness]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = roughness
		_materials[key] = material
	return _materials[key]


func _box(size: Vector3, at: Vector3, color: Color, roughness: float) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_mesh(box, at, _material(color, roughness))


func _sphere(radius: float, at: Vector3, color: Color, stretch := Vector3.ONE) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var mesh := _add_mesh(sphere, at, _material(color, 0.9))
	mesh.scale = stretch


func _cylinder(radius: float, height: float, at: Vector3, color: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 10
	_add_mesh(cylinder, at, _material(color, 0.85))


func _add_mesh(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


# ------------------------------------------------------------ vegetation ----

## A leafy lump (canopy, bush, tuft) with the living foliage shader.
func _leafy(radius: float, at: Vector3, color: Color, stretch := Vector3.ONE) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var detailed := GraphicsQuality.level() == "high"
	sphere.radial_segments = 18 if detailed else 12
	sphere.rings = 9 if detailed else 6
	var mesh := _add_mesh(sphere, at, _foliage_material(color, 0.04))
	mesh.scale = stretch
	mesh.rotation.y = _rng.randf() * TAU


func _foliage_material(color: Color, wind: float) -> ShaderMaterial:
	var key := "%s_%.3f" % [Color(snappedf(color.r, 0.04), snappedf(color.g, 0.04), snappedf(color.b, 0.04)).to_html(), wind]
	if not _foliage.has(key):
		var material := ShaderMaterial.new()
		material.shader = FOLIAGE_SHADER
		material.set_shader_parameter("base_color", color)
		material.set_shader_parameter("tip_color", color.lightened(0.35).lerp(Color(0.8, 0.85, 0.4), 0.25))
		material.set_shader_parameter("wind_strength", wind)
		_foliage[key] = material
		_tint_for_season(material)
	return _foliage[key]


## A gently tapering trunk with bark-like roughness.
func _trunk(top: float, bottom: float, height: float, at: Vector3) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 10
	var mesh := _add_mesh(cylinder, at, _material(Color(0.36, 0.26, 0.19), 0.95))
	mesh.rotation.z = _rng.randf_range(-0.06, 0.06)


## Grass blades scattered in a band around the room, `near` to `far`
## metres from its walls (front included: grass is low).
func _grass_ring(center: Vector3, half: Vector2, near: float, far: float, count: int, root: Color, tip: Color, height: float) -> void:
	# Fewer blades on lower graphics quality.
	count = int(count * GraphicsQuality.density())
	var spots: Array[Vector3] = []
	for i in count:
		var angle := _rng.randf() * TAU
		var dir := Vector2(cos(angle), sin(angle))
		var reach := absf(dir.x) * half.x + absf(dir.y) * half.y
		# More blades close to the room, thinning out further away.
		var t := pow(_rng.randf(), 1.6)
		spots.append(center + Vector3(dir.x, 0, dir.y) * (reach + lerpf(near, far, t)))
	_grass_blades(spots, root, tip, height)


func _grass_around_trees(radius: float, per_tree: int) -> void:
	var spots: Array[Vector3] = []
	per_tree = int(per_tree * GraphicsQuality.density())
	for tree in _tree_spots:
		for i in per_tree:
			var angle := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * radius
			spots.append(tree + Vector3(cos(angle) * r, 0, sin(angle) * r))
	_grass_blades(spots, Color(0.22, 0.34, 0.17), Color(0.58, 0.72, 0.34), 0.24)


func _grass_blades(spots: Array[Vector3], root: Color, tip: Color, height: float) -> void:
	if spots.is_empty():
		return
	var blade := QuadMesh.new()
	blade.size = Vector2(0.07, height)
	blade.center_offset = Vector3(0, height * 0.5, 0)
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	material.set_shader_parameter("root_color", root)
	material.set_shader_parameter("tip_color", tip)
	blade.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = blade
	multimesh.instance_count = spots.size()
	for i in spots.size():
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.35))
		basis = Basis(Vector3(1, 0, 0), _rng.randf_range(-0.25, 0.25)) * basis
		multimesh.set_instance_transform(i, Transform3D(basis, spots[i] + Vector3(0, -0.16, 0)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Little flower heads dotted in the grass.
func _flowers(center: Vector3, half: Vector2, near: float, far: float, count: int, colors: Array) -> void:
	count = int(count * GraphicsQuality.density())
	var head := SphereMesh.new()
	head.radius = 0.035
	head.height = 0.05
	head.radial_segments = 6
	head.rings = 3
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.6
	material.backlight_enabled = true
	material.backlight = Color(0.6, 0.5, 0.4)
	head.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = head
	multimesh.instance_count = count
	for i in count:
		var angle := _rng.randf() * TAU
		var dir := Vector2(cos(angle), sin(angle))
		var reach := absf(dir.x) * half.x + absf(dir.y) * half.y
		var at := center + Vector3(dir.x, 0, dir.y) * (reach + _rng.randf_range(near, far))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3(0, _rng.randf_range(0.02, 0.16), 0)))
		multimesh.set_instance_color(i, colors[_rng.randi() % colors.size()])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Ivy trailing along the tops of the back and left walls, with a few
## strands hanging down inside: the room looks lived-in and overgrown.
func _build_ivy() -> void:
	if room_builder == null:
		return
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	var x1: float = room_builder.x_max()
	var z1: float = room_builder.z_max()
	var greens := [Color(0.26, 0.46, 0.24), Color(0.34, 0.54, 0.28), Color(0.22, 0.4, 0.22)]
	# Along the back wall (z0), then the left wall (x0).
	for wall in 2:
		var length := (x1 - x0) if wall == 0 else (z1 - z0)
		var steps := int(length / 0.28)
		for k in steps:
			if _rng.randf() < 0.3:
				continue
			var along := (k + _rng.randf()) * length / steps
			var top := Vector3(x0 + along, WALL_TOP, z0 - 0.08) if wall == 0 else Vector3(x0 - 0.08, WALL_TOP, z0 + along)
			_leafy(_rng.randf_range(0.12, 0.2), top, greens[_rng.randi() % greens.size()], Vector3(1.3, 0.7, 1.3))
			# Now and then a strand trails down the inside of the wall.
			if _rng.randf() < 0.22:
				var inside := Vector3(0, 0, 0.1) if wall == 0 else Vector3(0.1, 0, 0)
				var drop := _rng.randi_range(2, 5)
				for d in drop:
					var at := top + inside + Vector3(0, -0.14 * (d + 1), 0) + Vector3(_rng.randf_range(-0.04, 0.04), 0, 0)
					_leafy(0.07 - d * 0.006, at, greens[_rng.randi() % greens.size()], Vector3(1.2, 0.9, 0.6))


## Golden pollen floating in the sunlight by day, fireflies at night.
func _build_ambient_life(center: Vector3, half: Vector2) -> void:
	var area := Vector3(half.x * 2.0 + 14.0, 2.5, half.y * 2.0 + 14.0)
	_pollen = _drifting_motes(center + Vector3(0, 1.4, 0), area, 120, Color(1.0, 0.88, 0.55), 0.03, 1.2, false)
	_fireflies = _drifting_motes(center + Vector3(0, 0.9, 0), area * Vector3(1, 0.6, 1), 60, Color(0.75, 1.0, 0.45), 0.045, 4.0, true)


func _drifting_motes(at: Vector3, area: Vector3, amount: int, color: Color, size: float, glow: float, blink: bool) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.visibility_aabb = AABB(-area, area * 2.0)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = area * 0.5
	process.direction = Vector3(0.3, 1, 0.1)
	process.spread = 180.0
	process.initial_velocity_min = 0.03
	process.initial_velocity_max = 0.12
	process.gravity = Vector3(0, 0.01, 0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_speed_random = 0.4
	var fade := Gradient.new()
	if blink:
		# Fireflies glow on and off.
		fade.offsets = PackedFloat32Array([0.0, 0.2, 0.35, 0.5, 0.7, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 1), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	else:
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.add_point(0.5, Color(1, 1, 1, 0.8))
		fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = _soft_dot()
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = glow
	quad.material = material
	particles.draw_pass_1 = quad
	particles.position = at
	add_child(particles)
	return particles


static func _soft_dot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 32
	texture.height = 32
	return texture

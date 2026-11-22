extends StaticBody3D
## The customers' waiting corner: a sage-green velvet sofa (#9BAF91) with
## button tufting, a carved wooden armchair with a cushion, and a small
## round coffee table with herb jars and botanical magazines. Customers
## waiting their turn sit here (seat_transform). Built from simple meshes.
## The sofa faces +Z; the armchair sits at its right, turned towards it.

const SEATS := [
	Vector3(-0.38, 0, -0.32), Vector3(0.32, 0, -0.32), Vector3(1.0, 0, 0.18), Vector3(-1.05, 0, 0.18),
]
const SEAT_YAWS := [0.0, 0.0, -PI * 0.5, PI * 0.5]
## Seat cushion height (the sitter's hips).
const SEAT_HEIGHT := 0.46


func _ready() -> void:
	_add_seat_markers()
	var velvet := StandardMaterial3D.new()
	velvet.albedo_color = Color(0.608, 0.686, 0.569)
	velvet.roughness = 0.95
	velvet.rim_enabled = true
	velvet.rim = 0.12
	velvet.rim_tint = 0.6
	var velvet_dark := velvet.duplicate()
	velvet_dark.albedo_color = Color(0.5, 0.58, 0.46)
	var walnut := _mat(Color(0.36, 0.22, 0.13), 0.35, 0.0)
	var brass := _mat(Color(0.86, 0.68, 0.34), 0.28, 0.9)
	var cushion := velvet.duplicate()
	cushion.albedo_color = Color(0.72, 0.64, 0.81)
	# Sofa: walnut plinth on brass feet, two seat cushions, a tufted back,
	# rolled arms.
	_box(Vector3(1.5, 0.12, 0.72), Vector3(0, 0.2, -0.35), walnut)
	for x in [-0.7, 0.7]:
		for z in [-0.66, -0.05]:
			_cyl(0.02, 0.015, 0.14, Vector3(x, 0.07, z), brass)
	for x in [-0.36, 0.36]:
		_box(Vector3(0.68, 0.14, 0.62), Vector3(x, 0.33, -0.32), velvet)
	_box(Vector3(1.42, 0.5, 0.16), Vector3(0, 0.55, -0.66), velvet_dark)
	for x in [-0.5, -0.17, 0.17, 0.5]:
		for y in [0.5, 0.65]:
			_sphere(0.012, Vector3(x, y, -0.575), brass)
	for side in [-1, 1]:
		var arm := _cyl(0.1, 0.1, 0.7, Vector3(side * 0.72, 0.42, -0.33), velvet_dark)
		arm.rotation.x = PI * 0.5
	_box(Vector3(0.34, 0.26, 0.08), Vector3(-0.42, 0.5, -0.53), cushion).rotation.z = 0.12
	# Carved wooden armchair, turned towards the sofa.
	var chair := Node3D.new()
	chair.position = SEATS[2]
	chair.rotation.y = SEAT_YAWS[2]
	add_child(chair)
	_box(Vector3(0.58, 0.06, 0.55), Vector3(0, 0.38, 0), walnut, chair)
	_box(Vector3(0.5, 0.08, 0.48), Vector3(0, 0.44, 0.02), velvet, chair)
	_box(Vector3(0.58, 0.6, 0.06), Vector3(0, 0.7, -0.26), walnut, chair).rotation.x = -0.1
	_box(Vector3(0.46, 0.46, 0.04), Vector3(0, 0.72, -0.22), velvet, chair).rotation.x = -0.1
	_sphere(0.05, Vector3(0, 1.02, -0.29), walnut, chair).scale = Vector3(2.6, 0.7, 0.7)
	for side in [-1, 1]:
		_box(Vector3(0.06, 0.06, 0.5), Vector3(side * 0.3, 0.6, 0.0), walnut, chair)
		_sphere(0.04, Vector3(side * 0.3, 0.6, 0.25), walnut, chair)
		for z in [-0.24, 0.24]:
			var leg := _cyl(0.025, 0.035, 0.36, Vector3(side * 0.25, 0.18, z), walnut, chair)
			leg.rotation.z = side * 0.06
	# A second carved armchair on the other side.
	var chair2 := Node3D.new()
	chair2.position = SEATS[3]
	chair2.rotation.y = SEAT_YAWS[3]
	add_child(chair2)
	_box(Vector3(0.58, 0.06, 0.55), Vector3(0, 0.38, 0), walnut, chair2)
	_box(Vector3(0.5, 0.08, 0.48), Vector3(0, 0.44, 0.02), velvet, chair2)
	_box(Vector3(0.58, 0.6, 0.06), Vector3(0, 0.7, -0.26), walnut, chair2).rotation.x = -0.1
	_box(Vector3(0.46, 0.46, 0.04), Vector3(0, 0.72, -0.22), velvet, chair2).rotation.x = -0.1
	for side in [-1, 1]:
		_box(Vector3(0.06, 0.06, 0.5), Vector3(side * 0.3, 0.6, 0.0), walnut, chair2)
		for z in [-0.24, 0.24]:
			_cyl(0.025, 0.035, 0.36, Vector3(side * 0.25, 0.18, z), walnut, chair2)
	# The creatures' corner: a round cushion bed and a water bowl, in front.
	var bed := _cyl(0.38, 0.4, 0.12, Vector3(-1.0, 0.06, 0.95), velvet_dark)
	bed.name = "CreatureBed"
	_cyl(0.3, 0.3, 0.04, Vector3(-1.0, 0.13, 0.95), cushion)
	_cyl(0.1, 0.08, 0.06, Vector3(-0.45, 0.03, 1.1), brass)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.5, 0.75, 0.95)
	water.emission_enabled = true
	water.emission = Color(0.4, 0.7, 1.0)
	water.emission_energy_multiplier = 0.4
	_cyl(0.085, 0.085, 0.01, Vector3(-0.45, 0.06, 1.1), water)
	# Round coffee table with herb jars and botanical magazines.
	var table := Node3D.new()
	table.position = Vector3(0.1, 0, 0.42)
	add_child(table)
	_cyl(0.32, 0.32, 0.04, Vector3(0, 0.4, 0), walnut, table)
	_cyl(0.33, 0.33, 0.012, Vector3(0, 0.375, 0), brass, table)
	_cyl(0.04, 0.06, 0.36, Vector3(0, 0.19, 0), walnut, table)
	_cyl(0.18, 0.2, 0.03, Vector3(0, 0.015, 0), walnut, table)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.96, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var herbs := [Color(0.55, 0.65, 0.4), Color(0.72, 0.55, 0.82)]
	for i in 2:
		var at := Vector3(-0.12 + i * 0.12, 0.42, -0.08)
		_cyl(0.035, 0.035, 0.08, at + Vector3(0, 0.04, 0), _mat(herbs[i], 0.8, 0.0), table)
		var jar := _cyl(0.042, 0.042, 0.11, at + Vector3(0, 0.055, 0), glass, table)
		jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cyl(0.045, 0.045, 0.015, at + Vector3(0, 0.115, 0), _mat(Color(0.62, 0.45, 0.3), 0.8, 0.0), table)
	var covers := [Color(0.3, 0.45, 0.32), Color(0.85, 0.7, 0.45)]
	for i in 2:
		var mag := _box(Vector3(0.18, 0.008, 0.24), Vector3(0.12, 0.425 + i * 0.009, 0.1), _mat(covers[i], 0.6, 0.0), table)
		mag.rotation.y = 0.3 - i * 0.5
		var leaf := _box(Vector3(0.08, 0.002, 0.08), Vector3(0.12, 0.43 + i * 0.009, 0.08), _mat(Color(0.5, 0.7, 0.45), 0.6, 0.0), table)
		leaf.rotation.y = 0.3 - i * 0.5
	# Collisions: sofa, armchair, table (plants can go on the table).
	_shape(Vector3(1.6, 0.8, 0.75), Vector3(0, 0.4, -0.35))
	_shape(Vector3(0.6, 1.0, 0.6), SEATS[2] + Vector3(0, 0.5, 0))
	_shape(Vector3(0.64, 0.42, 0.64), Vector3(0.1, 0.21, 0.42))


## One Marker3D per seat ("Seat_0".."Seat_3"), on the cushion at hip
## height and facing the way the sitter faces: where the customers sit.
func _add_seat_markers() -> void:
	for i in SEATS.size():
		var marker := Marker3D.new()
		marker.name = "Seat_%d" % i
		marker.transform = Transform3D(Basis(Vector3.UP, SEAT_YAWS[i]), SEATS[i] + Vector3(0, SEAT_HEIGHT, 0))
		add_child(marker)
	# The two sofa places by name (sitting properly, facing the room).
	for i in 2:
		var anchor := Marker3D.new()
		anchor.name = "WaitingSofaSpot_%d" % (i + 1)
		anchor.transform = Transform3D(Basis(Vector3.UP, SEAT_YAWS[i]), SEATS[i] + Vector3(0, SEAT_HEIGHT, 0))
		add_child(anchor)


## The marker of a seat (on the cushion), or null.
func seat_marker(index: int) -> Marker3D:
	return get_node_or_null("Seat_%d" % clampi(index, 0, SEATS.size() - 1)) as Marker3D


## A seat in world space at floor level, facing the way the sitter faces.
func seat_transform(index: int) -> Transform3D:
	var marker := seat_marker(index)
	if marker:
		var t := marker.global_transform.orthonormalized()
		return Transform3D(t.basis, t.origin - Vector3(0, SEAT_HEIGHT, 0))
	var i := clampi(index, 0, SEATS.size() - 1)
	return global_transform * Transform3D(Basis(Vector3.UP, SEAT_YAWS[i]), SEATS[i])


func seat_count() -> int:
	return SEATS.size()


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, material, parent)


func _cyl(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return _add(mesh, at, material, parent)


func _sphere(radius: float, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return _add(mesh, at, material, parent)


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	(parent if parent else self).add_child(instance)
	return instance


func _shape(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)

extends StaticBody3D
## The big centre table for rare plants and potions: light oak on turned
## legs, a lavender runner, a stepped riser with three glass cloches over
## small rare plants, and a row of potion bottles with softly glowing
## liquids (sage, lavender, gold). A few golden motes drift above it
## (one small particle system). Plants can be put on it like any table.

const TOP := 0.78
const POTIONS := [Color(0.61, 0.69, 0.57), Color(0.72, 0.64, 0.81), Color(0.95, 0.78, 0.38), Color(0.55, 0.78, 0.8), Color(0.9, 0.6, 0.7)]


func _ready() -> void:
	var oak := _mat(Color(0.7, 0.52, 0.36), 0.32, 0.0)
	var oak_dark := _mat(Color(0.5, 0.35, 0.23), 0.4, 0.0)
	var runner := _mat(Color(0.72, 0.64, 0.81), 0.85, 0.0)
	var brass := _mat(Color(0.86, 0.68, 0.36), 0.3, 0.9)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.97, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Table: oak top, apron and four turned legs.
	_box(Vector3(1.8, 0.06, 0.9), Vector3(0, TOP - 0.03, 0), oak)
	_box(Vector3(1.66, 0.1, 0.76), Vector3(0, TOP - 0.11, 0), oak_dark)
	for x in [-0.8, 0.8]:
		for z in [-0.36, 0.36]:
			_cylinder(0.035, 0.05, TOP - 0.06, Vector3(x, (TOP - 0.06) * 0.5, z), oak_dark)
	_box(Vector3(1.5, 0.004, 0.32), Vector3(0, TOP + 0.002, 0), runner)
	# Stepped riser in the middle with three cloches.
	_box(Vector3(0.7, 0.06, 0.36), Vector3(0, TOP + 0.03, -0.12), oak)
	_box(Vector3(0.4, 0.06, 0.26), Vector3(0, TOP + 0.09, -0.15), oak)
	var spots := [Vector3(-0.25, TOP + 0.06, -0.05), Vector3(0, TOP + 0.12, -0.15), Vector3(0.25, TOP + 0.06, -0.05)]
	var leaf_colors := [Color(0.36, 0.6, 0.4), Color(0.62, 0.5, 0.78), Color(0.45, 0.66, 0.38)]
	for i in spots.size():
		var at: Vector3 = spots[i]
		_cylinder(0.075, 0.075, 0.015, at + Vector3(0, 0.008, 0), brass)
		_cylinder(0.035, 0.028, 0.05, at + Vector3(0, 0.04, 0), _mat(Color(0.95, 0.94, 0.9), 0.3, 0.0))
		var leaf := _mat(leaf_colors[i], 0.3, 0.0)
		leaf.emission_enabled = true
		leaf.emission = leaf_colors[i]
		leaf.emission_energy_multiplier = 0.25
		for j in 5:
			var blade := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.03
			sphere.height = 0.06
			sphere.radial_segments = 8
			sphere.rings = 4
			blade.mesh = sphere
			blade.material_override = leaf
			var angle := j * TAU / 5.0 + i
			blade.position = at + Vector3(cos(angle) * 0.025, 0.09 + (j % 2) * 0.02, sin(angle) * 0.025)
			blade.scale = Vector3(0.7, 1.6, 0.7)
			blade.rotation = Vector3(cos(angle) * 0.4, 0, sin(angle) * 0.4)
			add_child(blade)
		var dome := MeshInstance3D.new()
		var bell := SphereMesh.new()
		bell.radius = 0.07
		bell.height = 0.2
		bell.is_hemisphere = false
		bell.radial_segments = 16
		bell.rings = 8
		dome.mesh = bell
		dome.material_override = glass
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome.position = at + Vector3(0, 0.11, 0)
		add_child(dome)
		_sphere(0.012, at + Vector3(0, 0.215, 0), brass)
	# Potions along the front of the table.
	for i in POTIONS.size():
		var x := -0.62 + i * 0.31
		if absf(x) < 0.2:
			x += 0.14
		var at := Vector3(x, TOP, 0.26 + (i % 2) * 0.05)
		var liquid := StandardMaterial3D.new()
		liquid.albedo_color = POTIONS[i]
		liquid.emission_enabled = true
		liquid.emission = POTIONS[i]
		liquid.emission_energy_multiplier = 0.9
		liquid.roughness = 0.15
		var tall := i % 2 == 0
		_sphere(0.045 if not tall else 0.035, at + Vector3(0, 0.045 if not tall else 0.04, 0), liquid)
		if tall:
			_cylinder(0.033, 0.033, 0.06, at + Vector3(0, 0.08, 0), liquid)
		var bottle := MeshInstance3D.new()
		var shell := CylinderMesh.new()
		shell.top_radius = 0.016
		shell.bottom_radius = 0.05 if not tall else 0.04
		shell.height = 0.14 if not tall else 0.17
		shell.radial_segments = 12
		bottle.mesh = shell
		bottle.material_override = glass
		bottle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bottle.position = at + Vector3(0, shell.height * 0.5, 0)
		add_child(bottle)
		_cylinder(0.018, 0.016, 0.025, at + Vector3(0, shell.height + 0.012, 0), _mat(Color(0.62, 0.45, 0.3), 0.8, 0.0))
	add_child(MagicSparkles.make(Vector3(1.5, 0.35, 0.6), Vector3(0, TOP + 0.3, 0), 12))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, TOP, 0.9)
	shape.shape = box
	shape.position.y = TOP * 0.5
	add_child(shape)


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, at, material)


func _cylinder(top: float, bottom: float, height: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	_add(mesh, at, material)


func _sphere(radius: float, at: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	_add(mesh, at, material)


func _add(mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)

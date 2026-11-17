extends StaticBody3D
## The magical flora (bought from the Elite Wizard or the shop). Built in
## code, but laid out like every plant: a "Pot" mesh, "Leaf..." meshes the
## sway and growth code pick up, and a "Collision" shape.
##   crystal   Champignons Cristallins: luminous cyan crystal caps
##   flytrap   Dionée néon: neon jaws that snap now and then
##   moon      Fleur de Lune dorée: golden petals with drifting motes
##   volatile  Herbes Volatiles: leaves that float above the pot

@export var kind := "crystal"


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var pot_material := StandardMaterial3D.new()
	pot_material.albedo_color = Color(0.3, 0.24, 0.36)
	pot_material.roughness = 0.4
	var pot := MeshInstance3D.new()
	pot.name = "Pot"
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.18
	pot_mesh.bottom_radius = 0.14
	pot_mesh.height = 0.28
	pot.mesh = pot_mesh
	pot.material_override = pot_material
	pot.position.y = 0.14
	add_child(pot)
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.16
	rim_mesh.outer_radius = 0.19
	rim.mesh = rim_mesh
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.68, 0.34)
	brass.metallic = 0.9
	brass.roughness = 0.3
	rim.material_override = brass
	rim.position.y = 0.28
	add_child(rim)
	var height := 0.6
	match kind:
		"flytrap":
			height = _build_flytrap()
		"moon":
			height = _build_moon()
		"volatile":
			height = _build_volatile()
		_:
			height = _build_crystal()
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, height, 0.45)
	shape.shape = box
	shape.position.y = height * 0.5
	add_child(shape)


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.2
	return material


func _leaf(name_suffix: String, mesh: Mesh, material: Material, at: Vector3, scale_by := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var leaf := MeshInstance3D.new()
	leaf.name = "Leaf" + name_suffix
	leaf.mesh = mesh
	leaf.material_override = material
	leaf.position = at
	leaf.scale = scale_by
	leaf.rotation = rot
	add_child(leaf)
	return leaf


func _sphere(radius: float, hemisphere := false) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * (1.0 if hemisphere else 2.0)
	mesh.is_hemisphere = hemisphere
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh


func _stem(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.8
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	return mesh


func _build_crystal() -> float:
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color(0.85, 0.9, 0.95)
	var cap := _glow(Color(0.25, 0.75, 1.0), 0.5)
	cap.albedo_color = Color(0.3, 0.7, 0.95)
	var spots := [[Vector3(0, 0.28, 0), 0.24, 0.13], [Vector3(-0.09, 0.28, 0.05), 0.15, 0.08], [Vector3(0.08, 0.28, -0.06), 0.18, 0.1]]
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var tall: float = spots[i][1]
		_leaf("Stem%d" % i, _stem(0.025, tall), stem, at + Vector3(0, tall * 0.5, 0))
		_leaf("Cap%d" % i, _sphere(spots[i][2], true), cap, at + Vector3(0, tall, 0), Vector3(1, 0.7, 1))
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(cap, "emission_energy_multiplier", 0.9, 1.5)
	pulse.tween_property(cap, "emission_energy_multiplier", 0.35, 1.5)
	add_child(MagicSparkles.make(Vector3(0.35, 0.3, 0.35), Vector3(0, 0.6, 0), 5))
	return 0.65


func _build_flytrap() -> float:
	var green := _glow(Color(0.35, 1.0, 0.3), 0.6)
	var pink := _glow(Color(1.0, 0.3, 0.7), 1.2)
	for i in 3:
		var angle := i * TAU / 3.0
		var base := Vector3(cos(angle) * 0.07, 0.28, sin(angle) * 0.07)
		_leaf("Stem%d" % i, _stem(0.015, 0.22), green, base + Vector3(0, 0.11, 0), Vector3.ONE, Vector3(sin(angle) * 0.3, 0, -cos(angle) * 0.3))
		var trap := Node3D.new()
		trap.position = base + Vector3(cos(angle) * 0.06, 0.24, sin(angle) * 0.06)
		trap.rotation.y = -angle
		trap.scale = Vector3.ONE * 1.7
		add_child(trap)
		for side in [-1, 1]:
			var jaw := Node3D.new()
			jaw.rotation.z = side * 0.6
			trap.add_child(jaw)
			var lobe := MeshInstance3D.new()
			lobe.name = "LeafJaw"
			lobe.mesh = _sphere(0.05, true)
			lobe.material_override = pink if side < 0 else green
			lobe.scale = Vector3(1.0, 0.45, 0.7)
			lobe.rotation.z = side * PI * 0.5
			lobe.position = Vector3(side * 0.025, 0.03, 0)
			jaw.add_child(lobe)
			var snap := jaw.create_tween().set_loops()
			snap.tween_interval(1.4 + i * 0.6)
			snap.tween_property(jaw, "rotation:z", side * 0.05, 0.07)
			snap.tween_interval(0.4)
			snap.tween_property(jaw, "rotation:z", side * 0.6, 0.45).set_trans(Tween.TRANS_SINE)
	return 0.6


func _build_moon() -> float:
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color(0.4, 0.6, 0.35)
	var gold := _glow(Color(1.0, 0.82, 0.35), 1.0)
	var heart := _glow(Color(1.0, 0.95, 0.7), 2.0)
	_leaf("Stem", _stem(0.02, 0.35), stem, Vector3(0, 0.45, 0))
	for i in 6:
		var angle := i * TAU / 6.0
		_leaf("Petal%d" % i, _sphere(0.09), gold, Vector3(cos(angle) * 0.1, 0.64, sin(angle) * 0.1),
			Vector3(0.6, 0.18, 1.3), Vector3(0, -angle + PI * 0.5, 0.3))
	_leaf("Heart", _sphere(0.035), heart, Vector3(0, 0.65, 0))
	for side in [-1, 1]:
		_leaf("Side%d" % side, _sphere(0.06), stem, Vector3(side * 0.07, 0.4, 0), Vector3(0.6, 0.15, 1.4), Vector3(0, 0, side * 0.5))
	add_child(MagicSparkles.make(Vector3(0.3, 0.3, 0.3), Vector3(0, 0.75, 0), 6))
	return 0.75


func _build_volatile() -> float:
	var colors := [Color(0.72, 0.64, 0.95), Color(0.6, 0.85, 0.7), Color(0.9, 0.75, 0.95)]
	for i in 7:
		var holder := Node3D.new()
		var angle := i * TAU / 7.0
		holder.position = Vector3(cos(angle) * 0.07, 0.36 + (i % 3) * 0.06, sin(angle) * 0.07)
		add_child(holder)
		var leaf := MeshInstance3D.new()
		leaf.name = "LeafFloat%d" % i
		leaf.mesh = _sphere(0.06)
		leaf.material_override = _glow(colors[i % colors.size()], 0.5)
		leaf.scale = Vector3(0.6, 0.15, 1.4)
		leaf.rotation.y = angle
		holder.add_child(leaf)
		var drift := holder.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		drift.tween_property(holder, "position:y", holder.position.y + 0.08, 1.2 + i * 0.15)
		drift.tween_property(holder, "position:y", holder.position.y, 1.2 + i * 0.15)
		var spin := leaf.create_tween().set_loops()
		spin.tween_property(leaf, "rotation:y", angle + TAU, 6.0 + i).from(angle)
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.3, 0.22, 0.16)
	_leaf("Sprout", _stem(0.012, 0.1), _glow(Color(0.6, 0.85, 0.7), 0.4), Vector3(0, 0.33, 0))
	return 0.7

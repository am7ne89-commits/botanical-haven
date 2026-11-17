class_name JungleDecor
## Builders for the "Urban Jungle Magique" loft, used by ShopLayout. Every
## piece is plain meshes; leaves are MultiMeshes so a whole hanging planter
## costs three draw calls.

const COPPER := Color(0.72, 0.42, 0.24)


## Overhead things (beams, roof, hanging planters, lanterns) dissolve when
## the camera comes close, so from inside the room they never block the
## view. Dithered fade: no transparency sorting, cheap on any GPU.
static func fade_near_camera(root: Node) -> void:
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var materials := []
		if node.material_override is BaseMaterial3D:
			materials.append(node.material_override)
		if node is MeshInstance3D and node.mesh:
			if node.get_active_material(0) is BaseMaterial3D:
				materials.append(node.get_active_material(0))
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var mesh: Mesh = node.multimesh.mesh
			if mesh is PrimitiveMesh and mesh.material is BaseMaterial3D:
				materials.append(mesh.material)
			elif mesh.get_surface_count() > 0 and mesh.surface_get_material(0) is BaseMaterial3D:
				materials.append(mesh.surface_get_material(0))
		for material in materials:
			material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			material.distance_fade_min_distance = 1.2
			material.distance_fade_max_distance = 3.2


static func mat(color: Color, roughness := 0.6, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func add_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, shadow := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	if not shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func cyl(top: float, bottom: float, height: float, segments := 12) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## A leaf mesh (a flattened sphere) shared by every planter.
static func leaf_mesh(radius: float) -> SphereMesh:
	var leaf := SphereMesh.new()
	leaf.radius = radius
	leaf.height = radius * 2.0
	leaf.radial_segments = 8
	leaf.rings = 4
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.45
	material.metallic_specular = 0.6
	leaf.material = material
	return leaf


static func leaves(parent: Node3D, mesh: Mesh, transforms: Array, colors: Array) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i % colors.size()])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## A copper planter hanging from a beam, overflowing with one kind of
## jungle plant: "monstera", "vine", "fern" or "flytrap".
static func hanging_planter(parent: Node3D, top: Vector3, drop: float, kind: String, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.position = top
	parent.add_child(root)
	var copper := mat(COPPER, 0.35, 0.85)
	add_mesh(root, cyl(0.004, 0.004, drop), mat(Color(0.3, 0.25, 0.2)), Vector3(0, -drop * 0.5, 0))
	add_mesh(root, cyl(0.17, 0.12, 0.2), copper, Vector3(0, -drop - 0.1, 0), true)
	var transforms := []
	var colors := []
	var base := Vector3(0, -drop, 0)
	match kind:
		"monstera":
			for i in 9:
				var angle := i * TAU / 9.0 + rng.randf() * 0.3
				var out := rng.randf_range(0.18, 0.42)
				var at := base + Vector3(cos(angle) * out, rng.randf_range(-0.25, 0.15), sin(angle) * out)
				transforms.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(0.4, 1.2), -angle, 0)).scaled(Vector3(1.6, 0.12, 2.0)), at))
			colors = [Color(0.18, 0.42, 0.24), Color(0.24, 0.5, 0.28), Color(0.15, 0.36, 0.2)]
		"fern":
			for i in 14:
				var angle := i * TAU / 14.0
				var at := base + Vector3(cos(angle) * 0.2, -0.05 - rng.randf() * 0.25, sin(angle) * 0.2)
				transforms.append(Transform3D(Basis.from_euler(Vector3(1.1, -angle, 0)).scaled(Vector3(0.45, 0.08, 2.6)), at))
			colors = [Color(0.36, 0.6, 0.3), Color(0.45, 0.68, 0.34)]
		"flytrap":
			for i in 7:
				var angle := i * TAU / 7.0
				var at := base + Vector3(cos(angle) * 0.22, -0.2 - (i % 2) * 0.15, sin(angle) * 0.22)
				transforms.append(Transform3D(Basis.from_euler(Vector3(0.5, -angle, 0.6)).scaled(Vector3(0.9, 0.5, 0.9)), at))
				transforms.append(Transform3D(Basis.from_euler(Vector3(0.5, -angle, -0.6)).scaled(Vector3(0.9, 0.5, 0.9)), at + Vector3(0, 0.03, 0)))
			colors = [Color(0.4, 0.95, 0.3), Color(1.0, 0.35, 0.55)]
		_:
			for s in 7:
				var angle := s * TAU / 7.0
				var length := rng.randi_range(6, 13)
				for k in length:
					var at := base + Vector3(cos(angle) * (0.15 + k * 0.01), -0.05 - k * 0.075, sin(angle) * (0.15 + k * 0.01))
					transforms.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(1.0, 0.3, 1.4)), at))
			colors = [Color(0.3, 0.55, 0.3), Color(0.42, 0.66, 0.36), Color(0.55, 0.45, 0.85)]
	var mesh := leaf_mesh(0.07 if kind != "flytrap" else 0.06)
	if kind == "flytrap":
		(mesh.material as StandardMaterial3D).emission_enabled = true
		(mesh.material as StandardMaterial3D).emission = Color(0.4, 0.9, 0.3)
		(mesh.material as StandardMaterial3D).emission_energy_multiplier = 0.4
	leaves(root, mesh, transforms, colors)
	var sway := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	sway.tween_property(root, "rotation:z", 0.035, 2.4 + rng.randf())
	sway.tween_property(root, "rotation:z", -0.035, 2.4 + rng.randf())
	return root


## A big floor planter of tropical leaves (monstera and palm fronds) for
## the corners and along the walls: a copper pot and one MultiMesh.
static func floor_planter(parent: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	add_mesh(root, cyl(0.3, 0.24, 0.55), mat(COPPER, 0.35, 0.85), Vector3(0, 0.275, 0), true)
	add_mesh(root, cyl(0.28, 0.28, 0.02), mat(Color(0.25, 0.18, 0.12)), Vector3(0, 0.54, 0))
	var transforms := []
	for i in 16:
		var angle := i * TAU / 16.0 + rng.randf() * 0.3
		var height := rng.randf_range(0.9, 2.0)
		var out := rng.randf_range(0.15, 0.45)
		transforms.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(0.3, 0.9), -angle, 0)).scaled(Vector3(2.2, 0.12, 3.0)),
			Vector3(cos(angle) * out, height, sin(angle) * out)))
		transforms.append(Transform3D(Basis().scaled(Vector3(0.12, 1.0, 0.12)), Vector3(cos(angle) * out * 0.5, 0.55 + height * 0.25, sin(angle) * out * 0.5)))
	leaves(root, leaf_mesh(0.1), transforms, [Color(0.17, 0.4, 0.22), Color(0.24, 0.5, 0.27), Color(0.3, 0.45, 0.25)])
	var sway := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	sway.tween_property(root, "rotation:y", 0.06, 3.0 + rng.randf())
	sway.tween_property(root, "rotation:y", -0.06, 3.0 + rng.randf())


## A living wall on the back wall: a moss panel full of leaves, framed in
## wood, with copper-bracketed shelves of glowing vials and little leafy
## creatures with blinking eyes.
static func living_wall(parent: Node3D, center: Vector3, wide: float, high: float) -> void:
	var root := Node3D.new()
	root.position = center
	parent.add_child(root)
	var wood := mat(Color(0.36, 0.23, 0.14), 0.4)
	var copper := mat(COPPER, 0.35, 0.85)
	add_mesh(root, box(Vector3(wide, high, 0.05)), mat(Color(0.2, 0.32, 0.18), 0.95), Vector3(0, high * 0.5, 0.025))
	for x in [-wide * 0.5, wide * 0.5]:
		add_mesh(root, box(Vector3(0.08, high + 0.08, 0.12)), wood, Vector3(x, high * 0.5, 0.06), true)
	add_mesh(root, box(Vector3(wide + 0.16, 0.08, 0.12)), wood, Vector3(0, high + 0.02, 0.06), true)
	# Leaves covering the panel.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var transforms := []
	for i in int(wide * high * 26.0):
		var at := Vector3(rng.randf_range(-wide * 0.47, wide * 0.47), rng.randf_range(0.05, high - 0.05), 0.07 + rng.randf() * 0.05)
		transforms.append(Transform3D(Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.4, 0.4), 0, rng.randf() * TAU)).scaled(Vector3(1.0, 0.25, 1.5)), at))
	leaves(root, leaf_mesh(0.06), transforms, [Color(0.22, 0.45, 0.24), Color(0.32, 0.56, 0.3), Color(0.45, 0.65, 0.35), Color(0.18, 0.38, 0.22)])
	# Shelves on copper brackets, with glowing vials and leaf creatures.
	var vial_colors := [Color(0.35, 1.0, 0.3), Color(1.0, 0.45, 0.85), Color(0.35, 0.6, 1.0), Color(1.0, 0.78, 0.25), Color(0.4, 1.0, 0.95)]
	for row in 2:
		var y := high * (0.42 + row * 0.3)
		add_mesh(root, box(Vector3(wide * 0.85, 0.04, 0.24)), wood, Vector3(0, y, 0.2), true)
		for x in [-wide * 0.35, wide * 0.35]:
			add_mesh(root, box(Vector3(0.03, 0.14, 0.18)), copper, Vector3(x, y - 0.08, 0.16), true)
		var count := int(wide * 2.2)
		for i in count:
			var x: float = -wide * 0.38 + i * (wide * 0.76 / maxf(count - 1, 1))
			if (i + row) % 4 == 3:
				_leaf_creature(root, Vector3(x, y + 0.02, 0.2))
				continue
			var color: Color = vial_colors[(i + row * 2) % vial_colors.size()]
			var liquid := glow(color, 1.0)
			add_mesh(root, cyl(0.03, 0.035, 0.1), liquid, Vector3(x, y + 0.07, 0.2))
			var pulse := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			pulse.tween_property(liquid, "emission_energy_multiplier", 1.7, 0.9 + i * 0.07)
			pulse.tween_property(liquid, "emission_energy_multiplier", 0.6, 0.9 + i * 0.07)
		root.add_child(MagicSparkles.make(Vector3(wide * 0.7, 0.2, 0.15), Vector3(0, y + 0.18, 0.2), 6))


## A little leafy creature: a mossy body, two leaf ears and glowing eyes
## that blink.
static func _leaf_creature(parent: Node3D, at: Vector3) -> void:
	var body := SphereMesh.new()
	body.radius = 0.06
	body.height = 0.11
	add_mesh(parent, body, mat(Color(0.35, 0.55, 0.3), 0.8), at + Vector3(0, 0.055, 0))
	for side in [-1, 1]:
		var ear := add_mesh(parent, leaf_mesh(0.035), mat(Color(0.45, 0.7, 0.35)), at + Vector3(side * 0.05, 0.12, 0))
		ear.scale = Vector3(0.5, 0.2, 1.4)
		ear.rotation = Vector3(0.3, 0, side * 0.8)
	var eye_glow := glow(Color(0.9, 1.0, 0.5), 1.6)
	var eyes := []
	for side in [-1, 1]:
		var eye := SphereMesh.new()
		eye.radius = 0.011
		eye.height = 0.022
		eyes.append(add_mesh(parent, eye, eye_glow, at + Vector3(side * 0.022, 0.07, 0.052)))
	var blink := parent.create_tween().set_loops()
	blink.tween_interval(2.5 + randf() * 2.0)
	for eye in eyes:
		blink.parallel().tween_property(eye, "scale:y", 0.1, 0.06)
	blink.tween_interval(0.08)
	for eye in eyes:
		blink.parallel().tween_property(eye, "scale:y", 1.0, 0.08)


## A large cozy oriental rug: a woven-looking pattern drawn once into an
## image (border bands, medallion, fringe), laid flat on the floor.
static var _rug_texture: ImageTexture


static func rug(parent: Node3D, center: Vector3, size: Vector2, yaw: float) -> void:
	if _rug_texture == null:
		_rug_texture = ImageTexture.create_from_image(_draw_rug())
	var plane := PlaneMesh.new()
	plane.size = size
	var material := StandardMaterial3D.new()
	material.albedo_texture = _rug_texture
	material.roughness = 0.95
	var instance := add_mesh(parent, plane, material, center + Vector3(0, 0.006, 0))
	instance.rotation.y = yaw


static func _draw_rug() -> Image:
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var red := Color(0.55, 0.2, 0.18)
	var cream := Color(0.92, 0.84, 0.68)
	var navy := Color(0.18, 0.22, 0.36)
	var gold := Color(0.85, 0.62, 0.28)
	var sage := Color(0.52, 0.6, 0.48)
	for y in size:
		for x in size:
			var u := absf(x - size * 0.5) / (size * 0.5)
			var v := absf(y - size * 0.5) / (size * 0.5)
			var edge := maxf(u, v)
			var color := red
			if edge > 0.94:
				color = cream
			elif edge > 0.88:
				color = navy
			elif edge > 0.84:
				color = gold if (x / 4 + y / 4) % 2 == 0 else navy
			elif edge > 0.8:
				color = cream
			else:
				var d := u + v
				if d < 0.35:
					color = gold if d > 0.28 else navy
				elif d < 0.42:
					color = cream
				elif absf(d - 0.62) < 0.03:
					color = sage
				elif ((x + y) % 12 < 2) and d > 0.5:
					color = red.darkened(0.2)
			# A little weave noise.
			var noise := absi(hash(Vector2i(x, y)) % 100) / 1000.0
			image.set_pixel(x, y, color.darkened(noise))
	return image

class_name RoomDressing
## Lived-in detail for every room, built by room_builder after the walls
## (and rebuilt with them). Pure decoration: no collision, nothing to click,
## so placing furniture is never blocked; anything that lands on a piece of
## furniture the player placed is removed a moment later (prune).
##   every closed room   wooden wainscoting with a chair rail on all four
##                       walls (cut away with its wall), botanical prints
##                       between the windows
##   front office        corners of books, candles, spare jars, terracotta
##                       pots, a stack of crates by the door
##   nursery             a glass conservatory: species potting benches
##                       (PlantLayout), tiered stands with rows of
##                       terracotta and ceramic pots,
##                       watering cans, bags of enchanted soil, vines
##                       trailing down the glass, warm sunbeams
##   client job sites    the room itself stays free for the player's work;
##                       outdoor ones get a garden around them: mossy
##                       boulders, gnarled trees, a glowing mushroom ring,
##                       a signpost, a foraging table and fireflies
## Repeated small things (books, pots, leaves, stones) are MultiMeshes:
## a handful of draw calls per room, smooth on gl_compatibility.

const WAINSCOT := 1.0
const FRAME_ART := preload("res://shaders/frame_art.gdshader")
const MAGIC_FLORA := ["res://scenes/plants/neon_flytrap.tscn", "res://scenes/plants/crystal_mushroom.tscn",
	"res://scenes/plants/volatile_herb.tscn", "res://scenes/plants/moon_flower.tscn"]

static var _materials := {}
## Switch for performance comparisons (tests).
static var enabled := true


## Builds the dressing of the room `builder` has just built.
static func dress(builder: Node3D, role: String) -> void:
	if not enabled:
		return
	var root := Node3D.new()
	root.name = "Dressing"
	builder.add_child(root)
	var type: String = builder.zone_type
	var rng := RandomNumberGenerator.new()
	rng.seed = int(builder.width * 100.0 + builder.depth * 7.0) + type.hash()
	if type == "loft":
		_wainscoting(builder, root)
		_prints(builder, root, rng)
		_sconces(builder, root)
		if role == "office":
			_office_corners(builder, root, rng)
			_owl_perch(builder, root)
	elif type == "greenhouse":
		_conservatory(builder, root, rng)
	if type in ["loft", "greenhouse"]:
		_ceiling_lanterns(builder, root)
		_floating_candles(builder, root, rng)
		if role in ["office", "nursery"]:
			_connecting_door(builder, root, "nursery" if role == "office" else "office")
	elif type in ["rooftop", "patio"]:
		_garden_surroundings(builder, root, rng, type)
	# Two frames later the player's furniture is in place: clear what overlaps it.
	_prune_later(builder, root)


# ------------------------------------------------------------- helpers ----

static func _mat(color: Color, roughness := 0.7, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [color.to_html(), roughness, metallic]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = roughness
		material.metallic = metallic
		_materials[key] = material
	return _materials[key]


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "glow/%s/%s" % [color.to_html(), energy]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
		_materials[key] = material
	return _materials[key]


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, yaw := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	mesh.rotation.y = yaw
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func _cyl(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 12
	mesh.mesh = cylinder
	mesh.material_override = material
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material, squash := Vector3.ONE) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 6
	mesh.mesh = sphere
	mesh.material_override = material
	mesh.position = at
	mesh.scale = squash
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


## Many copies of one mesh in one draw call, each with its own colour.
static func _many(parent: Node3D, mesh: Mesh, transforms: Array, colors: Array, roughness := 0.7) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
		multi.set_instance_color(i, colors[i % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _box_mesh(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


## Marks a decoration to remove if furniture ends up within `radius` of it.
static func _avoid(node: Node3D, radius: float) -> void:
	node.set_meta("avoid_radius", radius)


static func _prune_later(builder: Node3D, root: Node3D) -> void:
	var tree := builder.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(root):
		return
	var furniture := []
	for node in tree.get_nodes_in_group("draggable"):
		if node is Node3D and node.is_inside_tree() and not root.is_ancestor_of(node):
			furniture.append(node.global_position)
	for node in root.get_children():
		if not node.has_meta("avoid_radius"):
			continue
		var radius: float = node.get_meta("avoid_radius")
		var here := Vector2(node.global_position.x, node.global_position.z)
		for at in furniture:
			if here.distance_to(Vector2(at.x, at.z)) < radius:
				node.queue_free()
				break


## Free stretches along a wall (between windows and the door): [from, to].
static func _wall_gaps(builder: Node3D, wall: int) -> Array:
	var start: float = builder.x_min if wall % 2 == 0 else builder.z_min
	var end: float = builder.x_max() if wall % 2 == 0 else builder.z_max()
	var blocked := []
	for window in builder.windows:
		if int(window.wall) == wall:
			blocked.append([float(window.along) - window.size.x * 0.5 - 0.12, float(window.along) + window.size.x * 0.5 + 0.12])
	if wall == 1 and not builder.door.is_empty():
		blocked.append([float(builder.door.along) - 0.75, float(builder.door.along) + 0.75])
	blocked.sort_custom(func(a, b): return a[0] < b[0])
	var gaps := []
	var cursor := start + 0.2
	for span in blocked:
		if span[0] - cursor > 0.3:
			gaps.append([cursor, span[0]])
		cursor = maxf(cursor, span[1])
	if end - 0.2 - cursor > 0.3:
		gaps.append([cursor, end - 0.2])
	return gaps


## A point on the inner face of a wall, `inset` metres into the room.
static func _on_wall(builder: Node3D, wall: int, along: float, height: float, inset: float) -> Vector3:
	match wall:
		0:
			return Vector3(along, height, builder.z_min + inset)
		1:
			return Vector3(builder.x_min + inset, height, along)
		2:
			return Vector3(along, height, builder.z_max() - inset)
		_:
			return Vector3(builder.x_max() - inset, height, along)


## Rotation that makes a flat thing hang on that wall, facing the room.
static func _wall_yaw(wall: int) -> float:
	return [0.0, PI * 0.5, PI, -PI * 0.5][wall]


# --------------------------------------------------------- architecture ----

## Wooden panelling up to a chair rail, along every wall, skipping the
## windows and the door. Each wall's panels are cut away with it.
static func _wainscoting(builder: Node3D, root: Node3D) -> void:
	var panel := _mat(Color(0.5, 0.34, 0.22), 0.65)
	var rail := _mat(Color(0.36, 0.23, 0.14), 0.5)
	var groove := _mat(Color(0.42, 0.28, 0.18), 0.7)
	for wall in 4:
		for gap in _wall_gaps(builder, wall):
			var length: float = gap[1] - gap[0]
			var mid: float = (gap[0] + gap[1]) * 0.5
			var size := Vector3(length, WAINSCOT, 0.03) if wall % 2 == 0 else Vector3(0.03, WAINSCOT, length)
			var rail_size := Vector3(length, 0.06, 0.06) if wall % 2 == 0 else Vector3(0.06, 0.06, length)
			var parts := [
				_box(root, size, _on_wall(builder, wall, mid, WAINSCOT * 0.5, 0.016), panel),
				_box(root, rail_size, _on_wall(builder, wall, mid, WAINSCOT + 0.03, 0.03), rail),
			]
			# Vertical grooves every 45 cm.
			var u: float = gap[0] + 0.22
			while u < gap[1] - 0.1:
				var groove_size := Vector3(0.025, WAINSCOT - 0.12, 0.012) if wall % 2 == 0 else Vector3(0.012, WAINSCOT - 0.12, 0.025)
				parts.append(_box(root, groove_size, _on_wall(builder, wall, u, WAINSCOT * 0.5, 0.036), groove))
				u += 0.45
			for part in parts:
				builder.follow_wall(part, wall)


## Framed botanical prints between the windows of the back and left walls.
static func _prints(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var frame := _mat(Color(0.25, 0.17, 0.11), 0.5)
	var gold := _mat(Color(0.82, 0.64, 0.32), 0.35, 0.8)
	var arts := [1, 1, 0, 4, 2, 3]
	var k := 0
	for wall in [0, 1]:
		for gap in _wall_gaps(builder, wall):
			var length: float = gap[1] - gap[0]
			if length < 0.9:
				continue
			var count := clampi(int(length / 1.5), 1, 4)
			for i in count:
				var along: float = gap[0] + length * (i + 0.5) / count
				var size := Vector2(rng.randf_range(0.45, 0.6), rng.randf_range(0.6, 0.8))
				var node := Node3D.new()
				node.position = _on_wall(builder, wall, along, 1.75, 0.03)
				node.rotation.y = _wall_yaw(wall)
				root.add_child(node)
				_box(node, Vector3(size.x + 0.08, size.y + 0.08, 0.03), Vector3.ZERO, gold if k % 3 == 0 else frame)
				var canvas := MeshInstance3D.new()
				var quad := QuadMesh.new()
				quad.size = size
				var art := ShaderMaterial.new()
				art.shader = FRAME_ART
				art.set_shader_parameter("art", arts[k % arts.size()])
				quad.material = art
				canvas.mesh = quad
				canvas.position = Vector3(0, 0, 0.017)
				node.add_child(canvas)
				_avoid(node, 0.55)
				builder.follow_wall(node, wall)
				k += 1


# ------------------------------------------------------ indoor lighting ----

## Copper lanterns hanging from the ceiling on chains, one every ~4.5 m,
## each with a warm light (no shadows: cheap on gl_compatibility). Faded
## when the camera comes close, so they never block the view.
static func _ceiling_lanterns(builder: Node3D, root: Node3D) -> void:
	var copper := _mat(Color(0.75, 0.45, 0.25), 0.35, 0.85)
	var chain := _mat(Color(0.25, 0.2, 0.16), 0.5, 0.6)
	var flame := _glow(Color(1.0, 0.75, 0.4), 2.6)
	var across := maxi(1, int(round(builder.width / 4.5)))
	var deep := maxi(1, int(round(builder.depth / 4.5)))
	var count := 0
	for i in across:
		for j in deep:
			if count >= 6:
				break
			var at := Vector3(builder.x_min + builder.width * (i + 0.5) / across, 0, builder.z_min + builder.depth * (j + 0.5) / deep)
			var lantern := Node3D.new()
			lantern.name = "CeilingLantern"
			lantern.position = Vector3(at.x, 3.6, at.z)
			root.add_child(lantern)
			_cyl(lantern, 0.012, 0.012, 0.55, Vector3(0, -0.28, 0), chain)
			_cyl(lantern, 0.05, 0.16, 0.1, Vector3(0, -0.6, 0), copper)
			_cyl(lantern, 0.13, 0.13, 0.3, Vector3(0, -0.8, 0), flame)
			for k in 4:
				var bar := _box(lantern, Vector3(0.02, 0.32, 0.02), Vector3(cos(k * PI * 0.5) * 0.135, -0.8, sin(k * PI * 0.5) * 0.135), copper)
				bar.rotation.y = k * PI * 0.5
			_cyl(lantern, 0.15, 0.08, 0.06, Vector3(0, -0.98, 0), copper)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.76, 0.48)
			light.light_energy = 0.7
			light.omni_range = 5.5
			light.omni_attenuation = 1.2
			light.position = Vector3(0, -0.8, 0)
			lantern.add_child(light)
			JungleDecor.fade_near_camera(lantern)
			count += 1


## Enchanted candles floating under the rafters, each bobbing at its own
## pace (no lights of their own: their glow is emission, cheap).
static func _floating_candles(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var wax := _mat(Color(0.97, 0.94, 0.86), 0.8)
	var flame := _glow(Color(1.0, 0.75, 0.35), 3.2)
	var count := clampi(int(builder.width * builder.depth / 9.0), 6, 16)
	for i in count:
		var candle := Node3D.new()
		candle.name = "FloatingCandle"
		candle.position = Vector3(rng.randf_range(builder.x_min + 1.0, builder.x_max() - 1.0), rng.randf_range(2.2, 2.55),
			rng.randf_range(builder.z_min + 1.0, builder.z_max() - 1.0))
		root.add_child(candle)
		var tall := rng.randf_range(0.14, 0.24)
		_cyl(candle, 0.028, 0.03, tall, Vector3(0, tall * 0.5, 0), wax)
		_cyl(candle, 0.034, 0.034, 0.012, Vector3(0, tall - 0.01, 0), wax)
		_sphere(candle, 0.016, Vector3(0, tall + 0.03, 0), flame, Vector3(1, 1.9, 1))
		var bob := candle.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var drift := rng.randf_range(0.05, 0.1)
		bob.tween_property(candle, "position:y", candle.position.y + drift, rng.randf_range(1.6, 2.6))
		bob.tween_property(candle, "position:y", candle.position.y, rng.randf_range(1.6, 2.6))
		JungleDecor.fade_near_camera(candle)


## Brass wall sconces with a glowing candle-bulb, on the back and left
## walls between the windows (every other one casts light).
static func _sconces(builder: Node3D, root: Node3D) -> void:
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var bulb := _glow(Color(1.0, 0.8, 0.5), 2.4)
	var k := 0
	for wall in [0, 1]:
		for gap in _wall_gaps(builder, wall):
			if gap[1] - gap[0] < 0.6:
				continue
			for along in [gap[0] + 0.25, gap[1] - 0.25]:
				var sconce := Node3D.new()
				sconce.position = _on_wall(builder, wall, along, 2.3, 0.0)
				sconce.rotation.y = _wall_yaw(wall)
				root.add_child(sconce)
				_box(sconce, Vector3(0.1, 0.18, 0.03), Vector3(0, 0, 0.015), brass)
				var arm := _box(sconce, Vector3(0.03, 0.03, 0.16), Vector3(0, -0.02, 0.09), brass)
				arm.rotation.x = -0.4
				_cyl(sconce, 0.05, 0.035, 0.05, Vector3(0, 0.03, 0.17), brass)
				_sphere(sconce, 0.045, Vector3(0, 0.09, 0.17), bulb, Vector3(1, 1.4, 1))
				if k % 2 == 0 and k < 8:
					var light := OmniLight3D.new()
					light.light_color = Color(1.0, 0.78, 0.5)
					light.light_energy = 0.6
					light.omni_range = 2.6
					light.position = Vector3(0, 0.1, 0.3)
					sconce.add_child(light)
				k += 1


## A panelled wooden door with a glowing transom in the back (or left)
## wall, leading to the other room (office <-> nursery). Click it to go there.
static func _connecting_door(builder: Node3D, root: Node3D, to_role: String) -> void:
	var wood := _mat(Color(0.45, 0.29, 0.17), 0.7)
	var frame := _mat(Color(0.3, 0.19, 0.11), 0.6)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	# In the widest free stretch of the back wall (seen from the camera),
	# else of the left wall.
	var wall := 0
	var best := []
	for candidate in [0, 1]:
		for gap in _wall_gaps(builder, candidate):
			if gap[1] - gap[0] >= 1.5 and (best.is_empty() or gap[1] - gap[0] > best[1] - best[0]):
				best = gap
				wall = candidate
		if not best.is_empty():
			break
	if best.is_empty():
		return
	var along: float = (best[0] + best[1]) * 0.5
	var door := StaticBody3D.new()
	door.set_script(preload("res://scripts/objects/room_door.gd"))
	door.role = to_role
	door.name = "RoomDoor"
	door.collision_layer = 2
	door.collision_mask = 0
	door.position = _on_wall(builder, wall, along, 0.0, 0.03)
	door.rotation.y = _wall_yaw(wall)
	root.add_child(door)
	# Frame and arched transom (stained glass).
	_box(door, Vector3(1.3, 0.12, 0.08), Vector3(0, 2.62, 0.02), frame)
	for x in [-0.6, 0.6]:
		_box(door, Vector3(0.1, 2.62, 0.08), Vector3(x, 1.31, 0.02), frame)
	var arch := _box(door, Vector3(1.1, 0.4, 0.02), Vector3(0, 2.4, 0.0), _glow(Color(1.0, 0.8, 0.45), 1.2))
	arch.scale = Vector3(1, 1, 1)
	# The leaf, hinged on its left edge.
	var leaf := Node3D.new()
	leaf.position = Vector3(-0.55, 0, 0.03)
	door.add_child(leaf)
	door.leaf = leaf
	_box(leaf, Vector3(1.1, 2.18, 0.05), Vector3(0.55, 1.09, 0), wood)
	for y in [0.55, 1.5]:
		_box(leaf, Vector3(0.82, 0.7, 0.02), Vector3(0.55, y, 0.03), frame)
	_sphere(leaf, 0.035, Vector3(0.98, 1.05, 0.06), brass)
	# Its sign.
	var sign := Label3D.new()
	sign.text = TranslationServer.translate("Pépinière") if to_role == "nursery" else TranslationServer.translate("Bureau d'accueil")
	sign.font_size = 40
	sign.pixel_size = 0.004
	sign.modulate = Color(1.0, 0.92, 0.7)
	sign.outline_size = 8
	sign.outline_modulate = Color(0.25, 0.15, 0.08)
	sign.position = Vector3(0, 2.85, 0.06)
	door.add_child(sign)
	# Click zone.
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 2.6, 0.3)
	shape.shape = box
	shape.position = Vector3(0, 1.3, 0.1)
	door.add_child(shape)
	_avoid(door, 0.0)


# --------------------------------------------------------------- office ----

## The post owl's perch, beside a window of the left wall.
static func _owl_perch(builder: Node3D, root: Node3D) -> void:
	var along: float = builder.z_min + 1.4
	for window in builder.windows:
		if int(window.wall) == 1:
			along = float(window.along) + float(window.size.x) * 0.5 + 0.45
			break
	var perch := StaticBody3D.new()
	perch.name = "OwlPerch"
	perch.set_script(preload("res://scripts/objects/owl_perch.gd"))
	perch.position = _on_wall(builder, 1, along, 0.0, 0.55)
	perch.rotation.y = _wall_yaw(1)
	root.add_child(perch)
	_avoid(perch, 0.5)

## The back corners and the wall by the door: book stacks, a candle, jars,
## terracotta pots with a sprig, and crates by the entrance.
static func _office_corners(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var spots := [
		Vector3(builder.x_min + 0.45, 0, builder.z_min + 0.45),
		Vector3(builder.x_max() - 0.5, 0, builder.z_min + 0.45),
		Vector3(builder.x_min + 0.45, 0, builder.z_max() - 2.2),
	]
	for spot in spots:
		var corner := Node3D.new()
		corner.position = spot
		root.add_child(corner)
		_avoid(corner, 0.7)
		_books(corner, Vector3(0, 0, 0), rng, rng.randi_range(5, 8))
		_books(corner, Vector3(0.35, 0, 0.1), rng, rng.randi_range(3, 5))
		_candle(corner, Vector3(0.02, 0.09 * 5 + 0.02, 0.0))
		_jars(corner, Vector3(-0.05, 0, 0.38), rng)
		_pot(corner, Vector3(0.4, 0, 0.45), rng.randf_range(0.12, 0.16), rng)
	# Crates by the door, one with jars in it.
	if not builder.door.is_empty():
		var crates := Node3D.new()
		crates.position = Vector3(builder.x_min + 0.4, 0, float(builder.door.along) - 1.2)
		root.add_child(crates)
		_avoid(crates, 0.6)
		var wood := _mat(Color(0.62, 0.45, 0.28), 0.85)
		_box(crates, Vector3(0.45, 0.32, 0.4), Vector3(0, 0.16, 0), wood, 0.1)
		_box(crates, Vector3(0.4, 0.28, 0.36), Vector3(0.02, 0.46, 0.0), wood, -0.15)
		_jars(crates, Vector3(0.0, 0.6, 0.0), rng)


static func _books(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, count: int) -> void:
	var transforms := []
	var y := 0.0
	for i in count:
		var thick := rng.randf_range(0.04, 0.07)
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)).scaled(Vector3(rng.randf_range(0.85, 1.1), thick / 0.05, rng.randf_range(0.85, 1.05))),
			at + Vector3(rng.randf_range(-0.02, 0.02), y + thick * 0.5, rng.randf_range(-0.02, 0.02)))
		transforms.append(t)
		y += thick
	_many(parent, _box_mesh(Vector3(0.26, 0.05, 0.19)), transforms,
		[Color(0.5, 0.15, 0.18), Color(0.18, 0.3, 0.45), Color(0.3, 0.42, 0.25), Color(0.55, 0.38, 0.16), Color(0.32, 0.18, 0.42), Color(0.75, 0.68, 0.55)])


static func _candle(parent: Node3D, at: Vector3) -> void:
	_cyl(parent, 0.025, 0.028, 0.12, at + Vector3(0, 0.06, 0), _mat(Color(0.96, 0.93, 0.86), 0.8))
	var flame := _sphere(parent, 0.014, at + Vector3(0, 0.14, 0), _glow(Color(1.0, 0.72, 0.3), 3.0), Vector3(1, 1.8, 1))
	var flicker := flame.create_tween().set_loops()
	flicker.tween_property(flame, "scale:y", 2.2, 0.16)
	flicker.tween_property(flame, "scale:y", 1.5, 0.13)


## A cluster of glass jars with coloured contents.
static func _jars(parent: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var contents := [Color(0.55, 0.85, 0.4), Color(0.95, 0.6, 0.3), Color(0.6, 0.45, 0.85), Color(0.9, 0.85, 0.55)]
	for i in 3:
		var offset := Vector3(cos(i * 2.1) * 0.08, 0, sin(i * 2.1) * 0.08)
		var tall := rng.randf_range(0.1, 0.16)
		_cyl(parent, 0.04, 0.04, tall * 0.7, at + offset + Vector3(0, tall * 0.35, 0), _mat(contents[(i + rng.randi()) % contents.size()], 0.6))
		_cyl(parent, 0.045, 0.045, tall, at + offset + Vector3(0, tall * 0.5, 0), glass)
		_cyl(parent, 0.03, 0.03, 0.025, at + offset + Vector3(0, tall + 0.012, 0), _mat(Color(0.55, 0.38, 0.22), 0.8))


## A terracotta pot with a little leafy sprig.
static func _pot(parent: Node3D, at: Vector3, radius: float, rng: RandomNumberGenerator, ceramic := false) -> void:
	var clay := _mat(Color(0.78, 0.43, 0.28), 0.9) if not ceramic else _mat([Color(0.85, 0.88, 0.9), Color(0.35, 0.5, 0.62), Color(0.9, 0.8, 0.6)][rng.randi() % 3], 0.35)
	_cyl(parent, radius, radius * 0.75, radius * 1.4, at + Vector3(0, radius * 0.7, 0), clay)
	_cyl(parent, radius * 1.08, radius * 1.08, radius * 0.25, at + Vector3(0, radius * 1.4, 0), clay)
	var leaf := _mat(Color(0.3, 0.55, 0.3).lerp(Color(0.45, 0.68, 0.35), rng.randf()), 0.6)
	for i in 4:
		var angle := i * TAU / 4.0 + rng.randf() * 0.5
		_sphere(parent, radius * 0.75, at + Vector3(cos(angle) * radius * 0.45, radius * 1.9 + i * 0.02, sin(angle) * radius * 0.45), leaf, Vector3(1.0, 0.45, 1.6))


# ---------------------------------------------------------------- nursery ----

## The glass conservatory: tiered plant tables along the back and left
## walls, crowded with pots and glowing magical flora; watering cans and
## bags of enchanted soil underneath; vines trailing down the glass;
## warm sunbeams slanting in.
static func _conservatory(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var wood := _mat(Color(0.55, 0.38, 0.24), 0.8)
	var dark := _mat(Color(0.38, 0.25, 0.15), 0.8)
	var pot := CylinderMesh.new()
	pot.top_radius = 0.075
	pot.bottom_radius = 0.055
	pot.height = 0.14
	pot.radial_segments = 10
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 8
	leaf.rings = 4
	for wall in [1]:
		var start: float = (builder.x_min if wall == 0 else builder.z_min) + 0.6
		var end: float = (builder.x_max() if wall == 0 else builder.z_max()) - 0.6
		var along := start
		while along + 1.8 <= end:
			var stand := Node3D.new()
			stand.position = _on_wall(builder, wall, along + 0.9, 0.0, 0.45)
			stand.rotation.y = _wall_yaw(wall)
			root.add_child(stand)
			_avoid(stand, 1.0)
			var pot_transforms := []
			var leaf_transforms := []
			# Three tiers stepping back to the glass.
			for tier in 3:
				var h := 0.35 + tier * 0.3
				var z := 0.2 - tier * 0.22
				_box(stand, Vector3(1.7, 0.04, 0.22), Vector3(0, h, z), wood)
				for x in [-0.8, 0.8]:
					_box(stand, Vector3(0.04, h, 0.04), Vector3(x, h * 0.5, z + 0.08), dark)
				# Pots along the tier (one MultiMesh for all of them).
				var n := 5
				for i in n:
					var x := -0.68 + i * 0.34 + rng.randf_range(-0.03, 0.03)
					var local := Vector3(x, h + 0.02, z)
					pot_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)), local + Vector3(0, 0.07, 0)))
					for k in 3:
						var angle := k * TAU / 3.0 + rng.randf()
						leaf_transforms.append(Transform3D(
							Basis(Vector3.UP, angle).scaled(Vector3(0.06, 0.035, 0.1) * rng.randf_range(0.8, 1.3)),
							local + Vector3(cos(angle) * 0.04, 0.17 + k * 0.015, sin(angle) * 0.04)))
			# Pots (terracotta and ceramic) and their leaves: two draw calls a stand.
			_many(stand, pot, pot_transforms,
				[Color(0.78, 0.43, 0.28), Color(0.72, 0.38, 0.25), Color(0.85, 0.88, 0.9), Color(0.35, 0.5, 0.62), Color(0.82, 0.5, 0.33)], 0.85)
			_many(stand, leaf, leaf_transforms, [Color(0.3, 0.55, 0.3), Color(0.4, 0.66, 0.35), Color(0.24, 0.48, 0.32), Color(0.5, 0.7, 0.4)], 0.6)
			along += 2.1
	# The species potting benches (back wall, right wall, centre island):
	# the real magical plants stand on them (PlantLayout).
	PlantLayout.build_benches(builder, root, rng)
	# Watering cans and bags of enchanted soil along the front of the stands.
	var tin := _mat(Color(0.45, 0.6, 0.55), 0.35, 0.6)
	var sack := _mat(Color(0.7, 0.58, 0.4), 0.95)
	var cans := [Vector3(builder.x_min + 1.05, 0, builder.z_min + 1.35), Vector3(builder.x_min + 1.05, 0, builder.z_min + 3.3)]
	for at in cans:
		var can := Node3D.new()
		can.position = at
		can.rotation.y = rng.randf() * TAU
		root.add_child(can)
		_avoid(can, 0.45)
		_cyl(can, 0.09, 0.1, 0.2, Vector3(0, 0.1, 0), tin)
		var spout := _cyl(can, 0.012, 0.02, 0.26, Vector3(0.14, 0.18, 0), tin)
		spout.rotation.z = -0.9
		var handle := _box(can, Vector3(0.02, 0.02, 0.16), Vector3(-0.02, 0.24, 0), tin)
		handle.rotation.x = PI * 0.5
	for i in 2:
		var bag := Node3D.new()
		bag.position = Vector3(builder.x_max() - 0.5, 0, builder.z_max() - 0.6 - i * 0.55)
		bag.rotation.y = rng.randf_range(-0.3, 0.3)
		root.add_child(bag)
		_avoid(bag, 0.4)
		_box(bag, Vector3(0.42, 0.5, 0.26), Vector3(0, 0.25, 0), sack)
		_box(bag, Vector3(0.3, 0.12, 0.27), Vector3(0, 0.3, 0.001), _glow(Color(0.55, 1.0, 0.6), 0.9))
		_sphere(bag, 0.16, Vector3(0, 0.5, 0), sack, Vector3(1.2, 0.5, 0.8))
	# Vines hanging from every rafter.
	_hanging_vines(builder, root, rng)
	# Warm sunbeams through the glass roof.
	var shaft := StandardMaterial3D.new()
	shaft.albedo_color = Color(1.0, 0.85, 0.55, 0.07)
	shaft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in 3:
		var beam := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, 4.2)
		beam.mesh = quad
		beam.material_override = shaft
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(builder.x_min + builder.width * (0.25 + i * 0.25), 1.8, builder.z_min + builder.depth * 0.45)
		beam.rotation = Vector3(0, 0.5, 0.35)
		root.add_child(beam)
	root.add_child(MagicSparkles.make(Vector3(builder.width * 0.8, 1.5, builder.depth * 0.6),
		Vector3(builder.x_min + builder.width * 0.5, 1.6, builder.z_min + builder.depth * 0.5), 18))


static func _lift(transforms: Array, dy: float) -> Array:
	var out := []
	for t in transforms:
		out.append(Transform3D(t.basis, t.origin + Vector3(0, dy, 0)))
	return out


## Strands of leaves trailing down the glass from the top rails of the
## back and left walls (one MultiMesh).
static func _hanging_vines(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var transforms := []
	for wall in [0, 1]:
		var start: float = builder.x_min if wall == 0 else builder.z_min
		var end: float = builder.x_max() if wall == 0 else builder.z_max()
		var along := start + 0.3
		while along < end - 0.3:
			var length := rng.randi_range(6, 16)
			for k in length:
				var at := _on_wall(builder, wall, along + sin(k * 0.8) * 0.04, 3.5 - k * 0.075, 0.12)
				transforms.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(0.045, 0.016, 0.065)), at))
			along += rng.randf_range(0.35, 0.8)
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 6
	leaf.rings = 3
	_many(root, leaf, transforms, [Color(0.32, 0.56, 0.3), Color(0.44, 0.66, 0.36), Color(0.28, 0.5, 0.34)], 0.6)


# ---------------------------------------------------- outdoor job sites ----

## Around an open-air job site (outside its floor, so the site stays free):
## mossy boulders, gnarled old trees, a ring of glowing mushrooms, a
## wooden signpost, a foraging table and fireflies.
static func _garden_surroundings(builder: Node3D, root: Node3D, rng: RandomNumberGenerator, type: String) -> void:
	var x0: float = builder.x_min
	var z0: float = builder.z_min
	var x1: float = builder.x_max()
	var z1: float = builder.z_max()
	var stone := SphereMesh.new()
	stone.radius = 1.0
	stone.height = 2.0
	stone.radial_segments = 8
	stone.rings = 5
	var boulders := []
	var moss := []
	for i in 9:
		var on_left := i % 2 == 0
		var at := Vector3(x0 - rng.randf_range(0.8, 2.2), 0, rng.randf_range(z0, z1)) if on_left else Vector3(rng.randf_range(x0, x1), 0, z0 - rng.randf_range(0.8, 2.2))
		var size := rng.randf_range(0.25, 0.6)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.3, size * 0.75, size))
		boulders.append(Transform3D(basis, at + Vector3(0, size * 0.35, 0)))
		moss.append(Transform3D(basis.scaled(Vector3(1.02, 0.4, 1.02)), at + Vector3(0, size * 0.75, 0)))
	_many(root, stone, boulders, [Color(0.5, 0.5, 0.48), Color(0.42, 0.43, 0.42), Color(0.56, 0.54, 0.5)], 0.95)
	_many(root, stone, moss, [Color(0.3, 0.48, 0.25), Color(0.36, 0.55, 0.28)], 1.0)
	# Gnarled old trees at the back corners.
	var bark := _mat(Color(0.33, 0.24, 0.17), 0.95)
	var crown := _mat(Color(0.27, 0.45, 0.27), 0.8)
	for at in [Vector3(x0 - 2.0, 0, z0 - 1.6), Vector3(x0 - 2.6, 0, z0 + 2.5), Vector3(x0 + 2.2, 0, z0 - 2.4)]:
		var tree := Node3D.new()
		tree.position = at
		tree.rotation.y = rng.randf() * TAU
		root.add_child(tree)
		var trunk := _cyl(tree, 0.16, 0.3, 2.2, Vector3(0, 1.1, 0), bark)
		trunk.rotation.z = rng.randf_range(-0.15, 0.15)
		for b in 3:
			var branch := _cyl(tree, 0.05, 0.1, 1.1, Vector3(0, 1.6 + b * 0.25, 0), bark)
			branch.rotation = Vector3(rng.randf_range(-0.9, 0.9), b * 2.1, rng.randf_range(0.6, 1.0))
		for c in 4:
			_sphere(tree, rng.randf_range(0.6, 0.9), Vector3(rng.randf_range(-0.6, 0.6), 2.5 + rng.randf_range(0.0, 0.5), rng.randf_range(-0.6, 0.6)), crown, Vector3(1.2, 0.8, 1.2))
		for r in 3:
			var root_part := _cyl(tree, 0.03, 0.09, 0.6, Vector3(cos(r * 2.1) * 0.3, 0.08, sin(r * 2.1) * 0.3), bark)
			root_part.rotation = Vector3(0, -r * 2.1, PI * 0.42)
	# A fairy ring of glowing mushrooms.
	var ring_center := Vector3(x0 - 1.4, 0, z1 - 1.2)
	var caps := [_glow(Color(0.45, 0.85, 1.0), 1.4), _glow(Color(0.9, 0.5, 1.0), 1.2)]
	var stem := _mat(Color(0.92, 0.9, 0.82), 0.8)
	for i in 10:
		var angle := i * TAU / 10.0
		var at := ring_center + Vector3(cos(angle) * 0.7, 0, sin(angle) * 0.7)
		var tall := rng.randf_range(0.08, 0.16)
		_cyl(root, 0.015, 0.02, tall, at + Vector3(0, tall * 0.5, 0), stem)
		_sphere(root, rng.randf_range(0.04, 0.06), at + Vector3(0, tall, 0), caps[i % 2], Vector3(1.0, 0.55, 1.0))
	# Wooden signpost.
	var wood := _mat(Color(0.5, 0.35, 0.22), 0.85)
	var post := Vector3(x0 - 0.7, 0, z1 + 0.4)
	_box(root, Vector3(0.08, 1.4, 0.08), post + Vector3(0, 0.7, 0), wood)
	for i in 2:
		var arrow := _box(root, Vector3(0.6, 0.14, 0.03), post + Vector3(0.18 if i == 0 else -0.18, 1.15 - i * 0.22, 0), wood)
		arrow.rotation.y = 0.3 if i == 0 else -0.5
	# Foraging camp table with a basket and jars.
	var camp := Node3D.new()
	camp.position = Vector3(x1 + 1.3, 0, z0 + 0.9)
	camp.rotation.y = -0.4
	root.add_child(camp)
	_box(camp, Vector3(1.0, 0.05, 0.55), Vector3(0, 0.72, 0), wood)
	for x in [-0.42, 0.42]:
		for z in [-0.22, 0.22]:
			_box(camp, Vector3(0.05, 0.72, 0.05), Vector3(x, 0.36, z), wood)
	_cyl(camp, 0.16, 0.12, 0.13, Vector3(-0.2, 0.81, 0), _mat(Color(0.72, 0.55, 0.3), 0.9))
	for i in 5:
		_sphere(camp, 0.035, Vector3(-0.2 + randf_range(-0.07, 0.07), 0.88, randf_range(-0.07, 0.07)), caps[i % 2])
	_jars(camp, Vector3(0.25, 0.745, 0), rng)
	# Fireflies drifting around the site.
	root.add_child(_fireflies(Vector3(builder.width + 4.0, 2.0, builder.depth + 4.0),
		Vector3((x0 + x1) * 0.5, 1.2, (z0 + z1) * 0.5)))


static func _fireflies(extent: Vector3, at: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "Fireflies"
	particles.amount = 40
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.position = at
	particles.visibility_aabb = AABB(-extent * 0.6, extent * 1.2)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extent * 0.5
	process.gravity = Vector3.ZERO
	process.direction = Vector3(0, 1, 0)
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.2
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	particles.process_material = process
	var dot := SphereMesh.new()
	dot.radius = 0.025
	dot.height = 0.05
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = _glow(Color(1.0, 0.92, 0.45), 4.0)
	particles.draw_pass_1 = dot
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles

extends StaticBody3D
## The Elite Wizard's arcane counter: a dark carved lectern holding a
## floating grimoire, a crystal ball, a rack of bubbling vials, and a glowing
## rune circle on the floor in front. The wizard stands behind it
## (wizard_transform) and magical customers come to its front
## (customer_spot). The front faces +Z.
## Around it, the Elite Wizard's sanctum (_sanctum): a towering dark-wood
## bookcase of leather grimoires behind him, a potion rack of glowing vials,
## a celestial star-globe, a barrel of scrolls and an arcane rune rug.
## Decoration only (no collision), so it never gets in the way.

const WIZARD := Vector3(0, 0, -0.55)
const CUSTOMER := Vector3(0, 0, 0.95)
const CURIO := Vector3(0.35, 0.92, 0.05)
const BREW_IDLE := Color(0.35, 1.0, 0.45)

var _brew_material: StandardMaterial3D
var _brew_at := Vector3(1.05, 0.6, -0.25)


func _ready() -> void:
	add_to_group("cauldron")
	var ebony := _mat(Color(0.18, 0.11, 0.14), 0.35, 0.0)
	var violet := _mat(Color(0.34, 0.22, 0.48), 0.6, 0.0)
	var brass := _mat(Color(0.86, 0.68, 0.34), 0.28, 0.9)
	# Carved counter: base, top, brass trim, star inlay.
	_box(Vector3(1.2, 0.85, 0.5), Vector3(0, 0.425, 0), ebony)
	_box(Vector3(1.3, 0.05, 0.6), Vector3(0, 0.875, 0), ebony)
	_box(Vector3(1.32, 0.015, 0.62), Vector3(0, 0.85, 0), brass)
	_box(Vector3(1.0, 0.5, 0.01), Vector3(0, 0.45, 0.255), violet)
	var star := _glow(Color(1.0, 0.85, 0.4), 1.2)
	for i in 5:
		var ray := _box(Vector3(0.02, 0.18, 0.005), Vector3(0, 0.45, 0.262), star)
		ray.rotation.z = i * PI / 5.0
	# Crystal ball on a brass stand.
	_cyl(0.05, 0.07, 0.04, Vector3(-0.4, 0.92, 0.0), brass)
	var orb := _glow(Color(0.55, 0.75, 1.0), 0.8)
	orb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb.albedo_color.a = 0.6
	_sphere(0.09, Vector3(-0.4, 1.03, 0.0), orb)
	var swirl := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	swirl.tween_property(orb, "emission_energy_multiplier", 2.0, 1.4)
	swirl.tween_property(orb, "emission_energy_multiplier", 0.6, 1.4)
	# Floating open grimoire with glowing pages.
	var book := Node3D.new()
	book.position = Vector3(0.0, 1.1, -0.05)
	add_child(book)
	var cover := _mat(Color(0.45, 0.12, 0.18), 0.5, 0.0)
	var pages := _glow(Color(1.0, 0.95, 0.8), 0.4)
	for side in [-1, 1]:
		var half := _box(Vector3(0.17, 0.012, 0.24), Vector3(side * 0.085, 0, 0), cover)
		half.rotation.z = side * -0.2
		half.reparent(book, false)
		var leaf := _box(Vector3(0.155, 0.02, 0.22), Vector3(side * 0.08, 0.012, 0), pages)
		leaf.rotation.z = side * -0.2
		leaf.reparent(book, false)
	var hover := book.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	hover.tween_property(book, "position:y", 1.16, 1.3)
	hover.tween_property(book, "position:y", 1.1, 1.3)
	book.add_child(MagicSparkles.make(Vector3(0.3, 0.2, 0.25), Vector3(0, 0.1, 0), 8))
	# Rack of bubbling vials.
	_box(Vector3(0.3, 0.03, 0.08), Vector3(0.4, 0.915, -0.15), ebony)
	var colors := [Color(0.35, 1.0, 0.3), Color(1.0, 0.45, 0.85), Color(0.35, 0.6, 1.0), Color(1.0, 0.78, 0.25), Color(0.4, 1.0, 0.95)]
	for i in colors.size():
		var liquid := _glow(colors[i], 1.0)
		var at := Vector3(0.28 + i * 0.06, 0.93, -0.15)
		_cyl(0.017, 0.017, 0.08, at + Vector3(0, 0.04, 0), liquid)
		var bubble := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bubble.tween_property(liquid, "emission_energy_multiplier", 1.8, 0.7 + i * 0.13)
		bubble.tween_property(liquid, "emission_energy_multiplier", 0.7, 0.7 + i * 0.13)
	add_child(MagicSparkles.make(Vector3(0.3, 0.15, 0.08), Vector3(0.4, 1.05, -0.15), 5))
	# Rune circle on the floor where the customers stand.
	var rune := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.46
	ring.rings = 32
	ring.ring_segments = 4
	rune.mesh = ring
	var rune_glow := _glow(Color(0.7, 0.55, 1.0), 1.0)
	rune_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune.material_override = rune_glow
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rune.scale = Vector3(1, 0.05, 1)
	rune.position = CUSTOMER + Vector3(0, 0.01, 0)
	add_child(rune)
	var spin := rune.create_tween().set_loops()
	spin.tween_property(rune, "rotation:y", TAU, 12.0).as_relative()
	_alchemy_corner(ebony, brass)
	_sanctum(ebony, brass)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 0.9, 0.6)
	shape.shape = box
	shape.position.y = 0.45
	add_child(shape)


## Soft white steam curling up from the cauldron.
func _steam(at: Vector3) -> GPUParticles3D:
	var steam := GPUParticles3D.new()
	steam.name = "Steam"
	steam.amount = 14
	steam.lifetime = 2.4
	steam.position = at
	steam.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.6), Vector3(1.2, 2.0, 1.2))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.16
	process.direction = Vector3.UP
	process.spread = 15.0
	process.initial_velocity_min = 0.18
	process.initial_velocity_max = 0.3
	process.gravity = Vector3(0, 0.05, 0)
	process.scale_min = 0.8
	process.scale_max = 1.6
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.3))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1, 0.0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = fade
	process.scale_curve = scale_curve
	steam.process_material = process
	var puff := SphereMesh.new()
	puff.radius = 0.06
	puff.height = 0.12
	puff.radial_segments = 8
	puff.rings = 4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 1.0, 0.94, 0.35)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = white
	steam.draw_pass_1 = puff
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return steam


## The sanctum around the counter (all in one "Sanctum" node).
func _sanctum(ebony: Material, brass: Material) -> void:
	var sanctum := Node3D.new()
	sanctum.name = "Sanctum"
	add_child(sanctum)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Towering bookcase behind the wizard, stuffed with leather grimoires.
	var case_at := Vector3(0, 0, -1.2)
	var dark := _mat(Color(0.16, 0.1, 0.08), 0.55, 0.0)
	_in(sanctum, _box(Vector3(1.7, 2.3, 0.05), case_at + Vector3(0, 1.15, -0.16), dark))
	for x in [-0.84, 0.84]:
		_in(sanctum, _box(Vector3(0.06, 2.3, 0.36), case_at + Vector3(x, 1.15, 0), dark))
	_in(sanctum, _box(Vector3(1.8, 0.08, 0.42), case_at + Vector3(0, 2.34, 0), dark))
	var books := []
	var colors := []
	for shelf in 5:
		var y := 0.12 + shelf * 0.44
		_in(sanctum, _box(Vector3(1.62, 0.035, 0.34), case_at + Vector3(0, y, 0), ebony))
		var x := -0.76
		while x < 0.72:
			var thick := rng.randf_range(0.04, 0.075)
			var tall := rng.randf_range(0.24, 0.34)
			var lean := 0.0 if rng.randf() > 0.12 else rng.randf_range(-0.25, 0.25)
			books.append(Transform3D(Basis(Vector3.FORWARD, lean).scaled(Vector3(thick, tall, rng.randf_range(0.2, 0.26))),
				case_at + Vector3(x + thick * 0.5, y + 0.02 + tall * 0.5, 0.02)))
			colors.append([Color(0.45, 0.12, 0.16), Color(0.18, 0.26, 0.42), Color(0.25, 0.38, 0.22), Color(0.5, 0.34, 0.14),
				Color(0.32, 0.16, 0.4), Color(0.6, 0.48, 0.3), Color(0.12, 0.12, 0.14)][rng.randi() % 7])
			x += thick + rng.randf_range(0.002, 0.012)
	_multi(sanctum, BoxMesh.new(), books, colors, false)
	# Potion rack: three shelves of glowing vials, to the right.
	var rack := Vector3(1.35, 0, -0.95)
	for shelf in 3:
		var y := 0.7 + shelf * 0.38
		_in(sanctum, _box(Vector3(0.6, 0.03, 0.18), rack + Vector3(0, y, 0), ebony))
	for x in [-0.29, 0.29]:
		_in(sanctum, _box(Vector3(0.03, 1.5, 0.18), rack + Vector3(x, 0.75, 0), ebony))
	var vials := []
	var hues := []
	for shelf in 3:
		for i in 6:
			vials.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.035, rng.randf_range(0.09, 0.15), 0.035)),
				rack + Vector3(-0.23 + i * 0.09, 0.78 + shelf * 0.38, 0)))
			hues.append([Color(0.4, 1.0, 0.45), Color(1.0, 0.45, 0.85), Color(0.4, 0.65, 1.0), Color(1.0, 0.8, 0.3), Color(0.45, 1.0, 0.95), Color(0.85, 0.5, 1.0)][rng.randi() % 6])
	var vial := CylinderMesh.new()
	vial.top_radius = 0.5
	vial.bottom_radius = 0.7
	vial.height = 1.0
	vial.radial_segments = 8
	_multi(sanctum, vial, vials, hues, true)
	sanctum.add_child(MagicSparkles.make(Vector3(0.5, 1.0, 0.2), rack + Vector3(0, 1.1, 0), 6))
	# Celestial star-globe on a brass stand, slowly turning.
	var globe_at := Vector3(-1.3, 0, -0.9)
	_in(sanctum, _cyl(0.04, 0.1, 0.9, globe_at + Vector3(0, 0.45, 0), brass))
	var globe := Node3D.new()
	globe.position = globe_at + Vector3(0, 1.12, 0)
	sanctum.add_child(globe)
	var night := _glow(Color(0.25, 0.3, 0.75), 0.9)
	var core := _sphere(0.13, Vector3.ZERO, night)
	core.reparent(globe, false)
	for r in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.2
		torus.outer_radius = 0.215
		torus.rings = 24
		torus.ring_segments = 4
		ring.mesh = torus
		ring.material_override = brass
		ring.rotation = Vector3(PI * 0.5, r * PI / 3.0, 0.4)
		globe.add_child(ring)
	var stars := _glow(Color(1.0, 0.95, 0.7), 3.0)
	for i in 8:
		var star := _sphere(0.012, Vector3(cos(i * 0.8) * 0.135, sin(i * 1.7) * 0.1, sin(i * 0.8) * 0.135), stars)
		star.reparent(globe, false)
	var turn := globe.create_tween().set_loops()
	turn.tween_property(globe, "rotation:y", TAU, 20.0).as_relative()
	# A barrel of rolled scrolls.
	var barrel_at := Vector3(-1.25, 0, -0.25)
	var oak := _mat(Color(0.45, 0.3, 0.18), 0.85, 0.0)
	_in(sanctum, _cyl(0.2, 0.18, 0.5, barrel_at + Vector3(0, 0.25, 0), oak))
	for y in [0.08, 0.42]:
		_in(sanctum, _cyl(0.205, 0.205, 0.03, barrel_at + Vector3(0, y, 0), _mat(Color(0.3, 0.3, 0.32), 0.4, 0.8)))
	var parchment := _mat(Color(0.93, 0.86, 0.68), 0.9, 0.0)
	for i in 6:
		var scroll := _cyl(0.03, 0.03, 0.42, barrel_at + Vector3(cos(i * 1.05) * 0.09, 0.55, sin(i * 1.05) * 0.09), parchment)
		scroll.rotation = Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		_in(sanctum, scroll)
	# Arcane rune rug under the counter and the wizard.
	var rug := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.25
	disc.height = 0.01
	disc.radial_segments = 40
	rug.mesh = disc
	rug.material_override = _mat(Color(0.2, 0.12, 0.3), 0.95, 0.0)
	rug.position = Vector3(0, 0.005, -0.35)
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sanctum.add_child(rug)
	var gold_line := _glow(Color(0.95, 0.75, 0.35), 0.5)
	for radius in [1.15, 0.85]:
		var line := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.025
		torus.outer_radius = radius
		torus.rings = 40
		torus.ring_segments = 3
		line.mesh = torus
		line.material_override = gold_line
		line.scale = Vector3(1, 0.05, 1)
		line.position = Vector3(0, 0.012, -0.35)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sanctum.add_child(line)
	for i in 8:
		var angle := i * TAU / 8.0
		var rune := _box(Vector3(0.12, 0.004, 0.035), Vector3(cos(angle) * 1.0, 0.013, -0.35 + sin(angle) * 1.0), gold_line)
		rune.rotation.y = -angle + (0.6 if i % 2 == 0 else -0.6)
		_in(sanctum, rune)


## Moves a part made by the helpers (added to the station) into `parent`.
func _in(parent: Node3D, node: GeometryInstance3D) -> GeometryInstance3D:
	node.reparent(parent, false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Many small things (books, vials) in one draw call; `glowing` lights them.
func _multi(parent: Node3D, mesh: Mesh, transforms: Array, colors: Array, glowing: bool) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
		multi.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.6
	if glowing:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## Beside the counter: a bubbling cauldron on legs over glowing embers, and
## a tall stack of grimoires with a candle.
func _alchemy_corner(ebony: Material, brass: Material) -> void:
	var iron := _mat(Color(0.12, 0.12, 0.13), 0.5, 0.7)
	var at := Vector3(1.05, 0, -0.25)
	# A brass belly over iron legs, steaming gently.
	_cyl(0.28, 0.22, 0.42, at + Vector3(0, 0.36, 0), brass)
	_cyl(0.3, 0.3, 0.04, at + Vector3(0, 0.57, 0), brass)
	add_child(_steam(at + Vector3(0, 0.62, 0)))
	var brew := _glow(Color(0.35, 1.0, 0.45), 1.2)
	_brew_material = brew
	_cyl(0.26, 0.26, 0.02, at + Vector3(0, 0.56, 0), brew)
	for i in 3:
		var angle := i * TAU / 3.0
		var leg := _cyl(0.025, 0.02, 0.2, at + Vector3(cos(angle) * 0.18, 0.1, sin(angle) * 0.18), iron)
		leg.rotation.z = 0.2
	var embers := _glow(Color(1.0, 0.45, 0.15), 1.6)
	_cyl(0.12, 0.14, 0.04, at + Vector3(0, 0.03, 0), embers)
	var simmer := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	simmer.tween_property(brew, "emission_energy_multiplier", 2.0, 0.8)
	simmer.tween_property(brew, "emission_energy_multiplier", 0.9, 0.8)
	var bubbles := MagicSparkles.make(Vector3(0.4, 0.3, 0.4), at + Vector3(0, 0.75, 0), 8)
	add_child(bubbles)
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.5)
	light.light_energy = 0.5
	light.omni_range = 1.6
	light.shadow_enabled = false
	light.position = at + Vector3(0, 0.9, 0)
	add_child(light)
	# Grimoire stack with a candle on top.
	var covers := [Color(0.45, 0.12, 0.18), Color(0.2, 0.3, 0.5), Color(0.3, 0.45, 0.25), Color(0.5, 0.35, 0.15), Color(0.35, 0.18, 0.45)]
	var pile := Vector3(-1.0, 0, -0.2)
	for i in covers.size():
		var book := _box(Vector3(0.36 - i * 0.02, 0.09, 0.26), pile + Vector3(0, 0.045 + i * 0.09, 0), _mat(covers[i], 0.6, 0.0))
		book.rotation.y = 0.12 * (i % 3 - 1)
		_box(Vector3(0.02, 0.092, 0.262), pile + Vector3(0.17 - i * 0.01, 0.045 + i * 0.09, 0), brass).rotation.y = book.rotation.y
	_cyl(0.025, 0.025, 0.12, pile + Vector3(0, 0.52, 0), _mat(Color(0.95, 0.92, 0.85), 0.8, 0.0))
	var flame := _glow(Color(1.0, 0.75, 0.3), 2.5)
	var tip := _sphere(0.015, pile + Vector3(0, 0.6, 0), flame)
	tip.scale = Vector3(1, 1.8, 1)
	var flicker := create_tween().set_loops()
	flicker.tween_property(tip, "scale:y", 2.2, 0.15)
	flicker.tween_property(tip, "scale:y", 1.5, 0.12)


func wizard_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(), WIZARD)


func customer_spot() -> Vector3:
	var spot := global_transform * CUSTOMER
	spot.y = 0
	return spot


func curio_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, 0.3), CURIO)


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, material)


func _cyl(top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	return _add(mesh, at, material)


func _sphere(radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _add(mesh, at, material)


func _add(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


## A quick click on the counter: the alchemy station opens (the workbench),
## and its cauldron splashes and smokes with every brew.
func interact() -> void:
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if customers and customers.has_method("open_bench"):
		customers.open_bench()


# ------------------------------------------------------------- brewing ----

## Every extract dropped in makes a splash of its colour; the brew turns
## that colour little by little (the workbench drives it: counter_customers
## calls the "cauldron" group).
func on_extract_added(color: Color) -> void:
	if _brew_material == null:
		return
	_splash(color)
	var mix := _brew_material.albedo_color.lerp(color, 0.55)
	var tween := create_tween()
	tween.tween_property(_brew_material, "albedo_color", mix, 0.4)
	tween.parallel().tween_property(_brew_material, "emission", mix, 0.4)


## The potion is done: a puff of magical smoke in its colour (grey if the
## mix fizzled), then the brew settles back to its usual green.
func on_brewed(color: Color, success: bool) -> void:
	if _brew_material == null:
		return
	_smoke(color if success else Color(0.5, 0.5, 0.5))
	var tween := create_tween()
	tween.tween_property(_brew_material, "albedo_color", color, 0.3)
	tween.parallel().tween_property(_brew_material, "emission", color, 0.3)
	tween.parallel().tween_property(_brew_material, "emission_energy_multiplier", 3.0 if success else 0.4, 0.3)
	tween.tween_interval(2.5)
	tween.tween_property(_brew_material, "albedo_color", BREW_IDLE, 1.5)
	tween.parallel().tween_property(_brew_material, "emission", BREW_IDLE, 1.5)
	tween.parallel().tween_property(_brew_material, "emission_energy_multiplier", 1.3, 1.5)


func _burst(color: Color, amount: int, speed: float, size: float, life: float, rise: float) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.position = _brew_at
	particles.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 2.5, 2))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 45.0 if rise > 0.0 else 70.0
	process.initial_velocity_min = speed * 0.5
	process.initial_velocity_max = speed
	process.gravity = Vector3(0, rise, 0)
	process.scale_min = 0.6
	process.scale_max = 1.4
	particles.process_material = process
	var drop := SphereMesh.new()
	drop.radius = size
	drop.height = size * 2.0
	drop.radial_segments = 6
	drop.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color, 0.8)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.5
	drop.material = material
	particles.draw_pass_1 = drop
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(particles.queue_free)


func _splash(color: Color) -> void:
	_burst(color, 14, 1.2, 0.025, 0.8, -4.0)


func _smoke(color: Color) -> void:
	_burst(color.lerp(Color.WHITE, 0.35), 18, 0.35, 0.09, 2.2, 0.25)

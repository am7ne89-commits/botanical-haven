extends StaticBody3D
## A copper cauldron on three iron feet, its potion bubbling green and
## glowing. Built from simple meshes in code; sold at the Wizards' Market.
## Click it to brew: it opens the workbench, and every extract dropped in
## splashes and tints the brew; a finished potion rises in coloured smoke.

const COPPER := Color(0.72, 0.42, 0.24)
const POTION := Color(0.35, 1.0, 0.45)
const BREW_IDLE := Color(0.35, 1.0, 0.45)

var _brew_material: StandardMaterial3D
var _brew_at := Vector3(0, 0.5, 0)


func _ready() -> void:
	collision_layer = 3
	collision_mask = 0
	add_to_group("cauldron")
	var copper := StandardMaterial3D.new()
	copper.albedo_color = COPPER
	copper.metallic = 0.85
	copper.roughness = 0.35
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.16, 0.18)
	iron.metallic = 0.6
	iron.roughness = 0.5
	var brew := StandardMaterial3D.new()
	brew.albedo_color = POTION
	brew.emission_enabled = true
	brew.emission = POTION
	brew.emission_energy_multiplier = 1.4
	_brew_material = brew
	# Belly, rim and the potion surface.
	var belly := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.26
	sphere.height = 0.44
	belly.mesh = sphere
	belly.material_override = copper
	belly.position.y = 0.3
	add_child(belly)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.18
	torus.outer_radius = 0.23
	rim.mesh = torus
	rim.material_override = copper
	rim.position.y = 0.48
	add_child(rim)
	var surface := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.19
	disc.bottom_radius = 0.19
	disc.height = 0.02
	surface.mesh = disc
	surface.material_override = brew
	surface.position.y = 0.46
	add_child(surface)
	for i in 3:
		var angle := i * TAU / 3.0
		var foot := MeshInstance3D.new()
		var leg := CylinderMesh.new()
		leg.top_radius = 0.025
		leg.bottom_radius = 0.015
		leg.height = 0.16
		foot.mesh = leg
		foot.material_override = iron
		foot.position = Vector3(cos(angle) * 0.17, 0.08, sin(angle) * 0.17)
		add_child(foot)
	# Bubbles rising from the brew, and its green glow.
	var bubbles := GPUParticles3D.new()
	bubbles.amount = 10
	bubbles.lifetime = 1.4
	bubbles.position.y = 0.48
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.14
	process.direction = Vector3.UP
	process.spread = 12.0
	process.initial_velocity_min = 0.12
	process.initial_velocity_max = 0.25
	process.gravity = Vector3.ZERO
	process.scale_min = 0.6
	process.scale_max = 1.2
	bubbles.process_material = process
	var bubble := SphereMesh.new()
	bubble.radius = 0.025
	bubble.height = 0.05
	bubble.material = brew
	bubbles.draw_pass_1 = bubble
	add_child(bubbles)
	var light := OmniLight3D.new()
	light.light_color = POTION
	light.light_energy = 0.8
	light.omni_range = 1.6
	light.position.y = 0.7
	add_child(light)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(0.55, 0.55, 0.55)
	shape.shape = box
	shape.position.y = 0.28
	add_child(shape)


## A quick click: brew at the workbench (with this cauldron bubbling along).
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

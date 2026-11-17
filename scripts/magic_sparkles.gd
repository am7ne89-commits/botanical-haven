class_name MagicSparkles
## A few soft golden motes drifting up around rare plants and potions.
## One shared particle material and mesh for every emitter, a handful of
## particles each, no shadows: almost free on the GPU, nothing on the CPU.

static var _process: ParticleProcessMaterial
static var _mesh: SphereMesh


## A small emitter filling `box` (full size), centred at `at`.
static func make(box: Vector3, at: Vector3, amount := 8) -> GPUParticles3D:
	_ensure()
	var sparkles := GPUParticles3D.new()
	sparkles.name = "Sparkles"
	sparkles.amount = amount
	sparkles.lifetime = 3.0
	sparkles.preprocess = 2.0
	sparkles.process_material = _process
	sparkles.draw_pass_1 = _mesh
	sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparkles.position = at
	sparkles.visibility_aabb = AABB(-box * 0.5 - Vector3(0, 0.2, 0), box + Vector3(0, 1.0, 0))
	sparkles.set_meta("box", box)
	# Each emitter gets its own extents through a tiny duplicate.
	var material: ParticleProcessMaterial = _process.duplicate()
	material.emission_box_extents = box * 0.5
	sparkles.process_material = material
	return sparkles


## Adds sparkles to a rare plant (once).
static func decorate_plant(plant: Node3D) -> void:
	if plant.has_node("Sparkles"):
		return
	plant.add_child(make(Vector3(0.45, 0.4, 0.45), Vector3(0, 0.45, 0), 6))


static func _ensure() -> void:
	if _process:
		return
	_process = ParticleProcessMaterial.new()
	_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_process.direction = Vector3.UP
	_process.spread = 25.0
	_process.initial_velocity_min = 0.03
	_process.initial_velocity_max = 0.09
	_process.gravity = Vector3(0, 0.02, 0)
	_process.turbulence_enabled = false
	_process.scale_min = 0.6
	_process.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	var fade := CurveTexture.new()
	fade.curve = curve
	_process.scale_curve = fade
	# Tiny round motes (a low-poly sphere reads as a soft dot).
	_mesh = SphereMesh.new()
	_mesh.radius = 0.013
	_mesh.height = 0.026
	_mesh.radial_segments = 6
	_mesh.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(1.0, 0.85, 0.45, 0.85)
	glow.vertex_color_use_as_albedo = false
	_mesh.material = glow

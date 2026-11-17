extends StaticBody3D
## Ambient humidifier (Brumisateur d'ambiance). Click to switch it on: a
## soft cloud of mist rolls out around it. Plants within `reach` breathe
## moist air, grow faster and glisten with dew (see PlantManager).

## How far the mist helps plants, in metres.
@export var reach := 2.2
@export var on := false

var _mist: GPUParticles3D
var _glow: StandardMaterial3D


func _ready() -> void:
	add_to_group("humidifier")
	collision_layer = 2
	collision_mask = 0
	_build()
	_apply()


func interact() -> void:
	on = not on
	_apply()


func get_state() -> Dictionary:
	return {"on": on}


func set_state(state: Dictionary) -> void:
	on = bool(state.get("on", on))
	_apply()


## True if this humidifier is on and close enough to mist `point`.
func mists(point: Vector3) -> bool:
	return on and Vector2(point.x - global_position.x, point.z - global_position.z).length() <= reach


func _apply() -> void:
	if _mist:
		_mist.emitting = on
	if _glow:
		_glow.emission_energy_multiplier = 1.5 if on else 0.05


func _build() -> void:
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.93, 0.92, 0.88)
	body.roughness = 0.3
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.45, 0.3)
	wood.roughness = 0.7
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.7, 0.9, 1.0)
	_glow.emission_enabled = true
	_glow.emission = Color(0.55, 0.85, 1.0)
	var base := CylinderMesh.new()
	base.top_radius = 0.17
	base.bottom_radius = 0.2
	base.height = 0.12
	base.material = wood
	_add(base, Vector3(0, 0.06, 0))
	var tank := CylinderMesh.new()
	tank.top_radius = 0.1
	tank.bottom_radius = 0.17
	tank.height = 0.32
	tank.material = body
	_add(tank, Vector3(0, 0.28, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.08
	ring.outer_radius = 0.1
	ring.material = _glow
	_add(ring, Vector3(0, 0.45, 0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.5, 0.4)
	shape.shape = box
	shape.position.y = 0.25
	add_child(shape)

	_mist = GPUParticles3D.new()
	_mist.amount = 36
	_mist.lifetime = 5.0
	_mist.preprocess = 2.0
	_mist.visibility_aabb = AABB(Vector3(-3, -0.5, -3), Vector3(6, 3, 6))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 0.15
	process.initial_velocity_max = 0.35
	process.gravity = Vector3(0, -0.04, 0)
	process.damping_min = 0.05
	process.damping_max = 0.1
	process.scale_min = 0.6
	process.scale_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.6))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 0.22))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	_mist.process_material = process
	var puff := QuadMesh.new()
	puff.size = Vector2(0.7, 0.7)
	var cloud := StandardMaterial3D.new()
	cloud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud.vertex_color_use_as_albedo = true
	cloud.albedo_texture = _soft_dot()
	cloud.albedo_color = Color(0.92, 0.97, 1.0)
	cloud.proximity_fade_enabled = true
	cloud.proximity_fade_distance = 0.4
	puff.material = cloud
	_mist.draw_pass_1 = puff
	_mist.position = Vector3(0, 0.48, 0)
	add_child(_mist)


func _add(mesh: Mesh, at: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	add_child(instance)


## A round, soft-edged puff.
static func _soft_dot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	return texture

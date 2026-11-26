extends StaticBody3D
## The shop's little delivery truck (Phase 7, Blender:
## assets/models/vehicles/delivery_truck.glb, tools/blender_delivery_truck.py,
## 2,898 triangles): a sage-green box truck with a brass name band, its four
## wheels as their own nodes and an "Exhaust" point at the tail pipe.
## Clickable. While driving (set_driving) the wheels turn and soft grey
## puffs leave the exhaust (a small GPUParticles3D, no shadow).

signal clicked(van: Node3D)

const MODEL := "res://assets/models/vehicles/delivery_truck.glb"

var _wheels: Array[Node3D] = []
var _smoke: GPUParticles3D
var _driving := false
var _speed := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if ResourceLoader.exists(MODEL):
		var model := (load(MODEL) as PackedScene).instantiate() as Node3D
		model.name = "Model"
		add_child(model)
		for wheel in model.find_children("Wheel_*", "Node3D", true, false):
			_wheels.append(wheel)
		var exhaust := model.find_child("Exhaust", true, false) as Node3D
		_smoke = _make_smoke()
		if exhaust:
			exhaust.add_child(_smoke)
		else:
			add_child(_smoke)
	var tag := Label3D.new()
	tag.text = "Expéditions"
	tag.font_size = 56
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color(1, 0.97, 0.88)
	tag.outline_modulate = Color(0.25, 0.4, 0.3, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.2, 0)
	add_child(tag)
	var bob := tag.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(tag, "position:y", 2.32, 1.0)
	bob.tween_property(tag, "position:y", 2.2, 1.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.8, 3.4)
	shape.shape = box
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	set_process(false)


func interact() -> void:
	clicked.emit(self)


## Wheels turning and exhaust puffing (speed in m/s, signed: + forward).
func set_driving(on: bool, speed := 6.0) -> void:
	_driving = on
	_speed = speed
	if _smoke:
		_smoke.emitting = on
	set_process(on)


func _process(delta: float) -> void:
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, _speed / 0.3 * delta)


func _make_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 16
	p.lifetime = 1.6
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.4, -1)
	process.spread = 20.0
	process.initial_velocity_min = 0.4
	process.initial_velocity_max = 0.8
	process.gravity = Vector3(0, 0.25, 0)
	process.damping_min = 0.4
	process.damping_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.4))
	var size := CurveTexture.new()
	size.curve = grow
	process.scale_curve = size
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(0.82, 0.82, 0.8)
	material.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = material
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-2, -1, -4), Vector3(4, 3, 5))
	return p

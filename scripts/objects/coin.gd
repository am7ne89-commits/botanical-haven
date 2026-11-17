extends StaticBody3D
## A sparkling coin floating above a plant. Click it to collect its value.

var value := 0
var care: Node

var _time := 0.0
var _base_y := 0.0
var _visual: Node3D
var _label: Label3D


func setup(amount: int, owner_care: Node, position_above: Vector3) -> void:
	value = amount
	care = owner_care
	position = position_above
	_base_y = position_above.y


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, 0.3)
	shape.shape = box
	add_child(shape)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.8, 0.3)
	material.metallic = 0.8
	material.roughness = 0.25
	material.emission_enabled = true
	material.emission = Color(1.0, 0.75, 0.25)
	material.emission_energy_multiplier = 0.8
	var disc := CylinderMesh.new()
	disc.top_radius = 0.09
	disc.bottom_radius = 0.09
	disc.height = 0.022
	disc.radial_segments = 20
	disc.material = material
	_visual = MeshInstance3D.new()
	_visual.mesh = disc
	_visual.rotation.x = PI / 2.0
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.004
	_label.outline_size = 8
	_label.modulate = Color(1, 0.86, 0.4)
	_label.outline_modulate = Color(0.35, 0.22, 0.1)
	_label.position = Vector3(0, 0.17, 0)
	_label.no_depth_test = true
	add_child(_label)
	_refresh()

	var sparkle := GPUParticles3D.new()
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.12
	process.gravity = Vector3(0, 0.15, 0)
	process.scale_min = 0.5
	process.scale_max = 1.0
	sparkle.process_material = process
	var dot := QuadMesh.new()
	dot.size = Vector2(0.03, 0.03)
	var dot_material := StandardMaterial3D.new()
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dot_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dot_material.albedo_color = Color(1, 0.9, 0.5, 0.9)
	dot.material = dot_material
	sparkle.draw_pass_1 = dot
	sparkle.amount = 8
	sparkle.lifetime = 0.9
	sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparkle)

	scale = Vector3.ONE * 0.01
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector3.ONE, 0.35)


func add_value(amount: int) -> void:
	value += amount
	_refresh()
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 1.25, 0.1)
	tween.tween_property(self, "scale", Vector3.ONE, 0.15)


func _process(delta: float) -> void:
	_time += delta
	_visual.rotation.y = _time * 2.5
	position.y = _base_y + sin(_time * 2.2) * 0.04


func interact() -> void:
	if care:
		care.collect(self)


func _refresh() -> void:
	_label.text = "+%d $" % value

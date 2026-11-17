extends "res://scripts/visitor.gd"
## A small sick dragon customer: emerald scales, a cream belly, little horns,
## flapping wings and a swishing tail. While ill it coughs weak sparks and
## grey smoke instead of fire; cure() makes it breathe a proper burst of
## flame. Uses the visitor's walking, talking and expressions (its legs are
## the visitor's legs and arms), so the customer code treats it like anyone.

var _smoke: GPUParticles3D
var _sparks: GPUParticles3D
var _cough: Tween


func _build() -> void:
	var scales := _material(info.get("skin", Color(0.3, 0.62, 0.42)), 0.45)
	scales.rim_enabled = true
	scales.rim = 0.3
	var belly := _material(Color(0.95, 0.88, 0.66), 0.6)
	var horn := _material(Color(0.95, 0.9, 0.78), 0.4)
	var wing_skin := _material(Color(0.55, 0.3, 0.45), 0.6)
	wing_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body = Node3D.new()
	add_child(_body)
	# Body lying along Z, belly underneath.
	_body.add_child(_part(_capsule(0.17, 0.62), scales, Vector3(0, 0.42, -0.02), Vector3.ONE, Vector3(PI / 2.0, 0, 0)))
	_body.add_child(_part(_capsule(0.13, 0.5), belly, Vector3(0, 0.36, 0.0), Vector3(1.0, 0.8, 1.0), Vector3(PI / 2.0, 0, 0)))
	# Four legs: the back pair are "legs", the front pair "arms".
	for side in [-1, 1]:
		var leg := Node3D.new()
		_body.add_child(leg)
		leg.position = Vector3(side * 0.12, 0.34, -0.2)
		leg.add_child(_part(_capsule(0.055, 0.32), scales, Vector3(0, -0.15, 0)))
		leg.add_child(_part(_sphere(0.05), scales, Vector3(0, -0.31, 0.03), Vector3(1.0, 0.6, 1.4)))
		_legs.append(leg)
		var arm := Node3D.new()
		_body.add_child(arm)
		arm.position = Vector3(side * 0.12, 0.34, 0.16)
		arm.add_child(_part(_capsule(0.045, 0.3), scales, Vector3(0, -0.14, 0)))
		arm.add_child(_part(_sphere(0.045), scales, Vector3(0, -0.3, 0.03), Vector3(1.0, 0.6, 1.4)))
		_arms.append(arm)
	# Wings, flapping slowly.
	for side in [-1, 1]:
		var wing := Node3D.new()
		wing.position = Vector3(side * 0.12, 0.55, -0.05)
		_body.add_child(wing)
		var membrane := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.45, 0.3, 0.01)
		membrane.mesh = prism
		membrane.material_override = wing_skin
		membrane.position = Vector3(side * 0.22, 0.08, 0)
		membrane.rotation = Vector3(PI / 2.0, 0, side * 0.3)
		wing.add_child(membrane)
		var flap := wing.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		flap.tween_property(wing, "rotation:z", side * 0.5, 0.5)
		flap.tween_property(wing, "rotation:z", side * -0.15, 0.5)
	# Tail with a spade tip, swishing.
	var tail := Node3D.new()
	tail.position = Vector3(0, 0.42, -0.32)
	_body.add_child(tail)
	tail.add_child(_part(_capsule(0.06, 0.45), scales, Vector3(0, 0, -0.2), Vector3.ONE, Vector3(PI / 2.0 - 0.3, 0, 0)))
	tail.add_child(_part(_sphere(0.06), wing_skin, Vector3(0, -0.07, -0.43), Vector3(1.4, 0.4, 1.0)))
	var swish := tail.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	swish.tween_property(tail, "rotation:y", 0.5, 0.9)
	swish.tween_property(tail, "rotation:y", -0.5, 0.9)
	# Head on a short neck, facing +Z, with the visitor's face parts.
	_body.add_child(_part(_capsule(0.08, 0.26), scales, Vector3(0, 0.6, 0.3), Vector3.ONE, Vector3(0.6, 0, 0)))
	_head = Node3D.new()
	_body.add_child(_head)
	_head.position = Vector3(0, 0.74, 0.4)
	_head.add_child(_part(_sphere(0.14), scales, Vector3.ZERO, Vector3(1.0, 0.9, 1.15)))
	_head.add_child(_part(_sphere(0.09), scales, Vector3(0, -0.04, 0.12), Vector3(1.0, 0.75, 1.1)))
	for side in [-1, 1]:
		_head.add_child(_part(_sphere(0.012), _material(Color(0.15, 0.1, 0.08)), Vector3(side * 0.035, -0.02, 0.215)))
		var horn_mesh := CylinderMesh.new()
		horn_mesh.top_radius = 0.0
		horn_mesh.bottom_radius = 0.03
		horn_mesh.height = 0.14
		var horn_node := MeshInstance3D.new()
		horn_node.mesh = horn_mesh
		horn_node.material_override = horn
		horn_node.position = Vector3(side * 0.07, 0.12, -0.05)
		horn_node.rotation = Vector3(-0.5, 0, -side * 0.3)
		_head.add_child(horn_node)
	var white := _material(Color(0.98, 0.98, 0.9), 0.3)
	var iris := _material(Color(0.95, 0.7, 0.15), 0.3)
	iris.emission_enabled = true
	iris.emission = Color(0.95, 0.7, 0.15)
	iris.emission_energy_multiplier = 0.6
	var dark := _material(Color(0.08, 0.06, 0.06), 0.2)
	var brow_material := _material(Color(0.2, 0.4, 0.28), 0.8)
	for side in [-1, 1]:
		var eye := Node3D.new()
		_head.add_child(eye)
		eye.position = Vector3(side * 0.07, 0.04, 0.1)
		eye.add_child(_part(_sphere(0.035), white, Vector3.ZERO, Vector3(1.0, 1.1, 0.7)))
		eye.add_child(_part(_sphere(0.022), iris, Vector3(0, 0, 0.015), Vector3(1.0, 1.0, 0.5)))
		eye.add_child(_part(_sphere(0.01), dark, Vector3(0, 0, 0.024), Vector3(0.5, 1.2, 0.5)))
		_eyes.append(eye)
		var brow := Node3D.new()
		_head.add_child(brow)
		brow.position = Vector3(side * 0.07, 0.085, 0.11)
		brow.add_child(_part(_capsule(0.008, 0.05), brow_material, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2.0)))
		_brows.append(brow)
	var lips := _material(Color(0.2, 0.35, 0.25), 0.5)
	for i in 5:
		var dot := _part(_sphere(0.007), lips, Vector3.ZERO)
		_head.add_child(dot)
		_mouth.append(dot)
	set_expression("sad")
	# Coughing: grey smoke and a few weak sparks from the snout.
	_smoke = _puff(Color(0.6, 0.6, 0.62, 0.7), 8, 1.4, 0.15, Vector3(0, 0.3, 0))
	_sparks = _puff(Color(1.0, 0.6, 0.2), 6, 0.5, 0.35, Vector3(0, -0.6, 0))
	_cough = create_tween().set_loops()
	_cough.tween_interval(2.6)
	_cough.tween_property(_head, "rotation:x", 0.35, 0.12)
	_cough.tween_callback(func():
		_smoke.restart()
		_sparks.restart())
	_cough.tween_property(_head, "rotation:x", 0.0, 0.3)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.9, 0.9)
	shape.shape = box
	shape.position = Vector3(0, 0.45, 0)
	add_child(shape)

	_marker = Label3D.new()
	_marker.font_size = 72
	_marker.pixel_size = 0.005
	_marker.outline_size = 10
	_marker.modulate = Color(1.0, 0.8, 0.3)
	_marker.outline_modulate = Color(0.35, 0.22, 0.1)
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.visible = false
	add_child(_marker)
	_bubble = Label3D.new()
	_bubble.font_size = 44
	_bubble.pixel_size = 0.004
	_bubble.outline_size = 28
	_bubble.modulate = Color(0.32, 0.22, 0.15)
	_bubble.outline_modulate = Color(1, 0.99, 0.96)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.width = 380
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.position = Vector3(0, 1.5, 0)
	_bubble.visible = false
	add_child(_bubble)


## Cured: no more smoke, a real burst of flame.
func cure() -> void:
	if _cough:
		_cough.kill()
	set_expression("smile")
	var fire := _puff(Color(1.0, 0.5, 0.15), 30, 0.7, 1.2, Vector3(0, 0.0, 0))
	fire.explosiveness = 0.3
	fire.restart()
	var glow := _puff(Color(1.0, 0.85, 0.3), 16, 0.5, 0.9, Vector3(0, 0.2, 0))
	glow.restart()


func _puff(color: Color, amount: int, lifetime: float, speed: float, gravity: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.2, 1)
	process.spread = 25.0
	process.initial_velocity_min = speed * 0.6
	process.initial_velocity_max = speed
	process.gravity = gravity
	process.scale_min = 0.6
	process.scale_max = 1.4
	particles.process_material = process
	var dot := SphereMesh.new()
	dot.radius = 0.02
	dot.height = 0.04
	dot.radial_segments = 6
	dot.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.material = material
	particles.draw_pass_1 = dot
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.8
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = Vector3(0, -0.03, 0.2)
	_head.add_child(particles)
	return particles

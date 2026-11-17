extends StaticBody3D
## A sick creature a customer brings to the apothecary, set down on the
## counter. Its model comes from Blender with two blend shapes, Sick and
## Healed_Happy (CharacterLook blends them).
##
##   Symptoms  sickly motes floating up, a pulsing aura in its illness's
##             colour, the Sick face, a shiver now and then.
##   Click     the camera's close-up orbit (inspection), with the symptoms
##             written over the creature; back from it, the counter's
##             consultation opens.
##   heal()    the climax: a golden burst of sparks, a warm flash, the rim
##             light pulsing gold, a happy hop and the smile.
##   carry_to(owner)  hops into its owner's arms and leaves with them.

signal inspected
## Every symptom found with the inspection lens.
signal diagnosed

var profile := {}
var model_id := ""
var _aura: MeshInstance3D
var _aura_light: OmniLight3D
var _motes: CPUParticles3D
var _label: Label3D
var _life: Tween
var _healed := false
## The symptoms to spot with the lens: [marker, label, found].
var _spots: Array = []
## The top of the creature (its label floats just above).
var _top := 0.35


func setup(patient_profile: Dictionary) -> void:
	profile = patient_profile
	model_id = str(profile.get("model", ""))


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 0.42, 0.45)
	shape.shape = box
	shape.position.y = 0.21
	add_child(shape)
	if not ModelLibrary.apply(self, model_id, Vector2.ZERO):
		return
	_own_materials()
	for mesh in get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		_top = maxf(_top, bounds.end.y - global_position.y)
	_top = minf(_top, 0.7)
	CharacterLook.set_expression(self, "sick")
	_build_symptoms()
	_build_spots()
	_start_life()


## Its own copies of the cozy materials, so its rim can pulse alone.
func _own_materials() -> void:
	for mesh in get_node("Model").find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material: Material = mesh.get_active_material(i)
			if material is ShaderMaterial:
				mesh.set_surface_override_material(i, material.duplicate())


func _build_symptoms() -> void:
	var color: Color = profile.get("aura", Color(0.55, 0.9, 0.45))
	_aura = MeshInstance3D.new()
	var bubble := SphereMesh.new()
	bubble.radius = 0.24
	bubble.height = 0.44
	_aura.mesh = bubble
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_FRONT
	glow.albedo_color = Color(color.r, color.g, color.b, 0.1)
	_aura.material_override = glow
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.position.y = 0.22
	add_child(_aura)
	_aura_light = OmniLight3D.new()
	_aura_light.light_color = color
	_aura_light.light_energy = 0.3
	_aura_light.omni_range = 1.2
	_aura_light.shadow_enabled = false
	_aura_light.position = Vector3(0, 0.65, 0.25)
	add_child(_aura_light)
	_motes = CPUParticles3D.new()
	_motes.amount = 18
	_motes.lifetime = 2.2
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.2
	_motes.direction = Vector3.UP
	_motes.spread = 25.0
	_motes.gravity = Vector3(0, 0.05, 0)
	_motes.initial_velocity_min = 0.08
	_motes.initial_velocity_max = 0.2
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.0
	var dot := SphereMesh.new()
	dot.radius = 0.012
	dot.height = 0.024
	var dot_material := StandardMaterial3D.new()
	dot_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_material.albedo_color = color.lightened(0.2)
	dot_material.emission_enabled = true
	dot_material.emission = color
	dot_material.emission_energy_multiplier = 1.5
	dot.material = dot_material
	_motes.mesh = dot
	_motes.position.y = 0.2
	add_child(_motes)
	_label = Label3D.new()
	_label.text = "%s\n%s" % [tr(str(profile.get("who", ""))), tr(str(profile.get("symptoms", "")))]
	_label.font_size = 28
	_label.pixel_size = 0.0007
	_label.width = 560
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.97, 0.9)
	_label.outline_modulate = Color(0.25, 0.15, 0.1)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = _top + 0.07
	_label.visible = false
	add_child(_label)


## The 2 or 3 visible symptoms (profile "spots": [text, offset]): a small
## pulsing glint on the creature each, clickable during the close-up; found,
## it names the symptom.
func _build_spots() -> void:
	for entry in profile.get("spots", []):
		var marker := StaticBody3D.new()
		marker.collision_layer = 8
		marker.collision_mask = 0
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.06
		shape.shape = ball
		marker.add_child(shape)
		var glint := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.03
		sphere.height = 0.06
		glint.mesh = sphere
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.92, 0.55)
		glow.no_depth_test = true
		glint.material_override = glow
		marker.add_child(glint)
		marker.position = entry[1]
		marker.visible = false
		add_child(marker)
		var pulse := marker.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(glint, "scale", Vector3.ONE * 1.6, 0.6)
		pulse.tween_property(glint, "scale", Vector3.ONE, 0.6)
		var label := Label3D.new()
		label.text = tr(str(entry[0]))
		label.font_size = 28
		label.pixel_size = 0.0011
		label.outline_size = 8
		label.modulate = Color(1.0, 0.95, 0.75)
		label.outline_modulate = Color(0.25, 0.12, 0.08)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.position = entry[1] + Vector3(0, 0.07, 0)
		label.visible = false
		add_child(label)
		_spots.append([marker, label, false])


## A click during the close-up: true when it found a symptom.
func inspect_click(screen: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _spots.is_empty():
		return false
	var from := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * 8.0, 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	for spot in _spots:
		if spot[0] == hit.collider and not spot[2]:
			spot[2] = true
			spot[0].visible = false
			spot[1].visible = true
			Sfx.play("chime", -6.0, 1.2)
			if _spots.all(func(s): return s[2]):
				_label.text = "%s\n%s" % [tr("Diagnostic complet !"), tr("Ouvre le Grimoire pour choisir le remède.")]
				diagnosed.emit()
			return true
	return false


## How many symptoms are left to find.
func spots_left() -> int:
	return _spots.filter(func(s): return not s[2]).size()


## Breathing aura, and a sick shiver now and then.
func _start_life() -> void:
	_life = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_life.tween_property(_aura, "scale", Vector3.ONE * 1.12, 1.1)
	_life.parallel().tween_property(_aura_light, "light_energy", 0.5, 1.1)
	_life.tween_property(_aura, "scale", Vector3.ONE, 1.1)
	_life.parallel().tween_property(_aura_light, "light_energy", 0.25, 1.1)
	_life.tween_callback(_shiver)


func _shiver() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or _healed or randf() > 0.5:
		return
	var shake := create_tween()
	for i in 4:
		shake.tween_property(model, "rotation:z", 0.06 if i % 2 == 0 else -0.06, 0.06)
	shake.tween_property(model, "rotation:z", 0.0, 0.06)


## Clicked: the close-up orbit with the symptoms over the creature.
func interact() -> void:
	if _healed:
		return
	Sfx.play("sparkle", -10.0, 0.7)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("inspect") and not camera.get("inspecting"):
		_label.visible = true
		for spot in _spots:
			spot[0].visible = not spot[2]
		if spots_left() > 0:
			_label.text = "%s\n%s" % [tr(str(profile.get("who", ""))), tr("Loupe magique : clique sur les %d symptômes qui brillent.") % spots_left()]
		camera.inspect(self)
		# The close-up starts facing the creature (its symptoms in view).
		var front := global_basis.z
		camera.set("_inspect_angle", atan2(front.x, front.z))
		if camera.has_signal("inspection_ended") and not camera.inspection_ended.is_connected(_on_inspection_ended):
			camera.inspection_ended.connect(_on_inspection_ended, CONNECT_ONE_SHOT)
	else:
		inspected.emit()


func _on_inspection_ended() -> void:
	if is_instance_valid(_label):
		_label.visible = false
	for spot in _spots:
		if is_instance_valid(spot[0]):
			spot[0].visible = false
			spot[1].visible = false
	inspected.emit()


func inspect_height() -> float:
	return _top + 0.1


## The healing climax.
func heal() -> void:
	if _healed:
		return
	_healed = true
	var model := get_node_or_null("Model") as Node3D
	Sfx.play("chord", -2.0, 1.1)
	Sfx.play("sparkle", -2.0, 1.0)
	# The illness lifts: motes and aura fade away.
	if _life:
		_life.kill()
	_motes.emitting = false
	var fade := create_tween().set_parallel()
	fade.tween_property(_aura, "scale", Vector3.ONE * 1.8, 0.6)
	fade.tween_property(_aura.material_override, "albedo_color:a", 0.0, 0.6)
	fade.tween_property(_aura_light, "light_color", Color(1.0, 0.82, 0.45), 0.3)
	# A golden burst and a warm flash.
	add_child(_burst())
	var flash := create_tween()
	flash.tween_property(_aura_light, "light_energy", 2.2, 0.12)
	flash.tween_property(_aura_light, "light_energy", 0.0, 1.4)
	# The rim light pulses gold.
	for mesh in model.find_children("*", "MeshInstance3D", true, false) if model else []:
		for i in mesh.mesh.get_surface_count():
			var material: Material = mesh.get_active_material(i)
			if material is ShaderMaterial:
				var current: Variant = material.get_shader_parameter("rim_strength")
				var base: float = float(current) if current != null else 0.3
				material.set_shader_parameter("rim_color", Color(1.0, 0.8, 0.35))
				var pulse := create_tween().set_trans(Tween.TRANS_SINE)
				pulse.tween_method(func(v: float): material.set_shader_parameter("rim_strength", v), base, 2.2, 0.25)
				pulse.tween_method(func(v: float): material.set_shader_parameter("rim_strength", v), 2.2, base, 1.2)
	# The smile, and a happy hop with squash and stretch.
	CharacterLook.set_expression(self, "happy")
	if model:
		var base_position: Vector3 = model.position
		var base_scale: Vector3 = model.scale
		var hop := create_tween()
		hop.tween_property(model, "scale", base_scale * Vector3(1.15, 0.8, 1.15), 0.1)
		hop.tween_property(model, "position:y", base_position.y + 0.28, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.parallel().tween_property(model, "scale", base_scale * Vector3(0.9, 1.15, 0.9), 0.15)
		hop.tween_property(model, "position:y", base_position.y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		hop.parallel().tween_property(model, "scale", base_scale, 0.22)
		hop.tween_property(model, "scale", base_scale * Vector3(1.1, 0.88, 1.1), 0.08)
		hop.tween_property(model, "scale", base_scale, 0.12)
		ModelLibrary.play_once(self, "Jump", 0.8)
	add_child(MagicSparkles.make(Vector3(0.5, 0.6, 0.5), Vector3(0, 0.3, 0), 18))


func _burst() -> CPUParticles3D:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 90
	burst.lifetime = 1.4
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.08
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 0.8
	burst.initial_velocity_max = 1.8
	burst.gravity = Vector3(0, -1.2, 0)
	burst.damping_min = 0.6
	burst.damping_max = 1.2
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.4
	var spark := SphereMesh.new()
	spark.radius = 0.016
	spark.height = 0.032
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(1.0, 0.86, 0.4)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.78, 0.3)
	gold.emission_energy_multiplier = 3.0
	spark.material = gold
	burst.mesh = spark
	burst.position.y = 0.25
	burst.emitting = true
	burst.finished.connect(burst.queue_free)
	return burst


## Hops into the owner's arms and leaves with them.
func carry_to(owner_node: Node3D) -> void:
	if not is_instance_valid(owner_node):
		queue_free()
		return
	_label.visible = false
	var target := owner_node.global_position + Vector3(0, 0.95, 0) + owner_node.global_basis.z * 0.22
	var jump := create_tween()
	jump.tween_property(self, "global_position", (global_position + target) * 0.5 + Vector3(0, 0.35, 0), 0.25).set_ease(Tween.EASE_OUT)
	jump.tween_property(self, "global_position", target, 0.25).set_ease(Tween.EASE_IN)
	jump.tween_callback(func():
		if is_instance_valid(owner_node):
			reparent(owner_node, true)
			scale = Vector3.ONE * 0.8
		else:
			queue_free())

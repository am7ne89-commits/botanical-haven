class_name AlchemyMishaps
## Failed experiments at the cauldron backfire, harmlessly and for a laugh:
##   bubbles   a stream of iridescent bubbles floats up for a while
##   hair      Inès's hair glows the colour of the mixture
##   cloud     a tiny rain cloud drizzles over the cauldron
##   hiccups   the cauldron hiccups puffs of coloured smoke ("hic!")
## Everything frees itself after a few seconds. backfire() returns the
## sentence describing what happened (translated).

const LAST := 12.0


static func backfire(customers: Node, mix: Array) -> String:
	var tree := customers.get_tree()
	var anchor := tree.get_first_node_in_group("cauldron") as Node3D
	if anchor == null:
		for node in tree.get_nodes_in_group("draggable"):
			if node is Node3D and node.scene_file_path.ends_with("botanist_table.tscn"):
				anchor = node
	var color := Color(0.6, 1.0, 0.5)
	if not mix.is_empty() and customers.has_method("extract_info"):
		color = customers.extract_info(str(mix[0])).color
	var staff := tree.get_first_node_in_group("staff")
	var seller = staff.get("_seller") if staff else null
	var options := ["bubbles", "cloud", "hiccups"]
	if is_instance_valid(seller) and seller is Node3D:
		options.append("hair")
	if anchor == null:
		return ""
	Sfx.play("glug", -2.0, 0.7)
	# The cauldron bursts: everyone in the shop looks surprised.
	CharacterLook.react(tree, "surprised", 2.5)
	match options[randi() % options.size()]:
		"bubbles":
			_bubbles(anchor, color)
			return TranslationServer.translate("Des bulles irisées s'échappent du chaudron et flottent dans la boutique !")
		"cloud":
			_cloud(anchor)
			return TranslationServer.translate("Un minuscule nuage de pluie se forme au-dessus du chaudron…")
		"hair":
			_hair(seller, color)
			return TranslationServer.translate("Pouf ! Les cheveux d'Inès se mettent à briller…")
		_:
			_hiccups(anchor, color)
			return TranslationServer.translate("Le chaudron a le hoquet et crache des nuages colorés. Hic !")


## A mythic potion is born: a fountain of golden sparks, a flash of light,
## a ring of colour sweeping the floor and a golden flash on the screen.
static func mythic_burst(customers: Node, color: Color) -> void:
	var tree := customers.get_tree()
	var anchor := tree.get_first_node_in_group("cauldron") as Node3D
	if anchor == null:
		for node in tree.get_nodes_in_group("draggable"):
			if node is Node3D and (node.scene_file_path.contains("hero_copper_cauldron") or node.scene_file_path.ends_with("botanist_table.tscn")):
				anchor = node
	Sfx.play("chord", 0.0, 0.9)
	Sfx.play("sparkle", 0.0, 0.7)
	CharacterLook.react(tree, "surprised", 2.5)
	Sfx.play("chime", -2.0, 1.2)
	if anchor:
		var sparks := CPUParticles3D.new()
		sparks.amount = 120
		sparks.lifetime = 2.2
		sparks.one_shot = true
		sparks.explosiveness = 0.85
		sparks.direction = Vector3.UP
		sparks.spread = 50.0
		sparks.initial_velocity_min = 2.0
		sparks.initial_velocity_max = 4.5
		sparks.gravity = Vector3(0, -2.5, 0)
		sparks.scale_amount_min = 0.6
		sparks.scale_amount_max = 1.6
		var dot := SphereMesh.new()
		dot.radius = 0.025
		dot.height = 0.05
		dot.radial_segments = 6
		dot.rings = 3
		dot.material = _glow(Color(1.0, 0.85, 0.4), 4.0)
		sparks.mesh = dot
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.95, 0.7))
		ramp.set_color(1, color)
		sparks.color_ramp = ramp
		sparks.position = Vector3(0, 0.9, 0)
		anchor.add_child(sparks)
		sparks.emitting = true
		_expire(sparks, 3.0)
		var flash := OmniLight3D.new()
		flash.light_color = color.lightened(0.3)
		flash.light_energy = 6.0
		flash.omni_range = 7.0
		flash.position = Vector3(0, 1.4, 0)
		anchor.add_child(flash)
		var fade := flash.create_tween()
		fade.tween_property(flash, "light_energy", 0.0, 1.8)
		fade.tween_callback(flash.queue_free)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.45
		torus.outer_radius = 0.5
		ring.mesh = torus
		ring.material_override = _glow(color, 3.0)
		ring.position = Vector3(0, 0.05, 0)
		anchor.add_child(ring)
		var sweep := ring.create_tween().set_parallel()
		sweep.tween_property(ring, "scale", Vector3(9, 1, 9), 1.4)
		sweep.tween_property(ring, "transparency", 1.0, 1.4)
		sweep.chain().tween_callback(ring.queue_free)
	var layer := CanvasLayer.new()
	layer.layer = 90
	tree.root.add_child(layer)
	var veil := ColorRect.new()
	veil.color = Color(1.0, 0.85, 0.45, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	var shine := layer.create_tween()
	shine.tween_property(veil, "color:a", 0.45, 0.15)
	shine.tween_property(veil, "color:a", 0.0, 0.9)
	shine.tween_callback(layer.queue_free)


static func _glow(color: Color, energy := 1.5) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func _expire(node: Node, seconds: float) -> void:
	var timer := node.get_tree().create_timer(seconds)
	var ref: WeakRef = weakref(node)
	timer.timeout.connect(func():
		var still: Node = ref.get_ref()
		if still:
			still.queue_free())


static func _bubbles(anchor: Node3D, color: Color) -> void:
	var bubbles := CPUParticles3D.new()
	bubbles.amount = 40
	bubbles.lifetime = 4.0
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.35
	bubbles.direction = Vector3.UP
	bubbles.spread = 35.0
	bubbles.gravity = Vector3(0, 0.25, 0)
	bubbles.initial_velocity_min = 0.2
	bubbles.initial_velocity_max = 0.5
	bubbles.scale_amount_min = 0.6
	bubbles.scale_amount_max = 1.6
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	sphere.radial_segments = 8
	sphere.rings = 4
	var film := _glow(Color(color, 0.45), 0.8)
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.rim_enabled = true
	film.rim = 1.0
	sphere.material = film
	bubbles.mesh = sphere
	bubbles.position = Vector3(0, 1.0, 0)
	anchor.add_child(bubbles)
	_expire(bubbles, LAST)


static func _cloud(anchor: Node3D) -> void:
	var cloud := Node3D.new()
	cloud.position = Vector3(0, 2.0, 0)
	anchor.add_child(cloud)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.72, 0.74, 0.8)
	for i in 5:
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.16 + (i % 2) * 0.05
		sphere.height = sphere.radius * 2.0
		puff.mesh = sphere
		puff.material_override = grey
		puff.position = Vector3(-0.3 + i * 0.15, sin(i * 1.7) * 0.05, cos(i * 2.3) * 0.08)
		cloud.add_child(puff)
	var rain := CPUParticles3D.new()
	rain.amount = 30
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(0.35, 0.02, 0.12)
	rain.direction = Vector3.DOWN
	rain.gravity = Vector3(0, -6, 0)
	rain.initial_velocity_min = 0.5
	var drop := BoxMesh.new()
	drop.size = Vector3(0.01, 0.07, 0.01)
	drop.material = _glow(Color(0.6, 0.8, 1.0), 0.5)
	rain.mesh = drop
	rain.position = Vector3(0, -0.15, 0)
	cloud.add_child(rain)
	var drift := cloud.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(cloud, "position:x", 0.15, 1.5)
	drift.tween_property(cloud, "position:x", -0.15, 1.5)
	_expire(cloud, LAST)


static func _hair(seller: Node3D, color: Color) -> void:
	var halo := Node3D.new()
	halo.position = Vector3(0, 1.55, 0)
	seller.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 1.2
	halo.add_child(light)
	var sparks := MagicSparkles.make(Vector3(0.35, 0.25, 0.35), Vector3.ZERO, 14)
	halo.add_child(sparks)
	var glow := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.3
	glow.mesh = sphere
	var mat := _glow(Color(color, 0.35), 2.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.material_override = mat
	halo.add_child(glow)
	var pulse := glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(glow, "scale", Vector3.ONE * 1.2, 0.5)
	pulse.tween_property(glow, "scale", Vector3.ONE, 0.5)
	_expire(halo, LAST + 4.0)


static func _hiccups(anchor: Node3D, color: Color) -> void:
	var tree := anchor.get_tree()
	for i in 4:
		var timer := tree.create_timer(i * 1.6)
		var ref: WeakRef = weakref(anchor)
		timer.timeout.connect(func():
			var still := ref.get_ref() as Node3D
			if still == null:
				return
			Sfx.play("glug", -6.0, 1.6)
			var puff := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.18
			sphere.height = 0.36
			puff.mesh = sphere
			var smoke := _glow(Color(color.lightened(0.3), 0.6), 0.6)
			smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			puff.material_override = smoke
			puff.position = Vector3(0, 1.0, 0)
			still.add_child(puff)
			var hic := Label3D.new()
			hic.text = TranslationServer.translate("Hic !")
			hic.font_size = 56
			hic.pixel_size = 0.004
			hic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			hic.no_depth_test = true
			hic.modulate = color.lightened(0.4)
			hic.outline_size = 8
			hic.position = Vector3(0.3, 1.3, 0)
			still.add_child(hic)
			var tween := puff.create_tween().set_parallel()
			tween.tween_property(puff, "position:y", 1.9, 1.4)
			tween.tween_property(puff, "scale", Vector3.ONE * 2.2, 1.4)
			tween.tween_property(smoke, "albedo_color:a", 0.0, 1.4)
			tween.tween_property(hic, "position:y", 1.9, 1.2)
			tween.tween_property(hic, "modulate:a", 0.0, 1.2)
			tween.chain().tween_callback(puff.queue_free)
			tween.chain().tween_callback(hic.queue_free))

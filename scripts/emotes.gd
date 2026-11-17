class_name Emotes
## Little emotion bubbles over creatures and customers (3D, no textures):
##   question(npc)  a gold "?" bobbing over someone waiting for a remedy
##   heart(npc)     a red heart floating up when healed
##   joy(npc)       a burst of sparkles of joy
##   clear(npc)     removes the waiting "?"
## Looping tweens owned by the bubble: they stop when it is freed.


static func question(npc: Node3D) -> void:
	if not is_instance_valid(npc) or npc.has_node("EmoteQuestion"):
		return
	var mark := Label3D.new()
	mark.name = "EmoteQuestion"
	mark.text = "?"
	mark.font_size = 96
	mark.pixel_size = 0.004
	mark.outline_size = 14
	mark.modulate = Color(1.0, 0.85, 0.3)
	mark.outline_modulate = Color(0.35, 0.2, 0.05)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.position = Vector3(0, _top(npc) + 0.25, 0)
	npc.add_child(mark)
	var bob := mark.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(mark, "position:y", mark.position.y + 0.08, 0.7)
	bob.tween_property(mark, "position:y", mark.position.y, 0.7)


static func clear(npc: Node3D) -> void:
	if is_instance_valid(npc) and npc.has_node("EmoteQuestion"):
		npc.get_node("EmoteQuestion").queue_free()


## A heart made of two spheres and a turned box, rising and fading.
static func heart(npc: Node3D) -> void:
	if not is_instance_valid(npc):
		return
	clear(npc)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(1.0, 0.3, 0.42)
	red.emission_enabled = true
	red.emission = Color(1.0, 0.25, 0.4)
	red.emission_energy_multiplier = 1.4
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.no_depth_test = true
	var heart_node := Node3D.new()
	heart_node.name = "EmoteHeart"
	heart_node.position = Vector3(0, _top(npc) + 0.2, 0)
	npc.add_child(heart_node)
	for side in [-1, 1]:
		var lobe := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.07
		sphere.height = 0.14
		lobe.mesh = sphere
		lobe.material_override = red
		lobe.position = Vector3(side * 0.055, 0.03, 0)
		heart_node.add_child(lobe)
	var point := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.12, 0.1)
	point.mesh = box
	point.material_override = red
	point.rotation.z = PI * 0.25
	point.position = Vector3(0, -0.04, 0)
	heart_node.add_child(point)
	heart_node.scale = Vector3.ONE * 0.2
	var rise := heart_node.create_tween()
	rise.tween_property(heart_node, "scale", Vector3.ONE * 1.2, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(heart_node, "position:y", heart_node.position.y + 0.7, 1.4).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(red, "albedo_color:a", 0.0, 1.0).set_delay(0.5)
	rise.tween_callback(heart_node.queue_free)
	var spin := heart_node.create_tween().set_loops()
	spin.tween_property(heart_node, "rotation:y", TAU, 1.6).as_relative()


## A short burst of golden sparkles around the head.
static func joy(npc: Node3D) -> void:
	if not is_instance_valid(npc):
		return
	var burst := MagicSparkles.make(Vector3(0.6, 0.5, 0.6), Vector3(0, _top(npc), 0), 24)
	burst.name = "EmoteJoy"
	burst.one_shot = true
	burst.explosiveness = 0.8
	npc.add_child(burst)
	burst.restart()
	var tree := npc.get_tree()
	if tree:
		var ref: WeakRef = weakref(burst)
		tree.create_timer(3.0).timeout.connect(func():
			var still: Node = ref.get_ref()
			if still:
				still.queue_free())


## Roughly the top of the head: the model's height, or a person's 1.6 m.
static func _top(npc: Node3D) -> float:
	var model := npc.get_node_or_null("Model") as Node3D
	if model:
		var box := ModelLibrary._bounds(model)
		if box.size.y > 0.05:
			return clampf((box.position.y + box.size.y) * model.scale.y + model.position.y, 0.5, 2.2)
	return 1.75

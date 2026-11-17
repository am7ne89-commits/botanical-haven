extends StaticBody3D
## The post owl, on its perch by a window of the front office (built by
## RoomDressing). It breathes and turns its head; when a letter is waiting
## it holds a glowing envelope and a "!" floats over it. A click opens the
## letter (OwlPost).

var _owl: Node3D
var _letter: Node3D
var _mark: Label3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.26, 0.15)
	# Perch: a post on a little base, a crossbar.
	_mesh(_cyl(0.16, 0.2, 0.05), Vector3(0, 0.025, 0), wood)
	_mesh(_cyl(0.025, 0.03, 1.5), Vector3(0, 0.75, 0), wood)
	var bar := _mesh(_cyl(0.022, 0.022, 0.5), Vector3(0, 1.5, 0), wood)
	bar.rotation.z = PI * 0.5
	# The owl (the bestiary's owl model, barn-owl colours), or a drawn one.
	_owl = Node3D.new()
	_owl.position = Vector3(0, 1.52, 0)
	add_child(_owl)
	if ModelLibrary.has_model("creature_owl"):
		ModelLibrary.apply(_owl, "creature_owl", Vector2.ZERO)
		var model := _owl.get_node_or_null("Model") as Node3D
		if model:
			model.scale *= 0.17
		ModelLibrary.tint_model(_owl, Color(0.8, 0.62, 0.42), 0.0, true)
	else:
		var feathers := StandardMaterial3D.new()
		feathers.albedo_color = Color(0.75, 0.6, 0.42)
		var body := _mesh(_sphere(0.14), Vector3(0, 0.16, 0), feathers, _owl)
		body.scale = Vector3(1, 1.3, 0.9)
	# The letter in its beak and the "!" (shown when mail waits).
	_letter = Node3D.new()
	_letter.position = Vector3(0, 0.3, 0.2)
	_owl.add_child(_letter)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.97, 0.92, 0.78)
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.85, 0.5)
	paper.emission_energy_multiplier = 0.6
	var envelope := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.1, 0.01)
	envelope.mesh = box
	envelope.material_override = paper
	_letter.add_child(envelope)
	var seal := StandardMaterial3D.new()
	seal.albedo_color = Color(0.7, 0.1, 0.12)
	_mesh(_sphere(0.018), Vector3(0, 0, 0.008), seal, _letter)
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font_size = 96
	_mark.pixel_size = 0.004
	_mark.modulate = Color(1.0, 0.85, 0.3)
	_mark.outline_size = 12
	_mark.outline_modulate = Color(0.3, 0.15, 0.05)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.position = Vector3(0, 2.25, 0)
	add_child(_mark)
	var bob := _mark.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(_mark, "position:y", 2.33, 0.6)
	bob.tween_property(_mark, "position:y", 2.25, 0.6)
	var look := _owl.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	look.tween_interval(3.0)
	look.tween_property(_owl, "rotation:y", 0.6, 0.5)
	look.tween_interval(1.5)
	look.tween_property(_owl, "rotation:y", -0.4, 0.6)
	look.tween_interval(1.2)
	look.tween_property(_owl, "rotation:y", 0.0, 0.5)
	var shape := CollisionShape3D.new()
	var collision := BoxShape3D.new()
	collision.size = Vector3(0.5, 1.9, 0.5)
	shape.shape = collision
	shape.position.y = 0.95
	add_child(shape)
	var post := get_tree().get_first_node_in_group("owl_post")
	if post:
		post.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var post := get_tree().get_first_node_in_group("owl_post")
	var waiting: bool = post != null and not post.contract.is_empty()
	_letter.visible = waiting
	_mark.visible = post != null and post.has_unread()


func interact() -> void:
	var post := get_tree().get_first_node_in_group("owl_post")
	if post:
		var flap := _owl.create_tween()
		flap.tween_property(_owl, "position:y", 1.62, 0.12)
		flap.tween_property(_owl, "position:y", 1.52, 0.18)
		Sfx.play("hoot", -6.0)
		post.open_letter()


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 10
	return cylinder


func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	return sphere


func _mesh(mesh: Mesh, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

extends StaticBody3D
## The bound collection book on the manager's desk: a green cloth cover,
## cream pages, a gold title band and a small bobbing "Encyclopédie" tag.

signal clicked(book: Node3D)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var cover := StandardMaterial3D.new()
	cover.albedo_color = Color(0.2, 0.36, 0.26)
	cover.roughness = 0.7
	var pages := StandardMaterial3D.new()
	pages.albedo_color = Color(0.96, 0.93, 0.84)
	pages.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.93, 0.74, 0.32)
	gold.metallic = 0.85
	gold.roughness = 0.3
	_box(Vector3(0.24, 0.012, 0.32), Vector3(0, 0.006, 0), cover)
	_box(Vector3(0.225, 0.036, 0.305), Vector3(0.006, 0.03, 0), pages)
	_box(Vector3(0.24, 0.012, 0.32), Vector3(0, 0.054, 0), cover)
	_box(Vector3(0.016, 0.06, 0.32), Vector3(-0.118, 0.03, 0), cover)
	_box(Vector3(0.12, 0.002, 0.03), Vector3(0.01, 0.061, -0.06), gold)
	_box(Vector3(0.06, 0.002, 0.06), Vector3(0.01, 0.061, 0.05), gold)
	var tag := Label3D.new()
	tag.text = "Encyclopédie"
	tag.font_size = 48
	tag.pixel_size = 0.0035
	tag.outline_size = 10
	tag.modulate = Color(1, 0.95, 0.8)
	tag.outline_modulate = Color(0.25, 0.35, 0.25, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 0.3, 0)
	add_child(tag)
	var bob := tag.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(tag, "position:y", 0.36, 1.1)
	bob.tween_property(tag, "position:y", 0.3, 1.1)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.12, 0.36)
	shape.shape = box
	shape.position.y = 0.05
	add_child(shape)


func interact() -> void:
	clicked.emit(self)


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)

extends StaticBody3D
## The shop's little delivery van: a sage-green body, a white roof, dark
## windows, four wheels and the shop's name on the side. Clickable.

signal clicked(van: Node3D)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var paint := _material(Color(0.52, 0.66, 0.54), 0.35)
	var roof := _material(Color(0.95, 0.94, 0.9), 0.4)
	var glass := _material(Color(0.12, 0.16, 0.2), 0.08)
	var tyre := _material(Color(0.08, 0.08, 0.09), 0.9)
	var chrome := _material(Color(0.8, 0.8, 0.82), 0.25)
	chrome.metallic = 0.8
	_box(Vector3(1.5, 1.15, 2.6), Vector3(0, 0.85, 0), paint)
	_box(Vector3(1.52, 0.08, 2.62), Vector3(0, 1.46, 0), roof)
	_box(Vector3(1.42, 0.75, 0.9), Vector3(0, 0.67, 1.65), paint)
	_box(Vector3(1.3, 0.45, 0.04), Vector3(0, 1.05, 2.1), glass).rotation.x = -0.3
	_box(Vector3(0.04, 0.4, 0.6), Vector3(0.76, 1.05, 1.55), glass)
	_box(Vector3(0.04, 0.4, 0.6), Vector3(-0.76, 1.05, 1.55), glass)
	_box(Vector3(1.46, 0.14, 0.08), Vector3(0, 0.4, 2.12), chrome)
	for side in [-1, 1]:
		for z in [-0.85, 1.55]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.28
			wheel.bottom_radius = 0.28
			wheel.height = 0.22
			var mesh := MeshInstance3D.new()
			mesh.mesh = wheel
			mesh.material_override = tyre
			mesh.rotation.z = PI * 0.5
			mesh.position = Vector3(side * 0.72, 0.28, z)
			add_child(mesh)
		var name_tag := Label3D.new()
		name_tag.text = "Botanical Haven"
		name_tag.font_size = 56
		name_tag.pixel_size = 0.004
		name_tag.modulate = Color(0.98, 0.95, 0.88)
		name_tag.position = Vector3(side * 0.76, 0.95, -0.2)
		name_tag.rotation.y = PI * 0.5 * side
		add_child(name_tag)
	var tag := Label3D.new()
	tag.text = "Expéditions"
	tag.font_size = 56
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color(1, 0.97, 0.88)
	tag.outline_modulate = Color(0.25, 0.4, 0.3, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.0, 0)
	add_child(tag)
	var bob := tag.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(tag, "position:y", 2.12, 1.0)
	bob.tween_property(tag, "position:y", 2.0, 1.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.5, 3.6)
	shape.shape = box
	shape.position = Vector3(0, 0.75, 0.4)
	add_child(shape)


func interact() -> void:
	clicked.emit(self)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance

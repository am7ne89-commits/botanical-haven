extends StaticBody3D
## A trophy from the weekly botanical contest: gold, silver or bronze cup on
## a wooden base, with the week engraved. Saved with its tier and week.

const METALS := {
	"gold": Color(0.95, 0.76, 0.3), "silver": Color(0.82, 0.84, 0.86), "bronze": Color(0.76, 0.5, 0.3),
}

var info := {"tier": "gold", "week": 1, "score": 0}


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	_build()


func get_state() -> Dictionary:
	return info.duplicate()


func set_state(state: Dictionary) -> void:
	for key in info:
		if state.has(key):
			info[key] = state[key]
	if is_inside_tree():
		_build()


func _build() -> void:
	for child in get_children():
		child.queue_free()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = METALS.get(info.tier, METALS.gold)
	metal.metallic = 0.9
	metal.roughness = 0.2
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.16)
	wood.roughness = 0.5
	var base := BoxMesh.new()
	base.size = Vector3(0.22, 0.08, 0.22)
	_add(base, wood, Vector3(0, 0.04, 0))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.025
	stem.bottom_radius = 0.05
	stem.height = 0.12
	_add(stem, metal, Vector3(0, 0.14, 0))
	var cup := CylinderMesh.new()
	cup.top_radius = 0.1
	cup.bottom_radius = 0.04
	cup.height = 0.16
	_add(cup, metal, Vector3(0, 0.28, 0))
	for side in [-1, 1]:
		var handle := TorusMesh.new()
		handle.inner_radius = 0.025
		handle.outer_radius = 0.04
		var mesh := _add(handle, metal, Vector3(side * 0.1, 0.29, 0))
		mesh.rotation.z = PI * 0.5
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.4, 0.62, 0.34)
	var sprout := SphereMesh.new()
	sprout.radius = 0.05
	sprout.height = 0.08
	_add(sprout, leaf, Vector3(0, 0.38, 0))
	var plaque := Label3D.new()
	plaque.text = tr("Semaine %d") % int(info.week)
	plaque.font_size = 24
	plaque.pixel_size = 0.002
	plaque.modulate = Color(0.95, 0.85, 0.6)
	plaque.position = Vector3(0, 0.04, 0.112)
	add_child(plaque)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.26, 0.42, 0.26)
	shape.shape = box
	shape.position.y = 0.21
	add_child(shape)


func _add(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance

extends "res://scripts/objects/model_prop.gd"
## A decoration hung on a wall (brass mirror, ivy garland...): like a
## model_prop, but its box lies flat against the wall (footprint = width x
## height, a few centimetres deep), as the drag controller expects.


func _ready() -> void:
	super()
	var footprint: Vector2 = get_meta("footprint", Vector2(0.5, 0.5))
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			child.shape.size = Vector3(footprint.x, footprint.y, 0.08)
			child.position = Vector3(0, footprint.y * 0.5, 0.04)
		elif child is MeshInstance3D and child.mesh is BoxMesh:
			child.mesh.size = Vector3(footprint.x * 0.9, footprint.y * 0.9, 0.04)
			child.position = Vector3(0, footprint.y * 0.5, 0.02)

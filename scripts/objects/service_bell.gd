extends StaticBody3D
## The brass service bell on the office desk. Not draggable on its own: the
## VisitorManager keeps it on top of the desk. A click rings it (a little
## bounce) and announces EventBus.interaction(self, "ring_bell"), which calls
## the next client in right away.

var _visual: Node3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	# Visuals in their own node: the bounce must not scale the physics body.
	_visual = Node3D.new()
	add_child(_visual)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.66, 0.3)
	brass.metallic = 0.9
	brass.roughness = 0.25
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.2, 0.16, 0.12)
	dark.roughness = 0.6
	var base := CylinderMesh.new()
	base.top_radius = 0.065
	base.bottom_radius = 0.07
	base.height = 0.015
	base.material = dark
	_part(base, Vector3(0, 0.0075, 0))
	var dome := SphereMesh.new()
	dome.radius = 0.05
	dome.height = 0.05
	dome.is_hemisphere = true
	dome.material = brass
	_part(dome, Vector3(0, 0.015, 0))
	var knob := SphereMesh.new()
	knob.radius = 0.012
	knob.height = 0.024
	knob.material = brass
	_part(knob, Vector3(0, 0.07, 0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16, 0.12, 0.16)
	shape.shape = box
	shape.position.y = 0.05
	add_child(shape)


func interact() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(_visual, "scale", Vector3(1.15, 0.8, 1.15), 0.06)
	tween.tween_property(_visual, "scale", Vector3.ONE, 0.2)
	EventBus.interaction.emit(self, "ring_bell")


func _part(mesh: Mesh, pos: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	_visual.add_child(part)

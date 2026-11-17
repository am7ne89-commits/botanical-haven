extends Node3D
## Animates the fish: each one swims a slow loop through the tank, turning to
## face where it's going and wiggling its tail.

## Children of this node are the fish (each fish faces +X).
@export var fish_root: Node3D
## Half size of the swimming area, around fish_root.
@export var swim_extents := Vector3(0.36, 0.14, 0.12)

var _time := 0.0


func _process(delta: float) -> void:
	if fish_root == null:
		return
	_time += delta
	var i := 0
	for fish in fish_root.get_children():
		if not fish is Node3D:
			continue
		var speed := 0.35 + i * 0.07
		var t := _time * speed + i * 1.7
		var pos := Vector3(
			sin(t) * swim_extents.x,
			sin(t * 1.3 + i) * swim_extents.y,
			sin(t * 2.0 + i * 0.5) * swim_extents.z)
		var ahead := Vector3(
			sin(t + 0.05) * swim_extents.x,
			sin((t + 0.05) * 1.3 + i) * swim_extents.y,
			sin((t + 0.05) * 2.0 + i * 0.5) * swim_extents.z)
		fish.position = pos
		var dir := ahead - pos
		if dir.length() > 0.0001:
			fish.rotation.y = atan2(-dir.z, dir.x)
		fish.rotation.x = sin(_time * 9.0 + i) * 0.12
		i += 1

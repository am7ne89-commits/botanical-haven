extends Node
## Makes foliage sway gently, as if in a light breeze. Every "draggable"
## object is scanned; meshes whose name starts with one of LEAF_PREFIXES tilt
## a little around the plant's base. An object with a "sway_pivot" meta
## (the hanging plant) swings as a whole around that point instead, except
## the parts listed in its "sway_fixed" meta.

const LEAF_PREFIXES := ["Leaf", "Leaves", "Foliage", "Vine", "Stem"]

## Maximum tilt in radians in a light breeze.
@export var strength := 0.035
## The ambience: its wind makes the foliage move more (rain) or less (night).
@export var weather: Node
@export var speed := 1.1
## Where leaves pivot, in the plant's own space, when it has no sway_pivot.
@export var default_pivot := Vector3(0, 0.3, 0)

var _time := 0.0
## The swaying objects, listed again once a second (not searched every frame).
var _objects: Array = []
var _list_tick := 0.0


func _process(delta: float) -> void:
	_time += delta
	# A slow swell so the breeze comes and goes.
	var wind: float = weather.wind if weather else 0.4
	var gust := (0.7 + 0.3 * sin(_time * 0.37) * sin(_time * 0.23 + 1.0)) * (0.6 + wind * 1.4)
	# Stronger wind also shakes things a little faster.
	_time += delta * wind * 0.8
	_list_tick -= delta
	if _list_tick <= 0.0:
		_list_tick = 1.0
		_objects = get_tree().get_nodes_in_group("draggable").filter(func(o): return o is Node3D and not _parts(o).is_empty())
	for object in _objects:
		if is_instance_valid(object):
			_sway(object, gust)


## The swaying meshes of each object are found once and kept in a meta
## ("_sway_parts"); furniture gets an empty list and costs nothing after.
func _parts(object: Node3D) -> Array:
	var parts: Array = object.get_meta("_sway_parts", [])
	if object.has_meta("_sway_parts"):
		# Rebuilt if a mesh went away (e.g. a hybrid regrowing its leaves).
		var valid := true
		for part in parts:
			if not is_instance_valid(part):
				valid = false
				break
		if valid:
			return parts
	parts = []
	var swings_whole := object.has_meta("sway_pivot")
	var fixed: PackedStringArray = object.get_meta("sway_fixed", PackedStringArray())
	for child in object.get_children():
		if not child is MeshInstance3D:
			continue
		if swings_whole:
			if fixed.has(child.name):
				continue
		elif not _is_leaf(child.name):
			continue
		if not child.has_meta("_sway_base"):
			child.set_meta("_sway_base", child.transform)
		parts.append(child)
	object.set_meta("_sway_parts", parts)
	return parts


func _sway(object: Node3D, gust: float) -> void:
	var parts := _parts(object)
	if parts.is_empty():
		return
	var swings_whole := object.has_meta("sway_pivot")
	var pivot: Vector3 = object.get_meta("sway_pivot", default_pivot)
	var phase := float(object.get_instance_id() % 1000) * 0.37
	var amount := strength * gust * (1.4 if swings_whole else 1.0)
	for index in parts.size():
		var child: MeshInstance3D = parts[index]
		var base: Transform3D = child.get_meta("_sway_base")
		# Each leaf moves a little out of step with its neighbours.
		var offset := 0.0 if swings_whole else index * 0.9
		var t := _time * speed + phase + offset
		var tilt := Basis(Vector3.RIGHT, sin(t) * amount) * Basis(Vector3.FORWARD, sin(t * 0.8 + 1.3) * amount * 0.7)
		child.transform = Transform3D(tilt, pivot - tilt * pivot) * base


func _is_leaf(node_name: String) -> bool:
	for prefix in LEAF_PREFIXES:
		if node_name.begins_with(prefix):
			return true
	return false

extends Node3D
## A plant hanging from a ceiling beam. Its origin is the hook on the beam;
## "level" sets how far down the pot hangs (R cycles it).

const DROPS := [0.35, 0.7, 1.05]

@export var level := 1

var _bases := {}


func _ready() -> void:
	for child in get_children():
		if child is Node3D:
			_bases[child.name] = child.position
	_apply()


func cycle_level() -> void:
	level = (level + 1) % DROPS.size()
	_apply()


func get_state() -> Dictionary:
	return {"level": level}


func set_state(state: Dictionary) -> void:
	level = clampi(int(state.get("level", level)), 0, DROPS.size() - 1)
	_apply()


func _apply() -> void:
	var drop: float = DROPS[level]
	for child in get_children():
		if not child is Node3D or not _bases.has(child.name):
			continue
		var base: Vector3 = _bases[child.name]
		if child.name == "Hook":
			continue
		if child.name == "Rope":
			child.scale = Vector3(1, drop, 1)
			child.position = Vector3(base.x, -drop * 0.5, base.z)
		else:
			child.position = base + Vector3(0, -drop, 0)
		# Let the sway animation pick up the new resting place.
		if child.has_meta("_sway_base"):
			child.remove_meta("_sway_base")
	if has_meta("sway_pivot"):
		set_meta("sway_pivot", Vector3.ZERO)

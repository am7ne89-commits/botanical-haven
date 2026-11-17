extends Node3D
## Wall frame whose painting changes on each click (5 procedural paintings).

const ART_COUNT := 5

@export var canvas: MeshInstance3D
@export var art := 0


func _ready() -> void:
	_apply()


func interact() -> void:
	art = (art + 1) % ART_COUNT
	_apply()
	# Small wobble so the change feels physical.
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.06, 1.06, 1.0), 0.08)
	tween.tween_property(self, "scale", Vector3.ONE, 0.15)


func get_state() -> Dictionary:
	return {"art": art}


func set_state(state: Dictionary) -> void:
	art = int(state.get("art", art)) % ART_COUNT
	_apply()


func _apply() -> void:
	var material := canvas.get_active_material(0) as ShaderMaterial if canvas else null
	if material:
		material.set_shader_parameter("art", art)

extends Node3D
## A lamp, TV or computer that switches on and off when clicked.
## The light, the glowing parts and the screen fade together.

@export var light: Light3D
## Meshes whose material glows while on (their material should be local to scene).
@export var glow_meshes: Array[MeshInstance3D] = []
## Screens using screen.gdshader; their "power" follows the switch.
@export var screens: Array[MeshInstance3D] = []
@export var on := true

var _light_energy := 1.0
var _tween: Tween


func _ready() -> void:
	if light:
		_light_energy = light.light_energy
	_apply(1.0 if on else 0.0)


func interact() -> void:
	on = not on
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply, 0.0 if on else 1.0, 1.0 if on else 0.0, 0.35)


func get_state() -> Dictionary:
	return {"on": on}


func set_state(state: Dictionary) -> void:
	on = bool(state.get("on", on))
	_apply(1.0 if on else 0.0)


func _apply(amount: float) -> void:
	if light:
		light.light_energy = _light_energy * amount
		light.visible = amount > 0.01
	for mesh in glow_meshes:
		var material := mesh.get_active_material(0) as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = 0.05 + amount * 2.5
	for screen in screens:
		var material := screen.get_active_material(0) as ShaderMaterial
		if material:
			material.set_shader_parameter("power", amount)

extends ColorRect
## Drives the tilt-shift shader as a dynamic depth of field: the sharp band
## glides to whatever is selected (or being moved), and back to the middle
## of the room when nothing is.

@export var controller: Node3D
## While a visitor is talking, focus on them.
@export var visitors: Node
@export var dialogue: Control
@export var smoothing := 4.0

var _focus := 0.46
var _width := 0.2


func _ready() -> void:
	# Nothing to steer while the blur is switched off.
	visibility_changed.connect(func(): set_process(visible))
	set_process(visible)


func _process(delta: float) -> void:
	var material := self.material as ShaderMaterial
	if material == null:
		return
	var target := 0.46
	var camera := get_viewport().get_camera_3d()
	var object = controller.selected if controller else null
	if visitors and dialogue and dialogue.visible and is_instance_valid(visitors.visitor):
		object = visitors.visitor
	if camera and is_instance_valid(object):
		var lift := 1.4 if object == (visitors.visitor if visitors else null) else 0.4
		var screen := camera.unproject_position(object.global_position + Vector3.UP * lift)
		target = clampf(screen.y / maxf(get_viewport_rect().size.y, 1.0), 0.15, 0.85)
	_focus = lerpf(_focus, target, clampf(delta * smoothing, 0.0, 1.0))
	material.set_shader_parameter("focus_center", _focus)
	# A tighter band while something is in focus, for a clearer depth effect.
	_width = lerpf(_width, 0.13 if is_instance_valid(object) else 0.2, clampf(delta * smoothing, 0.0, 1.0))
	material.set_shader_parameter("focus_width", _width)

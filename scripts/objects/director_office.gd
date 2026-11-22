extends "res://scripts/objects/model_prop.gd"
## The director's glazed office (assets/models/furniture/director_office.glb,
## Blender): an atelier-style glass room against the back wall, with warm oak
## frames, an open door, a walnut desk and laptop, a leather chair, ledgers,
## a brass desk lamp, a botanical bookcase and plants. Fixed in place (the
## drag controller locks it). Bernard works here (StaffManager): the model's
## markers give his seat ("SeatPos", the floor under the chair) and the way
## in and out ("InsideDoor", "OutsideDoor"). A click opens his dashboard on
## the laptop.


func _ready() -> void:
	super()
	_add_lamp_light.call_deferred()
	_add_director_spot.call_deferred()


func _marker(marker_name: String) -> Node3D:
	var model := get_node_or_null("Model")
	return model.find_child(marker_name, true, false) as Node3D if model else null


## Where the director sits (world space, on the floor under the chair's
## seat), facing the desk.
func seat_transform() -> Transform3D:
	var seat := _marker("SeatPos")
	var at := seat.global_position if seat else global_transform * Vector3(-0.3, 0, 0.58)
	return Transform3D(global_basis.orthonormalized(), Vector3(at.x, global_position.y, at.z))


## The doorway, inside then outside (world space, on the floor).
func door_points() -> Array:
	var points := []
	for marker_name in ["InsideDoor", "OutsideDoor"]:
		var marker := _marker(marker_name)
		if marker:
			points.append(Vector3(marker.global_position.x, global_position.y, marker.global_position.z))
	return points


## The desk lamp's warm pool of light (no shadows, cheap).
func _add_lamp_light() -> void:
	var glow := _marker("LampGlow")
	if glow == null or glow.get_node_or_null("Light"):
		return
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.82, 0.55)
	light.light_energy = 0.8
	light.omni_range = 1.6
	light.shadow_enabled = false
	glow.add_child(light)


func interact() -> void:
	EventBus.interaction.emit(self, "manager_computer")
	EventBus.object_interacted.emit(self)


## The director's place, sitting properly inside the glass office (a named
## anchor at the seat, StaffManager seats Bernard there).
func _add_director_spot() -> void:
	if has_node("DirectorDeskSpot"):
		return
	var anchor := Marker3D.new()
	anchor.name = "DirectorDeskSpot"
	add_child(anchor)
	anchor.global_transform = seat_transform()

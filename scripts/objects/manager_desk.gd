extends StaticBody3D
## The manager's executive desk: a varnished walnut top on brushed-steel
## frames, an open laptop with a glowing screen, a brass desk lamp (click the
## desk to switch it on or off, saved), contract folders and a leather
## swivel armchair behind it. Built from simple meshes in code, so it costs
## nothing to load. The front faces +Z; the manager sits at -Z.

const SEAT := Vector3(0, 0, -0.5)
## Everything moves forward by this much so the desk and chair together are
## centred on the origin (footprint 1.6 x 1.4).
const SHIFT := 0.1

var lamp_on := true

var _light: OmniLight3D
var _shade: StandardMaterial3D
var _bulb: StandardMaterial3D
var _click: AudioStreamPlayer3D


func _ready() -> void:
	_add_director_spot.call_deferred()
	var walnut := _mat(Color(0.33, 0.2, 0.12), 0.3, 0.0, 0.7)
	var walnut_edge := _mat(Color(0.27, 0.16, 0.09), 0.35, 0.0, 0.6)
	var steel := _mat(Color(0.62, 0.63, 0.65), 0.32, 0.9, 0.6)
	var black_steel := _mat(Color(0.12, 0.12, 0.13), 0.4, 0.7, 0.5)
	var aluminium := _mat(Color(0.72, 0.73, 0.76), 0.28, 0.85, 0.6)
	var leather := _mat(Color(0.36, 0.2, 0.12), 0.42, 0.0, 0.55)
	var leather_dark := _mat(Color(0.26, 0.14, 0.08), 0.45, 0.0, 0.5)
	var brass := _mat(Color(0.85, 0.66, 0.34), 0.3, 0.9, 0.7)
	var paper := _mat(Color(0.97, 0.96, 0.92), 0.85, 0.0, 0.3)
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.2, 0.32, 0.38)
	screen.emission_enabled = true
	screen.emission = Color(0.55, 0.85, 0.95)
	screen.emission_energy_multiplier = 0.9
	screen.roughness = 0.1

	# Desk: walnut top and modesty panel, brushed steel sled frames.
	_box(Vector3(1.6, 0.05, 0.8), Vector3(0, 0.735, 0.2), walnut)
	_box(Vector3(1.6, 0.015, 0.8), Vector3(0, 0.705, 0.2), walnut_edge)
	_box(Vector3(1.44, 0.34, 0.025), Vector3(0, 0.5, 0.52), walnut_edge)
	for side in [-1, 1]:
		_box(Vector3(0.05, 0.7, 0.05), Vector3(side * 0.74, 0.35, -0.13), steel)
		_box(Vector3(0.05, 0.7, 0.05), Vector3(side * 0.74, 0.35, 0.53), steel)
		_box(Vector3(0.05, 0.04, 0.71), Vector3(side * 0.74, 0.02, 0.2), steel)
		_box(Vector3(0.05, 0.04, 0.71), Vector3(side * 0.74, 0.68, 0.2), steel)
	_box(Vector3(0.36, 0.13, 0.5), Vector3(0.48, 0.6, 0.18), walnut_edge)
	_box(Vector3(0.1, 0.012, 0.02), Vector3(0.48, 0.6, -0.075), brass)

	# Laptop: the screen faces the manager (-Z), the lid's back the room.
	_box(Vector3(0.34, 0.016, 0.24), Vector3(0.0, 0.768, 0.12), aluminium)
	_box(Vector3(0.3, 0.003, 0.11), Vector3(0.0, 0.777, 0.1), black_steel)
	var lid := Node3D.new()
	lid.position = Vector3(0.0, 0.776, 0.24)
	lid.rotation.x = 0.32
	add_child(lid)
	_box(Vector3(0.34, 0.23, 0.01), Vector3(0, 0.115, 0), aluminium, lid)
	_box(Vector3(0.31, 0.2, 0.004), Vector3(0, 0.115, -0.007), screen, lid)
	var logo := _box(Vector3(0.04, 0.04, 0.002), Vector3(0, 0.12, 0.006), _glow(Color(0.85, 1.0, 0.9), 1.2), lid)
	logo.rotation.z = PI * 0.25

	# Contract folders and an open file in front of the chair.
	var folder_colors := [Color(0.22, 0.4, 0.3), Color(0.72, 0.52, 0.22), Color(0.3, 0.36, 0.52)]
	for i in folder_colors.size():
		var folder := _box(Vector3(0.24, 0.022, 0.31), Vector3(0.55, 0.771 + i * 0.023, 0.27), _mat(folder_colors[i], 0.7, 0.0, 0.3))
		folder.rotation.y = 0.08 * (i - 1)
	_box(Vector3(0.24, 0.006, 0.32), Vector3(-0.28, 0.763, 0.03), _mat(Color(0.82, 0.68, 0.45), 0.75, 0.0, 0.3)).rotation.y = -0.15
	_box(Vector3(0.2, 0.004, 0.28), Vector3(-0.28, 0.768, 0.03), paper).rotation.y = -0.12
	var pen := _box(Vector3(0.012, 0.012, 0.14), Vector3(-0.15, 0.772, 0.0), brass)
	pen.rotation.y = 0.5

	# A leather-bound notebook with brass corners, and two parchment scrolls.
	var leather_book := _mat(Color(0.4, 0.2, 0.12), 0.5, 0.0, 0.5)
	var notebook := _box(Vector3(0.16, 0.03, 0.22), Vector3(0.3, 0.775, 0.46), leather_book)
	notebook.rotation.y = 0.2
	_box(Vector3(0.14, 0.024, 0.2), Vector3(0.305, 0.775, 0.46), paper).rotation.y = 0.2
	_box(Vector3(0.012, 0.032, 0.22), Vector3(0.38, 0.775, 0.44), brass).rotation.y = 0.2
	var parchment := _mat(Color(0.9, 0.82, 0.62), 0.85, 0.0, 0.3)
	var ribbon := _mat(Color(0.62, 0.14, 0.12), 0.6, 0.0, 0.3)
	for i in 2:
		var scroll := _cylinder(0.022, 0.022, 0.3, Vector3(0.5, 0.782 + i * 0.03, -0.08 + i * 0.012), parchment)
		scroll.rotation.z = PI * 0.5
		scroll.rotation.y = 0.15 * i
		var tie := _cylinder(0.024, 0.024, 0.02, Vector3(0.5, 0.782 + i * 0.03, -0.08 + i * 0.012), ribbon)
		tie.rotation.z = PI * 0.5
	# Brass desk lamp with a green banker's shade.
	_cylinder(0.07, 0.08, 0.025, Vector3(-0.6, 0.772, 0.32), brass)
	_cylinder(0.01, 0.01, 0.3, Vector3(-0.6, 0.92, 0.32), brass)
	_shade = _mat(Color(0.12, 0.38, 0.24), 0.25, 0.2, 0.8)
	_shade.emission_enabled = true
	_shade.emission = Color(0.2, 0.5, 0.3)
	var shade := _cylinder(0.04, 0.11, 0.08, Vector3(-0.6, 1.08, 0.27), _shade)
	shade.rotation.x = -0.35
	_bulb = _glow(Color(1.0, 0.86, 0.6), 3.0)
	_cylinder(0.03, 0.03, 0.01, Vector3(-0.6, 1.04, 0.255), _bulb)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.55)
	_light.light_energy = 0.9
	_light.omni_range = 1.6
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = false
	_light.position = Vector3(-0.55, 0.95, 0.2)
	add_child(_light)

	# Leather swivel armchair, facing the desk front (+Z).
	var chair := Node3D.new()
	chair.name = "Armchair"
	chair.position = SEAT
	add_child(chair)
	_cylinder(0.03, 0.03, 0.3, Vector3(0, 0.2, 0), steel, chair)
	for i in 5:
		var spoke := _box(Vector3(0.04, 0.03, 0.3), Vector3(0, 0.04, 0), steel, chair)
		spoke.rotation.y = i * TAU / 5.0
		spoke.position = Vector3(sin(i * TAU / 5.0), 0, cos(i * TAU / 5.0)) * 0.14 + Vector3(0, 0.04, 0)
	_box(Vector3(0.56, 0.1, 0.52), Vector3(0, 0.42, 0), leather, chair)
	_box(Vector3(0.52, 0.03, 0.48), Vector3(0, 0.485, 0.0), leather_dark, chair)
	_box(Vector3(0.56, 0.62, 0.12), Vector3(0, 0.78, -0.25), leather, chair).rotation.x = -0.12
	_box(Vector3(0.5, 0.12, 0.1), Vector3(0, 1.12, -0.29), leather_dark, chair).rotation.x = -0.12
	for side in [-1, 1]:
		_box(Vector3(0.07, 0.06, 0.4), Vector3(side * 0.3, 0.62, 0.02), leather_dark, chair)
		_box(Vector3(0.03, 0.15, 0.03), Vector3(side * 0.3, 0.53, 0.08), black_steel, chair)

	# Collisions: the desk top (plants can stand on it) and the armchair.
	_shape(Vector3(1.6, 0.76, 0.8), Vector3(0, 0.38, 0.2))
	_shape(Vector3(0.6, 1.0, 0.6), SEAT + Vector3(0, 0.5, 0))
	for child in get_children():
		if child is Node3D:
			child.position.z += SHIFT
	_click = AudioStreamPlayer3D.new()
	_click.stream = load("res://assets/audio/lamp_click.wav")
	_click.unit_size = 4.0
	_click.position = Vector3(-0.6, 1.0, 0.3)
	add_child(_click)
	_apply_lamp()


## A click near the lamp switches it; anywhere else on the desk opens the
## HR panel on the laptop.
func interact() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var mouse := get_viewport().get_mouse_position()
		var hit = Plane(Vector3.UP, global_position.y + 0.9).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit != null and to_local(hit).x > -0.35:
			EventBus.interaction.emit(self, "manager_computer")
			return
	lamp_on = not lamp_on
	_apply_lamp()
	_click.volume_db = -6.0 + GameSettings.effects_db()
	_click.play()
	EventBus.object_interacted.emit(self)


func interact_lamp() -> void:
	lamp_on = not lamp_on
	_apply_lamp()


func get_state() -> Dictionary:
	return {"lamp": lamp_on}


func set_state(state: Dictionary) -> void:
	lamp_on = bool(state.get("lamp", true))
	if is_node_ready():
		_apply_lamp()


## Where the manager sits (world space), facing the desk front.
func seat_transform() -> Transform3D:
	var marker := get_node_or_null("BernardSeatPos") as Node3D
	if marker:
		return marker.global_transform
	return global_transform * Transform3D(Basis(), SEAT + Vector3(0, 0, SHIFT))


func _apply_lamp() -> void:
	_light.visible = lamp_on
	_bulb.emission_energy_multiplier = 3.0 if lamp_on else 0.0
	_shade.emission_energy_multiplier = 0.35 if lamp_on else 0.0


func _mat(color: Color, roughness: float, metallic: float, specular: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = specular
	return material


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, material, parent)


func _cylinder(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	return _add(mesh, at, material, parent)


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	(parent if parent else self).add_child(instance)
	return instance


func _shape(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)


## The director's place, sitting properly inside the glass office (a named
## anchor at the seat, StaffManager seats Bernard there).
func _add_director_spot() -> void:
	if has_node("DirectorDeskSpot"):
		return
	var anchor := Marker3D.new()
	anchor.name = "DirectorDeskSpot"
	add_child(anchor)
	anchor.global_transform = seat_transform()

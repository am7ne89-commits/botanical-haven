extends SubViewportContainer
## Interactive 3D map: a little floating island with one miniature per
## destination: the front office (a loft building), the nursery (a glass
## greenhouse), the job sites (a rooftop terrace), the Wizards' Market (a
## striped stall), the Enchanted Forest (trees) and the four regions of the
## wider world (WorldRegions: a crystal cave, a misty swamp, a domed
## observatory tower, a smoking volcano). The view slowly turns;
## hover a miniature to lift it, click it to travel there (economy_ui). A
## bouncing pin marks where you are.

signal zone_clicked(zone_id: String)

## Destination id -> where it stands, its name and its miniature.
const ZONES := {
	"office": {"pos": Vector3(-0.7, 0, -1.2), "label": "Clinique · Consultation", "model": "loft"},
	"greenhouse": {"pos": Vector3(0.9, 0, -1.3), "label": "Serre", "model": "greenhouse"},
	"forest": {"pos": Vector3(-1.6, 0, 1.0), "label": "Bosquet Murmurant", "model": "forest"},
	"market": {"pos": Vector3(1.6, 0, 1.1), "label": "Bazar Nocturne", "model": "market"},
}

var current_zone := "loft"

var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _tokens := {}
var _pin: Node3D
var _hovered := ""
var _time := 0.0


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(0, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_build_world()
	# The map only animates (and renders) while it is on screen.
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


## The pin: on the office or the nursery, or on the job sites for a client's room.
func set_current(zone_id: String) -> void:
	current_zone = zone_id if ZONES.has(zone_id) else "office"


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y = sin(_time * 0.25) * 0.35
	for id in _tokens:
		var token: Node3D = _tokens[id]
		var lift := 0.25 if id == _hovered else 0.0
		token.position.y = lerpf(token.position.y, lift, clampf(delta * 10.0, 0.0, 1.0))
	if _tokens.has(current_zone):
		var t: Node3D = _tokens[current_zone]
		_pin.position = t.position + Vector3(0, 1.6 + absf(sin(_time * 3.0)) * 0.2, 0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hovered = _zone_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hovered.is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _zone_at(event.position)
		if not id.is_empty():
			zone_clicked.emit(id)


func _zone_at(pos: Vector2) -> String:
	var scale_factor := Vector2(_viewport.size) / size
	var p := pos * scale_factor
	var from := _camera.project_ray_origin(p)
	var to := from + _camera.project_ray_normal(p) * 100.0
	var hit := _pivot.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	if hit.is_empty():
		return ""
	return str(hit.collider.get_meta("zone", ""))


func _build_world() -> void:
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 7.8
	_viewport.add_child(_camera)
	_camera.look_at_from_position(Vector3(6, 6, 6), Vector3(0, 0.3, 0), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_color = Color(1, 0.9, 0.78)
	_viewport.add_child(sun)
	sun.look_at_from_position(Vector3(-3, 6, 2), Vector3.ZERO, Vector3.UP)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 0.92, 0.82)
	env.environment.ambient_light_energy = 0.6
	_viewport.add_child(env)

	# The island: grass on top of a rocky base.
	_pivot.add_child(_cylinder(4.4, 4.2, 0.25, Color(0.62, 0.78, 0.52), Vector3(0, -0.12, 0)))
	_pivot.add_child(_cylinder(4.2, 3.0, 0.9, Color(0.62, 0.52, 0.42), Vector3(0, -0.7, 0)))
	_pivot.add_child(_box(Vector3(0.5, 0.02, 3.2), Color(0.9, 0.84, 0.72), Vector3(0.05, 0.01, 0.15)))
	_pivot.add_child(_box(Vector3(3.2, 0.02, 0.5), Color(0.9, 0.84, 0.72), Vector3(0.05, 0.01, 0.2)))

	for id in ZONES:
		var token := Node3D.new()
		_pivot.add_child(token)
		token.position = ZONES[id].pos
		match str(ZONES[id].model):
			"loft":
				token.add_child(_box(Vector3(1.1, 1.0, 0.9), Color(0.93, 0.86, 0.76), Vector3(0, 0.5, 0)))
				token.add_child(_box(Vector3(1.15, 0.08, 0.95), Color(0.45, 0.32, 0.22), Vector3(0, 1.04, 0)))
				for x in [-0.3, 0.0, 0.3]:
					token.add_child(_box(Vector3(0.18, 0.4, 0.02), Color(0.3, 0.42, 0.55), Vector3(x, 0.55, 0.46)))
			"greenhouse":
				var glass := _box(Vector3(1.1, 0.8, 0.9), Color(0.75, 0.9, 0.95, 0.45), Vector3(0, 0.4, 0))
				token.add_child(glass)
				token.add_child(_prism(Vector3(1.1, 0.4, 0.9), Color(0.75, 0.9, 0.95, 0.5), Vector3(0, 1.0, 0)))
				token.add_child(_sphere(0.25, Color(0.35, 0.62, 0.36), Vector3(-0.2, 0.25, 0)))
				token.add_child(_sphere(0.2, Color(0.42, 0.7, 0.4), Vector3(0.25, 0.22, 0.1)))
			"rooftop":
				token.add_child(_box(Vector3(1.0, 0.9, 0.9), Color(0.72, 0.7, 0.68), Vector3(0, 0.45, 0)))
				token.add_child(_box(Vector3(1.05, 0.08, 0.95), Color(0.75, 0.6, 0.42), Vector3(0, 0.94, 0)))
				token.add_child(_cylinder(0.03, 0.03, 0.5, Color(0.3, 0.3, 0.3), Vector3(0.2, 1.2, 0)))
				token.add_child(_cylinder(0.02, 0.4, 0.15, Color(0.92, 0.55, 0.45), Vector3(0.2, 1.45, 0)))
				token.add_child(_sphere(0.18, Color(0.38, 0.65, 0.38), Vector3(-0.25, 1.1, 0.2)))
			"market":
				# A striped market stall with its counter and goods.
				var wood := Color(0.48, 0.3, 0.18)
				token.add_child(_box(Vector3(0.9, 0.35, 0.4), wood, Vector3(0, 0.18, 0.1)))
				for x in [-0.42, 0.42]:
					token.add_child(_box(Vector3(0.05, 0.85, 0.05), wood, Vector3(x, 0.42, -0.15)))
				for k in 4:
					token.add_child(_box(Vector3(0.24, 0.04, 0.6), Color(0.42, 0.25, 0.55) if k % 2 == 0 else Color(0.95, 0.78, 0.4), Vector3(-0.36 + k * 0.24, 0.88, 0.0)))
				token.add_child(_sphere(0.08, Color(0.4, 1.0, 0.5), Vector3(-0.2, 0.42, 0.1)))
				token.add_child(_sphere(0.07, Color(1.0, 0.75, 0.3), Vector3(0.15, 0.42, 0.12)))
			"tower":
				# The Elite Wizard's sanctum: a little violet tower with a star.
				token.add_child(_cylinder(0.32, 0.38, 0.9, Color(0.4, 0.3, 0.55), Vector3(0, 0.45, 0)))
				token.add_child(_cylinder(0.0, 0.42, 0.5, Color(0.25, 0.18, 0.42), Vector3(0, 1.15, 0)))
				token.add_child(_sphere(0.07, Color(1.0, 0.85, 0.4), Vector3(0, 1.45, 0)))
				token.add_child(_box(Vector3(0.14, 0.22, 0.02), Color(1.0, 0.8, 0.45), Vector3(0, 0.5, 0.37)))
			"forest":
				for t in [[Vector3(-0.35, 0, 0), 0.5], [Vector3(0.3, 0, -0.1), 0.65], [Vector3(0.0, 0, 0.3), 0.42]]:
					var at: Vector3 = t[0]
					var tall: float = t[1]
					token.add_child(_cylinder(0.05, 0.06, tall * 0.5, Color(0.45, 0.32, 0.2), at + Vector3(0, tall * 0.25, 0)))
					token.add_child(_sphere(tall * 0.45, Color(0.3, 0.55, 0.32), at + Vector3(0, tall * 0.75, 0)))
				token.add_child(_sphere(0.06, Color(0.55, 0.9, 1.0), Vector3(0.2, 0.06, 0.3)))
			"caverns":
				var mound := _sphere(0.55, Color(0.55, 0.53, 0.58), Vector3(0, 0.2, 0))
				mound.scale = Vector3(1.2, 0.8, 1.0)
				token.add_child(mound)
				token.add_child(_sphere(0.18, Color(0.12, 0.1, 0.16), Vector3(0, 0.2, 0.45)))
				for k in 4:
					token.add_child(_cylinder(0.0, 0.07, 0.35, Color(0.5, 0.85, 1.0), Vector3(-0.35 + k * 0.22, 0.55 + (k % 2) * 0.08, 0.2)))
			"swamp":
				token.add_child(_cylinder(0.6, 0.6, 0.04, Color(0.25, 0.4, 0.35), Vector3(0, 0.03, 0)))
				for t in [Vector3(-0.35, 0, -0.2), Vector3(0.3, 0, -0.3)]:
					token.add_child(_cylinder(0.04, 0.08, 0.8, Color(0.35, 0.28, 0.22), t + Vector3(0, 0.4, 0)))
					token.add_child(_sphere(0.28, Color(0.3, 0.45, 0.32), t + Vector3(0, 0.85, 0)))
				token.add_child(_sphere(0.07, Color(0.5, 1.0, 0.6), Vector3(0.1, 0.12, 0.25)))
			"observatory":
				token.add_child(_cylinder(0.35, 0.38, 0.9, Color(0.72, 0.68, 0.65), Vector3(0, 0.45, 0)))
				token.add_child(_sphere(0.36, Color(0.45, 0.4, 0.75), Vector3(0, 0.9, 0)))
				var scope := _cylinder(0.05, 0.07, 0.6, Color(0.85, 0.65, 0.3), Vector3(0.15, 1.2, 0))
				scope.rotation.z = -0.7
				token.add_child(scope)
				token.add_child(_sphere(0.05, Color(1.0, 0.95, 0.6), Vector3(-0.3, 1.4, 0.1)))
			"ridge":
				token.add_child(_cylinder(0.12, 0.6, 0.9, Color(0.4, 0.3, 0.27), Vector3(0, 0.45, 0)))
				token.add_child(_sphere(0.14, Color(1.0, 0.45, 0.15), Vector3(0, 0.92, 0)))
				token.add_child(_sphere(0.12, Color(0.55, 0.52, 0.5), Vector3(0.1, 1.15, 0)))
			"patio":
				var red := Color(0.82, 0.32, 0.25)
				token.add_child(_box(Vector3(0.08, 0.9, 0.08), red, Vector3(-0.35, 0.45, 0)))
				token.add_child(_box(Vector3(0.08, 0.9, 0.08), red, Vector3(0.35, 0.45, 0)))
				token.add_child(_box(Vector3(1.0, 0.08, 0.12), red, Vector3(0, 0.93, 0)))
				token.add_child(_box(Vector3(0.85, 0.06, 0.1), red, Vector3(0, 0.75, 0)))
				token.add_child(_cylinder(0.35, 0.35, 0.03, Color(0.4, 0.62, 0.7), Vector3(0.1, 0.02, 0.35)))
				token.add_child(_sphere(0.15, Color(0.3, 0.5, 0.3), Vector3(-0.3, 0.12, -0.3)))
		var label := Label3D.new()
		label.text = tr(str(ZONES[id].label))
		label.font_size = 48
		label.pixel_size = 0.005
		label.no_depth_test = true
		label.outline_size = 10
		label.modulate = Color(0.36, 0.25, 0.17)
		label.outline_modulate = Color(1, 0.97, 0.9)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(0, 1.25, 0)
		token.add_child(label)
		var body := StaticBody3D.new()
		body.set_meta("zone", id)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.3, 1.4, 1.2)
		shape.shape = box
		shape.position = Vector3(0, 0.6, 0)
		body.add_child(shape)
		token.add_child(body)
		_tokens[id] = token

	_pin = Node3D.new()
	_pivot.add_child(_pin)
	_pin.add_child(_sphere(0.14, Color(0.9, 0.4, 0.35), Vector3.ZERO))
	_pin.add_child(_prism(Vector3(0.22, 0.25, 0.22), Color(0.9, 0.4, 0.35), Vector3(0, -0.2, 0), true))


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color)
	instance.position = pos
	return instance


func _box(size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, color, pos)


func _sphere(radius: float, color: Color, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _mesh(mesh, color, pos)


func _cylinder(top: float, bottom: float, height: float, color: Color, pos: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _mesh(mesh, color, pos)


func _prism(size: Vector3, color: Color, pos: Vector3, upside_down := false) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	var instance := _mesh(mesh, color, pos)
	if upside_down:
		instance.rotation.x = PI
	return instance

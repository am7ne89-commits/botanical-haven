extends StaticBody3D
## Hand-built apothecary pieces (no free model fits them), all from simple
## meshes in code, set on the floor, each with its collision box:
##   clock         an antique grandfather clock, its pendulum swinging
##   hourglass     a brass hourglass; a click turns it over
##   scale         apothecary scales on a wooden base, gently balancing
##   mortar        a stone mortar and pestle with herbs
##   crystal_ball  a crystal ball on a brass stand; a click shows a vision:
##                 the next rare visitor (who then really comes next) and
##                 the magical weather
##   lantern       a standing magic lantern; a click lights it in turn
##                 warm, violet, cyan, then off
##   lectern       a carved lectern holding an open grimoire (book model)

@export var kind := "clock"

var _hourglass: Node3D
var _light: OmniLight3D
var _glass: StandardMaterial3D
var _hue := 0
const HUES := [Color(1.0, 0.75, 0.45), Color(0.75, 0.5, 1.0), Color(0.45, 0.85, 1.0)]


func _ready() -> void:
	collision_layer = 3
	collision_mask = 0
	var size := Vector3(0.4, 0.5, 0.4)
	match kind:
		"clock":
			size = _build_clock()
		"hourglass":
			size = _build_hourglass()
		"scale":
			size = _build_scale()
		"mortar":
			size = _build_mortar()
		"crystal_ball":
			size = _build_crystal_ball()
		"lantern":
			size = _build_lantern()
		"lectern":
			size = _build_lectern()
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)


func interact() -> void:
	match kind:
		"hourglass":
			Sfx.play("clink", -8.0)
			var turn := _hourglass.create_tween().set_trans(Tween.TRANS_BACK)
			turn.tween_property(_hourglass, "rotation:z", _hourglass.rotation.z + PI, 0.6)
		"crystal_ball":
			_vision()
		"lantern":
			_cycle_lantern()
		"lectern":
			var grimoire := get_tree().current_scene.find_child("Grimoire", true, false) if get_tree().current_scene else null
			if grimoire and grimoire.has_method("toggle"):
				grimoire.toggle()


# ------------------------------------------------------------- helpers ----

func _mat(color: Color, roughness := 0.7, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := _mat(color, 0.4)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(size: Vector3, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _cyl(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 14
	mesh.mesh = cylinder
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _sphere(radius: float, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mesh.mesh = sphere
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


# -------------------------------------------------------------- pieces ----

func _build_clock() -> Vector3:
	var wood := _mat(Color(0.36, 0.2, 0.12), 0.5)
	var dark := _mat(Color(0.22, 0.12, 0.07), 0.5)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	_box(Vector3(0.5, 0.12, 0.36), Vector3(0, 0.06, 0), dark)
	_box(Vector3(0.4, 1.3, 0.3), Vector3(0, 0.77, 0), wood)
	_box(Vector3(0.52, 0.5, 0.36), Vector3(0, 1.67, 0), wood)
	_box(Vector3(0.56, 0.08, 0.4), Vector3(0, 1.96, 0), dark)
	_cyl(0.18, 0.18, 0.02, Vector3(0, 1.68, 0.18), _mat(Color(0.97, 0.93, 0.82)), self).rotation.x = PI * 0.5
	_cyl(0.19, 0.19, 0.015, Vector3(0, 1.68, 0.175), brass).rotation.x = PI * 0.5
	for hand in [[0.12, 0.5], [0.08, 2.2]]:
		var arm := _box(Vector3(0.012, hand[0], 0.006), Vector3(0, 1.68, 0.195), dark)
		arm.rotation.z = hand[1]
	# Pendulum behind a glass door, swinging.
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 1.35, 0.13)
	add_child(pivot)
	_cyl(0.008, 0.008, 0.6, Vector3(0, -0.3, 0), brass, pivot)
	_cyl(0.07, 0.07, 0.02, Vector3(0, -0.62, 0), brass, pivot).rotation.x = PI * 0.5
	var swing := pivot.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	swing.tween_property(pivot, "rotation:z", 0.22, 1.0)
	swing.tween_property(pivot, "rotation:z", -0.22, 1.0)
	var glass := _mat(Color(0.85, 0.95, 1.0, 0.18), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(Vector3(0.3, 0.8, 0.01), Vector3(0, 0.95, 0.155), glass)
	return Vector3(0.56, 2.0, 0.4)


func _build_hourglass() -> Vector3:
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var sand := _mat(Color(0.95, 0.8, 0.5), 0.9)
	var glass := _mat(Color(0.85, 0.95, 1.0, 0.3), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hourglass = Node3D.new()
	_hourglass.position.y = 0.17
	add_child(_hourglass)
	for y in [-0.15, 0.15]:
		_cyl(0.09, 0.09, 0.025, Vector3(0, y, 0), brass, _hourglass)
	for k in 3:
		var angle := k * TAU / 3.0
		_cyl(0.008, 0.008, 0.3, Vector3(cos(angle) * 0.075, 0, sin(angle) * 0.075), brass, _hourglass)
	_cyl(0.012, 0.065, 0.13, Vector3(0, 0.07, 0), glass, _hourglass)
	_cyl(0.065, 0.012, 0.13, Vector3(0, -0.07, 0), glass, _hourglass)
	_cyl(0.01, 0.055, 0.07, Vector3(0, -0.1, 0), sand, _hourglass)
	return Vector3(0.22, 0.34, 0.22)


func _build_scale() -> Vector3:
	var wood := _mat(Color(0.45, 0.29, 0.17), 0.6)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	_box(Vector3(0.4, 0.05, 0.22), Vector3(0, 0.025, 0), wood)
	_cyl(0.015, 0.02, 0.42, Vector3(0, 0.26, 0), brass)
	var beam := Node3D.new()
	beam.position.y = 0.47
	add_child(beam)
	_box(Vector3(0.36, 0.012, 0.012), Vector3.ZERO, brass, beam)
	for side in [-1, 1]:
		_cyl(0.003, 0.003, 0.14, Vector3(side * 0.17, -0.07, 0), brass, beam)
		_cyl(0.06, 0.05, 0.015, Vector3(side * 0.17, -0.145, 0), brass, beam)
	_sphere(0.025, Vector3(-0.17, -0.12, 0), _glow(Color(0.5, 1.0, 0.6), 0.8), beam)
	var tip := beam.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tip.tween_property(beam, "rotation:z", 0.08, 1.6)
	tip.tween_property(beam, "rotation:z", -0.05, 1.6)
	return Vector3(0.4, 0.5, 0.22)


func _build_mortar() -> Vector3:
	var stone := _mat(Color(0.62, 0.6, 0.57), 0.9)
	_cyl(0.13, 0.09, 0.14, Vector3(0, 0.07, 0), stone)
	_cyl(0.11, 0.11, 0.02, Vector3(0, 0.13, 0), _mat(Color(0.35, 0.5, 0.3), 0.9))
	var pestle := _cyl(0.018, 0.03, 0.22, Vector3(0.04, 0.2, 0), _mat(Color(0.7, 0.68, 0.64), 0.8))
	pestle.rotation.z = -0.5
	for i in 4:
		var leaf := _sphere(0.025, Vector3(0.16 + i * 0.03, 0.01, 0.05 - i * 0.03), _mat(Color(0.4, 0.6, 0.35), 0.7))
		leaf.scale = Vector3(1, 0.3, 1.6)
	return Vector3(0.3, 0.3, 0.3)


func _build_crystal_ball() -> Vector3:
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var wood := _mat(Color(0.25, 0.14, 0.1), 0.5)
	_cyl(0.16, 0.2, 0.08, Vector3(0, 0.04, 0), wood)
	for k in 3:
		var angle := k * TAU / 3.0
		var claw := _cyl(0.012, 0.02, 0.16, Vector3(cos(angle) * 0.09, 0.15, sin(angle) * 0.09), brass)
		claw.rotation = Vector3(sin(angle) * 0.4, 0, -cos(angle) * 0.4)
	_glass = _glow(Color(0.6, 0.75, 1.0), 0.7)
	_glass.albedo_color.a = 0.75
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sphere(0.14, Vector3(0, 0.33, 0), _glass)
	var mist := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	mist.tween_property(_glass, "emission_energy_multiplier", 1.6, 1.8)
	mist.tween_property(_glass, "emission_energy_multiplier", 0.6, 1.8)
	add_child(MagicSparkles.make(Vector3(0.3, 0.3, 0.3), Vector3(0, 0.35, 0), 6))
	return Vector3(0.4, 0.48, 0.4)


func _build_lantern() -> Vector3:
	var iron := _mat(Color(0.18, 0.18, 0.2), 0.4, 0.7)
	_cyl(0.14, 0.18, 0.06, Vector3(0, 0.03, 0), iron)
	_cyl(0.025, 0.03, 1.2, Vector3(0, 0.63, 0), iron)
	_cyl(0.11, 0.14, 0.06, Vector3(0, 1.26, 0), iron)
	_glass = _glow(HUES[0], 2.2)
	_cyl(0.1, 0.1, 0.26, Vector3(0, 1.42, 0), _glass)
	for k in 4:
		var bar := _box(Vector3(0.02, 0.28, 0.02), Vector3(cos(k * PI * 0.5) * 0.105, 1.42, sin(k * PI * 0.5) * 0.105), iron)
		bar.rotation.y = k * PI * 0.5
	_cyl(0.0, 0.15, 0.14, Vector3(0, 1.62, 0), iron)
	_light = OmniLight3D.new()
	_light.light_color = HUES[0]
	_light.light_energy = 0.9
	_light.omni_range = 3.2
	_light.position.y = 1.42
	add_child(_light)
	return Vector3(0.36, 1.7, 0.36)


func _build_lectern() -> Vector3:
	var wood := _mat(Color(0.38, 0.22, 0.12), 0.5)
	_cyl(0.2, 0.24, 0.06, Vector3(0, 0.03, 0), wood)
	_cyl(0.05, 0.07, 1.0, Vector3(0, 0.55, 0), wood)
	var top := _box(Vector3(0.5, 0.04, 0.38), Vector3(0, 1.08, 0), wood)
	top.rotation.x = -0.35
	if ResourceLoader.exists("res://assets/models/props/open_book.glb"):
		var book: Node3D = load("res://assets/models/props/open_book.glb").instantiate()
		add_child(book)
		var bounds := ModelLibrary._bounds(book)
		var fit := 0.42 / maxf(bounds.size.x, 0.01)
		book.scale = Vector3.ONE * fit
		book.position = Vector3(0, 1.11, 0.0) - Vector3(bounds.position.x + bounds.size.x * 0.5, bounds.position.y, bounds.position.z + bounds.size.z * 0.5) * fit
		book.rotation.x = -0.35
	else:
		_box(Vector3(0.42, 0.04, 0.3), Vector3(0, 1.12, 0), _glow(Color(1.0, 0.95, 0.8), 0.3)).rotation.x = -0.35
	add_child(MagicSparkles.make(Vector3(0.4, 0.3, 0.3), Vector3(0, 1.3, 0), 6))
	return Vector3(0.5, 1.2, 0.4)


# --------------------------------------------------------- interactions ----

## A vision in the crystal ball: who the next rare visitor will be (and
## they really are the next magical customer), and the magical weather.
func _vision() -> void:
	Sfx.play("sparkle")
	var flash := create_tween()
	flash.tween_property(_glass, "emission_energy_multiplier", 4.0, 0.2)
	flash.tween_property(_glass, "emission_energy_multiplier", 0.8, 1.0)
	var customers := get_tree().get_first_node_in_group("counter_customers")
	var lines := []
	if customers and customers.has_method("foresee_next"):
		var profile: Dictionary = customers.foresee_next()
		if not profile.is_empty():
			lines.append(tr("La brume s'écarte… « %s » poussera bientôt la porte de la boutique.") % tr(str(profile.who)))
			lines.append(tr("Il lui faudra : %s.") % tr(str(customers.REMEDIES.get(str(profile.remedy), {}).get("name", ""))))
	var weather := get_tree().get_first_node_in_group("weather")
	if weather:
		lines.append("")
		lines.append(tr("Météo magique : %s.") % tr(AmbienceDirector.phase_name(weather)))
	OrderBoard.show_text(get_tree(), tr("Vision de la boule de cristal"), "\n".join(lines))


func _cycle_lantern() -> void:
	if not _light.visible:
		_light.visible = true
		_hue = 0
	else:
		_hue += 1
		if _hue >= HUES.size():
			_light.visible = false
	var color: Color = HUES[_hue % HUES.size()]
	_light.light_color = color
	_glass.emission = color
	_glass.albedo_color = color
	_glass.emission_energy_multiplier = 2.2 if _light.visible else 0.0
	Sfx.play("sparkle", -12.0, 1.2)

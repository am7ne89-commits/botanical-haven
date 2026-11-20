extends "res://scripts/objects/wall_prop.gd"
## The Misting Sanctuary (assets/models/furniture/moon_fountain.glb,
## Blender): a wall fountain of mossy stone and hammered copper with a
## shimmering basin, and a brass misting line with four nozzles.
## It keeps the air ideally humid for tropical plants (Calathea, ferns...)
## all around it: a "humidifier" for the plant care (PlantManager._misted),
## with dew on their leaves. Fine cool mist drifts from the nozzles, the
## basin's water shimmers, and by day small rainbows appear in the mist
## where the sunlight of the glass roof falls. Click it to pause or restart
## the misting (saved).

const RANGE := 4.5

var misting := true

var _shimmer := 0.0
var _built := false
var _mists: Array = []
var _rainbows: Array = []
var _water_material: StandardMaterial3D


func get_state() -> Dictionary:
	return {"misting": misting}


func set_state(state: Dictionary) -> void:
	misting = bool(state.get("misting", true))


func _ready() -> void:
	super()
	add_to_group("humidifier")
	set_process(true)


## True when this fountain mists the air around `pos` (PlantManager).
func mists(pos: Vector3) -> bool:
	return misting and Vector2(pos.x - global_position.x, pos.z - global_position.z).length() < RANGE


func _process(delta: float) -> void:
	super(delta)
	if not _built and has_node("Model"):
		_built = true
		_build_effects()
	_shimmer += delta
	if _water_material:
		_water_material.uv1_offset = Vector3(sin(_shimmer * 0.7) * 0.05, cos(_shimmer * 0.5) * 0.05, 0)
		_water_material.emission_energy_multiplier = 0.25 + 0.15 * sin(_shimmer * 2.3)
	if int(_shimmer * 2.0) != int((_shimmer - delta) * 2.0):
		_update_effects()


func _build_effects() -> void:
	var model := get_node("Model")
	var water := model.find_child("Water", true, false) as MeshInstance3D
	if water:
		_water_material = StandardMaterial3D.new()
		_water_material.albedo_color = Color(0.45, 0.75, 0.82, 0.78)
		_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_material.metallic = 0.4
		_water_material.roughness = 0.04
		_water_material.emission_enabled = true
		_water_material.emission = Color(0.55, 0.85, 1.0)
		water.material_override = _water_material
	for i in 4:
		var nozzle := model.find_child("Nozzle_%d" % i, true, false) as Node3D
		if nozzle == null:
			continue
		var mist := _mist_particles()
		nozzle.add_child(mist)
		_mists.append(mist)
		var rainbow := Sprite3D.new()
		rainbow.texture = _rainbow_texture()
		rainbow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rainbow.shaded = false
		rainbow.transparent = true
		rainbow.pixel_size = 0.0022
		rainbow.position = Vector3(0, -0.35, 0.18)
		rainbow.modulate = Color(1, 1, 1, 0.0)
		nozzle.add_child(rainbow)
		_rainbows.append(rainbow)
	_update_effects()


func _update_effects() -> void:
	var model := get_node_or_null("Model")
	var stream: Node3D = model.find_child("Stream", true, false) as Node3D if model else null
	if stream:
		stream.visible = misting
	for mist in _mists:
		if is_instance_valid(mist):
			mist.emitting = misting
	var sunny := _sunny()
	for rainbow in _rainbows:
		if is_instance_valid(rainbow):
			var goal := 0.55 if misting and sunny else 0.0
			rainbow.modulate.a = move_toward(rainbow.modulate.a, goal, 0.1)


func _sunny() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	return weather != null and int(weather.mode) == 0 and not (weather.has_method("is_night_time") and weather.is_night_time())


## A soft, slow plume of cool mist falling from a nozzle.
func _mist_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 3.0
	p.direction = Vector3(0, -1, 0.4)
	p.spread = 25.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.12
	p.gravity = Vector3(0, -0.03, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.92, 0.97, 1.0, 0.18)
	quad.material = m
	p.mesh = quad
	return p


static var _rainbow: Texture2D


## A small rainbow arc (a ring of the spectrum, upper half).
static func _rainbow_texture() -> Texture2D:
	if _rainbow:
		return _rainbow
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 0.68, 0.74, 0.8, 0.86, 0.92, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.6, 0.3, 1.0, 0), Color(0.4, 0.4, 1.0, 0.7), Color(0.3, 0.9, 0.5, 0.8),
		Color(1.0, 0.95, 0.3, 0.8), Color(1.0, 0.55, 0.2, 0.7), Color(1.0, 0.25, 0.25, 0.5), Color(1, 0.2, 0.2, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 1.0)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 64
	_rainbow = texture
	return _rainbow


func interact() -> void:
	misting = not misting
	Sfx.play("glug", -8.0, 1.3 if misting else 0.8)
	_update_effects()
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Brumisation en marche : air humide pour les plantes tropicales.") if misting else tr("Brumisation à l'arrêt."))
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

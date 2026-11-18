extends StaticBody3D
## The touch of magic on a rare plant (Urban Jungle + Magic Charm), on its
## Blender model once ModelLibrary has put it in:
##   "Floating"  hovers a few centimetres above its brass stand, turning slowly
##   "Buds"      let out a puff of golden sparks when someone walks past
##   "Glow"      (and the buds) light the plant softly, mostly in the evening
## Cheap on an Intel UHD: one small light without shadows, a few particles,
## and a proximity check four times a second.

## Light colour of the plant's glow.
@export var glow_color := Color(1.0, 0.8, 0.45)
## Glow light energy in the evening (a tenth of it by day).
@export var glow_energy := 0.6

var _floating: Node3D
var _floating_base := Vector3.ZERO
var _buds: Node3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _time := randf() * 10.0
var _check := 0.0
var _cooldown := 0.0
var _found := false


func _ready() -> void:
	_light = OmniLight3D.new()
	_light.light_color = glow_color
	_light.omni_range = 1.4
	_light.light_energy = glow_energy * 0.1
	_light.shadow_enabled = false
	_light.position = Vector3(0, 0.45, 0)
	_light.set_meta("own_evening", true)
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	if not _found:
		_find_parts()
	if _floating:
		_floating.position = _floating_base + Vector3(0, sin(_time * 1.3) * 0.012, 0)
		_floating.rotation.y = _time * 0.25
	# The glow follows the evening (the shop's lights take over at night).
	var target := glow_energy * (0.1 + 0.9 * AmbienceDirector.evening_in(get_tree()))
	_light.light_energy = move_toward(_light.light_energy, target, delta * 0.5)
	_cooldown = maxf(0.0, _cooldown - delta)
	_check -= delta
	if _buds and _check <= 0.0:
		_check = 0.25
		if _cooldown <= 0.0 and _someone_near(1.3):
			_cooldown = 4.0
			_burst()


func _find_parts() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	_found = true
	_floating = model.find_child("Floating", true, false) as Node3D
	if _floating:
		_floating_base = _floating.position
	_buds = model.find_child("Buds", true, false) as Node3D
	if _buds:
		_sparks = _make_sparks()
		add_child(_sparks)


func _someone_near(radius: float) -> bool:
	for person in get_tree().get_nodes_in_group("people"):
		if person is Node3D and person.is_visible_in_tree():
			var d: Vector3 = person.global_position - global_position
			d.y = 0
			if d.length() < radius:
				return true
	return false


## A puff of golden sparks rising from the buds.
func _burst() -> void:
	_sparks.restart()
	_sparks.emitting = true
	_light.light_energy = glow_energy * 1.6


func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 28
	p.lifetime = 1.6
	p.explosiveness = 0.7
	p.position = Vector3(0, 0.55, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.gravity = Vector3(0, 0.05, 0)
	p.damping_min = 0.3
	p.damping_max = 0.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.85, 0.45)
	m.albedo_texture = _dot()
	quad.material = m
	p.mesh = quad
	return p


static var _dot_texture: Texture2D


static func _dot() -> Texture2D:
	if _dot_texture:
		return _dot_texture
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	_dot_texture = t
	return t

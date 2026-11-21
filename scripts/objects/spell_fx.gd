extends Node3D
## The visible side of a charm on a plant (Spells): a glowing rune circle
## under the pot, threads of energy spiralling up round the plant in the
## charm's two colours, the plant floating a few centimetres, and the
## charm's own touch:
##   bloom     glowing gold and pink blossoms round the leaves
##   aura      the leaves glow cyan-emerald, much brighter at night
##   serenity  a slow mist of violet stars; nearby customers stay patient
##             (CounterCustomers asks Spells.calms)
##   crystal   (older charm) the same circle and float, lilac
## Checks a few times a second that the charm still works, then fades out.

## A soft round dot for every particle (no hard squares).
static var _dot: Texture2D


static func soft_dot() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.85))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_dot = tex
	return _dot


const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform vec4 tint2 : source_color = vec4(1.0, 0.55, 0.78, 1.0);
uniform float fade = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float outer = smoothstep(0.035, 0.0, abs(r - 0.86));
	float inner = smoothstep(0.03, 0.0, abs(r - 0.6)) * 0.8;
	float band = step(0.62, r) * step(r, 0.84);
	float glyph = band * step(0.55, fract(a * 16.0 / 6.2831 - TIME * 0.08)) * step(0.3, fract(r * 9.0 + a)) * 0.6;
	float star = smoothstep(0.02, 0.0, abs(abs(p.x) + abs(p.y) - 0.42)) * step(r, 0.6) * 0.7;
	float pulse = 0.75 + 0.25 * sin(TIME * 2.2);
	ALBEDO = mix(tint.rgb, tint2.rgb, 0.5 + 0.5 * sin(a * 2.0 + TIME));
	ALPHA = clamp((outer + inner + glyph + star) * pulse * fade, 0.0, 1.0);
}
"""

var spell := ""

var _halo: MeshInstance3D
var _halo_material: ShaderMaterial
var _threads: CPUParticles3D
var _extra: Node3D
var _light: OmniLight3D
var _tick := 0.0
var _calm_tick := 0.0
var _ending := false


func _ready() -> void:
	var info: Dictionary = Spells.SPELLS.get(spell, Spells.SPELLS.bloom)
	var c1: Color = info.color
	var c2: Color = info.color2
	# The rune circle under the pot.
	_halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.orientation = PlaneMesh.FACE_Y
	_halo.mesh = quad
	var shader := Shader.new()
	shader.code = HALO_SHADER
	_halo_material = ShaderMaterial.new()
	_halo_material.shader = shader
	_halo_material.set_shader_parameter("tint", c1)
	_halo_material.set_shader_parameter("tint2", c2)
	_halo_material.set_shader_parameter("fade", 0.0)
	_halo.material_override = _halo_material
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = Vector3(0, 0.015, 0)
	add_child(_halo)
	create_tween().tween_method(func(v): _halo_material.set_shader_parameter("fade", v), 0.0, 1.0, 0.8)
	# Threads of energy spiralling up.
	_threads = _particles(28, 2.4, c1, c2, Vector2(0.025, 0.025))
	_threads.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_threads.emission_ring_axis = Vector3.UP
	_threads.emission_ring_radius = 0.38
	_threads.emission_ring_inner_radius = 0.3
	_threads.emission_ring_height = 0.02
	_threads.direction = Vector3.UP
	_threads.spread = 5.0
	_threads.initial_velocity_min = 0.25
	_threads.initial_velocity_max = 0.45
	_threads.gravity = Vector3.ZERO
	_threads.orbit_velocity_min = 0.25
	_threads.orbit_velocity_max = 0.4
	_threads.radial_accel_min = -0.12
	_threads.radial_accel_max = -0.05
	add_child(_threads)
	# The glow of the charm.
	_light = OmniLight3D.new()
	_light.light_color = c1
	_light.omni_range = 1.5
	_light.shadow_enabled = false
	_light.position = Vector3(0, 0.55, 0)
	_light.set_meta("own_evening", true)
	add_child(_light)
	match spell:
		"bloom":
			_extra = _blossoms(c1, c2)
		"serenity":
			_extra = _star_mist(c1, c2)
		"aura":
			_extra = _particles(14, 3.0, c1, c2, Vector2(0.02, 0.02))
			(_extra as CPUParticles3D).emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			(_extra as CPUParticles3D).emission_sphere_radius = 0.4
			(_extra as CPUParticles3D).gravity = Vector3(0, 0.03, 0)
			_extra.position = Vector3(0, 0.6, 0)
	if _extra:
		add_child(_extra)
	_float(true)
	_refresh()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	_refresh()


func _refresh() -> void:
	if _ending:
		return
	var plant := get_parent()
	if Spells.active(plant) != spell:
		end()
		return
	var night := AmbienceDirector.evening_in(get_tree())
	match spell:
		"aura":
			# The leaves glow, far brighter once night falls.
			_light.light_energy = 0.5 + 1.6 * night
			_light.light_color = Color(0.35, 0.95, 1.0).lerp(Color(0.3, 1.0, 0.6), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001))
		"bloom":
			_light.light_energy = 0.9
		_:
			_light.light_energy = 0.7


## The cast itself: a bright ring of sparks and a chime (the circle and the
## threads stay while the charm works).
func cast_burst() -> void:
	var info: Dictionary = Spells.SPELLS.get(spell, Spells.SPELLS.bloom)
	burst(get_parent(), info.color, info.color2)


static func burst(plant: Node3D, c1: Color, c2: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 60
	p.lifetime = 1.8
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.5
	p.emission_ring_inner_radius = 0.4
	p.emission_ring_height = 0.02
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.5
	p.orbit_velocity_min = 0.3
	p.orbit_velocity_max = 0.5
	p.gravity = Vector3(0, -0.4, 0)
	var ramp := Gradient.new()
	ramp.set_color(0, c1)
	ramp.set_color(1, Color(c2, 0.0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	quad.material = m
	p.mesh = quad
	plant.add_child(p)
	p.position = Vector3(0, 0.05, 0)
	p.emitting = true
	plant.get_tree().create_timer(2.4).timeout.connect(p.queue_free)


## Fades the effects out and lets the plant down.
func end() -> void:
	if _ending:
		return
	_ending = true
	_float(false)
	if _threads:
		_threads.emitting = false
	var fade := create_tween()
	fade.tween_method(func(v): _halo_material.set_shader_parameter("fade", v), 1.0, 0.0, 0.8)
	fade.parallel().tween_property(_light, "light_energy", 0.0, 0.8)
	if _extra:
		fade.parallel().tween_property(_extra, "scale", Vector3.ONE * 0.01, 0.8)
	fade.tween_callback(queue_free)


## The plant's model floats a few centimetres while the charm works.
func _float(on: bool) -> void:
	var plant := get_parent() as Node3D
	var model := plant.get_node_or_null("Model") as Node3D if plant else null
	if model == null:
		return
	var running = plant.get_meta("_spell_float") if plant.has_meta("_spell_float") else null
	if not on:
		if running is Tween:
			running.kill()
		if plant.has_meta("_spell_float_y"):
			var down := model.create_tween().set_trans(Tween.TRANS_SINE)
			down.tween_property(model, "position:y", float(plant.get_meta("_spell_float_y")), 0.6)
			plant.remove_meta("_spell_float_y")
		plant.remove_meta("_spell_float")
		return
	if running is Tween:
		return
	var base_y: float = float(plant.get_meta("_spell_float_y", model.position.y))
	plant.set_meta("_spell_float_y", base_y)
	var tween := model.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(model, "position:y", base_y + 0.1, 1.0)
	tween.tween_callback(_bob.bind(plant, model, base_y))
	plant.set_meta("_spell_float", tween)


func _bob(plant: Node3D, model: Node3D, base_y: float) -> void:
	if _ending or not is_instance_valid(model):
		return
	var bob := model.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(model, "position:y", base_y + 0.13, 1.8)
	bob.tween_property(model, "position:y", base_y + 0.08, 1.8)
	plant.set_meta("_spell_float", bob)


## Glowing blossoms opening round the foliage (Floraison Instantanée).
func _blossoms(c1: Color, c2: Color) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Blossoms"
	var rng := RandomNumberGenerator.new()
	rng.seed = get_parent().get_instance_id()
	for i in 9:
		var flower := Node3D.new()
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(0.18, 0.32)
		flower.position = Vector3(cos(a) * r, rng.randf_range(0.35, 0.8), sin(a) * r)
		var colour := c1 if i % 2 == 0 else c2
		for k in 5:
			var petal := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.022
			sphere.height = 0.016
			sphere.radial_segments = 6
			sphere.rings = 3
			var m := StandardMaterial3D.new()
			m.albedo_color = colour
			m.emission_enabled = true
			m.emission = colour
			m.emission_energy_multiplier = 1.8
			sphere.material = m
			petal.mesh = sphere
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var b := TAU * k / 5.0
			petal.position = Vector3(cos(b) * 0.024, 0, sin(b) * 0.024)
			flower.add_child(petal)
		var heart := MeshInstance3D.new()
		var core := SphereMesh.new()
		core.radius = 0.012
		core.height = 0.024
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(1.0, 0.95, 0.6)
		hm.emission_enabled = true
		hm.emission = Color(1.0, 0.85, 0.4)
		hm.emission_energy_multiplier = 2.5
		core.material = hm
		heart.mesh = core
		flower.add_child(heart)
		flower.scale = Vector3.ONE * 0.01
		holder.add_child(flower)
		var open := flower.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		open.tween_interval(0.15 * i)
		open.tween_property(flower, "scale", Vector3.ONE, 0.5)
	return holder


## A slow mist of violet stars drifting round the plant (Sérénité).
func _star_mist(c1: Color, c2: Color) -> Node3D:
	var p := _particles(26, 4.5, c1, c2, Vector2(0.035, 0.035))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.06
	p.gravity = Vector3(0, 0.02, 0)
	p.orbit_velocity_min = 0.05
	p.orbit_velocity_max = 0.1
	p.position = Vector3(0, 0.6, 0)
	return p


func _particles(amount: int, life: float, c1: Color, c2: Color, size: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	var ramp := Gradient.new()
	ramp.set_color(0, Color(c1, 0.0))
	ramp.add_point(0.2, c1)
	ramp.add_point(0.7, c2)
	ramp.set_color(ramp.get_point_count() - 1, Color(c2, 0.0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	quad.material = m
	p.mesh = quad
	return p

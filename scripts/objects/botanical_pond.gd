extends "res://scripts/objects/model_prop.gd"
## The botanical pond of the Mother Tree's square
## (assets/models/furniture/botanical_pond.glb, Blender): an oval basin of
## mossy river stones, lily pads, three lotus flowers glowing soft pink, a
## clump of reeds and three koi.
## Here: the water ripples (its own shader), the koi swim slow loops under
## the surface, each lotus carries a little pink light that grows warmer in
## the evening, and tiny water spirits (turquoise motes) dance over it.

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.16, 0.42, 0.46, 0.82);
uniform vec4 shallow : source_color = vec4(0.42, 0.72, 0.7, 0.6);
uniform float glow = 0.0;
void fragment() {
	vec2 p = UV * 9.0;
	float t = TIME * 0.6;
	float w = sin(p.x * 1.7 + t) * 0.5 + sin(p.y * 2.3 - t * 1.3) * 0.5 + sin((p.x + p.y) * 1.1 + t * 0.7) * 0.4;
	vec3 n = normalize(vec3(cos(p.x * 1.7 + t) * 0.18, 1.0, cos(p.y * 2.3 - t * 1.3) * 0.18));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec4 c = mix(deep, shallow, 0.5 + 0.25 * w);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a + fresnel * 0.3, 0.0, 0.95);
	ROUGHNESS = 0.04;
	METALLIC = 0.1;
	SPECULAR = 0.9;
	EMISSION = vec3(0.25, 0.85, 0.8) * glow * (0.4 + 0.6 * smoothstep(0.6, 1.0, w));
}
"""

var _koi: Array[Node3D] = []
var _water_material: ShaderMaterial
var _lily_lights: Array[OmniLight3D] = []
var _dressed := false
var _swim_time := randf() * 10.0


func _ready() -> void:
	super._ready()
	add_to_group("botanical_pond")
	set_process(true)


func _process(delta: float) -> void:
	_swim_time += delta
	if not _dressed:
		_dress()
		return
	# The koi: slow loops of different sizes, turning where they swim.
	for i in _koi.size():
		var fish := _koi[i]
		if not is_instance_valid(fish):
			continue
		var speed := 0.25 + i * 0.06
		var t := _swim_time * speed + i * 2.1
		var r := 0.45 + 0.18 * sin(t * 0.7 + i)
		var pos := Vector3(cos(t) * r * 1.15, 0.19 + 0.015 * sin(t * 3.0), sin(t) * r * 0.8)
		var ahead := Vector3(cos(t + 0.05) * r * 1.15, pos.y, sin(t + 0.05) * r * 0.8)
		fish.position = pos
		var dir := ahead - pos
		if dir.length() > 0.0001:
			fish.rotation.y = atan2(-dir.z, dir.x)
		fish.rotation.z = sin(_swim_time * 7.0 + i) * 0.08
	# The lotus lights grow warmer as evening falls.
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var evening := AmbienceDirector.evening_in(get_tree())
		for light in _lily_lights:
			if is_instance_valid(light):
				light.light_energy = 0.25 + 0.75 * evening
		if _water_material:
			_water_material.set_shader_parameter("glow", 0.15 + 0.85 * evening)


## Once the Blender model is in: the water shader, the koi, the lights and
## the water spirits.
func _dress() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	_dressed = true
	var water := model.find_child("Water", true, false) as MeshInstance3D
	if water:
		var shader := Shader.new()
		shader.code = WATER_SHADER
		_water_material = ShaderMaterial.new()
		_water_material.shader = shader
		water.material_override = _water_material
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var fish := model.find_child("Koi_%d" % i, true, false) as Node3D
		if fish:
			_koi.append(fish)
		var lily := model.find_child("Lily_%d" % i, true, false) as Node3D
		if lily:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.62, 0.8)
			light.light_energy = 0.3
			light.omni_range = 0.9
			light.shadow_enabled = false
			light.set_meta("own_evening", true)
			lily.add_child(light)
			_lily_lights.append(light)
	# Little water spirits: turquoise motes dancing just over the water.
	var spirits := MagicSparkles.make(Vector3(1.8, 0.35, 1.2), Vector3(0, 0.45, 0), 24)
	spirits.name = "WaterSpirits"
	var motion := spirits.process_material as ParticleProcessMaterial
	if motion:
		motion.color = Color(0.55, 1.0, 0.92)
		motion.turbulence_enabled = true
		motion.turbulence_noise_strength = 0.5
	add_child(spirits)
	print("🪷 Bassin botanique : nénuphars lumineux, koïs et esprits de l'eau")

extends Node
## PBR pass: as objects appear in the scene, gives their materials a
## consistent finish. Wood and terracotta go matte, leaves get a soft sheen
## and let light through (subsurface scattering and backlight, so they glow
## green against a window), ceramic and glazed pots a light gloss. Each material is tuned only once.
## The "Next-Gen Cozy" pass on top:
##   - opaque leaves become a living foliage shader: light through the leaf
##     (subsurface scattering, off in Basse, and backlight) and a soft
##     breeze in the vertex shader, phase-shifted per plant;
##   - glass gets crisp reflections (roughness 0.05, a clear Fresnel coat);
##   - water (cascade, pools, streams) becomes an animated shader with
##     ripples and glints;
##   - wood gets a procedural grain (NoiseTexture2D normal and roughness
##     maps, stretched along the grain), terracotta and ceramic a fine
##     handmade grain: no more smooth plastic.

const LEAF_WORDS := ["Leaf", "Leaves", "Foliage", "Frond", "Vine", "Stem", "Body", "Arm"]
const WOOD_WORDS := ["Top", "Leg", "Plank", "Shelf", "Board", "Side", "Back", "Drawer", "Cabinet", "Door", "Step", "Rail", "Stand", "Trunk"]
## Blender material names (tools/blender_urban_jungle.py) by family.
const WOOD_NAMES := ["Oak", "Walnut", "Cedar", "Wood", "Plank", "Ebonised"]
const CERAMIC_NAMES := ["Ceramic", "Glaze", "Terracotta", "Clay"]
const LEAF_NAMES := ["Leaf", "Calathea", "Snake", "StarFrond", "Succulent", "CactusGreen", "Fern", "Ivy", "Hearts", "Frond", "Monstera", "Pothos"]
const WATER_NAMES := ["Water", "CascadeWater", "PoolWater", "StreamWater"]

const FOLIAGE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(0.3, 0.6, 0.3, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform vec4 backlight_color : source_color = vec4(0.45, 0.65, 0.2, 1.0);
uniform float sss = 0.35;
uniform float breeze = 1.0;
void vertex() {
	// A soft breeze: the higher the vertex, the more it moves; each plant
	// sways with its own phase.
	vec3 root = NODE_POSITION_WORLD;
	float h = max(VERTEX.y, 0.0);
	float t = TIME * 1.6 + root.x * 1.7 + root.z * 1.3;
	VERTEX.x += sin(t + VERTEX.y * 2.0) * 0.012 * h * breeze;
	VERTEX.z += cos(t * 0.8 + VERTEX.x * 2.5) * 0.009 * h * breeze;
}
void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.6;
	CLEARCOAT = 0.3;
	CLEARCOAT_ROUGHNESS = 0.35;
	BACKLIGHT = backlight_color.rgb;
	SSS_LINE
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec4 colour : source_color = vec4(0.55, 0.8, 0.95, 0.7);
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float glow = 0.15;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = world_pos.xz * 1.6 + vec2(0.0, world_pos.y * 1.6);
	vec3 n1 = texture(ripples, uv + vec2(TIME * 0.05, TIME * 0.11)).rgb;
	vec3 n2 = texture(ripples, uv * 1.7 - vec2(TIME * 0.08, TIME * 0.04)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = colour.rgb;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	EMISSION = colour.rgb * glow * (0.6 + 0.4 * sin(TIME * 2.0 + world_pos.x * 6.0));
	ALPHA = clamp(colour.a + fres * 0.35, 0.0, 1.0);
}
"""

var _foliage_cache := {}
var _water_shader: Shader
var _foliage_shaders := {}
var _wood_cache: Array = []
var _grain_cache: Array = []
var _ripple_cache: NoiseTexture2D


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().get_nodes_in_group("draggable"):
		_tune_object(node)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		_tune_mesh.call_deferred(node)


func _tune_object(object: Node) -> void:
	for child in object.find_children("*", "MeshInstance3D", true, false):
		_tune_mesh(child)


func _tune_mesh(mesh) -> void:
	if not is_instance_valid(mesh) or not mesh is MeshInstance3D or mesh.mesh == null:
		return
	# Only furniture and plants (the room's own walls and floor have their shaders).
	var node: Node = mesh.get_parent()
	var depth := 0
	while node != null and depth < 3 and not node.is_in_group("draggable"):
		node = node.get_parent()
		depth += 1
	if node == null or not node.is_in_group("draggable"):
		return
	for i in mesh.mesh.get_surface_count():
		var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if material == null:
			continue
		# Living foliage and animated water replace the plain material on
		# this mesh (shared per source material).
		if mesh.get_surface_override_material(i) == null and mesh.material_override == null:
			var living := _living_material(material, String(mesh.name))
			if living:
				mesh.set_surface_override_material(i, living)
		if material.has_meta("_tuned"):
			continue
		# The Blender models: tuned by what their material is made of.
		if _tune_by_name(material):
			material.set_meta("_tuned", true)
			continue
		if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		material.set_meta("_tuned", true)
		var part := String(mesh.name)
		if _matches(part, LEAF_WORDS):
			# Leaves: a gentle waxy sheen.
			material.roughness = 0.36
			material.metallic_specular = 0.65
			# A thin waxy coat: leaves look fresh and alive.
			material.clearcoat_enabled = true
			material.clearcoat = 0.35
			material.clearcoat_roughness = 0.3
			material.rim_enabled = true
			material.rim = 0.25
			material.rim_tint = 0.6
			# Light passing through the leaf: soft inner scattering, and a warm
			# green glow when the sun or a lamp is behind it.
			material.subsurf_scatter_enabled = true
			material.subsurf_scatter_strength = 0.35
			material.backlight_enabled = true
			material.backlight = (material.albedo_color * 0.55).lerp(Color(0.55, 0.75, 0.25), 0.3)
			# Fine veins and a soft waxy relief.
			material.normal_enabled = true
			material.normal_texture = _leaf_relief()
			material.normal_scale = 0.35
			material.uv1_triplanar = true
			material.uv1_scale = Vector3(6, 6, 6)
		elif part.begins_with("Pot"):
			var c := material.albedo_color
			# Warm reddish pots read as terracotta (matte), the rest as glazed ceramic.
			if c.r > c.b + 0.2:
				material.roughness = 0.95
				material.metallic_specular = 0.2
			else:
				material.roughness = 0.3
				material.metallic_specular = 0.6
		elif part.begins_with("Soil"):
			# Potting soil: grainy, crumbly, completely matte.
			material.albedo_texture = _soil_texture(false)
			material.normal_enabled = true
			material.normal_texture = _soil_texture(true)
			material.normal_scale = 0.8
			material.uv1_scale = Vector3(3, 3, 3)
			material.roughness = 1.0
		elif _matches(part, WOOD_WORDS):
			material.roughness = maxf(material.roughness, 0.82)
			material.metallic_specular = 0.3


## Finishes for the Urban Jungle models (tools/blender_urban_jungle.py):
## matte terracotta, satin ceramic, waxy leaves, soft gleams on brass,
## copper and glass. True when the material was one of them.
func _tune_by_name(material: StandardMaterial3D) -> bool:
	var name := material.resource_name
	if name == "":
		return false
	if name.begins_with("Terracotta") or name in ["SparePot", "Soil", "Moss", "Sack", "Cork"]:
		material.roughness = 0.94
		material.metallic_specular = 0.2
		if name.begins_with("Terracotta") or name == "SparePot":
			_ceramic_grain(material, true)
	elif name in ["SageCeramic", "CreamCeramic", "NightGlaze"] or (_contains_any(name, CERAMIC_NAMES) and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED):
		# Satin glaze: a soft, broad highlight and a thin clear coat.
		material.roughness = 0.32
		material.metallic_specular = 0.6
		material.clearcoat_enabled = true
		material.clearcoat = 0.25
		material.clearcoat_roughness = 0.35
		_ceramic_grain(material, false)
	elif name.begins_with("Leaf") or name.begins_with("Calathea") or name.begins_with("Snake") or name in ["StarFrond", "Succulent", "CactusGreen"]:
		# Waxy leaves: sheen, a little light through them.
		material.roughness = 0.42
		material.metallic_specular = 0.6
		material.clearcoat_enabled = true
		material.clearcoat = 0.3
		material.clearcoat_roughness = 0.35
		material.backlight_enabled = true
		material.backlight = (material.albedo_color * 0.5).lerp(Color(0.5, 0.72, 0.25), 0.3)
	elif name in ["Brass", "Copper"]:
		material.metallic = 0.9
		material.roughness = 0.28
		material.metallic_specular = 0.7
	elif name in ["BlackMetal"]:
		material.metallic = 0.75
		material.roughness = 0.42
	elif name in ["LightOak", "OakEdge", "Bark", "Rattan", "RattanDark"] or _contains_any(name, WOOD_NAMES):
		material.roughness = maxf(material.roughness, 0.72)
		material.metallic_specular = 0.35
		if _contains_any(name, WOOD_NAMES) or name in ["LightOak", "OakEdge"]:
			_wood_grain(material)
	elif name.contains("Glass") or name.begins_with("Vial") or name in ["Quartz", "Borosilicate", "Lens"]:
		# Real glass: crisp highlights and a clear coat that reflects more at
		# grazing angles (Fresnel).
		material.roughness = 0.05
		material.metallic_specular = 0.9
		material.clearcoat_enabled = true
		material.clearcoat = 1.0
		material.clearcoat_roughness = 0.03
	else:
		return false
	return true


## The foliage or water shader for a material, or null (cached).
func _living_material(material: StandardMaterial3D, part: String) -> ShaderMaterial:
	var name := material.resource_name
	if _contains_any(name, WATER_NAMES) and not name.begins_with("Rain"):
		if _foliage_cache.has(material):
			return _foliage_cache[material]
		if _water_shader == null:
			_water_shader = Shader.new()
			_water_shader.code = WATER_SHADER
		var water := ShaderMaterial.new()
		water.shader = _water_shader
		var c := material.albedo_color
		water.set_shader_parameter("colour", Color(c.r, c.g, c.b, clampf(c.a, 0.45, 0.85)))
		water.set_shader_parameter("ripples", _ripples())
		_foliage_cache[material] = water
		return water
	var leafy := _contains_any(name, LEAF_NAMES) or (name == "" and _matches(part, ["Leaf", "Leaves", "Foliage", "Frond", "Vine"]))
	if not leafy or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or material.emission_enabled:
		return null
	if _foliage_cache.has(material):
		return _foliage_cache[material]
	var foliage := ShaderMaterial.new()
	foliage.shader = _foliage_shader(GraphicsQuality.level() != "low")
	foliage.set_shader_parameter("albedo", material.albedo_color)
	if material.albedo_texture:
		foliage.set_shader_parameter("albedo_tex", material.albedo_texture)
		foliage.set_shader_parameter("use_tex", true)
	foliage.set_shader_parameter("backlight_color", (material.albedo_color * 0.55).lerp(Color(0.55, 0.75, 0.25), 0.3))
	foliage.set_shader_parameter("sss", 0.35)
	_foliage_cache[material] = foliage
	return foliage


## Subsurface scattering has a screen-space cost: left out in Basse.
func _foliage_shader(with_sss: bool) -> Shader:
	if not _foliage_shaders.has(with_sss):
		var shader := Shader.new()
		shader.code = FOLIAGE_SHADER.replace("SSS_LINE", "SSS_STRENGTH = sss;" if with_sss else "")
		_foliage_shaders[with_sss] = shader
	return _foliage_shaders[with_sss]


func _contains_any(text: String, words: Array) -> bool:
	for word in words:
		if text.contains(word):
			return true
	return false


## Wood grain: a stretched noise, as normal map and roughness map.
func _wood(normal: bool) -> NoiseTexture2D:
	if _wood_cache.is_empty():
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 4
		noise.frequency = 0.035
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 12.0
		for as_normal in [false, true]:
			var texture := NoiseTexture2D.new()
			texture.width = 256
			texture.height = 256
			texture.seamless = true
			texture.noise = noise
			texture.as_normal_map = as_normal
			texture.bump_strength = 4.0
			if not as_normal:
				var ramp := Gradient.new()
				ramp.set_color(0, Color(0.62, 0.62, 0.62))
				ramp.set_color(1, Color(0.92, 0.92, 0.92))
				texture.color_ramp = ramp
			_wood_cache.append(texture)
	return _wood_cache[1 if normal else 0]


## The fine handmade grain of terracotta and ceramic.
func _grain(normal: bool) -> NoiseTexture2D:
	if _grain_cache.is_empty():
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.18
		for as_normal in [false, true]:
			var texture := NoiseTexture2D.new()
			texture.width = 128
			texture.height = 128
			texture.seamless = true
			texture.noise = noise
			texture.as_normal_map = as_normal
			texture.bump_strength = 2.5
			if not as_normal:
				var ramp := Gradient.new()
				ramp.set_color(0, Color(0.8, 0.8, 0.8))
				ramp.set_color(1, Color(1.0, 1.0, 1.0))
				texture.color_ramp = ramp
			_grain_cache.append(texture)
	return _grain_cache[1 if normal else 0]


func _ripples() -> NoiseTexture2D:
	if _ripple_cache == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.frequency = 0.05
		_ripple_cache = NoiseTexture2D.new()
		_ripple_cache.width = 128
		_ripple_cache.height = 128
		_ripple_cache.seamless = true
		_ripple_cache.as_normal_map = true
		_ripple_cache.bump_strength = 5.0
		_ripple_cache.noise = noise
	return _ripple_cache


func _wood_grain(material: StandardMaterial3D) -> void:
	material.normal_enabled = true
	material.normal_texture = _wood(true)
	material.normal_scale = 0.45
	material.roughness_texture = _wood(false)
	material.roughness = maxf(material.roughness, 0.78)
	material.uv1_triplanar = true
	# Stretched along one axis: long grain lines.
	material.uv1_scale = Vector3(1.2, 6.0, 1.2)


func _ceramic_grain(material: StandardMaterial3D, matte: bool) -> void:
	material.normal_enabled = true
	material.normal_texture = _grain(true)
	material.normal_scale = 0.3 if matte else 0.15
	if matte:
		material.roughness_texture = _grain(false)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(7, 7, 7)


func _matches(text: String, words: Array) -> bool:
	for word in words:
		if text.begins_with(word):
			return true
	return false


var _soil_cache := {}
var _leaf_cache: NoiseTexture2D


func _leaf_relief() -> NoiseTexture2D:
	if _leaf_cache:
		return _leaf_cache
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.06
	_leaf_cache = NoiseTexture2D.new()
	_leaf_cache.width = 128
	_leaf_cache.height = 128
	_leaf_cache.seamless = true
	_leaf_cache.as_normal_map = true
	_leaf_cache.bump_strength = 3.0
	_leaf_cache.noise = noise
	return _leaf_cache


func _soil_texture(normal: bool) -> NoiseTexture2D:
	if _soil_cache.has(normal):
		return _soil_cache[normal]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.12
	var texture := NoiseTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.seamless = true
	texture.noise = noise
	if normal:
		texture.as_normal_map = true
		texture.bump_strength = 6.0
	else:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.7, 0.7, 0.7))
		ramp.set_color(1, Color(1.1, 1.05, 1.0))
		texture.color_ramp = ramp
	_soil_cache[normal] = texture
	return texture

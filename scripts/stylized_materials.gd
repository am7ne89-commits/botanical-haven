extends RefCounted
## The Phase 2 stylized materials, built from a model's own material and
## shared (cached) per source material:
##   foliage(source)  shaders/stylized_foliage.gdshader: wind sway anchored
##                    at the base, BACKLIGHT translucency, tonal variety;
##   water(source)    shaders/botanical_water.gdshader: two scrolling ripple
##                    normal maps, shallow-to-deep emerald teal, shore foam;
##   glass(source)    shaders/greenhouse_glass.gdshader: clear straight on,
##                    a warm golden Fresnel rim at grazing angles;
##   magic(source)    shaders/magic_charm_glow.gdshader: a soft emission
##                    pulse (1.2 to 2.2) for runes, crystals, elixirs and
##                    the Mother Tree's blossoms; set_strength() lets the
##                    pieces that already breathe with the game (the Mother
##                    Tree's vitality, a geode's charge, an elixir) scale it.
## Used by MaterialTuner, RoomLook, BotanicalPond and those pieces.
## (No class_name: loaded with preload, so no editor class cache is needed.)

const FOLIAGE := preload("res://shaders/stylized_foliage.gdshader")
const WATER := preload("res://shaders/botanical_water.gdshader")
const GLASS := preload("res://shaders/greenhouse_glass.gdshader")
const MAGIC := preload("res://shaders/magic_charm_glow.gdshader")

## Glass panes (Blender material names) that get the greenhouse glass.
const PANE_NAMES := ["RoofGlass", "GreenhouseGlass", "OfficeGlass", "TerrariumGlass"]
## Emissive materials that get the Magic Charm pulse.
const MAGIC_PREFIXES := ["Rune", "Elixir", "MotherBloom", "Blossom", "GeodeCrystal", "TerrCrystal", "CrystalBlossom"]

static var _cache := {}
static var _magic_clear: Shader
static var _ripples: Array[NoiseTexture2D] = []


static func is_pane(name: String) -> bool:
	return name in PANE_NAMES


static func is_magic(material: BaseMaterial3D) -> bool:
	if material == null or not material.emission_enabled:
		return false
	var name := material.resource_name
	for prefix in MAGIC_PREFIXES:
		if name.begins_with(prefix):
			return true
	return name.contains("Crystal")


static func foliage(source: BaseMaterial3D, breeze := 1.0, vertex_weights := 0.0) -> ShaderMaterial:
	var key := ["foliage", source, breeze, vertex_weights]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE
	var c := source.albedo_color if source else Color(0.3, 0.6, 0.3)
	m.set_shader_parameter("albedo", c)
	if source and source.albedo_texture:
		m.set_shader_parameter("albedo_tex", source.albedo_texture)
		m.set_shader_parameter("use_tex", true)
	# Warm lime-emerald light through the leaf, from the leaf's own green.
	m.set_shader_parameter("backlight_color", (c * 0.55).lerp(Color(0.6, 0.8, 0.25), 0.35))
	m.set_shader_parameter("breeze", breeze)
	if vertex_weights > 0.0:
		m.set_shader_parameter("use_vertex_weights", true)
		m.set_shader_parameter("vertex_weight_scale", vertex_weights)
	m.set_shader_parameter("roughness", clampf(source.roughness if source else 0.45, 0.35, 0.6))
	_cache[key] = m
	return m


static func water(source: BaseMaterial3D) -> ShaderMaterial:
	var key := ["water", source]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = WATER
	var c := source.albedo_color if source else Color(0.4, 0.75, 0.7)
	# Shallow: the model's own water colour nudged to emerald teal;
	# deep: a darker, denser teal.
	var shallow := c.lerp(Color(0.38, 0.74, 0.66), 0.5)
	m.set_shader_parameter("shallow_color", Color(shallow.r, shallow.g, shallow.b, 0.5))
	m.set_shader_parameter("deep_color", Color(0.06, 0.32, 0.34, 0.9))
	var textures := ripple_textures()
	m.set_shader_parameter("ripples_a", textures[0])
	m.set_shader_parameter("ripples_b", textures[1])
	_cache[key] = m
	return m


static func glass(source: BaseMaterial3D = null) -> ShaderMaterial:
	var key := ["glass", source]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = GLASS
	if source:
		var c := source.albedo_color
		m.set_shader_parameter("tint", Color(c.r, c.g, c.b, 1.0))
	_cache[key] = m
	return m


## A new material each call (pieces scale their own strength).
static func magic(source: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var see_through := source != null and source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if see_through:
		if _magic_clear == null:
			_magic_clear = Shader.new()
			_magic_clear.code = MAGIC.code.replace("render_mode", "#define CHARM_TRANSPARENT\nrender_mode")
		m.shader = _magic_clear
	else:
		m.shader = MAGIC
	if source:
		m.set_shader_parameter("albedo", source.albedo_color)
		m.set_shader_parameter("emission_color", source.emission)
		m.set_shader_parameter("roughness", source.roughness)
	m.render_priority = source.render_priority if source else 0
	return m


## Scales a glow made by magic() (or a plain emissive material's energy).
static func set_strength(material: Material, value: float) -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("strength", value)
	elif material is BaseMaterial3D:
		var base := float(material.get_meta("_base", (material as BaseMaterial3D).emission_energy_multiplier))
		material.set_meta("_base", base)
		(material as BaseMaterial3D).emission_energy_multiplier = base * value


## The Phase 3 hero plants (assets/models/plants/hero_*.glb,
## hanging_pothos_vine.glb, tools/blender_hero_plants.py): every surface
## of their "Leaves" mesh (leaves and stems) gets the stylized foliage,
## swaying by the weights painted in its vertex colours, and casts no
## shadow (Intel UHD). True once done.
static func dress_hero(model: Node, sway := 1.2) -> bool:
	if model == null:
		return false
	var leaves := model.find_child("Leaves", true, false) as MeshInstance3D
	if leaves == null or leaves.mesh == null:
		return false
	for i in leaves.mesh.get_surface_count():
		var source := leaves.mesh.surface_get_material(i) as BaseMaterial3D
		leaves.set_surface_override_material(i, foliage(source, 1.0, sway))
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := model.find_child("Glow", true, false) as GeometryInstance3D
	if glow:
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


## Two different seamless ripple normal maps (for the two scrolling layers).
static func ripple_textures() -> Array[NoiseTexture2D]:
	if _ripples.is_empty():
		for k in 2:
			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
			noise.frequency = 0.05 if k == 0 else 0.09
			noise.seed = 7 + k * 31
			noise.fractal_octaves = 3
			var texture := NoiseTexture2D.new()
			texture.width = 128
			texture.height = 128
			texture.seamless = true
			texture.as_normal_map = true
			texture.bump_strength = 4.0 if k == 0 else 2.5
			texture.noise = noise
			_ripples.append(texture)
	return _ripples

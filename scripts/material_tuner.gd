extends Node
## PBR pass: as objects appear in the scene, gives their materials a
## consistent finish. Wood and terracotta go matte, leaves get a soft sheen
## and let light through (subsurface scattering and backlight, so they glow
## green against a window), ceramic and glazed pots a light gloss. Each material is tuned only once.

const LEAF_WORDS := ["Leaf", "Leaves", "Foliage", "Frond", "Vine", "Stem", "Body", "Arm"]
const WOOD_WORDS := ["Top", "Leg", "Plank", "Shelf", "Board", "Side", "Back", "Drawer", "Cabinet", "Door", "Step", "Rail", "Stand", "Trunk"]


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
		if material == null or material.has_meta("_tuned"):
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
	elif name in ["SageCeramic", "CreamCeramic", "NightGlaze"]:
		# Satin glaze: a soft, broad highlight and a thin clear coat.
		material.roughness = 0.32
		material.metallic_specular = 0.6
		material.clearcoat_enabled = true
		material.clearcoat = 0.25
		material.clearcoat_roughness = 0.35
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
	elif name in ["LightOak", "OakEdge", "Bark", "Rattan", "RattanDark"]:
		material.roughness = maxf(material.roughness, 0.72)
		material.metallic_specular = 0.35
	elif name.contains("Glass") or name.begins_with("Vial") or name == "Quartz":
		material.roughness = 0.05
		material.metallic_specular = 0.85
	else:
		return false
	return true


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

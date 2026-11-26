class_name RoomLook
## The shop's own surfaces, given a real finish when the Blender room
## (room_front_office_hq.glb) is built: the floor becomes a warm satin oak
## parquet with visible boards (shaders/parquet.gdshader, roughness about
## 0.34 with a clear coat, plus a procedural grain normal map and wear
## roughness map), the plaster walls sage-green painted brick with recessed
## joints and a plaster band up high (shaders/painted_brick.gdshader),
## the perimeter stone wainscot aged brick with emerald moss creeping up
## from the floor (shaders/mossy_brick.gdshader), the paved paths stone
## with relief (roughness about 0.78), the oak counters and timber beams
## grain (NoiseTexture2D normal and roughness maps).
## Called by RoomBuilder; prints a confirmation in the console.

const PARQUET := preload("res://shaders/parquet.gdshader")
const BRICK := preload("res://shaders/painted_brick.gdshader")
const MOSSY := preload("res://shaders/mossy_brick.gdshader")
const STYLIZED := preload("res://scripts/stylized_materials.gd")

## Meshes whose "Stone" is the perimeter wainscot (big shop, nursery bases).
const WAINSCOT_MESHES := ["Room_stone", "StoneBase"]


static func dress(room: Node3D) -> void:
	var parquet := ShaderMaterial.new()
	parquet.shader = PARQUET
	parquet.set_shader_parameter("pattern", 0)
	parquet.set_shader_parameter("previous_pattern", 0)
	parquet.set_shader_parameter("transition", 1.0)
	parquet.set_shader_parameter("relief", 1.2)
	parquet.set_shader_parameter("detail_normal", _noise_texture(true, true))
	parquet.set_shader_parameter("detail_roughness", _noise_texture(false, true))
	parquet.set_shader_parameter("detail_strength", 0.35)
	parquet.set_shader_parameter("wood_roughness", 0.34)
	var brick := ShaderMaterial.new()
	brick.shader = BRICK
	var mossy := ShaderMaterial.new()
	mossy.shader = MOSSY
	var changed := 0
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance.mesh == null:
			continue
		var wainscot := false
		for prefix in WAINSCOT_MESHES:
			wainscot = wainscot or String(instance.name).begins_with(prefix)
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i)
			if source == null:
				continue
			match source.resource_name:
				"FloorPlanks":
					instance.set_surface_override_material(i, parquet)
					changed += 1
				"Plaster":
					instance.set_surface_override_material(i, brick)
					changed += 1
				"Stone":
					instance.set_surface_override_material(i, mossy if wainscot else _grained(source as StandardMaterial3D, 0.9, 0.8))
					changed += 1
				"PavingStone", "Flagstone":
					# The stone paths: matte, with chiselled relief.
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 1.0, 0.78))
					changed += 1
				"HearthStone":
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 0.9, 0.9))
					changed += 1
				"Oak", "CarvedOak":
					# The apothecary counters, gallery and tables: satin oak.
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 0.6, 0.48, true))
					changed += 1
				"Timber":
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 0.55, 0.6, true))
					changed += 1
				"Leaf", "LeafDeep":
					# The room's own leaves sway in the breeze too (stylized foliage).
					instance.set_surface_override_material(i, STYLIZED.foliage(source as BaseMaterial3D, 0.5))
					changed += 1
				"RoofGlass":
					# The cathedral roof: clear straight on, a golden rim at grazing angles.
					instance.set_surface_override_material(i, STYLIZED.glass(source as BaseMaterial3D))
					changed += 1
	print("🏠 Boutique : parquet satiné à grain, briques moussues, chemins de pierre et comptoirs en chêne texturés (%d surfaces)" % changed)


## A copy of a material with a procedural relief map and a roughness map
## (the roughness wanders between about 85 % and 100 % of `roughness`).
static func _grained(source: StandardMaterial3D, normal_scale: float, roughness: float, wood := false) -> StandardMaterial3D:
	if source == null:
		return null
	var material := source.duplicate() as StandardMaterial3D
	material.normal_enabled = true
	material.normal_texture = _noise_texture(true, wood)
	material.normal_scale = normal_scale
	material.roughness_texture = _noise_texture(false, wood)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.roughness = minf(roughness / 0.92, 1.0)
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(1.2, 6.0, 1.2) if wood else Vector3(1.5, 1.5, 1.5)
	return material


## Shared seamless noise maps: wood = stretched, warped simplex grain;
## stone = cellular. normal: as a normal map; else a 0.85-1.0 roughness map.
static var _noise_cache := {}


static func _noise_texture(normal: bool, wood: bool) -> NoiseTexture2D:
	var key := [normal, wood]
	if _noise_cache.has(key):
		return _noise_cache[key]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH if wood else FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.035 if wood else 0.08
	noise.fractal_octaves = 4
	if wood:
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 12.0
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	if normal:
		texture.as_normal_map = true
		texture.bump_strength = 5.0
	else:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.85, 0.85, 0.85))
		ramp.set_color(1, Color(1, 1, 1))
		texture.color_ramp = ramp
	_noise_cache[key] = texture
	return texture

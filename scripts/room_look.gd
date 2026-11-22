class_name RoomLook
## The shop's own surfaces, given a real finish when the Blender room
## (room_front_office_hq.glb) is built: the floor becomes a warm satin oak
## parquet with visible boards (shaders/parquet.gdshader, roughness about
## 0.35 with a clear coat), the plaster walls sage-green painted brick with
## recessed joints and a plaster band up high (shaders/painted_brick.gdshader),
## the stone wainscot and the timber beams get relief and grain.
## Called by RoomBuilder; prints a confirmation in the console.

const PARQUET := preload("res://shaders/parquet.gdshader")
const BRICK := preload("res://shaders/painted_brick.gdshader")


static func dress(room: Node3D) -> void:
	var parquet := ShaderMaterial.new()
	parquet.shader = PARQUET
	parquet.set_shader_parameter("pattern", 0)
	parquet.set_shader_parameter("previous_pattern", 0)
	parquet.set_shader_parameter("transition", 1.0)
	parquet.set_shader_parameter("relief", 1.2)
	var brick := ShaderMaterial.new()
	brick.shader = BRICK
	var changed := 0
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance.mesh == null:
			continue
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
				"Stone", "HearthStone", "PavingStone":
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 0.9, 1.0))
					changed += 1
				"Timber", "Oak":
					instance.set_surface_override_material(i, _grained(source as StandardMaterial3D, 0.55, 0.6, true))
					changed += 1
				"Leaf", "LeafDeep":
					# The room's own leaves sway in the breeze too.
					var foliage := ShaderMaterial.new()
					foliage.shader = _foliage_shader()
					foliage.set_shader_parameter("albedo", (source as BaseMaterial3D).albedo_color if source is BaseMaterial3D else Color(0.3, 0.6, 0.3))
					foliage.set_shader_parameter("backlight_color", Color(0.45, 0.65, 0.2))
					foliage.set_shader_parameter("breeze", 0.5)
					instance.set_surface_override_material(i, foliage)
					changed += 1
	print("🏠 Boutique : parquet satiné, briques vert sauge, pierre et poutres texturées (%d surfaces)" % changed)


static var _foliage: Shader


static func _foliage_shader() -> Shader:
	if _foliage == null:
		_foliage = Shader.new()
		_foliage.code = preload("res://scripts/material_tuner.gd").FOLIAGE_SHADER.replace("SSS_LINE", "")
	return _foliage


## A copy of a material with a procedural relief and roughness map.
static func _grained(source: StandardMaterial3D, normal_scale: float, roughness: float, wood := false) -> StandardMaterial3D:
	if source == null:
		return null
	var material := source.duplicate() as StandardMaterial3D
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH if wood else FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.035 if wood else 0.08
	noise.fractal_octaves = 4
	if wood:
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 12.0
	var normal := NoiseTexture2D.new()
	normal.width = 256
	normal.height = 256
	normal.seamless = true
	normal.as_normal_map = true
	normal.bump_strength = 5.0
	normal.noise = noise
	material.normal_enabled = true
	material.normal_texture = normal
	material.normal_scale = normal_scale
	material.roughness = roughness
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(1.2, 6.0, 1.2) if wood else Vector3(1.5, 1.5, 1.5)
	return material

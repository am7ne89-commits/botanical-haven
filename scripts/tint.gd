class_name Tint
## Colour customisation for furniture and pots. An object can be recoloured
## if it has a "tint_parts" meta (names of the meshes to paint, e.g. the
## armchair's fabric) or, for plants, a "Pot" mesh. The chosen colour index
## is kept in the "tint" meta and saved with the object.

const NAMES := ["Terracotta", "Sauge", "Bleu ciel", "Rose poudré", "Crème", "Moutarde", "Lavande", "Anthracite",
	"Céramique blanche", "Bois sombre", "Doré"]
const COLORS := [
	Color(0.82, 0.5, 0.38),
	Color(0.608, 0.686, 0.569),
	Color(0.6, 0.76, 0.88),
	Color(0.92, 0.7, 0.72),
	Color(0.96, 0.92, 0.84),
	Color(0.9, 0.72, 0.36),
	Color(0.718, 0.639, 0.808),
	Color(0.28, 0.29, 0.31),
	Color(0.95, 0.94, 0.91),
	Color(0.32, 0.21, 0.14),
	Color(0.86, 0.68, 0.32),
]

## The paint brush's finishes: a colour (index in COLORS) and a surface.
const STYLES := {
	"Terracotta": {"index": 0, "finish": "mat", "color": Color(0.82, 0.5, 0.38)},
	"Céramique blanche": {"index": 8, "finish": "émaillé", "color": Color(0.95, 0.94, 0.91)},
	"Bois sombre": {"index": 9, "finish": "bois", "color": Color(0.32, 0.21, 0.14)},
	"Doré": {"index": 10, "finish": "doré", "color": Color(0.86, 0.68, 0.32)},
}


static func parts_of(object: Node) -> PackedStringArray:
	if object.has_meta("tint_parts"):
		return object.get_meta("tint_parts")
	if object.has_node("Pot"):
		return PackedStringArray(["Pot"])
	return PackedStringArray()


static func can_tint(object: Node) -> bool:
	return is_instance_valid(object) and not parts_of(object).is_empty()


## index -1 puts the original colours back.
static func apply(object: Node, index: int) -> void:
	for part in parts_of(object):
		var mesh := object.get_node_or_null(NodePath(part)) as MeshInstance3D
		if mesh == null:
			continue
		if index < 0:
			mesh.material_override = null
			continue
		var original: Material = mesh.get_surface_override_material(0)
		if original == null and mesh.mesh:
			original = mesh.mesh.surface_get_material(0)
		var material: StandardMaterial3D
		if original is StandardMaterial3D:
			material = original.duplicate()
		else:
			material = StandardMaterial3D.new()
			material.roughness = 0.8
		var color: Color = COLORS[index % COLORS.size()]
		# Cushions and seats a shade lighter than the rest of the fabric.
		material.albedo_color = color.lightened(0.15) if String(part).begins_with("Seat") else color
		mesh.material_override = material
	if index < 0:
		object.remove_meta("tint")
	else:
		object.set_meta("tint", index)
	if object.has_meta("pot_finish"):
		set_finish(object, str(object.get_meta("pot_finish")))


const FINISHES := ["mat", "émaillé", "bois", "doré"]


## A paint-brush finish: colour and surface together (see STYLES).
static func apply_style(object: Node, style_name: String) -> void:
	var style: Dictionary = STYLES.get(style_name, {})
	if style.is_empty():
		return
	object.set_meta("pot_finish", style.finish)
	apply(object, style.index)


## Surface of the painted parts: "mat" (raw terracotta), "émaillé" (glossy
## glaze), "bois" (waxed wood) or "doré" (brushed gold).
static func set_finish(object: Node, finish: String) -> void:
	for part in parts_of(object):
		var mesh := object.get_node_or_null(NodePath(part)) as MeshInstance3D
		if mesh == null:
			continue
		var material := mesh.material_override as StandardMaterial3D
		if material == null:
			var original: Material = mesh.mesh.surface_get_material(0) if mesh.mesh else null
			material = original.duplicate() if original is StandardMaterial3D else StandardMaterial3D.new()
			mesh.material_override = material
		material.metallic = 0.0
		material.clearcoat_enabled = false
		match finish:
			"émaillé":
				material.roughness = 0.18
				material.metallic_specular = 0.8
				material.clearcoat_enabled = true
				material.clearcoat = 0.6
			"bois":
				material.roughness = 0.55
				material.metallic_specular = 0.45
				material.clearcoat_enabled = true
				material.clearcoat = 0.25
			"doré":
				material.metallic = 0.85
				material.roughness = 0.28
				material.metallic_specular = 0.9
			_:
				material.roughness = 0.95
				material.metallic_specular = 0.2
	object.set_meta("pot_finish", finish)

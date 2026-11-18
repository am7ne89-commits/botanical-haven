class_name PlantVariants
## Rare variants grown from a cutting at the propagation table (Propagation):
## a magic touch while the cutting roots decides the variant, saved in the
## plant's stats ("variant"); it raises the plant's value for good
## ("value_bonus": income and resale) and repaints its leaves.

const SHADER := preload("res://shaders/plant_variant.gdshader")

## The leaf materials of the Urban Jungle models (tools/blender_urban_jungle.py).
const LEAF_MATERIALS := ["LeafDeep", "LeafMid", "LeafLight", "LeafDark", "CalatheaDark", "CalatheaFeather", "SnakeBand", "SnakeDeep"]

## id: name (French, translated), value bonus, cream patches, glow.
const VARIANTS := {
	"variegata": {"name": "Variegata", "value": 0.8, "variegate": 1.0, "glow": 0.0},
	"lumineuse": {"name": "Lumineuse", "value": 1.0, "variegate": 0.0, "glow": 1.0},
	"variegata_lunaire": {"name": "Variegata lunaire", "value": 1.6, "variegate": 1.0, "glow": 0.8},
}


## The variant a cutting becomes from what it was given while rooting.
static func from_care(moon: bool, crystal: bool) -> String:
	if moon and crystal:
		return "variegata_lunaire"
	if moon:
		return "lumineuse"
	if crystal:
		return "variegata"
	return ""


static func label(variant: String) -> String:
	return TranslationServer.translate(str(VARIANTS.get(variant, {}).get("name", "")))


## A placed plant: repaints it if its stats carry a variant.
static func apply(node: Node3D) -> void:
	if not node.has_meta("plant_state"):
		return
	var variant := str(RoomState.plant(node).get("variant", ""))
	if variant != "":
		paint(node.get_node_or_null("Model"), variant)


## Repaints the leaves of a model (a plant's, or a cutting in its vase).
static func paint(model: Node, variant: String) -> void:
	if model == null or not VARIANTS.has(variant):
		return
	var spec: Dictionary = VARIANTS[variant]
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance.mesh == null:
			continue
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null or not LEAF_MATERIALS.has(source.resource_name):
				continue
			var material := ShaderMaterial.new()
			material.shader = SHADER
			material.set_shader_parameter("base_color", source.albedo_color)
			material.set_shader_parameter("roughness", source.roughness)
			material.set_shader_parameter("variegate", float(spec.variegate))
			material.set_shader_parameter("glow", float(spec.glow))
			instance.set_surface_override_material(i, material)

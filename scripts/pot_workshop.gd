class_name PotWorkshop
## Pot customisation at the potting workshop (care station): a new pot and
## a little hanging charm for a plant. Saved in the plant's stats
## ("pot_style", "charm"); each raises the plant's income and resale value
## (bonus()), and they are shown on its model (apply()).

const SHADER := preload("res://shaders/pot_style.gdshader")
const CHARMS_MODEL := "res://assets/models/props/pot_charms.glb"

## Pot materials of the Blender plants (tools/blender_urban_jungle.py).
const POT_MATERIALS := ["Terracotta", "TerracottaPatina", "SageCeramic", "CreamCeramic", "Rattan", "RattanDark", "NightGlaze"]

## id: name, price, value bonus, look. "gift": only from a regular (Regulars).
const POTS := {
	"terracotta": {"name": "Terre cuite brute", "price": 15, "value": 0.1, "base": Color(0.78, 0.45, 0.32), "accent": Color(0.6, 0.35, 0.25), "pattern": 0, "rough": 0.9},
	"painted": {"name": "Céramique peinte à la main", "price": 40, "value": 0.25, "base": Color(0.95, 0.93, 0.86), "accent": Color(0.25, 0.42, 0.68), "pattern": 1, "rough": 0.35},
	"rattan": {"name": "Rotin tressé", "price": 30, "value": 0.2, "base": Color(0.78, 0.62, 0.4), "accent": Color(0.6, 0.45, 0.28), "pattern": 2, "rough": 0.85},
	"floating_glass": {"name": "Verre flottant enchanté", "price": 90, "value": 0.45, "base": Color(0.75, 0.92, 0.95), "accent": Color(0.55, 1.0, 0.9), "pattern": 3, "rough": 0.05, "glow": 0.6, "float": true},
	# The artisan pots, only at the artisan potting bench (ArtisanBench), each
	# with a little magic aura (aura(): Harmony's magic charm).
	"engraved": {"name": "Terre cuite gravée", "price": 35, "value": 0.22, "aura": 1, "artisan": true, "base": Color(0.76, 0.42, 0.29), "accent": Color(0.5, 0.26, 0.18), "pattern": 4, "rough": 0.85},
	"sage_glaze": {"name": "Céramique émaillée vert sauge", "price": 45, "value": 0.28, "aura": 1, "artisan": true, "base": Color(0.58, 0.67, 0.52), "accent": Color(0.43, 0.55, 0.39), "pattern": 0, "rough": 0.14},
	"macrame": {"name": "Pot suspendu macramé & laiton", "price": 55, "value": 0.3, "aura": 1, "artisan": true, "base": Color(0.82, 0.64, 0.33), "accent": Color(0.94, 0.9, 0.8), "pattern": 5, "rough": 0.3, "metallic": 0.85},
	"moon": {"name": "Pot lunaire luminescent", "price": 110, "value": 0.5, "aura": 3, "artisan": true, "base": Color(0.16, 0.2, 0.3), "accent": Color(0.75, 0.88, 1.0), "pattern": 6, "rough": 0.2, "glow": 1.2},
	"mila": {"name": "Céramique de Mila", "price": 0, "value": 0.6, "base": Color(0.98, 0.9, 0.88), "accent": Color(0.85, 0.45, 0.55), "pattern": 1, "rough": 0.3, "glow": 0.15, "gift": true},
}
const CHARMS := {
	"bell": {"name": "Clochette en laiton", "price": 20, "value": 0.1, "node": "Bell"},
	"quartz": {"name": "Cristal de quartz", "price": 35, "value": 0.15, "node": "Quartz"},
	"ribbon": {"name": "Ruban runique", "price": 25, "value": 0.12, "node": "Ribbon"},
	"theo_bell": {"name": "Grelot porte-bonheur de Théo", "price": 0, "value": 0.3, "node": "Bell", "gift": true},
	"ysaline_quartz": {"name": "Œil de quartz d'Ysaline", "price": 0, "value": 0.35, "node": "Quartz", "gift": true},
}

## Pot rim (radius, height) of the Blender plants, for hanging the charm.
const RIMS := {"monstera": Vector2(0.2, 0.32), "ficus_lyrata": Vector2(0.24, 0.36), "pothos": Vector2(0.14, 0.22), "calathea": Vector2(0.15, 0.24),
	"glow_calathea": Vector2(0.15, 0.24), "sansevieria": Vector2(0.13, 0.24), "spark_bud": Vector2(0.13, 0.22), "star_fern": Vector2(0.15, 0.24),
	"floating_fern": Vector2(0.17, 0.05)}


## Income and resale bonus of a plant's pot and charm.
static func bonus(state: Dictionary) -> float:
	return float(POTS.get(str(state.get("pot_style", "")), {}).get("value", 0.0)) + float(CHARMS.get(str(state.get("charm", "")), {}).get("value", 0.0))


## The magic aura of a plant's pot and substrate (fairy humus adds one).
static func aura(state: Dictionary) -> int:
	var total := int(POTS.get(str(state.get("pot_style", "")), {}).get("aura", 0))
	if str(state.get("substrate", "")) == "fairy":
		total += 1
	return total


static func available(table: Dictionary, gifts: Array, artisan := false) -> Array:
	var out := []
	for id in table:
		if table[id].get("artisan", false) and not artisan:
			continue
		if not table[id].get("gift", false) or gifts.has(id):
			out.append(id)
	return out


static func label(table: Dictionary, id: String) -> String:
	return TranslationServer.translate(str(table.get(id, {}).get("name", "")))


## Shows a plant's pot style and charm (after its model is in place).
static func apply(plant: Node3D) -> void:
	if not plant.has_meta("plant_state"):
		return
	var state := RoomState.plant(plant)
	var style := str(state.get("pot_style", ""))
	if POTS.has(style):
		_paint_pot(plant, POTS[style])
	_hang_charm(plant, str(state.get("charm", "")))


static func _pot_material(spec: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("base", spec.base)
	material.set_shader_parameter("accent", spec.accent)
	material.set_shader_parameter("pattern", int(spec.pattern))
	material.set_shader_parameter("roughness", float(spec.rough))
	material.set_shader_parameter("glow", float(spec.get("glow", 0.0)))
	material.set_shader_parameter("metallic", float(spec.get("metallic", 0.0)))
	return material


static func _paint_pot(plant: Node3D, spec: Dictionary) -> void:
	var material := _pot_material(spec)
	var model := plant.get_node_or_null("Model")
	if model:
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			var instance := mesh as MeshInstance3D
			if instance.mesh == null:
				continue
			for i in instance.mesh.get_surface_count():
				var source := instance.mesh.surface_get_material(i)
				if source and POT_MATERIALS.has(source.resource_name):
					instance.set_surface_override_material(i, material)
	# A drawn plant: its pot mesh (and rim).
	for part in ["Pot", "Rim"]:
		var node := plant.get_node_or_null(part) as GeometryInstance3D
		if node and node.visible:
			node.material_override = material
	# The enchanted glass pot floats a little, the whole plant with it.
	var floating := bool(spec.get("float", false))
	var target := model if model else plant
	var running = plant.get_meta("_pot_float") if plant.has_meta("_pot_float") else null
	if not floating and running is Tween:
		running.kill()
		target.position.y = float(plant.get_meta("_pot_float_y", target.position.y))
		plant.remove_meta("_pot_float")
	elif floating and not (running is Tween):
		var base_y: float = target.position.y
		plant.set_meta("_pot_float_y", base_y)
		var tween := target.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tween.tween_property(target, "position:y", base_y + 0.04, 1.6)
		tween.tween_property(target, "position:y", base_y + 0.015, 1.6)
		plant.set_meta("_pot_float", tween)


static func _hang_charm(plant: Node3D, charm: String) -> void:
	var old := plant.get_node_or_null("PotCharm")
	if old:
		old.queue_free()
	if not CHARMS.has(charm) or not ResourceLoader.exists(CHARMS_MODEL):
		return
	var model := (load(CHARMS_MODEL) as PackedScene).instantiate() as Node3D
	model.name = "PotCharm"
	for child in model.get_children():
		child.visible = String(child.name) == str(CHARMS[charm].node)
	var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
	var rim: Vector2 = RIMS.get(id, Vector2.ZERO)
	if rim == Vector2.ZERO:
		var pot := plant.get_node_or_null("Pot") as MeshInstance3D
		if pot and pot.mesh:
			var box: AABB = pot.transform * pot.mesh.get_aabb()
			rim = Vector2(maxf(box.size.x, box.size.z) * 0.5, box.end.y)
		else:
			rim = Vector2(0.15, 0.25)
	model.position = Vector3(rim.x * 0.72, rim.y - 0.005, rim.x * 0.72)
	model.scale = Vector3.ONE * 1.6
	plant.add_child(model)
	var tween := model.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(model, "rotation:z", 0.12, 1.3)
	tween.tween_property(model, "rotation:z", -0.12, 1.3)

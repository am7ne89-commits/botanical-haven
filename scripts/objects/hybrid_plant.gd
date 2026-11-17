extends StaticBody3D
## A hybrid made at the botanist's table: it grows the shape of its first
## parent (pot, stems, leaves) in a colour neither parent has, with a faint
## shimmer and drifting pollen. It earns three times its parents' average
## and saves who its parents were (get_state / set_state, kept by RoomState).

const LEAF_WORDS := ["Leaf", "Leaves", "Foliage", "Frond", "Vine", "Stem", "Body", "Arm", "Petal", "Flower", "Bloom"]

## {"a": parent id, "b": parent id, "name": "...", "hue": 0..1}
var info := {"a": "monstera", "b": "orchid", "name": "", "hue": 0.8}

var _built := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if not _built:
		_build()


func get_state() -> Dictionary:
	return info.duplicate()


func set_state(state: Dictionary) -> void:
	for key in ["a", "b", "name", "hue", "sat", "val", "glow"]:
		if state.has(key):
			info[key] = state[key]
	if is_inside_tree():
		_build()


## The hybrid's name: a recipe's own ("Cactus doré") or "Monsdée hybride".
func display_name() -> String:
	return str(info.name) if info.has("glow") else "%s hybride" % info.get("name", "Plante")


## Dollars per cycle before health and growth: three times the parents' average.
func base_income() -> float:
	var a := Catalog.get_item(str(info.a))
	var b := Catalog.get_item(str(info.b))
	return (float(a.get("income", 10)) + float(b.get("income", 10))) * 0.5 * 3.0


## Same needs as the parent it looks like.
func needs() -> Dictionary:
	return Catalog.get_item(str(info.a)).get("needs", {"light": "half", "humid": true})


func leaf_color() -> Color:
	return Color.from_hsv(float(info.hue), float(info.get("sat", 0.55)), float(info.get("val", 0.78)))


## A name made of both parents', e.g. Monstera + Orchidée -> "Monsdée".
static func blend_name(a_name: String, b_name: String) -> String:
	var first := a_name.get_slice(" ", 0)
	var second := b_name.get_slice(" ", 0).to_lower()
	return first.substr(0, ceili(first.length() * 0.5)) + second.substr(floori(second.length() * 0.5))


func _build() -> void:
	_built = true
	for child in get_children():
		if child.name in ["Pollen", "DeadLeaves", "Blooms", "NeedIcons", "Pests", "Dew"]:
			continue
		if child is MeshInstance3D or child is CollisionShape3D or child.has_meta("_from_parent"):
			remove_child(child)
			child.queue_free()
	var parent_item := Catalog.get_item(str(info.a))
	var scene_path: String = parent_item.get("scene", "res://scenes/plants/monstera.tscn")
	var scene := load(scene_path) as PackedScene
	if scene == null:
		return
	var donor := scene.instantiate()
	# Recolour the foliage; the pot keeps its own look (and can still be painted).
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = leaf_color()
	leaf.roughness = 0.4
	leaf.emission_enabled = true
	leaf.emission = leaf_color().lightened(0.3)
	leaf.emission_energy_multiplier = 0.25 * float(info.get("glow", 1.0))
	leaf.rim_enabled = true
	leaf.rim = 0.4
	leaf.backlight_enabled = true
	leaf.backlight = leaf_color() * 0.6
	for child in donor.get_children():
		if not (child is Node3D):
			continue
		donor.remove_child(child)
		child.owner = null
		child.set_meta("_from_parent", true)
		add_child(child)
		if child is MeshInstance3D and _is_leaf(String(child.name)):
			child.material_override = leaf
	for key in ["sway_pivot", "sway_fixed", "footprint"]:
		if donor.has_meta(key):
			set_meta(key, donor.get_meta(key))
	donor.free()
	if not has_node("Pollen"):
		_add_pollen()


func _is_leaf(part: String) -> bool:
	for word in LEAF_WORDS:
		if part.begins_with(word):
			return true
	return false


## A few glowing motes drifting up around the leaves.
func _add_pollen() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Pollen"
	particles.amount = 10
	particles.lifetime = 3.0
	particles.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.5, 2))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.35
	process.direction = Vector3.UP
	process.spread = 30.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.15
	process.gravity = Vector3.ZERO
	process.scale_min = 0.6
	process.scale_max = 1.2
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(leaf_color().lightened(0.5), 0.8)
	glow.emission_enabled = true
	glow.emission = leaf_color().lightened(0.4)
	glow.emission_energy_multiplier = 2.0
	quad.material = glow
	particles.draw_pass_1 = quad
	particles.position = Vector3(0, 0.6, 0)
	add_child(particles)

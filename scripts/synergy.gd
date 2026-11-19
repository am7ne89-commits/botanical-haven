class_name Synergy
## Plant Synergy (Urban Jungle + Magic Charm): plants that like each other's
## company. Worked out by PlantManager once a second for every plant (kept
## in the "_synergy" meta), and shown as a halo on the floor while a pot is
## being placed (UrbanLife).
##   tropical  a humid-air lover with 2+ humid-air lovers around: a little
##             humid micro-climate (+0.2 air humidity, growth x1.2)
##   enchanted a classic plant beside a magic one: growth x1.15, and fine
##             luminous motes drift around its leaves
##   muse      a magic plant beside a classic one: income x1.1
##   rocaille  a sun-loving dry plant with 2+ of its kind: income x1.15

const RADIUS := 1.5

const RULES := {
	"tropical": {"label": "Micro-climat tropical", "color": Color(0.35, 0.85, 0.75), "growth": 1.2, "humidity": 0.2},
	"enchanted": {"label": "Voisinage enchanté", "color": Color(1.0, 0.82, 0.4), "growth": 1.15},
	"muse": {"label": "Muse des plantes", "color": Color(0.85, 0.65, 1.0), "income": 1.1},
	"rocaille": {"label": "Rocaille ensoleillée", "color": Color(0.95, 0.75, 0.45), "income": 1.15},
}


static func _item(plant: Node) -> Dictionary:
	return Catalog.by_scene(plant.scene_file_path)


## Enchanted flora (the rest is "classic").
const MAGIC := ["crystal_mushroom", "neon_flytrap", "moon_flower", "volatile_herb", "hybrid", "glow_calathea", "floating_fern", "spark_bud", "star_fern",
	"enchanted_citrus", "star_cactus", "moon_lavender", "crystal_tree", "crystal_bellflower", "flute_bamboo", "harp_flower"]


static func is_magic(item: Dictionary) -> bool:
	return MAGIC.has(str(item.get("id", "")))


static func _humid(item: Dictionary) -> bool:
	return bool(item.get("needs", {}).get("humid", false))


static func _dry_sun(item: Dictionary) -> bool:
	var needs: Dictionary = item.get("needs", {})
	return not bool(needs.get("humid", false)) and str(needs.get("light", "")) == "sun"


## The synergies a plant would have standing at `at` among `plants`.
static func bonuses(plant: Node3D, at: Vector3, plants: Array) -> Array:
	var item := _item(plant)
	if item.is_empty():
		return []
	var humid_near := 0
	var magic_near := false
	var classic_near := false
	var dry_near := 0
	for other in plants:
		if other == plant or not is_instance_valid(other) or not other.is_inside_tree():
			continue
		var d := Vector2(other.global_position.x - at.x, other.global_position.z - at.z).length()
		if d > RADIUS:
			continue
		var o := _item(other)
		if _humid(o):
			humid_near += 1
		if is_magic(o):
			magic_near = true
		else:
			classic_near = true
		if _dry_sun(o):
			dry_near += 1
	var out := []
	if _humid(item) and humid_near >= 2:
		out.append("tropical")
	if not is_magic(item) and magic_near:
		out.append("enchanted")
	if is_magic(item) and classic_near:
		out.append("muse")
	if _dry_sun(item) and dry_near >= 2:
		out.append("rocaille")
	return out


static func of(plant: Node) -> Array:
	return plant.get_meta("_synergy", [])


static func factor(plant: Node, key: String) -> float:
	var f := 1.0
	for id in of(plant):
		f *= float(RULES[id].get(key, 1.0))
	return f


static func humidity(plant: Node) -> float:
	var h := 0.0
	for id in of(plant):
		h += float(RULES[id].get("humidity", 0.0))
	return h


static func label(id: String) -> String:
	return TranslationServer.translate(str(RULES[id].label))


## Fine luminous motes drifting around a classic plant near magic flora.
static func show_motes(plant: Node3D, on: bool) -> void:
	var motes := plant.get_node_or_null("SynergyMotes") as CPUParticles3D
	if not on:
		if motes:
			motes.queue_free()
		return
	if motes:
		return
	motes = CPUParticles3D.new()
	motes.name = "SynergyMotes"
	motes.amount = 10
	motes.lifetime = 3.5
	motes.preprocess = 3.0
	motes.position = Vector3(0, 0.5, 0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.3
	motes.direction = Vector3.UP
	motes.spread = 180.0
	motes.gravity = Vector3(0, 0.03, 0)
	motes.initial_velocity_min = 0.02
	motes.initial_velocity_max = 0.08
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	motes.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.88, 0.5)
	quad.material = m
	motes.mesh = quad
	plant.add_child(motes)

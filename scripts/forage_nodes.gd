class_name ForageNodes
## Glowing ingredient nodes to gather by hand in the Enchanted Forest and
## the regions (crystals, moss, mushrooms, herbs, starlight dew, ember
## scales...). Each node gives its ingredient once a day and grows back the
## next morning (the shop's calendar day). Their state is kept in the save:
## city_map.forage = {place: {"day": d, "taken": [index...]}}.
## build() draws them (clickable: collision layer 8, meta "forage" = index);
## gather() records a harvest in the save dictionary.

const COLORS := {"crystal": Color(0.55, 0.85, 1.0), "bogmoss": Color(0.45, 1.0, 0.55), "stardew": Color(0.85, 0.8, 1.0),
	"ember": Color(1.0, 0.5, 0.2), "mushroom": Color(0.5, 0.85, 1.0), "neon": Color(1.0, 0.45, 0.85),
	"herb": Color(0.6, 0.85, 0.5), "dew": Color(0.75, 0.7, 1.0)}


static func taken_today(data: Dictionary, place: String) -> Array:
	var day := int(data.get("calendar", {}).get("day", 0))
	var forage: Dictionary = data.get("city_map", {}).get("forage", {})
	var entry: Dictionary = forage.get(place, {})
	if int(entry.get("day", -1)) != day:
		return []
	return entry.get("taken", [])


## Takes node `index` (extract `extract`) for today: the amount gathered,
## or 0 if it was already picked.
static func gather(data: Dictionary, place: String, index: int, extract: String) -> int:
	var day := int(data.get("calendar", {}).get("day", 0))
	if not data.get("city_map") is Dictionary:
		data["city_map"] = {}
	if not data.city_map.get("forage") is Dictionary:
		data.city_map["forage"] = {}
	var entry: Dictionary = data.city_map.forage.get(place, {})
	if int(entry.get("day", -1)) != day:
		entry = {"day": day, "taken": []}
	var taken: Array = entry.get("taken", [])
	if taken.has(index):
		return 0
	taken.append(index)
	entry["taken"] = taken
	data.city_map.forage[place] = entry
	if not data.get("counter_customers") is Dictionary:
		data["counter_customers"] = {}
	if not data.counter_customers.get("extracts") is Dictionary:
		data.counter_customers["extracts"] = {}
	var amount := 2 if randf() < 0.3 else 1
	var extracts: Dictionary = data.counter_customers.extracts
	extracts[extract] = int(extracts.get(extract, 0)) + amount
	return amount


## Draws the nodes under `parent`: [[position, extract], ...].
static func build(parent: Node3D, spots: Array, taken: Array) -> Array:
	var nodes := []
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var extract: String = spots[i][1]
		var node := Node3D.new()
		node.name = "Forage%d" % i
		node.position = at
		parent.add_child(node)
		var color: Color = COLORS.get(extract, Color.WHITE)
		_draw(node, extract, color)
		var light := OmniLight3D.new()
		light.name = "Glow"
		light.light_color = color
		light.light_energy = 0.8
		light.omni_range = 1.6
		light.position.y = 0.4
		node.add_child(light)
		var body := StaticBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 0
		body.set_meta("forage", i)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 0.9, 0.9)
		shape.shape = box
		shape.position.y = 0.4
		body.add_child(shape)
		node.add_child(body)
		var pulse := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(light, "light_energy", 1.3, 1.1 + i * 0.13)
		pulse.tween_property(light, "light_energy", 0.6, 1.1 + i * 0.13)
		if taken.has(i):
			set_picked(node)
		nodes.append(node)
	return nodes


## A node picked today: it shrinks to a sprout until tomorrow.
static func set_picked(node: Node3D) -> void:
	node.scale = Vector3.ONE * 0.35
	var light := node.get_node_or_null("Glow") as OmniLight3D
	if light:
		light.visible = false


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.4
	return material


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


static func _cyl(top: float, bottom: float, height: float, segments := 8) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh


static func _draw(node: Node3D, extract: String, color: Color) -> void:
	var glow := _glow(color, 1.8)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.35, 0.33, 0.36)
	match extract:
		"crystal":
			_mesh(node, _sphere(0.22), Vector3(0, 0.05, 0), stone).scale = Vector3(1.3, 0.5, 1.1)
			for k in 5:
				var shard := _mesh(node, _cyl(0.0, 0.06 + k % 2 * 0.02, 0.35 + k * 0.06, 6), Vector3(cos(k * 1.3) * 0.1, 0.2 + k * 0.02, sin(k * 1.3) * 0.1), glow)
				shard.rotation = Vector3(sin(k * 2.1) * 0.5, 0, cos(k * 1.7) * 0.5)
		"bogmoss":
			for k in 4:
				_mesh(node, _sphere(0.14 + k * 0.03), Vector3(cos(k * 1.6) * 0.15, 0.06, sin(k * 1.6) * 0.15), glow).scale = Vector3(1.2, 0.45, 1.2)
			for k in 3:
				_mesh(node, _cyl(0.008, 0.012, 0.45), Vector3(-0.1 + k * 0.1, 0.22, -0.05), _glow(Color(0.5, 0.75, 0.35), 0.3))
		"stardew":
			var basin := StandardMaterial3D.new()
			basin.albedo_color = Color(0.75, 0.72, 0.85)
			basin.metallic = 0.6
			_mesh(node, _cyl(0.2, 0.12, 0.16, 12), Vector3(0, 0.45, 0), basin)
			_mesh(node, _cyl(0.04, 0.06, 0.4, 8), Vector3(0, 0.2, 0), basin)
			_mesh(node, _sphere(0.09), Vector3(0, 0.6, 0), glow)
		"ember":
			_mesh(node, _sphere(0.25), Vector3(0, 0.05, 0), stone).scale = Vector3(1.2, 0.4, 1.2)
			for k in 4:
				var scale_mesh := _mesh(node, _sphere(0.08), Vector3(cos(k * 1.5) * 0.12, 0.14, sin(k * 1.5) * 0.12), glow)
				scale_mesh.scale = Vector3(1.0, 0.35, 1.4)
				scale_mesh.rotation.y = k * 1.5
		"mushroom":
			for k in 3:
				var tall := 0.16 + k * 0.06
				_mesh(node, _cyl(0.025, 0.03, tall), Vector3(-0.1 + k * 0.1, tall * 0.5, 0), _glow(Color(0.9, 0.88, 0.8), 0.2))
				_mesh(node, _sphere(0.08), Vector3(-0.1 + k * 0.1, tall, 0), glow).scale = Vector3(1, 0.55, 1)
		_:
			for k in 5:
				var tall := 0.25 + k * 0.04
				_mesh(node, _cyl(0.008, 0.012, tall), Vector3(cos(k * 1.3) * 0.1, tall * 0.5, sin(k * 1.3) * 0.1), _glow(Color(0.35, 0.6, 0.3), 0.2))
				_mesh(node, _sphere(0.045), Vector3(cos(k * 1.3) * 0.1, tall, sin(k * 1.3) * 0.1), glow)

extends Node3D
## The potion vitrine of the front office: a wall cabinet of two oak
## boards with brass rails, above the reception counter beside the nursery
## door (under the shop's sign), where every potion
## bottled at the cauldron is shown (its glass shape, its colour, its wax
## seal and a little label) until it is handed to a client. Built by
## ShopLayout with the room; redrawn when the bottles change
## (CounterCustomers.bottles_changed).

const SHAPES := ["round", "crescent", "decanter"]
const WAX := {"ruby": Color(0.72, 0.1, 0.14), "sapphire": Color(0.15, 0.25, 0.75),
	"emerald": Color(0.1, 0.55, 0.28), "gold": Color(0.95, 0.72, 0.2)}
const PER_BOARD := 4
const BOARDS := 2
## Inner height of the cabinet.
const HEIGHT := 0.7
const WIDTH := 1.25

var room_builder: Node3D
var _bottles: Node3D
var _glass: StandardMaterial3D
var _brass: StandardMaterial3D
var _paper: StandardMaterial3D


func _ready() -> void:
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.9, 0.96, 1.0, 0.3)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.05
	_glass.rim_enabled = true
	_glass.rim = 0.5
	_brass = StandardMaterial3D.new()
	_brass.albedo_color = Color(0.85, 0.66, 0.32)
	_brass.metallic = 0.9
	_brass.roughness = 0.3
	_paper = StandardMaterial3D.new()
	_paper.albedo_color = Color(0.97, 0.92, 0.78)
	if room_builder == null:
		return
	_place()
	_build_cabinet()
	_bottles = Node3D.new()
	add_child(_bottles)
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if customers and customers.has_signal("bottles_changed"):
		customers.bottles_changed.connect(_refresh)
	_refresh()


## On the back wall beside the nursery door (else the widest free stretch).
func _place() -> void:
	var door := room_builder.find_child("RoomDoor", true, false) as Node3D
	var along: float = room_builder.x_min + 2.2
	if door:
		along = door.global_position.x - 1.45
		if along < room_builder.x_min + 0.9:
			along = door.global_position.x + 1.6
	position = Vector3(along, 1.32, room_builder.z_min + 0.02)


func _build_cabinet() -> void:
	var oak := StandardMaterial3D.new()
	oak.albedo_color = Color(0.5, 0.32, 0.18)
	oak.roughness = 0.75
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.62, 0.68, 0.56)
	back.roughness = 0.9
	_box(Vector3(WIDTH, HEIGHT, 0.02), Vector3(0, HEIGHT * 0.5, 0.01), back)
	for side in [-1, 1]:
		_box(Vector3(0.04, HEIGHT + 0.04, 0.22), Vector3(side * WIDTH * 0.5, HEIGHT * 0.5, 0.11), oak)
	_box(Vector3(WIDTH + 0.08, 0.05, 0.25), Vector3(0, HEIGHT + 0.02, 0.12), oak)
	for board in BOARDS:
		var y := board * 0.34
		_box(Vector3(WIDTH, 0.03, 0.22), Vector3(0, y, 0.11), oak)
		_box(Vector3(WIDTH, 0.012, 0.012), Vector3(0, y + 0.07, 0.215), _brass)
	# A little brass plate under the bottom board.
	var plate := Label3D.new()
	plate.text = tr("Potions mises en bouteille")
	plate.font_size = 28
	plate.pixel_size = 0.0028
	plate.modulate = Color(1.0, 0.86, 0.5)
	plate.outline_size = 8
	plate.outline_modulate = Color(0.25, 0.14, 0.06)
	plate.position = Vector3(0, -0.06, 0.23)
	add_child(plate)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.6)
	glow.light_energy = 0.45
	glow.omni_range = 1.4
	glow.shadow_enabled = false
	glow.position = Vector3(0, 0.4, 0.4)
	add_child(glow)


func _refresh() -> void:
	for child in _bottles.get_children():
		child.queue_free()
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if customers == null or not customers.get("bottles") is Array:
		return
	var list: Array = customers.bottles
	for i in mini(list.size(), PER_BOARD * BOARDS):
		var entry: Dictionary = list[i]
		var board := floori(i / float(PER_BOARD))
		var column := i % PER_BOARD
		var at := Vector3(-WIDTH * 0.5 + WIDTH * (column + 0.5) / PER_BOARD, board * 0.34 + 0.015, 0.11)
		var color: Color = customers.REMEDY_COLORS.get(str(entry.get("remedy", "")), Color(0.6, 0.4, 0.8))
		var bottle := make_bottle(str(entry.get("shape", "round")), str(entry.get("wax", "ruby")), color)
		bottle.position = at
		_bottles.add_child(bottle)


## A bottle: "round" flask, "crescent" vial or starlight "decanter", filled
## with `color`, sealed with wax and labelled. About 0.2 m tall.
func make_bottle(shape: String, wax: String, color: Color) -> Node3D:
	var root := Node3D.new()
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = color
	liquid.emission_enabled = true
	liquid.emission = color
	liquid.emission_energy_multiplier = 0.5
	var seal := StandardMaterial3D.new()
	seal.albedo_color = WAX.get(wax, WAX.ruby)
	seal.roughness = 0.4
	var neck_y := 0.0
	match shape:
		"crescent":
			_mesh(root, _cyl(0.026, 0.03, 0.17), Vector3(0, 0.085, 0), _glass)
			_mesh(root, _cyl(0.021, 0.025, 0.13), Vector3(0, 0.068, 0), liquid)
			# The golden crescent moon on its side.
			var moon := TorusMesh.new()
			moon.inner_radius = 0.022
			moon.outer_radius = 0.032
			var crescent := _mesh(root, moon, Vector3(0, 0.1, 0.03), _brass)
			crescent.rotation.x = PI * 0.5
			neck_y = 0.17
		"decanter":
			var body := _cyl(0.035, 0.06, 0.13)
			body.radial_segments = 6
			_mesh(root, body, Vector3(0, 0.065, 0), _glass)
			var fill := _cyl(0.03, 0.054, 0.1)
			fill.radial_segments = 6
			_mesh(root, fill, Vector3(0, 0.052, 0), liquid)
			_mesh(root, _cyl(0.014, 0.018, 0.05), Vector3(0, 0.15, 0), _glass)
			neck_y = 0.175
			# A star stopper.
			var star := SphereMesh.new()
			star.radius = 0.02
			star.height = 0.04
			star.radial_segments = 5
			star.rings = 2
			_mesh(root, star, Vector3(0, neck_y + 0.035, 0), _brass)
		_:
			var sphere := SphereMesh.new()
			sphere.radius = 0.055
			sphere.height = 0.11
			sphere.radial_segments = 12
			sphere.rings = 6
			_mesh(root, sphere, Vector3(0, 0.055, 0), _glass)
			var fill := SphereMesh.new()
			fill.radius = 0.048
			fill.height = 0.08
			fill.radial_segments = 10
			fill.rings = 5
			_mesh(root, fill, Vector3(0, 0.047, 0), liquid)
			_mesh(root, _cyl(0.014, 0.016, 0.06), Vector3(0, 0.13, 0), _glass)
			neck_y = 0.16
	# Wax seal over the cork, a drip, and the parchment label.
	_mesh(root, _cyl(0.02, 0.022, 0.025), Vector3(0, neck_y, 0), seal)
	_mesh(root, _cyl(0.006, 0.009, 0.03), Vector3(0.015, neck_y - 0.02, 0.012), seal)
	var label := BoxMesh.new()
	label.size = Vector3(0.045, 0.032, 0.003)
	var front_z := 0.058 if shape == "round" else (0.032 if shape == "crescent" else 0.05)
	_mesh(root, label, Vector3(0, 0.05, front_z), _paper)
	return root


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(self, box, at, material)

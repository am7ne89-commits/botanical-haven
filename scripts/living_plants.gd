extends Node3D
## Living magical plants: rare species with active behaviours in the shop.
##   Singing (star_fern, harp_flower, flute_bamboo): every few seconds a
##     ring of musical sparkles and a floating note; browsing customers are
##     drawn to that aisle (CounterCustomers picks the browse spot nearest
##     the song, song_spot()).
##   Grumpy (neon_flytrap, volatile_herb): when thirsty, dark warning
##     ripples and a grumble; customers within GRUMPY_RADIUS lose patience
##     twice as fast (grumpy_near()) until it is watered.
##   Levitating (bonsai): the whole bonsai hovers and bobs a few centimetres
##     above the table on a soft ring of light, and the plants beside it on
##     the same table grow 30 % faster (growth_factor(), PlantManager).
## Light: rings and labels without shadows, nothing per frame but the bob.
## Added by RoomBuilder with every room.

const SINGING := ["star_fern", "harp_flower", "flute_bamboo"]
const GRUMPY := ["neon_flytrap", "volatile_herb"]
const LEVITATING := ["bonsai"]
const GRUMPY_RADIUS := 3.0
const THIRSTY := 0.3
const TABLE_REACH := 1.0
const LEVITATE_BOOST := 1.3
const RING_SHADER := preload("res://shaders/dew_ring.gdshader")

static var _singers: Array = []
static var _grumpy: Array = []
static var _floaters: Array = []

var _scan := 0.0
var _beat := 0
var _time := 0.0


func _ready() -> void:
	name = "LivingPlants"
	add_to_group("living_plants")


func _exit_tree() -> void:
	_singers.clear()
	_grumpy.clear()
	_floaters.clear()


# ------------------------------------------------------------- queries ----

## Where a singing plant is (null when none sings in this room).
static func song_spot() -> Variant:
	for plant in _singers:
		if is_instance_valid(plant) and plant.is_inside_tree():
			return (plant as Node3D).global_position
	return null


## The browse marker nearest a point.
static func nearest(markers: Array, at: Vector3) -> Marker3D:
	var best: Marker3D = markers[0]
	var best_d := INF
	for marker in markers:
		var d := (marker as Node3D).global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = marker
	return best


## True when a thirsty grumpy plant glowers near this point.
static func grumpy_near(at: Vector3) -> bool:
	for plant in _grumpy:
		if is_instance_valid(plant) and plant.is_inside_tree() and (plant as Node3D).global_position.distance_to(at) <= GRUMPY_RADIUS:
			return true
	return false


## Growth factor of a plant on the same table as a levitating bonsai.
static func growth_factor(plant: Node3D) -> float:
	for floater in _floaters:
		if floater == plant or not is_instance_valid(floater) or not floater.is_inside_tree():
			continue
		var at: Vector3 = (floater as Node3D).global_position
		var p := plant.global_position
		if absf(at.y - p.y) < 0.15 and Vector2(at.x - p.x, at.z - p.z).length() <= TABLE_REACH:
			return LEVITATE_BOOST
	return 1.0


# ----------------------------------------------------------- behaviours ----

func _process(delta: float) -> void:
	_time += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		_beat += 1
		_refresh()
	for plant in _floaters:
		if is_instance_valid(plant):
			_bob(plant)


func _refresh() -> void:
	var manager := get_tree().get_first_node_in_group("plant_manager")
	var singers := []
	var grumpy := []
	var floaters := []
	if manager:
		for plant in manager.plants():
			if not plant.is_inside_tree():
				continue
			var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
			if SINGING.has(id):
				singers.append(plant)
			elif GRUMPY.has(id) and float(RoomState.plant(plant).get("water", 1.0)) < THIRSTY:
				grumpy.append(plant)
			elif LEVITATING.has(id):
				floaters.append(plant)
	# Bonsais no longer here (sold, moved to storage) drop back down.
	for plant in _floaters:
		if is_instance_valid(plant) and not floaters.has(plant):
			_land(plant)
	_singers = singers
	_grumpy = grumpy
	_floaters = floaters
	for i in singers.size():
		if (_beat + i) % 4 == 0:
			_sing(singers[i])
	for i in grumpy.size():
		if (_beat + i) % 3 == 0:
			_grumble(grumpy[i])


## A ring of musical sparkles and a note drifting up.
func _sing(plant: Node3D) -> void:
	# Two rings of light (bright enough over the pale floorboards) and two notes.
	_floor_ring(plant.global_position, Color(1.0, 0.85, 0.3, 1.0), 1.8, 1.6, 0.16)
	get_tree().create_timer(0.35).timeout.connect(func():
		if is_instance_valid(plant):
			_floor_ring(plant.global_position, Color(0.6, 1.0, 0.55, 1.0), 1.2, 1.4, 0.14))
	for i in 2:
		var note := _float_label(plant, ["♪", "♫", "♬"][randi() % 3], Color("#FFE9A8"), Color("#3E6B48"), 110)
		note.global_position += Vector3(randf_range(-0.25, 0.25), 0.3 + i * 0.25, randf_range(-0.1, 0.1))
	var sparks := get_node_or_null("/root/NatureMagic")
	if sparks:
		sparks._spray(plant.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.9, 0.45), 0.35)


## Dark ripples (blended over the floor, not added) and a grumble.
func _grumble(plant: Node3D) -> void:
	var ripple := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	torus.rings = 24
	torus.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.18, 0.05, 0.22, 0.7)
	torus.material = material
	ripple.mesh = torus
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ripple)
	ripple.global_position = Vector3(plant.global_position.x, plant.global_position.y + 0.04, plant.global_position.z)
	ripple.scale = Vector3(0.6, 0.15, 0.6)
	var tween := ripple.create_tween().set_parallel()
	tween.tween_property(ripple, "scale", Vector3(GRUMPY_RADIUS * 2.0, 0.15, GRUMPY_RADIUS * 2.0), 1.8).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 1.8)
	tween.chain().tween_callback(ripple.queue_free)
	if _beat % 6 == 0:
		_float_label(plant, tr("Grr… de l'eau !"), Color("#E8D6F0"), Color("#2B1830"), 34)


## Hovering a few centimetres up, bobbing, on a soft ring of light.
func _bob(plant: Node3D) -> void:
	var meshes: Array = plant.get_meta("_levitate", [])
	var fresh := meshes.is_empty()
	for entry in meshes:
		fresh = fresh or not is_instance_valid(entry[0])
	if fresh:
		# Back down first, so the rest heights are the real ones.
		for entry in meshes:
			if is_instance_valid(entry[0]):
				(entry[0] as Node3D).position.y = float(entry[1])
		meshes = []
		for node in plant.find_children("*", "MeshInstance3D", true, false):
			if String(node.name) != "LevitateRing" and not (node.get_parent() is MeshInstance3D):
				meshes.append([node, (node as Node3D).position.y])
		plant.set_meta("_levitate", meshes)
		if not plant.has_node("LevitateRing"):
			var ring := _ring_mesh(0.45, Color(0.6, 1.0, 0.8, 0.8), 0.7)
			ring.name = "LevitateRing"
			plant.add_child(ring)
			ring.position.y = 0.02
	var lift := 0.06 + 0.025 * sin(_time * 1.6 + plant.get_instance_id() % 7)
	for entry in meshes:
		if is_instance_valid(entry[0]):
			(entry[0] as Node3D).position.y = float(entry[1]) + lift


func _land(plant: Node3D) -> void:
	for entry in plant.get_meta("_levitate", []):
		if is_instance_valid(entry[0]):
			(entry[0] as Node3D).position.y = float(entry[1])
	plant.remove_meta("_levitate")
	var ring := plant.get_node_or_null("LevitateRing")
	if ring:
		ring.queue_free()


func _floor_ring(at: Vector3, color: Color, radius: float, seconds: float, width := 0.08) -> void:
	var ring := _ring_mesh(radius, color, 0.0)
	((ring.mesh as PlaneMesh).material as ShaderMaterial).set_shader_parameter("width", width)
	add_child(ring)
	ring.global_position = Vector3(at.x, at.y + 0.03, at.z)
	var material := (ring.mesh as PlaneMesh).material as ShaderMaterial
	var tween := ring.create_tween()
	tween.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.1, 1.0, seconds).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ring.queue_free)


func _ring_mesh(radius: float, color: Color, progress: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("progress", progress)
	material.set_shader_parameter("width", 0.08)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func _float_label(plant: Node3D, text: String, fill: Color, outline: Color, size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.004
	label.outline_size = 10
	label.modulate = fill
	label.outline_modulate = outline
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	label.global_position = plant.global_position + Vector3(0, 0.9, 0)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.6, 2.0)
	tween.tween_property(label, "modulate:a", 0.0, 2.0).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)
	return label

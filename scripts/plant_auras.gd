extends Node3D
class_name PlantAuras
## Enchanted Plant Auras: a blooming (stage 3, Floraison) enchanted plant
## spreads a passive aura over its neighbours, shown as a slowly turning
## rune ring on the floor and a few drifting pollen motes (no shadows):
##   glow_fern     Moon-Glow Fern: plants within RADIUS keep their water 40 %
##                 longer (PlantManager drains them x 1 / 1.4).
##   bonsai        Sun-Amber Bonsai: plants within RADIUS grow and earn 25 %
##                 more (PlantManager growth and income_of).
##   crystal_rose  Starlight Rose: a customer within CALM_RADIUS waits
##                 calmer (one second of patience in three is spared) and
##                 tips 15 % more (CounterCustomers).
## Hovering an aura plant shows its effect on a parchment label above it.
## Also keeps the shop's temporary harmony bonus earned by spell-infused
## orders (Harmony adds harmony_bonus() to its score).
## The queries are static (cached once a second), so PlantManager and
## CounterCustomers ask them cheaply. Added by RoomBuilder with every room.

const RADIUS := 1.8
const CALM_RADIUS := 3.0
const WATER_KEEP := 1.0 / 1.4
const SUN_BOOST := 1.25
const STAR_TIP := 1.15
const RING_SHADER := preload("res://shaders/dew_ring.gdshader")
const ATMOSPHERE := preload("res://scripts/atmosphere_particles.gd")
const KINDS := {
	"glow_fern": {"name": "Aura Lune-Lumière", "color": Color(0.55, 0.85, 1.0),
		"text": "Les plantes voisines gardent leur eau 40 % plus longtemps."},
	"bonsai": {"name": "Aura Ambre-Soleil", "color": Color(1.0, 0.72, 0.3),
		"text": "Croissance et valeur des plantes voisines +25 %."},
	"crystal_rose": {"name": "Aura Lumière d'étoiles", "color": Color(0.85, 0.65, 1.0),
		"text": "Les clients proches patientent plus calmement et laissent plus de pourboire."},
}

## [kind, position, plant] of every blooming aura plant in the room.
static var _sources: Array = []
static var _harmony := 0.0
static var _harmony_until := 0
static var _announced := {}

var _fx := {}
var _scan := 0.0


func _ready() -> void:
	name = "PlantAuras"
	add_to_group("plant_auras")


func _exit_tree() -> void:
	_sources.clear()


# ------------------------------------------------------------- queries ----

## Water drain factor for this plant (under 1 near a blooming Moon-Glow Fern).
static func water_factor(plant: Node3D) -> float:
	return WATER_KEEP if _near("glow_fern", plant.global_position, RADIUS, plant) else 1.0


## Growth and income factor for this plant (1.25 near a Sun-Amber Bonsai).
static func sun_factor(plant: Node3D) -> float:
	return SUN_BOOST if _near("bonsai", plant.global_position, RADIUS, plant) else 1.0


## True when a customer standing here feels a Starlight Rose's calm.
static func calms(at: Vector3) -> bool:
	return _near("crystal_rose", at, CALM_RADIUS, null)


## Tip factor for a customer standing here.
static func tip_factor(at: Vector3) -> float:
	return STAR_TIP if calms(at) else 1.0


## Harmony points earned by spell-infused orders (fades after 5 minutes).
static func harmony_bonus() -> float:
	return _harmony if Time.get_ticks_msec() < _harmony_until else 0.0


static func add_harmony(points: float) -> void:
	_harmony = minf(harmony_bonus() + points, 12.0)
	_harmony_until = Time.get_ticks_msec() + 300000


static func _near(kind: String, at: Vector3, radius: float, except: Node3D) -> bool:
	for source in _sources:
		if source[0] != kind or not is_instance_valid(source[2]) or source[2] == except:
			continue
		var p: Vector3 = source[1]
		if Vector2(p.x - at.x, p.z - at.z).length() <= radius:
			return true
	return false


# ------------------------------------------------------------- refresh ----

func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		_refresh()
	# The rune rings turn slowly and follow their plant (it can be moved).
	var hovered = null
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller and controller.has_meta("_hovered"):
		hovered = controller.get_meta("_hovered")
	for id in _fx:
		var fx: Node3D = _fx[id]
		var plant := instance_from_id(id) as Node3D
		if not is_instance_valid(fx) or plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
			continue
		fx.global_position = Vector3(plant.global_position.x, 0.0, plant.global_position.z)
		var runes := fx.get_node_or_null("Runes") as Node3D
		if runes:
			runes.rotation.y += delta * 0.35
		var ring := fx.get_node_or_null("Ring") as Node3D
		if ring:
			ring.rotation.y -= delta * 0.12
		var label := fx.get_node_or_null("Label") as Label3D
		if label:
			label.visible = is_instance_valid(hovered) and hovered == plant


func _refresh() -> void:
	var manager := get_tree().get_first_node_in_group("plant_manager")
	var found: Array = []
	var keep := {}
	if manager:
		for plant in manager.plants():
			if not (plant is Node3D) or not plant.is_inside_tree():
				continue
			var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
			if not KINDS.has(id) or int(RoomState.plant(plant).get("stage", 0)) < 3:
				continue
			found.append([id, (plant as Node3D).global_position, plant])
			keep[plant.get_instance_id()] = true
			if not _fx.has(plant.get_instance_id()):
				_fx[plant.get_instance_id()] = _make_fx(id)
				_announce(plant, id)
	_sources = found
	for id in _fx.keys():
		if not keep.has(id):
			if is_instance_valid(_fx[id]):
				(_fx[id] as Node).queue_free()
			_fx.erase(id)


func _announce(plant: Node3D, kind: String) -> void:
	var key := "%s_%d" % [kind, plant.get_instance_id()]
	if _announced.has(key):
		return
	_announced[key] = true
	var info: Dictionary = KINDS[kind]
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("✦ %s éveillée : %s") % [tr(info.name), tr(info.text)])
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic:
		magic._ring(plant.global_position, info.color, RADIUS)
		magic._glow(plant, info.color, 1.6)


## A rune ring at the aura's edge, an inner turning ring of runes, a few
## pollen motes and the hover label. No shadows, about a dozen particles.
func _make_fx(kind: String) -> Node3D:
	var info: Dictionary = KINDS[kind]
	var color: Color = info.color
	var fx := Node3D.new()
	fx.name = "Aura_" + kind
	add_child(fx)
	fx.add_child(_ring_mesh("Ring", RADIUS / 0.82,Color(color, 0.55), 0.82, 0.03, 0.02))
	fx.add_child(_ring_mesh("Runes", 0.55, Color(color, 0.8), 0.7, 0.12, 0.045))
	var pollen: GPUParticles3D = ATMOSPHERE._make_fireflies(0.5)
	pollen.name = "Pollen"
	pollen.amount = 12
	pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := pollen.process_material as ParticleProcessMaterial
	process.color_initial_ramp = null
	process.color = color
	process.gravity = Vector3(0, 0.03, 0)
	pollen.position = Vector3(0, 0.6, 0)
	fx.add_child(pollen)
	var label := Label3D.new()
	label.name = "Label"
	label.text = "%s\n%s" % [tr(info.name), tr(info.text)]
	label.font_size = 30
	label.pixel_size = 0.004
	label.outline_size = 10
	label.width = 520.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color("#F6EFE2")
	label.outline_modulate = Color("#2B2620")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0, 1.5, 0)
	label.visible = false
	fx.add_child(label)
	return fx


func _ring_mesh(ring_name: String, radius: float, color: Color, progress: float, width: float, height: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = ring_name
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("progress", progress)
	material.set_shader_parameter("width", width)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, height, 0)
	return ring

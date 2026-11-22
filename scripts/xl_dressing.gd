extends Node3D
class_name XlDressing
## The finishing touches of the big shop (24 x 18 m), set every time it
## loads (nothing here is saved, nothing can be picked up):
##   - an elegant hanging oak sign over each of the five areas
##     (assets/models/props/pole_sign.glb), its amber lamp lighting up as
##     evening falls;
##   - a piece of work in progress on each workshop, in 3D: a terrarium half
##     layered on the terrarium station, cuttings rooting in water on the
##     propagation bar, a repotting on the potting bench, a macrame hanger
##     being knotted on the craft table (assets/models/props/wip_*.glb);
##   - glowing butterflies and firefly spirits flying from plant to plant
##     (glow_butterfly.glb, winged_firefly_spirit.glb).
## Created by ShopLayout.

const SIGN := "res://assets/models/props/pole_sign.glb"
const BUTTERFLY := "res://assets/models/props/glow_butterfly.glb"
const SPIRIT := "res://assets/models/props/winged_firefly_spirit.glb"
## [name on the board, where it hangs (x, z)]
const SIGNS := [
	["Place de l'Arbre-Mère", Vector2(11.8, 6.0)],
	["Allée des Plantes", Vector2(12.6, 0.4)],
	["Alchimie & Magie", Vector2(3.0, 0.2)],
	["Ateliers d'Artisan", Vector2(15.6, 6.4)],
	["Accueil & Comptoir", Vector2(3.4, 8.6)],
]
## Station id -> [work-in-progress model, offset along the top (x, z)]
const WORK := {
	"terrarium_station": ["res://assets/models/props/wip_terrarium.glb", Vector2(0.3, 0.0)],
	"propagation_bar": ["res://assets/models/props/wip_cuttings.glb", Vector2(-0.35, 0.0)],
	"artisan_potting_bench": ["res://assets/models/props/wip_repotting.glb", Vector2(0.3, 0.05)],
	"craft_table": ["res://assets/models/props/wip_macrame.glb", Vector2(-0.3, 0.0)],
}
const FLYERS := 7
const SPIRITS := 4

var layout: Node
var _lamps: Array[OmniLight3D] = []
var _flyers: Array[Dictionary] = []
var _tick := 0.0
var _time := 0.0


func _ready() -> void:
	name = "XlDressing"
	_hang_signs()
	# Once the physics has the furniture's collision boxes (and the big
	# shop's layout has moved them into their areas).
	get_tree().create_timer(1.2).timeout.connect(_works_in_progress)
	_release_flyers.call_deferred()


# ------------------------------------------------------------- signs --

func _hang_signs() -> void:
	if not ResourceLoader.exists(SIGN):
		return
	var scene := load(SIGN) as PackedScene
	var controller = layout.get("controller") if layout else null
	for entry in SIGNS:
		var spot: Vector2 = entry[1]
		var at := Vector3(spot.x, 2.85, spot.y)
		if controller and controller.has_method("_snap_ceiling"):
			at = controller._snap_ceiling(at)
		var board := scene.instantiate() as Node3D
		board.name = "Sign"
		add_child(board)
		board.global_position = at
		var text := board.find_child("Text", true, false) as Node3D
		for side in [1.0, -1.0]:
			var label := Label3D.new()
			label.text = tr(str(entry[0]))
			label.font_size = 56
			label.outline_size = 6
			label.pixel_size = 0.0032
			label.modulate = Color(1.0, 0.88, 0.55)
			label.outline_modulate = Color(0.25, 0.14, 0.06)
			label.double_sided = false
			label.shaded = false
			label.position = Vector3(0, text.position.y if text else -0.62, 0.06 * side)
			label.rotation.y = 0.0 if side > 0 else PI
			board.add_child(label)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.72, 0.4)
		lamp.light_energy = 0.0
		lamp.omni_range = 2.4
		lamp.shadow_enabled = false
		lamp.position = Vector3(0, -0.92, 0)
		lamp.set_meta("own_evening", true)
		board.add_child(lamp)
		_lamps.append(lamp)
		# A gentle sway.
		var sway := board.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(board, "rotation:z", 0.025, 2.6 + randf())
		sway.tween_property(board, "rotation:z", -0.025, 2.6 + randf())
	print("🪧 Enseignes suspendues sur les 5 pôles de la grande boutique")


# ------------------------------------------------ works in progress --

func _works_in_progress() -> void:
	var placed := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or node.has_node("WorkInProgress"):
			continue
		var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
		if not WORK.has(id) or not ResourceLoader.exists(str(WORK[id][0])):
			continue
		var station := node as Node3D
		var offset: Vector2 = WORK[id][1]
		var footprint: Vector2 = station.get_meta("footprint", Vector2(1.0, 0.6))
		var local := Vector3(offset.x * footprint.x, 0, offset.y * footprint.y)
		var at := station.global_transform * local
		var top := PlantLayout.surface_height(get_world_3d(), at, station)
		if top < 0.3 or top > 1.6:
			continue
		var work := (load(str(WORK[id][0])) as PackedScene).instantiate() as Node3D
		work.name = "WorkInProgress"
		station.add_child(work)
		work.global_position = Vector3(at.x, top, at.z)
		work.rotation.y = 0.0
		placed += 1
	if placed > 0:
		print("🛠️ %d ateliers avec leur ouvrage en cours (terrarium, boutures, rempotage, macramé)" % placed)


# ------------------------------------------------- butterflies --

func _release_flyers() -> void:
	for k in FLYERS + SPIRITS:
		var path := BUTTERFLY if k < FLYERS else SPIRIT
		if not ResourceLoader.exists(path):
			continue
		var body := (load(path) as PackedScene).instantiate() as Node3D
		body.name = "Butterfly" if k < FLYERS else "FireflySpirit"
		body.scale = Vector3.ONE * (1.6 if k < FLYERS else 2.2)
		add_child(body)
		var start := _somewhere()
		body.global_position = start
		_flyers.append({"node": body, "target": _somewhere(), "speed": randf_range(0.5, 0.9), "phase": randf() * TAU,
			"wings": [body.find_child("WingL", true, false), body.find_child("WingR", true, false)], "rest": 0.0})
	if not _flyers.is_empty():
		print("🦋 %d papillons lumineux et esprits-lucioles volent entre les plantes" % _flyers.size())


## A plant to visit (just above it), or a spot in the room.
func _somewhere() -> Vector3:
	var controller = layout.get("controller") if layout else null
	var plant_parent: Node = controller.get("plant_parent") if controller else null
	if plant_parent and plant_parent.get_child_count() > 0:
		var plant := plant_parent.get_child(randi() % plant_parent.get_child_count())
		if plant is Node3D:
			return (plant as Node3D).global_position + Vector3(randf_range(-0.2, 0.2), randf_range(0.55, 1.0), randf_range(-0.2, 0.2))
	var builder = layout.get("room_builder") if layout else null
	if builder:
		return Vector3(randf_range(builder.x_min + 1.0, builder.x_max() - 1.0), randf_range(0.8, 2.2), randf_range(builder.z_min + 1.0, builder.z_max() - 1.0))
	return Vector3(randf_range(0, 18), 1.4, randf_range(0, 12))


func _process(delta: float) -> void:
	_time += delta
	for flyer in _flyers:
		var body: Node3D = flyer.node
		if not is_instance_valid(body):
			continue
		var wings: Array = flyer.wings
		var resting: bool = flyer.rest > 0.0
		var flap := sin(_time * (5.0 if resting else 22.0) + flyer.phase) * (0.35 if resting else 0.9)
		if wings[0]:
			(wings[0] as Node3D).rotation.z = -flap
		if wings[1]:
			(wings[1] as Node3D).rotation.z = flap
		if resting:
			flyer.rest = float(flyer.rest) - delta
			if flyer.rest <= 0.0:
				flyer.target = _somewhere()
			continue
		var target: Vector3 = flyer.target
		var to := target - body.global_position
		if to.length() < 0.08:
			# A short rest on the plant, then off to another one.
			flyer.rest = randf_range(1.5, 4.0)
			continue
		var wobble := Vector3(sin(_time * 2.3 + flyer.phase), sin(_time * 3.1 + flyer.phase) * 0.6, cos(_time * 1.9 + flyer.phase)) * 0.25
		var step := (to.normalized() + wobble).normalized() * float(flyer.speed) * delta
		if step.length() > to.length():
			step = to
		body.global_position += step
		var flat := Vector2(step.x, step.z)
		if flat.length() > 0.0001:
			body.rotation.y = lerp_angle(body.rotation.y, atan2(step.x, step.z), minf(1.0, delta * 6.0))
	# The signs' amber lamps follow the evening.
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var evening := AmbienceDirector.evening_in(get_tree())
		for lamp in _lamps:
			if is_instance_valid(lamp):
				lamp.light_energy = 0.15 + 1.1 * evening

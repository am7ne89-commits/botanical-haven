extends "res://scripts/objects/wall_prop.gd"
## A Living Vine Trellis (assets/models/furniture/vine_trellis.glb, Blender):
## a bamboo and brass lattice on the wall with a copper trough at its foot.
## A climbing plant set at the foot of the wall (ivy, pothos, string of
## hearts...) climbs it day after day: its vine (Starry Ivy, Night Jasmine
## or Golden Pothos) grows up from the trough. A grown trellis raises the
## room's Harmony & Charm, and its flowers can be gathered up high once a
## day (golden petals for the infusion corner, and a few coins).
## Saved with the object.

const GROWTH_PER_DAY := 0.25
## Climbing plants at the foot -> the vine they become on the trellis.
const CLIMBERS := {"ivy": "Vine_StarIvy", "pothos": "Vine_GoldenPothos", "macrame": "Vine_GoldenPothos", "hanging_plant": "Vine_GoldenPothos",
	"string_of_hearts": "Vine_NightJasmine", "moon_flower": "Vine_NightJasmine"}
const VINE_NAMES := {"Vine_StarIvy": "Lierre étoilé", "Vine_NightJasmine": "Jasmin nocturne", "Vine_GoldenPothos": "Pothos doré"}
const FOOT_REACH := 1.2

var vine := ""
var growth := 0.0
var picked_day := -1
var grown_day := -1

var _scan := 0.0


func get_state() -> Dictionary:
	return {"vine": vine, "growth": growth, "picked_day": picked_day, "grown_day": grown_day}


func set_state(state: Dictionary) -> void:
	vine = str(state.get("vine", ""))
	growth = float(state.get("growth", 0.0))
	picked_day = int(state.get("picked_day", -1))
	grown_day = int(state.get("grown_day", -1))


func _ready() -> void:
	super()
	add_to_group("vine_trellis")
	set_process(true)
	EventBus.day_started.connect(func(day, _event): _grow_day(int(day)))


func _process(delta: float) -> void:
	super(delta)
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 1.0
	if vine == "":
		var climber := _climber_at_foot()
		if climber != "":
			vine = climber
			growth = maxf(growth, 0.08)
	_show()


## The vine a climbing plant at the foot of the wall becomes, or "".
func _climber_at_foot() -> String:
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not Catalog.is_plant(node) or not node.is_inside_tree():
			continue
		var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
		if not CLIMBERS.has(id):
			continue
		var local := global_transform.affine_inverse() * (node as Node3D).global_position
		if absf(local.x) < 0.8 and local.z > -0.1 and local.z < FOOT_REACH and local.y < 0.4:
			return str(CLIMBERS[id])
	return ""


func _grow_day(day: int) -> void:
	if vine == "" or day == grown_day:
		return
	grown_day = day
	if _climber_at_foot() == "":
		return
	growth = minf(1.0, growth + GROWTH_PER_DAY)
	_show()
	_save()


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 0


## Only the climbing vine shows, grown up from its foot.
func _show() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	for vine_id in VINE_NAMES:
		var node := model.find_child(vine_id, true, false) as Node3D
		if node == null:
			continue
		node.visible = vine_id == vine and growth > 0.0
		if node.visible:
			node.scale = Vector3(1.0, maxf(0.05, growth), 1.0)


## Flowers to gather up high, once a day, when the vine has reached the top.
func interact() -> void:
	if vine == "":
		_toast(tr("Pose une plante grimpante au pied du treillis : lierre, pothos, chaîne des cœurs…"))
		return
	if growth < 1.0:
		_toast(tr("%s grimpe : %d %% du treillis.") % [tr(str(VINE_NAMES[vine])), roundi(growth * 100.0)])
		return
	if picked_day == _today():
		_toast(tr("Les fleurs repousseront demain."))
		return
	picked_day = _today()
	var brewing := get_node_or_null("/root/Brewing")
	if brewing:
		brewing.add("golden_petal", 2)
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(20)
	Sfx.play("sparkle", -6.0, 1.3)
	add_child(MagicSparkles.make(Vector3(0.5, 0.3, 0.2), Vector3(0, 1.6, 0.1), 12))
	_toast(tr("Fleurs cueillies en hauteur : 2 pétales dorés et +20 $"))
	_save()


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

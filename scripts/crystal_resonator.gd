extends StaticBody3D
class_name CrystalResonator
## The Botanical Crystal Resonator (assets/models/props/crystal_resonator.glb,
## tools/blender_overhaul_assets.py, 2,194 triangles): a runic stone pedestal
## beside the Mother Tree, crowned with a floating crystal cluster.
##   - It stores the sap that would overflow the sap gauge (NatureMagic:
##     sales and the Mother Tree's regrowth while the gauge is full), up to
##     CAPACITY; the crystal glows brighter as it fills.
##   - Click it when full: the Harmonic Pulse rings through the whole shop:
##     every pest and shadow-mite spore is cleansed, every pot's soil is
##     watered, and for DELIGHT_SECONDS the customers' payouts get the
##     "Magic Delight" bonus (+15 %, CounterCustomers).
##   - Clicked before that, it says how full it is.
## Sits only in a room with a Mother Tree. Added by RoomBuilder.

const MODEL := "res://assets/models/props/crystal_resonator.glb"
const CAPACITY := 60.0
const DELIGHT_SECONDS := 45.0
const DELIGHT := 1.15
const COLOR := Color(0.78, 0.6, 1.0)
const OFFSETS := [Vector3(1.4, 0, 0.9), Vector3(-1.4, 0, 0.9), Vector3(1.4, 0, -0.9), Vector3(-1.4, 0, -0.9), Vector3(0, 0, 1.6)]

## Kept across room rebuilds (and zones).
static var charge := 0.0
static var _delight_until := 0

var _tree: Node3D
var _model: Node3D
var _glows: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _shape: CollisionShape3D
var _time := 0.0
var _scan := 0.0


static func delight_active() -> bool:
	return Time.get_ticks_msec() < _delight_until


## Payout factor for CounterCustomers while the Magic Delight lasts.
static func delight_factor() -> float:
	return DELIGHT if delight_active() else 1.0


func _ready() -> void:
	name = "CrystalResonator"
	add_to_group("crystal_resonator")
	# Layer 2: clickable (DragSnapController); 256: people walk round it (ShopNavigation).
	collision_layer = 0
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3
	cylinder.height = 1.3
	_shape.shape = cylinder
	_shape.position = Vector3(0, 0.65, 0)
	_shape.disabled = true
	add_child(_shape)
	visible = false
	if ResourceLoader.exists(MODEL):
		_model = (load(MODEL) as PackedScene).instantiate() as Node3D
		add_child(_model)
		for node in _model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if String(mesh.name).begins_with("Glow"):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for i in mesh.get_surface_override_material_count():
					var base := mesh.get_active_material(i) as StandardMaterial3D
					if base:
						var glow := base.duplicate() as StandardMaterial3D
						glow.emission_enabled = true
						mesh.set_surface_override_material(i, glow)
						_glows.append(glow)
	_light = OmniLight3D.new()
	_light.light_color = COLOR
	_light.omni_range = 2.2
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.1, 0)
	_light.set_meta("own_evening", true)
	add_child(_light)


## Overflowing sap from NatureMagic. Returns what was taken.
func store(amount: float) -> float:
	if not visible or amount <= 0.0:
		return 0.0
	var before := charge
	charge = minf(CAPACITY, charge + amount)
	if before < CAPACITY and charge >= CAPACITY:
		_toast(tr("✦ Le résonateur de cristal est plein : clique-le pour la Pulsation harmonique !"))
		Sfx.play("harp_lydian", -10.0)
	return charge - before


func _process(delta: float) -> void:
	_time += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		_place()
	if not visible:
		return
	var fill := charge / CAPACITY
	var shimmer := 0.5 + 0.5 * sin(_time * (1.5 + fill * 2.5))
	for glow in _glows:
		glow.emission_energy_multiplier = 0.3 + fill * 1.6 + shimmer * fill * 0.8
	_light.light_energy = 0.15 + fill * 0.7 + shimmer * fill * 0.3
	if _model:
		_model.position.y = sin(_time * 1.2) * 0.01


## Beside the Mother Tree, on a free spot (it can be moved).
func _place() -> void:
	var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
	if tree == null or not tree.is_inside_tree():
		visible = false
		_shape.disabled = true
		collision_layer = 0
		return
	if tree == _tree and visible:
		return
	_tree = tree
	var best: Vector3 = tree.global_position + OFFSETS[0]
	var best_room := -1.0
	for offset in OFFSETS:
		var spot: Vector3 = tree.global_position + offset
		var room := 99.0
		for node in get_tree().get_nodes_in_group("draggable"):
			if node is Node3D and node != tree:
				room = minf(room, Vector2((node as Node3D).global_position.x - spot.x, (node as Node3D).global_position.z - spot.z).length())
		if room > best_room:
			best_room = room
			best = spot
	global_position = Vector3(best.x, tree.global_position.y, best.z)
	visible = true
	_shape.disabled = false
	collision_layer = 2 | 256


func interact() -> void:
	if charge < CAPACITY:
		_toast(tr("Résonateur de cristal : %d / %d de sève en réserve. La sève en trop (jauge pleine) s'y accumule.") % [int(charge), int(CAPACITY)])
		var juice := get_node_or_null("/root/Juice")
		if juice:
			juice.glow(self, COLOR, 0.8)
		return
	_pulse()


## The Harmonic Pulse: cleanses, waters, delights.
func _pulse() -> void:
	charge = 0.0
	_delight_until = Time.get_ticks_msec() + int(DELIGHT_SECONDS * 1000.0)
	var manager := get_tree().get_first_node_in_group("plant_manager")
	var cleansed := 0
	if manager:
		for plant in manager.plants():
			var state := RoomState.plant(plant)
			if float(state.get("pests", 0.0)) > 0.0:
				cleansed += 1
			state.pests = 0.0
			state.water = maxf(float(state.water), 1.0)
			manager._show_pests(plant)
			manager._update_icons(plant)
	# Shadow-Spores too (ShadowOutbreak).
	get_tree().call_group("shadow_outbreak", "purify_area", global_position, 999.0)
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic:
		magic._chime("chord")
		for i in 3:
			get_tree().create_timer(i * 0.35).timeout.connect(func():
				if is_instance_valid(self) and is_inside_tree():
					magic._ring(global_position, Color(COLOR, 0.9) if i != 1 else Color(0.5, 1.0, 0.8, 0.9), 6.0 + i * 3.0))
		magic._spray(global_position + Vector3(0, 1.1, 0), COLOR, 0.6)
		if manager:
			for plant in manager.plants():
				var delay := 0.2 + (plant as Node3D).global_position.distance_to(global_position) * 0.08
				get_tree().create_timer(delay).timeout.connect(func():
					if is_instance_valid(plant) and plant.is_inside_tree():
						magic._glow(plant, Color(0.6, 1.0, 0.85), 1.2))
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.glow(self, COLOR, 2.0)
	_toast(tr("✦ Pulsation harmonique ! %d plante(s) libérée(s) des parasites, tous les pots arrosés, Délice magique +15 %% pendant %d s.") % [cleansed, int(DELIGHT_SECONDS)])


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

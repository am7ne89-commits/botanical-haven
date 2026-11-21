extends "res://scripts/objects/model_prop.gd"
## A resonance geode (Blender: assets/models/furniture/resonance_geode_*.glb,
## amethyst, citrine or emerald): a split rock packed with crystal points.
## Watering the plants around it (within CHARGE_REACH) charges it; its
## crystals glow brighter with each watering. Fully charged, it releases
## little glowing firefly spirits that fly from plant to plant nearby: each
## grown plant they touch may open a rare bloom (CareEvents). Saved with
## the object.

const CHARGE_REACH := 3.0
const CHARGE_PER_WATER := 0.34
const SPIRITS := 3
const FLIGHT_REACH := 5.0
const BLOOM_CHANCE := 0.6

@export var hue := Color(0.7, 0.55, 1.0)
var charge := 0.0

var _glows: Array = []
var _geode_light: OmniLight3D
var _flying := false


func get_state() -> Dictionary:
	return {"charge": charge}


func set_state(state: Dictionary) -> void:
	charge = clampf(float(state.get("charge", 0.0)), 0.0, 1.0)


func _ready() -> void:
	super._ready()
	add_to_group("resonance_geode")
	_geode_light = OmniLight3D.new()
	_geode_light.light_color = hue
	_geode_light.omni_range = 1.2
	_geode_light.shadow_enabled = false
	_geode_light.position = Vector3(0, 0.2, 0.05)
	_geode_light.set_meta("own_evening", true)
	add_child(_geode_light)
	EventBus.plant_cared.connect(_on_cared)
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	var model := get_node_or_null("Model")
	if _glows.is_empty() and model:
		var glow := model.find_child("Glow", true, false)
		if glow:
			for mesh in glow.find_children("*", "MeshInstance3D", true, false) + ([glow] if glow is MeshInstance3D else []):
				var instance := mesh as MeshInstance3D
				if instance.mesh == null:
					continue
				for i in instance.mesh.get_surface_count():
					var material := instance.mesh.surface_get_material(i) as StandardMaterial3D
					if material and material.emission_enabled:
						material = material.duplicate()
						instance.set_surface_override_material(i, material)
						material.set_meta("_base", material.emission_energy_multiplier)
						_glows.append(material)
	var pulse := 0.85 + 0.15 * sin(_time * (2.0 + charge * 4.0))
	for material in _glows:
		material.emission_energy_multiplier = float(material.get_meta("_base")) * (0.3 + charge * 2.2) * pulse
	_geode_light.light_energy = (0.1 + charge * 0.9) * pulse


func _on_cared(plant: Node3D, action: String) -> void:
	if action != "water" or _flying or not is_instance_valid(plant):
		return
	if plant.global_position.distance_to(global_position) > CHARGE_REACH:
		return
	charge = minf(1.0, charge + CHARGE_PER_WATER)
	Sfx.play("chime", -14.0, 1.5 + charge)
	if charge >= 1.0:
		release()


func interact() -> void:
	_toast(tr("Géode de résonance chargée à %d %% : arrose les plantes autour pour libérer les esprits-lucioles.") % roundi(charge * 100.0))


## The spirits fly off from plant to plant, then the geode rests.
func release() -> void:
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.has_meta("plant_state") and (node as Node3D).global_position.distance_to(global_position) <= FLIGHT_REACH:
			plants.append(node)
	charge = 0.0
	if plants.is_empty():
		return
	_flying = true
	plants.shuffle()
	_toast(tr("La géode libère ses esprits-lucioles !"))
	EventBus.plant_cared.emit(plants[0], "charm")
	for k in SPIRITS:
		var spirit := _make_spirit()
		get_tree().current_scene.add_child(spirit)
		spirit.global_position = global_position + Vector3(0, 0.25, 0)
		var flight := spirit.create_tween()
		flight.tween_interval(k * 0.35)
		var route := plants.slice(k, k + 3) if plants.size() > k else plants.slice(0, 2)
		var at: Vector3 = spirit.global_position
		for plant in route:
			var to: Vector3 = (plant as Node3D).global_position + Vector3(randf_range(-0.2, 0.2), 0.7, randf_range(-0.2, 0.2))
			var mid := at.lerp(to, 0.5) + Vector3(0, 0.5, 0)
			flight.tween_method(_arc.bind(spirit, at, mid, to), 0.0, 1.0, maxf(0.8, at.distance_to(to) / 1.6))
			flight.tween_callback(_touch.bind(plant))
			at = to
		flight.tween_property(spirit, "scale", Vector3.ONE * 0.01, 0.6)
		flight.tween_callback(spirit.queue_free)
	get_tree().create_timer(SPIRITS * 0.35 + 9.0).timeout.connect(func(): _flying = false)


func _arc(t: float, spirit: Node3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	if is_instance_valid(spirit):
		spirit.global_position = a.lerp(b, t).lerp(b.lerp(c, t), t)


## A spirit touches a plant: a rare bloom may open.
func _touch(plant: Node3D) -> void:
	if not is_instance_valid(plant):
		return
	var state := RoomState.plant(plant)
	var manager := get_tree().get_first_node_in_group("plant_manager")
	if int(state.get("stage", 0)) >= 2 and not bool(state.get("rare_bloom", false)) and randf() < BLOOM_CHANCE:
		state.rare_bloom = true
		if manager:
			CareEvents.show_bloom(manager, plant, true)
		EventBus.plant_cared.emit(plant, "bloom")
		_toast(tr("Un esprit-luciole fait éclore une fleur rare sur %s !") % tr(str(Catalog.by_scene(plant.scene_file_path).get("name", ""))))


func _make_spirit() -> Node3D:
	var spirit := Node3D.new()
	spirit.name = "FireflySpirit"
	var body := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.035
	sphere.height = 0.07
	sphere.radial_segments = 8
	sphere.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = hue.lightened(0.4)
	m.emission_enabled = true
	m.emission = hue
	m.emission_energy_multiplier = 3.0
	sphere.material = m
	body.mesh = sphere
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spirit.add_child(body)
	var light := OmniLight3D.new()
	light.light_color = hue
	light.light_energy = 0.6
	light.omni_range = 0.8
	light.shadow_enabled = false
	light.set_meta("own_evening", true)
	spirit.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 16
	trail.lifetime = 0.8
	trail.local_coords = false
	trail.direction = Vector3.DOWN
	trail.spread = 30.0
	trail.initial_velocity_min = 0.02
	trail.initial_velocity_max = 0.08
	trail.gravity = Vector3(0, -0.1, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tm.albedo_color = hue.lightened(0.3)
	quad.material = tm
	trail.mesh = quad
	spirit.add_child(trail)
	return spirit


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

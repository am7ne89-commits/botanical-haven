extends "res://scripts/objects/model_prop.gd"
## A resonance geode (Blender: assets/models/furniture/resonance_geode_*.glb:
## Améthyste, Quartz Solaire, Émeraude Brute, each on a brass stand): a
## split rock packed with crystal points.
## Watering it with enchanted water (the watering can on the geode itself)
## charges it fast; watering the plants around it charges it a little. Its
## crystals glow brighter with each watering. Fully charged, soft beams of
## light join the shop's geodes, and winged firefly spirits (winged_firefly_spirit.glb)
## fly freely from plant to plant leaving a trail of gold dust: a grown plant
## they touch may open a rare bloom (CareEvents), and two flowering plants
## of different kinds visited in turn may be pollinated into a rare hybrid
## seed (Economy.add_hybrid). Saved with the object.

const STYLIZED := preload("res://scripts/stylized_materials.gd")
const SPIRIT_MODEL := "res://assets/models/props/winged_firefly_spirit.glb"
const CHARGE_REACH := 3.0
const CHARGE_PER_WATER := 0.25
const CHARGE_PER_SELF_WATER := 0.5
const SPIRITS := 3
const HOPS := 6
const FLIGHT_REACH := 8.0
const BLOOM_CHANCE := 0.5
const SEED_CHANCE := 0.45

@export var hue := Color(0.7, 0.55, 1.0)
var charge := 0.0

var _glows: Array = []
var _geode_light: OmniLight3D
var _flying := false
var _seeded := false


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
						# The Magic Charm pulse (StylizedMaterials), scaled by the charge.
						var glow_material: Material = STYLIZED.magic(material) if STYLIZED.is_magic(material) else material.duplicate()
						instance.set_surface_override_material(i, glow_material)
						_glows.append(glow_material)
	var pulse := 0.85 + 0.15 * sin(_time * (2.0 + charge * 4.0))
	for material in _glows:
		STYLIZED.set_strength(material, (0.3 + charge * 2.2) * pulse)
	_geode_light.light_energy = (0.1 + charge * 0.9) * pulse


func _on_cared(plant: Node3D, action: String) -> void:
	if action != "water" or _flying or not is_instance_valid(plant):
		return
	if plant.global_position.distance_to(global_position) > CHARGE_REACH:
		return
	_add_charge(CHARGE_PER_WATER)


## Enchanted water poured on the geode itself (DragSnapController's
## watering can): a big charge and a splash of sparkles.
func water() -> void:
	if _flying:
		return
	var sparkle := CPUParticles3D.new()
	sparkle.one_shot = true
	sparkle.amount = 24
	sparkle.lifetime = 1.0
	sparkle.explosiveness = 0.8
	sparkle.direction = Vector3.UP
	sparkle.spread = 50.0
	sparkle.initial_velocity_min = 0.3
	sparkle.initial_velocity_max = 0.7
	sparkle.gravity = Vector3(0, -1.0, 0)
	sparkle.mesh = _dot_mesh(hue.lightened(0.4), 0.025)
	add_child(sparkle)
	sparkle.position = Vector3(0, 0.25, 0)
	sparkle.emitting = true
	get_tree().create_timer(1.5).timeout.connect(sparkle.queue_free)
	_add_charge(CHARGE_PER_SELF_WATER)


func _add_charge(amount: float) -> void:
	charge = minf(1.0, charge + amount)
	Sfx.play("chime", -12.0, 1.5 + charge)
	if charge >= 1.0:
		release()


func interact() -> void:
	_toast(tr("Géode de résonance chargée à %d %% : arrose-la à l'eau enchantée (ou les plantes autour) pour libérer les esprits-lucioles.") % roundi(charge * 100.0))


## Beams between the geodes, then the spirits fly off, then the geode rests.
func release() -> void:
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.has_meta("plant_state") and (node as Node3D).global_position.distance_to(global_position) <= FLIGHT_REACH:
			plants.append(node)
	charge = 0.0
	_beams()
	if plants.is_empty():
		return
	_flying = true
	_seeded = false
	_toast(tr("Les géodes résonnent : les esprits-lucioles s'envolent !"))
	EventBus.plant_cared.emit(plants[0], "charm")
	for k in SPIRITS:
		var spirit := _make_spirit()
		get_tree().current_scene.add_child(spirit)
		spirit.global_position = global_position + Vector3(0, 0.3, 0)
		var flight := spirit.create_tween()
		flight.tween_interval(0.6 + k * 0.4)
		var at: Vector3 = spirit.global_position
		var last: Node3D = null
		for hop in HOPS:
			var plant: Node3D = plants[randi() % plants.size()]
			var to: Vector3 = plant.global_position + Vector3(randf_range(-0.25, 0.25), randf_range(0.6, 1.0), randf_range(-0.25, 0.25))
			var mid := at.lerp(to, 0.5) + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.8), randf_range(-0.4, 0.4))
			flight.tween_method(_arc.bind(spirit, at, mid, to), 0.0, 1.0, maxf(0.9, at.distance_to(to) / 1.4))
			flight.tween_callback(_touch.bind(plant, last))
			flight.tween_interval(randf_range(0.3, 0.8))
			last = plant
			at = to
		flight.tween_property(spirit, "scale", Vector3.ONE * 0.01, 0.6)
		flight.tween_callback(spirit.queue_free)
	get_tree().create_timer(SPIRITS * 0.4 + HOPS * 2.5 + 2.0).timeout.connect(func(): _flying = false)


## Soft beams of light between this geode and the others, for a moment.
func _beams() -> void:
	for other in get_tree().get_nodes_in_group("resonance_geode"):
		if other == self or not (other is Node3D):
			continue
		var a := global_position + Vector3(0, 0.22, 0)
		var b := (other as Node3D).global_position + Vector3(0, 0.22, 0)
		var length := a.distance_to(b)
		if length < 0.2 or length > 14.0:
			continue
		var beam := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.02
		cylinder.bottom_radius = 0.02
		cylinder.height = length
		cylinder.radial_segments = 8
		cylinder.rings = 1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(hue.lerp((other as Node).get("hue"), 0.5), 0.0)
		cylinder.material = m
		beam.mesh = cylinder
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_tree().current_scene.add_child(beam)
		beam.global_position = a.lerp(b, 0.5)
		var dir := (b - a).normalized()
		var axis := Vector3.UP.cross(dir)
		if axis.length() > 0.001:
			beam.global_basis = Basis(axis.normalized(), Vector3.UP.angle_to(dir))
		var fade := beam.create_tween()
		fade.tween_property(m, "albedo_color:a", 0.7, 0.5)
		fade.tween_interval(3.0)
		fade.tween_property(m, "albedo_color:a", 0.0, 1.0)
		fade.tween_callback(beam.queue_free)


func _arc(t: float, spirit: Node3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	if not is_instance_valid(spirit):
		return
	var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
	var ahead := a.lerp(b, minf(1.0, t + 0.02)).lerp(b.lerp(c, minf(1.0, t + 0.02)), minf(1.0, t + 0.02))
	spirit.global_position = p
	if ahead.distance_to(p) > 0.001:
		spirit.look_at(ahead, Vector3.UP)


## A spirit touches a plant: a rare bloom may open; after another flowering
## kind, a rare hybrid seed may be pollinated.
func _touch(plant: Node3D, previous: Node3D) -> void:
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
	if _seeded or previous == null or not is_instance_valid(previous):
		return
	var a := str(Catalog.by_scene(previous.scene_file_path).get("id", ""))
	var b := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
	if a == b or int(RoomState.plant(previous).get("stage", 0)) < 3 or int(state.get("stage", 0)) < 3 or randf() > SEED_CHANCE:
		return
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null:
		return
	_seeded = true
	var first := str(Catalog.get_item(a).get("name", a)).get_slice(" ", 0)
	var second := str(Catalog.get_item(b).get("name", b)).get_slice(" ", 0).to_lower()
	economy.add_hybrid({"a": a, "b": b, "hue": randf(), "glow": 0.6, "name": "%s-%s %s" % [first, second, tr("des lucioles")]})
	Sfx.play("harp", -6.0, 1.2)
	_toast(tr("Pollinisation magique : une graine rare (%s × %s) dans l'inventaire !") % [tr(str(Catalog.get_item(a).get("name", a))),
		tr(str(Catalog.get_item(b).get("name", b)))])


func _make_spirit() -> Node3D:
	var spirit := Node3D.new()
	spirit.name = "FireflySpirit"
	if ResourceLoader.exists(SPIRIT_MODEL):
		var model := (load(SPIRIT_MODEL) as PackedScene).instantiate() as Node3D
		model.scale = Vector3.ONE * 2.2
		# Blender -Y forward is Godot +Z: turn it to fly along -Z (look_at).
		model.rotation.y = PI
		spirit.add_child(model)
		for wing_name in ["WingL", "WingR"]:
			var wing := model.find_child(wing_name, true, false) as Node3D
			if wing:
				var side := -1.0 if wing_name == "WingL" else 1.0
				var flap := wing.create_tween().set_loops()
				flap.tween_property(wing, "rotation:z", side * 0.7, 0.06)
				flap.tween_property(wing, "rotation:z", side * -0.3, 0.06)
	var light := OmniLight3D.new()
	light.light_color = Color(0.95, 1.0, 0.6)
	light.light_energy = 0.7
	light.omni_range = 0.9
	light.shadow_enabled = false
	light.set_meta("own_evening", true)
	spirit.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 40
	trail.lifetime = 1.4
	trail.local_coords = false
	trail.direction = Vector3.DOWN
	trail.spread = 40.0
	trail.initial_velocity_min = 0.02
	trail.initial_velocity_max = 0.08
	trail.gravity = Vector3(0, -0.15, 0)
	trail.mesh = _dot_mesh(Color(1.0, 0.85, 0.35), 0.022)
	spirit.add_child(trail)
	return spirit


func _dot_mesh(colour: Color, size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = colour
	m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = m
	return quad


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

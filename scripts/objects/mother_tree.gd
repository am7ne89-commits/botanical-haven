extends "res://scripts/objects/model_prop.gd"
## The luminous Mother Tree at the heart of the shop (Blender:
## assets/models/furniture/mother_tree.glb): three braided trunks in a round
## walnut and brass planter, an emerald canopy and golden fruits.
## Its leaves and fruits glow with the shop's health (the plants' health and
## the Harmony & Charm), glowing petals drift down from it (more of them
## when the shop thrives), and a thriving tree draws VIP clients sooner
## (VipOrders). Click it to read the shop's vitality.

var vitality := 0.5

const STYLIZED := preload("res://scripts/stylized_materials.gd")
var _glows: Array = []
var _tree_light: OmniLight3D
var _petals: GPUParticles3D
var _scan := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("mother_tree")
	_tree_light = OmniLight3D.new()
	_tree_light.light_color = Color(0.6, 1.0, 0.7)
	_tree_light.omni_range = 3.5
	_tree_light.shadow_enabled = false
	_tree_light.position = Vector3(0, 1.9, 0)
	_tree_light.set_meta("own_evening", true)
	add_child(_tree_light)
	_petals = _make_petals()
	add_child(_petals)
	set_process(true)
	print("🌳 Arbre-Mère luminescent prêt au cœur de la boutique")


func _process(delta: float) -> void:
	super._process(delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		vitality = _measure()
		if _glows.is_empty():
			_find_glows()
		_petals.amount_ratio = clampf(0.25 + vitality, 0.0, 1.0)
	var breathe := 0.85 + 0.15 * sin(_time * 1.2)
	for material in _glows:
		STYLIZED.set_strength(material, (0.3 + vitality * 2.2) * breathe)
	_tree_light.light_energy = (0.3 + vitality * 1.4) * breathe


## The shop's health: the plants' average health and the Harmony & Charm.
func _measure() -> float:
	var total := 0.0
	var count := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.has_meta("plant_state"):
			total += float(RoomState.plant(node).get("health", 1.0))
			count += 1
	var health := total / count if count > 0 else 0.5
	return clampf(health * 0.6 + float(Harmony.score) / 100.0 * 0.4, 0.0, 1.0)


## Thriving (vitality 0.7 and up) it draws VIPs sooner (VipOrders).
static func vip_factor(tree: SceneTree) -> float:
	for node in tree.get_nodes_in_group("mother_tree"):
		if float(node.get("vitality")) >= 0.7:
			return 0.8
	return 1.0


func _find_glows() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	for part in ["Canopy", "Fruits"]:
		var node := model.find_child(part, true, false)
		if node == null:
			continue
		for mesh in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			var instance := mesh as MeshInstance3D
			if instance.mesh == null:
				continue
			for i in instance.mesh.get_surface_count():
				var material := instance.mesh.surface_get_material(i) as StandardMaterial3D
				if material and material.emission_enabled:
					# The blossoms' Magic Charm pulse (StylizedMaterials),
					# scaled by the tree's vitality.
					var glow_material: Material = STYLIZED.magic(material) if STYLIZED.is_magic(material) else material.duplicate()
					instance.set_surface_override_material(i, glow_material)
					_glows.append(glow_material)


## Glowing petals drifting down from the canopy.
func _make_petals() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 7.0
	p.preprocess = 4.0
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.8
	process.direction = Vector3.DOWN
	process.spread = 30.0
	process.initial_velocity_min = 0.02
	process.initial_velocity_max = 0.06
	process.gravity = Vector3(0, -0.12, 0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.4
	process.angular_velocity_min = -90.0
	process.angular_velocity_max = 90.0
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 1.0, 0.7, 0.9)
	m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = m
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 2.0, 0)
	p.visibility_aabb = AABB(Vector3(-2, -2.5, -2), Vector3(4, 3.5, 4))
	return p


func interact() -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Arbre-Mère : vitalité de la boutique %d %%%s") % [roundi(vitality * 100.0),
			tr(" · il attire les clients VIP") if vitality >= 0.7 else tr(" · soigne tes plantes pour le faire briller")])

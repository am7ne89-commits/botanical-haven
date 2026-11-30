extends Node3D
## Shadow-Spore outbreaks: now and then dark Shadow-Mite spores infect a pot
## (purple-black wisps rising from it, a dark ring at its foot). Every
## SPREAD_EVERY seconds the spores creep to a neighbouring pot on the same
## table (under SPREAD_REACH), and every infected plant slowly loses health.
## Purify them with magic:
##   - Chlorophyll Chorus (NatureMagic, key 2) cleanses every pot in its wave;
##   - the Herbal Mist (the mister tool, PlantManager.mist) cleanses one pot;
##   - the Crystal Resonator's Harmonic Pulse cleanses the whole shop.
## Once the last infected pot is purified the outbreak is contained: bonus
## sap and coins, more the fewer pots it reached. The infection is saved
## with each plant ("shadow" in its RoomState). Added by RoomBuilder.

const FIRST_DELAY := Vector2(150.0, 260.0)
const DELAY := Vector2(300.0, 480.0)
const SPREAD_EVERY := 30.0
const SPREAD_REACH := 1.0
const MAX_INFECTED := 6
const DRAIN := 1.0 / 400.0
const MIN_PLANTS := 3
const SAP_REWARD := 15.0
const COIN_REWARD := 30

var _next := 0.0
var _spread := SPREAD_EVERY
var _tick := 0.0
var _active := false
var _purified := 0
var _peak := 0


func _ready() -> void:
	name = "ShadowOutbreak"
	add_to_group("shadow_outbreak")
	_next = randf_range(FIRST_DELAY.x, FIRST_DELAY.y)


func _manager() -> Node:
	return get_tree().get_first_node_in_group("plant_manager")


func _infected() -> Array:
	var out := []
	var manager := _manager()
	if manager:
		for plant in manager.plants():
			if plant.is_inside_tree() and float(RoomState.plant(plant).get("shadow", 0.0)) > 0.0:
				out.append(plant)
	return out


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	var manager := _manager()
	if manager == null:
		return
	var infected := _infected()
	# Saved infections come back with their wisps.
	for plant in infected:
		if not plant.has_node("ShadowSpores"):
			_show(plant, true)
		var state := RoomState.plant(plant)
		state.health = maxf(0.0, float(state.health) - DRAIN)
	if not infected.is_empty():
		if not _active:
			_active = true
			_purified = 0
		_peak = maxi(_peak, infected.size())
		_spread -= 1.0
		if _spread <= 0.0:
			_spread = SPREAD_EVERY
			_creep(manager, infected)
		return
	_next -= 1.0
	if _next <= 0.0:
		_next = randf_range(DELAY.x, DELAY.y)
		_outbreak(manager)


func _outbreak(manager: Node) -> void:
	var plants: Array = manager.plants()
	if plants.size() < MIN_PLANTS:
		return
	var plant: Node3D = plants[randi() % plants.size()]
	_infect(plant)
	_active = true
	_purified = 0
	_peak = 1
	_spread = SPREAD_EVERY
	_toast(tr("☠ Des spores d'ombre infectent %s ! Elles vont gagner les pots voisins : purifie-les avec le Chœur chlorophyllien (touche 2) ou la brume d'herbes (brumisateur).") % _name(plant))
	Sfx.play("chord", -14.0, 0.6)


## The spores creep to a neighbouring pot on the same table.
func _creep(manager: Node, infected: Array) -> void:
	if infected.size() >= MAX_INFECTED:
		return
	var candidates := []
	for source in infected:
		for other in manager.plants():
			if other == source or infected.has(other) or candidates.has(other):
				continue
			var a: Vector3 = source.global_position
			var b: Vector3 = other.global_position
			if absf(a.y - b.y) < 0.2 and Vector2(a.x - b.x, a.z - b.z).length() <= SPREAD_REACH:
				candidates.append(other)
	if candidates.is_empty():
		return
	var victim: Node3D = candidates[randi() % candidates.size()]
	_infect(victim)
	_toast(tr("☠ Les spores d'ombre gagnent %s !") % _name(victim))


func _infect(plant: Node3D) -> void:
	RoomState.plant(plant)["shadow"] = 1.0
	_show(plant, true)
	var magic := get_node_or_null("/root/NatureMagic")
	if magic:
		magic._glow(plant, Color(0.35, 0.1, 0.45), 1.5)


## Cleanses one pot (the Herbal Mist).
func purify(plant: Node3D) -> void:
	if not is_instance_valid(plant):
		return
	var state := RoomState.plant(plant)
	if float(state.get("shadow", 0.0)) <= 0.0:
		return
	state.erase("shadow")
	_show(plant, false)
	_purified += 1
	var magic := get_node_or_null("/root/NatureMagic")
	if magic:
		magic._ring(plant.global_position, Color(0.75, 1.0, 0.55), 0.9)
		magic._spray(plant.global_position + Vector3(0, 0.4, 0), Color(0.85, 1.0, 0.6), 0.25)
	Sfx.play("harp_lydian", -12.0)
	if _infected().is_empty():
		_contained()


## Cleanses every pot within a radius (the Chorus wave, the Harmonic Pulse).
func purify_area(centre: Vector3, radius: float) -> void:
	for plant in _infected():
		var at: Vector3 = plant.global_position
		if Vector2(at.x - centre.x, at.z - centre.z).length() <= radius:
			purify(plant)


func _contained() -> void:
	if not _active:
		return
	_active = false
	# The quicker it was stopped, the bigger the reward.
	var coins := COIN_REWARD * _purified + maxi(0, MAX_INFECTED - _peak) * 15
	var sap := SAP_REWARD + maxi(0, MAX_INFECTED - _peak) * 2.0
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(coins)
	var magic := get_node_or_null("/root/NatureMagic")
	if magic:
		magic.add_energy(sap)
	Sfx.play("register", -6.0)
	_toast(tr("✦ Épidémie d'ombre maîtrisée ! %d pot(s) purifié(s) · +%d $ · +%d sève") % [_purified, coins, int(sap)])
	_peak = 0
	_purified = 0


## Purple-black wisps rising from the pot and a dark ring at its foot.
func _show(plant: Node3D, on: bool) -> void:
	var old := plant.get_node_or_null("ShadowSpores")
	if not on:
		if old:
			var fade := old.create_tween()
			fade.tween_property(old, "scale", Vector3.ONE * 0.01, 0.4)
			fade.tween_callback(old.queue_free)
		return
	if old:
		return
	var holder := Node3D.new()
	holder.name = "ShadowSpores"
	plant.add_child(holder)
	var wisps := CPUParticles3D.new()
	wisps.amount = 36
	wisps.lifetime = 2.2
	wisps.local_coords = false
	wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	wisps.emission_sphere_radius = 0.25
	wisps.direction = Vector3.UP
	wisps.spread = 25.0
	wisps.initial_velocity_min = 0.08
	wisps.initial_velocity_max = 0.18
	wisps.gravity = Vector3(0, 0.05, 0)
	wisps.scale_amount_min = 0.8
	wisps.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.32, 0.06, 0.42, 0.95))
	ramp.set_color(1, Color(0.05, 0.02, 0.08, 0.0))
	wisps.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = material
	wisps.mesh = quad
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisps.position = Vector3(0, 0.45, 0)
	holder.add_child(wisps)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.5
	torus.rings = 20
	torus.ring_segments = 4
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.3, 0.05, 0.4, 0.85)
	torus.material = dark
	ring.mesh = torus
	ring.scale = Vector3(1, 0.1, 1)
	ring.position = Vector3(0, 0.02, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)
	var pulse := ring.create_tween().set_loops()
	pulse.tween_property(dark, "albedo_color:a", 0.4, 1.0)
	pulse.tween_property(dark, "albedo_color:a", 0.85, 1.0)
	# A warning badge over the pot, readable from the shop view.
	var badge := Label3D.new()
	badge.text = tr("☠ Spores d'ombre")
	badge.font_size = 44
	badge.pixel_size = 0.004
	badge.outline_size = 12
	badge.modulate = Color("#E9D2F5")
	badge.outline_modulate = Color("#2B1830")
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.position = Vector3(0, 1.45, 0)
	holder.add_child(badge)
	var bob := badge.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(badge, "position:y", 1.55, 0.9)
	bob.tween_property(badge, "position:y", 1.45, 0.9)


func _name(plant: Node3D) -> String:
	return tr(str(Catalog.by_scene(plant.scene_file_path).get("name", plant.name)))


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

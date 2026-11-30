extends Node
## Step 3: the four Botanical Apothecary Powers, powered by the Mother Tree's
## sap (autoload NatureMagic, active only in a scene with a PlantManager).
##
## Sap: 0 to MAX_ENERGY. +4/s while the view rests near the Mother Tree
## (the isometric camera's pivot is the player's presence in the shop),
## +SALE_ENERGY for each sale (EventBus.sale_made) and each signed
## consultation or settled order. Starts full.
##
## The quick-bar at the bottom centre of the HUD: the sap bar and four
## slots, keys 1-4 or a click:
##   [1] Root-Weave Vision (20)   emerald pulses run along the floor from the
##       Mother Tree to every pot; for 12 s each plant shows its soil
##       hydration, growth stage and aura synergy (and its most urgent care).
##   [2] Chlorophyll Chorus (30)  a golden-green harmonic wave spreads RADIUS m
##       around the view: the soil is watered, wilting leaves heal (health,
##       dead leaves), flowers bloom, and each plant reached gains quality
##       once: +10 % sale value (RoomState value_bonus "chorus").
##   [3] Grafting & Infusion (40) at a workbench, alembic or potting bench
##       (the one hovered or the nearest within 4 m of the view): one plant
##       from the stock is infused with sap into a living enchanted specimen
##       (Moon-Glow Fern, Levitating Bonsai or a Starlight Elixir) that goes
##       to the inventory, under a floating rune ring and fireflies.
##   [4] Serenity Bloom Aura (35) for 25 s, the enchanted plants (rare,
##       exotic, charmed) release calming pollen: waiting customers lose no
##       patience, smile, and tips are +30 % (CounterCustomers asks
##       lure_active() / tip_factor()).

signal energy_changed(value: float)

const MAX_ENERGY := 100.0
const TREE_REGEN := 4.0
const TREE_RADIUS := 5.5
const SALE_ENERGY := 12.0
const RADIUS := 4.5
const LURE_SECONDS := 25.0
const SIGHT_SECONDS := 12.0
const TIP_BONUS := 1.3
const CHORUS_VALUE := 0.1
## Stations where grafting and infusion work (scene file endings).
const GRAFT_STATIONS := ["craft_table.tscn", "copper_alembic.tscn", "alchemical_alembic.tscn", "potting_table.tscn",
	"artisan_potting_bench.tscn", "botanist_table.tscn", "herb_mortar_station.tscn"]
## What an infusion makes: [stock item id, name shown].
const SPECIMENS := [["glow_fern", "Fougère Lune-Lumière"], ["bonsai", "Bonsaï lévitant"], ["elixir_stars", "Élixir de lumière d'étoiles"]]

const ABILITIES := [
	{"id": "roots", "key": KEY_1, "name": "Vision des Racines", "icon": "Vision des Racines", "cost": 20.0,
		"tip": "Des pulsations partent de l'Arbre-Mère vers chaque pot : eau du sol, stade et synergie de chaque plante pendant 12 s."},
	{"id": "chorus", "key": KEY_2, "name": "Chœur Chlorophylle", "icon": "Chœur Chlorophylle", "cost": 30.0,
		"tip": "Une onde dorée à 4,5 m : arrose, soigne les feuilles fanées, fait fleurir, +10 % de valeur."},
	{"id": "graft", "key": KEY_3, "name": "Infusion Alchimique", "icon": "Infusion Alchimique", "cost": 40.0,
		"tip": "À un établi ou un alambic : une plante du stock devient un spécimen enchanté."},
	{"id": "serenity", "key": KEY_4, "name": "Floraison Sereine", "icon": "Floraison Sereine", "cost": 35.0,
		"tip": "25 s : les plantes enchantées apaisent les clients, sans perte de patience, pourboires +30 %."},
]

const RING_SHADER := preload("res://shaders/dew_ring.gdshader")
const BEAM_SHADER := preload("res://shaders/fake_sunbeam.gdshader")
const ATMOSPHERE := preload("res://scripts/atmosphere_particles.gd")
const SPELL_FX := preload("res://scripts/objects/spell_fx.gd")

var energy := MAX_ENERGY
var _active := false
var _lure_until := 0
var _sight_until := 0
var _badges: Array[Label3D] = []
var _last_plant: Node3D
var _last_plant_at := 0
var _tick := 0.0

var _layer: CanvasLayer
var _panel: PanelContainer
var _bar: ProgressBar
var _bar_label: Label
var _slots: Array[Button] = []


func _ready() -> void:
	add_to_group("nature_magic")
	EventBus.sale_made.connect(func(_amount): add_energy(SALE_ENERGY))
	EventBus.contract_signed.connect(func(_contract): add_energy(SALE_ENERGY))
	EventBus.order_settled.connect(func(_person, _outcome): add_energy(SALE_ENERGY))


func add_energy(amount: float) -> void:
	var before := energy
	# What overflows the gauge goes into the Crystal Resonator.
	var overflow := energy + amount - MAX_ENERGY
	if overflow > 0.0:
		var resonator := get_tree().get_first_node_in_group("crystal_resonator")
		if resonator:
			resonator.store(overflow)
	energy = clampf(energy + amount, 0.0, MAX_ENERGY)
	if energy != before:
		energy_changed.emit(energy)
		_refresh()


## Firefly Lure running: CounterCustomers freezes the patience.
func lure_active() -> bool:
	return Time.get_ticks_msec() < _lure_until


## CounterCustomers multiplies its payouts by this (tips +25 % under the lure).
func tip_factor() -> float:
	return TIP_BONUS if lure_active() else 1.0


func _manager() -> Node:
	return get_tree().get_first_node_in_group("plant_manager")


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		var manager := _manager()
		var active := manager != null
		if active != _active:
			_active = active
			if active and _layer == null:
				_build_hud()
			if _layer:
				_layer.visible = active
		if not _active:
			return
		_track_hovered_plant()
		if Time.get_ticks_msec() >= _sight_until and not _badges.is_empty():
			_clear_badges()
		var camera := get_viewport().get_camera_3d()
		if _panel:
			# Hidden in inspect mode and while a window hides the HUD (UIManager).
			var inspecting: bool = camera != null and camera.get("inspecting") == true
			_panel.visible = not inspecting and not bool(Engine.get_meta("hud_hidden", false))
	if not _active:
		return
	var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
	if tree and energy >= MAX_ENERGY and _view_point().distance_to(Vector3(tree.global_position.x, 0, tree.global_position.z)) < TREE_RADIUS:
		# Gauge full: the Mother Tree's sap trickles into the resonator (half rate).
		var resonator := get_tree().get_first_node_in_group("crystal_resonator")
		if resonator:
			resonator.store(TREE_REGEN * 0.5 * delta)
	if tree and energy < MAX_ENERGY and _view_point().distance_to(Vector3(tree.global_position.x, 0, tree.global_position.z)) < TREE_RADIUS:
		# The Starlight Night Market: the sap comes back 50 % faster.
		var calendar := get_tree().get_first_node_in_group("event_manager")
		var rate := float(calendar.event.get("sap_rate", 1.0)) if calendar and calendar.get("event") is Dictionary else 1.0
		add_energy(TREE_REGEN * rate * delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if bool(Engine.get_meta("modal_open", false)):
		return
	for i in ABILITIES.size():
		if event.keycode == ABILITIES[i].key or event.physical_keycode == ABILITIES[i].key:
			cast(i)
			get_viewport().set_input_as_handled()
			return


## Where the player is in the shop: the camera's pivot on the floor.
func _view_point() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var pivot = camera.get("pivot") if camera else null
	if pivot is Vector3:
		return Vector3(pivot.x, 0.0, pivot.z)
	return Vector3.ZERO


## Remembers the plant under the mouse (when it is not over the HUD), so a
## click on the [2] slot still knows which plant was meant.
func _track_hovered_plant() -> void:
	if get_viewport().gui_get_hovered_control() != null:
		return
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller == null or not controller.has_method("_object_under"):
		return
	var node = controller._object_under(get_viewport().get_mouse_position())
	if node is Node3D and Catalog.is_plant(node):
		_last_plant = node
		_last_plant_at = Time.get_ticks_msec()


func cast(index: int) -> void:
	var ability: Dictionary = ABILITIES[index]
	var cost := float(ability.cost)
	if energy < cost:
		_toast(tr("Pas assez de sève de l'Arbre-Mère (%d / %d)") % [int(energy), int(cost)])
		return
	var done := false
	match str(ability.id):
		"roots":
			done = _root_weave()
		"chorus":
			done = _chorus()
		"graft":
			done = _graft()
		"serenity":
			done = _serenity()
	if done:
		add_energy(-cost)
		_pulse(index)


# --------------------------------------------------------------- abilities --

## [1] Emerald pulses from the Mother Tree to every pot, then the readings.
func _root_weave() -> bool:
	var manager := _manager()
	if manager == null:
		return false
	_clear_badges()
	var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
	var source: Vector3 = tree.global_position if tree else _view_point()
	var plants: Array = manager.plants()
	for i in plants.size():
		var plant: Node3D = plants[i]
		if i < 24:
			_floor_pulse(source, plant.global_position, i * 0.04)
			_root_vein(source, plant.global_position, i * 0.04)
		var badge := Label3D.new()
		var info := _diagnose(manager, plant)
		var state := RoomState.plant(plant)
		var synergy := (float(Synergy.factor(plant, "income")) - 1.0) * 100.0
		badge.text = "%s\n%s · %s%s" % [info[0], tr("Eau %d %%") % roundi(float(state.get("water", 1.0)) * 100.0),
			tr(RoomState.STAGE_NAMES[clampi(int(state.get("stage", 0)), 0, 3)]), (tr(" · synergie %+d %%") % roundi(synergy)) if absf(synergy) >= 1.0 else ""]
		badge.modulate = info[1]
		badge.font_size = 38
		badge.pixel_size = 0.004
		badge.outline_size = 10
		badge.outline_modulate = Color(0.05, 0.08, 0.06, 0.9)
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.no_depth_test = true
		badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		badge.set_meta("hud_keep", true)
		plant.add_child(badge)
		badge.position = Vector3(0, manager._top_of(plant) + 0.6, 0)
		_badges.append(badge)
		_glow(plant, Color(0.3, 1.0, 0.6), 2.0)
		_aura_ring(plant, info[1], 0.42, SIGHT_SECONDS)
	_ring(source, Color(0.3, 1.0, 0.55), 3.0)
	_chime("chime")
	_sight_until = Time.get_ticks_msec() + int(SIGHT_SECONDS * 1000.0)
	_toast(tr("Vision des racines : %d plante(s) lues par l'Arbre-Mère") % plants.size())
	return true


## A glowing emerald dot running along the floor from one point to another.
func _floor_pulse(from: Vector3, to: Vector3, delay: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var dot := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(0.35, 1.0, 0.6)
	material.albedo_texture = SPELL_FX.soft_dot()
	material.no_depth_test = true
	quad.material = material
	dot.mesh = quad
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(dot)
	dot.global_position = Vector3(from.x, 0.08, from.z)
	dot.visible = false
	var tween := dot.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func(): dot.visible = true)
	tween.tween_property(dot, "global_position", Vector3(to.x, 0.08, to.z), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(dot, "scale", Vector3.ONE * 2.2, 0.25)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.25)
	tween.tween_callback(dot.queue_free)


## [2] The golden-green wave: water, heal, bloom, quality.
func _chorus() -> bool:
	var manager := _manager()
	var centre := _view_point()
	if manager == null or get_tree().current_scene == null:
		return false
	_ring(centre, Color(0.75, 1.0, 0.35), RADIUS)
	_water_dome(centre, RADIUS)
	# The wave cleanses the Shadow-Spores (ShadowOutbreak).
	get_tree().call_group("shadow_outbreak", "purify_area", centre, RADIUS)
	_spray(centre + Vector3(0, 0.15, 0), Color(0.75, 0.95, 1.0), RADIUS * 0.8)
	var reached := 0
	for plant in manager.plants():
		var at: Vector3 = plant.global_position
		if Vector2(at.x - centre.x, at.z - centre.z).length() > RADIUS:
			continue
		reached += 1
		manager.water(plant)
		var state := RoomState.plant(plant)
		state.health = minf(1.0, float(state.get("health", 1.0)) + 0.3)
		if int(state.get("dead_leaves", 0)) > 0:
			state.dead_leaves = 0
		if state.has("humidity"):
			state.humidity = maxf(float(state.humidity), 0.85)
		if not bool(state.get("rare_bloom", false)) and int(state.get("stage", 0)) >= 2:
			state.rare_bloom = true
			CareEvents.show_bloom(manager, plant, true)
		if not bool(state.get("chorus", false)):
			state.chorus = true
			state.value_bonus = float(state.get("value_bonus", 0.0)) + CHORUS_VALUE
		_glow(plant, Color(0.85, 1.0, 0.4), 1.8)
		_bloom_buds(plant, manager._top_of(plant), reached * 0.05)
	_spray(centre + Vector3(0, 0.4, 0), Color(0.8, 1.0, 0.45), RADIUS * 0.45)
	# The plant under the mouse gets the golden skylight shaft and rises.
	if is_instance_valid(_last_plant) and Time.get_ticks_msec() - _last_plant_at < 4000:
		_golden_shaft(_last_plant)
	_chime("harp")
	_toast(tr("Chœur chlorophylle : %d plante(s) arrosées, soignées et en fleurs") % reached)
	return true


## [3] At a workbench or alembic: one plant from the stock becomes an
## enchanted specimen.
func _graft() -> bool:
	var station := _graft_station()
	if station == null:
		_toast(tr("Greffe et infusion : place la vue près d'un établi, d'un alambic ou d'une table de rempotage."))
		return false
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null:
		return false
	var source := ""
	for id in economy.stock:
		if int(economy.stock[id]) > 0 and str(Catalog.get_item(str(id)).get("category", "")) == "plant":
			source = str(id)
			break
	if source == "":
		_toast(tr("Greffe et infusion : il faut au moins une plante en stock (achète-la au Marché)."))
		return false
	var made: Array = SPECIMENS[randi() % SPECIMENS.size()]
	if Catalog.get_item(str(made[0])).is_empty():
		made = SPECIMENS[0]
	economy.stock[source] = int(economy.stock[source]) - 1
	economy.stock[made[0]] = economy.stock_of(made[0]) + 1
	economy.stock_changed.emit()
	# The infusion: a rune ring rising over the station, fireflies, a glow.
	var top: Vector3 = station.global_position + Vector3(0, 1.0, 0)
	_rune_ring(top)
	_rune_ring(top + Vector3(0, 0.25, 0))
	var flies: GPUParticles3D = ATMOSPHERE._make_fireflies(0.6)
	station.add_child(flies)
	flies.position = Vector3(0, 1.1, 0)
	get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(flies):
			flies.emitting = false
			get_tree().create_timer(6.0).timeout.connect(flies.queue_free))
	_spray(top, Color(0.75, 0.6, 1.0), 0.35)
	_glow(station, Color(0.7, 0.55, 1.0), 2.5)
	_chime("crystal_bell")
	_toast(tr("Greffe et infusion : %s → %s (dans ton inventaire)") % [tr(str(Catalog.get_item(source).get("name", source))), tr(str(made[1]))])
	return true


## The station hovered, else the nearest one within 4 m of the view.
func _graft_station() -> Node3D:
	var hovered = null
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller and controller.has_meta("_hovered"):
		hovered = controller.get_meta("_hovered")
	var best: Node3D = null
	var best_d := 4.0
	var view := _view_point()
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D):
			continue
		var station := false
		for suffix in GRAFT_STATIONS:
			station = station or node.scene_file_path.ends_with(suffix)
		if not station:
			continue
		if node == hovered:
			return node
		var d: float = Vector2(node.global_position.x - view.x, node.global_position.z - view.z).length()
		if d < best_d:
			best_d = d
			best = node
	return best


## A ring of light rising and fading over a point (the infusion's runes).
func _rune_ring(at: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", Color(0.7, 0.55, 1.0))
	material.set_shader_parameter("progress", 0.6)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(ring)
	ring.global_position = at
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "global_position:y", at.y + 0.8, 2.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "rotation:y", TAU, 2.4)
	tween.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.55, 0.95, 2.4)
	tween.chain().tween_callback(ring.queue_free)


## [4] Calming pollen from the enchanted plants: patience frozen, tips +30 %.
func _serenity() -> bool:
	var manager := _manager()
	if manager == null:
		return false
	var enchanted := []
	for plant in manager.plants():
		var item := Catalog.by_scene(plant.scene_file_path)
		var rarity := str(item.get("rarity", ""))
		if rarity == "Rare" or rarity == "Exotique" or str(RoomState.plant(plant).get("spell", "")) != "":
			enchanted.append(plant)
	if enchanted.is_empty():
		_toast(tr("Floraison sereine : il faut au moins une plante rare, exotique ou charmée dans la boutique."))
		return false
	for plant in enchanted.slice(0, 8):
		var holder := Node3D.new()
		plant.add_child(holder)
		holder.position = Vector3(0, manager._top_of(plant), 0)
		var flies: GPUParticles3D = ATMOSPHERE._make_fireflies(0.5)
		flies.amount = 12
		holder.add_child(flies)
		get_tree().create_timer(LURE_SECONDS).timeout.connect(func():
			if is_instance_valid(flies):
				flies.emitting = false
			if is_instance_valid(holder):
				get_tree().create_timer(6.5).timeout.connect(holder.queue_free))
		_glow(plant, Color(1.0, 0.85, 0.55), 2.0)
	var counter := get_tree().get_first_node_in_group("counter_customers")
	var npc = counter.get("_npc") if counter else null
	if npc is Node3D and is_instance_valid(npc) and npc.has_method("set_expression"):
		npc.set_expression("smile")
	# Feature 5: the calming pollen also cleanses the shadow-mite spores
	# (pests) of every plant; each one cleansed gives back a little sap.
	var cleansed := 0
	for plant in manager.plants():
		var state := RoomState.plant(plant)
		if float(state.get("pests", 0.0)) > 0.0:
			state.pests = 0.0
			plant.set_meta("_protected_until", Time.get_ticks_msec() + 120000)
			manager._show_pests(plant)
			manager._update_icons(plant)
			cleansed += 1
	if cleansed > 0:
		add_energy(5.0 * cleansed)
		_toast(tr("Floraison sereine : %d plante(s) purifiées des spores d'acarien de l'ombre (+%d sève)") % [cleansed, 5 * cleansed])
	_lure_until = Time.get_ticks_msec() + int(LURE_SECONDS * 1000.0)
	_ring(_view_point(), Color(1.0, 0.85, 0.5), 3.0)
	var visitors := get_tree().get_first_node_in_group("visitor_manager")
	for person in [npc, visitors.get("visitor") if visitors else null]:
		if person is Node3D and is_instance_valid(person):
			_firefly_ribbon(person, LURE_SECONDS)
			_aura_ring(person, Color(1.0, 0.8, 0.4), 0.6, LURE_SECONDS)
	_chime("crystal_bell")
	_toast(tr("Floraison sereine : 25 s de calme, pas de perte de patience, pourboires +30 %"))
	return true


## [text, colour] of the plant's most urgent care.
func _diagnose(manager: Node, plant: Node3D) -> Array:
	var state := RoomState.plant(plant)
	if float(state.get("pests", 0.0)) > 0.0:
		return [tr("Parasites"), Color(1.0, 0.35, 0.3)]
	if float(state.water) < float(manager.get("thirsty_level")):
		return [tr("Soif"), Color(0.35, 0.7, 1.0)]
	if int(state.get("dead_leaves", 0)) > 0:
		return [tr("À tailler"), Color(1.0, 0.62, 0.25)]
	if float(state.get("health", 1.0)) < 0.5 and str(state.get("spell", "")) == "":
		return [tr("Faible"), Color(0.75, 0.55, 1.0)]
	return [tr("En forme"), Color(0.45, 0.95, 0.5)]


# ---------------------------------------------------------------- effects --

const DOME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float fade = 1.0;
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float ripple = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 6.0);
	float a = (rim * 0.8 + ripple * 0.08) * fade;
	ALBEDO = color.rgb * a;
	ALPHA = a;
}
"""
static var _dome_shader: Shader


## [Chorus] A translucent rippling water dome swelling over the area.
func _water_dome(centre: Vector3, radius: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _dome_shader == null:
		_dome_shader = Shader.new()
		_dome_shader.code = DOME_SHADER
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.0
	sphere.is_hemisphere = true
	sphere.radial_segments = 24
	sphere.rings = 8
	var material := ShaderMaterial.new()
	material.shader = _dome_shader
	sphere.material = material
	dome.mesh = sphere
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(dome)
	dome.global_position = Vector3(centre.x, 0.02, centre.z)
	dome.scale = Vector3.ONE * 0.2
	var tween := dome.create_tween()
	tween.tween_property(dome, "scale", Vector3(radius, radius * 0.55, radius), 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(v: float): material.set_shader_parameter("fade", v), 1.0, 0.0, 0.7)
	tween.tween_callback(dome.queue_free)


## [Chorus] Little flower buds popping open around the top of a pot.
func _bloom_buds(plant: Node3D, top: float, delay: float) -> void:
	var colours := [Color(1.0, 0.7, 0.8), Color(1.0, 0.9, 0.5), Color(0.85, 0.7, 1.0), Color(1.0, 1.0, 0.95)]
	for k in 5:
		var bud := Sprite3D.new()
		bud.texture = SPELL_FX.soft_dot()
		bud.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bud.modulate = colours[k % colours.size()]
		bud.pixel_size = 0.0022
		bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plant.add_child(bud)
		var a := k * TAU / 5.0 + randf() * 0.4
		bud.position = Vector3(cos(a) * 0.16, top * 0.8 + randf() * 0.12, sin(a) * 0.16)
		bud.scale = Vector3.ONE * 0.01
		var tween := bud.create_tween()
		tween.tween_interval(delay + k * 0.06)
		tween.tween_property(bud, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(2.2)
		tween.tween_property(bud, "modulate:a", 0.0, 0.6)
		tween.tween_callback(bud.queue_free)


## [Chorus] A golden skylight shaft, two rune rings turning round the pot,
## the plant rising a little while it swells, and golden leaves.
func _golden_shaft(plant: Node3D) -> void:
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.35
	tube.bottom_radius = 0.6
	tube.height = 4.5
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 14
	tube.rings = 1
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	material.set_shader_parameter("tint", Color(1.0, 0.8, 0.35, 1.0))
	material.set_shader_parameter("intensity", 0.0)
	tube.material = material
	beam.mesh = tube
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(beam)
	beam.position = Vector3(0, 2.25, 0)
	var light := beam.create_tween()
	light.tween_method(func(v: float): material.set_shader_parameter("intensity", v), 0.0, 0.55, 0.35)
	light.tween_interval(1.4)
	light.tween_method(func(v: float): material.set_shader_parameter("intensity", v), 0.55, 0.0, 0.8)
	light.tween_callback(beam.queue_free)
	for k in 2:
		_turning_ring(plant, Vector3(0, 0.25 + k * 0.45, 0), 0.5 - k * 0.12, Color(1.0, 0.82, 0.4), 2.4, 1.0 if k == 0 else -1.0)
	var rest := plant.position
	var rest_scale := plant.scale
	var lift := plant.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lift.tween_property(plant, "position:y", rest.y + 0.14, 0.6)
	lift.parallel().tween_property(plant, "scale", rest_scale * 1.12, 0.6).set_trans(Tween.TRANS_BACK)
	lift.tween_interval(0.8)
	lift.tween_property(plant, "position:y", rest.y, 0.6)
	lift.parallel().tween_property(plant, "scale", rest_scale, 0.5)
	_spray(plant.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.82, 0.3), 0.45)


## A rune ring standing round a node, turning, for a while.
func _turning_ring(node: Node3D, offset: Vector3, radius: float, color: Color, seconds: float, direction: float) -> void:
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("progress", 0.85)
	material.set_shader_parameter("width", 0.08)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	ring.position = offset
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "rotation:y", TAU * direction, seconds)
	tween.tween_property(ring, "position:y", offset.y + 0.2, seconds)
	tween.chain().tween_callback(ring.queue_free)


## A glowing ring on the floor round a node (colour-coded), pulsing.
func _aura_ring(node: Node3D, color: Color, radius: float, seconds: float) -> void:
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("width", 0.07)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	ring.position = Vector3(0, 0.03, 0)
	var pulse := ring.create_tween().set_loops(int(seconds / 1.2))
	pulse.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.62, 0.74, 0.6)
	pulse.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.74, 0.62, 0.6)
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(ring):
			ring.queue_free())


## [Root-Weave] A glowing emerald root vein growing over the floorboards.
func _root_vein(from: Vector3, to: Vector3, delay: float) -> void:
	var scene := get_tree().current_scene
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	if scene == null or flat.length() < 0.3:
		return
	var holder := Node3D.new()
	scene.add_child(holder)
	holder.global_position = Vector3(from.x, 0.025, from.z)
	holder.rotation.y = atan2(flat.x, flat.z)
	var vein := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.06, flat.length())
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.3, 1.0, 0.55, 0.8)
	quad.material = material
	vein.mesh = quad
	vein.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(vein)
	vein.position = Vector3(0, 0, flat.length() * 0.5)
	holder.scale = Vector3(1, 1, 0.01)
	var tween := holder.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(holder, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(SIGHT_SECONDS - 2.0)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.8)
	tween.tween_callback(holder.queue_free)


## [Serenity] A spiral ribbon of 35 amber and emerald fireflies round someone.
func _firefly_ribbon(person: Node3D, seconds: float) -> void:
	var holder := Node3D.new()
	person.add_child(holder)
	holder.position = Vector3(0, 1.0, 0)
	var flies: GPUParticles3D = ATMOSPHERE._make_fireflies(0.75)
	flies.amount = 35
	var process := flies.process_material as ParticleProcessMaterial
	process.emission_ring_height = 1.4
	process.emission_ring_inner_radius = 0.6
	holder.add_child(flies)
	var spin := holder.create_tween().set_loops(int(seconds / 3.0))
	spin.tween_property(holder, "rotation:y", TAU, 3.0).as_relative()
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(flies):
			flies.emitting = false
		if is_instance_valid(holder):
			get_tree().create_timer(6.5).timeout.connect(holder.queue_free))

## An expanding ring of light on the floor (shaders/dew_ring.gdshader).
func _ring(at: Vector3, color: Color, radius: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	material.set_shader_parameter("color", color)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(ring)
	ring.global_position = Vector3(at.x, 0.035, at.z)
	var tween := ring.create_tween()
	tween.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.0, 1.0, 1.0).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ring.queue_free)


## A sparkling one-shot burst of the spell's colour.
func _spray(at: Vector3, color: Color, radius: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var holder := Node3D.new()
	scene.add_child(holder)
	holder.global_position = at
	ATMOSPHERE.charm_burst(holder)
	var burst := holder.get_node_or_null("CharmBurst") as GPUParticles3D
	if burst:
		var process := burst.process_material as ParticleProcessMaterial
		process.color_initial_ramp = null
		process.color = color
		process.emission_ring_radius = radius
		process.emission_ring_inner_radius = radius * 0.7
		burst.finished.connect(holder.queue_free)
	else:
		holder.queue_free()


func _glow(plant: Node3D, color: Color, seconds := 1.4) -> void:
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.glow(plant, color, seconds)


## Every power answers with the harp arpeggio in F Lydian, and its own accent.
func _chime(sound: String) -> void:
	Sfx.play("harp_lydian", -4.0)
	Sfx.play(sound, -12.0)


func _clear_badges() -> void:
	for badge in _badges:
		if is_instance_valid(badge):
			badge.queue_free()
	_badges.clear()


func _name_of(plant: Node3D) -> String:
	if plant.has_method("display_name"):
		return str(plant.display_name())
	return tr(str(Catalog.by_scene(plant.scene_file_path).get("name", plant.name)))


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)
	else:
		print(text)


# --------------------------------------------------------------------- HUD --

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_panel = PanelContainer.new()
	# The botanical theme's parchment (BotanicalUI), a little tighter.
	var page := StyleBoxFlat.new()
	page.bg_color = Color("#F6EFE2")
	page.border_color = Color("#B5894C")
	page.set_border_width_all(2)
	page.set_corner_radius_all(12)
	page.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", page)
	_panel.add_to_group("hud_floating")
	_layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	_bar_label = Label.new()
	_bar_label.add_theme_font_size_override("font_size", 13)
	_bar_label.add_theme_color_override("font_color", Color("#2B2620"))
	_bar_label.custom_minimum_size = Vector2(150, 0)
	top.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.max_value = MAX_ENERGY
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(150, 12)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#EAE0CE")
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#3E6B48")
	fill.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	top.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for i in ABILITIES.size():
		var ability: Dictionary = ABILITIES[i]
		var slot := Button.new()
		slot.focus_mode = Control.FOCUS_NONE
		slot.custom_minimum_size = Vector2(132, 50)
		slot.add_theme_font_size_override("font_size", 13)
		slot.text = "[%d] %s\n%d %s" % [i + 1, tr(str(ability.icon)), int(ability.cost), tr("sève")]
		slot.tooltip_text = "[%d] %s (%d)\n%s" % [i + 1, tr(str(ability.name)), int(ability.cost), tr(str(ability.tip))]
		slot.pressed.connect(cast.bind(i))
		row.add_child(slot)
		_slots.append(slot)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_refresh()


func _refresh() -> void:
	if _bar == null:
		return
	_bar.value = energy
	_bar_label.text = tr("Sève de l'Arbre-Mère %d / %d") % [int(energy), int(MAX_ENERGY)]
	for i in _slots.size():
		_slots[i].disabled = energy < float(ABILITIES[i].cost)


func _pulse(index: int) -> void:
	if index >= _slots.size():
		return
	var slot := _slots[index]
	slot.pivot_offset = slot.size * 0.5
	var tween := slot.create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(slot, "scale", Vector2(1.12, 1.12), 0.08)
	tween.tween_property(slot, "scale", Vector2.ONE, 0.18)

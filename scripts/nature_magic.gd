extends Node
## Phase 6: Nature Energy and four botanical-magic abilities (autoload
## NatureMagic, active only in a scene with a PlantManager).
##
## Energy: 0 to MAX_ENERGY. +4/s while the view rests near the Mother Tree
## (the isometric camera's pivot is the player's presence in the shop),
## +SALE_ENERGY for each sale (EventBus.sale_made) and each signed
## consultation or settled order. Starts full.
##
## The quick-bar at the bottom centre of the HUD: the energy bar and four
## slots, keys 1-4 or a click:
##   [1] Dewburst Wave (25)    an emerald-blue ring of dew (shaders/
##       dew_ring.gdshader) spreads RADIUS m around the view: every plant
##       inside is watered (PlantManager.water: droplets) and its air moistened.
##   [2] Sunbeam Focus (35)    a warm golden beam on the hovered plant (or the
##       last one hovered): one growth stage on, in bloom, and once per plant
##       "Sun-Kissed": +20 % value (RoomState value_bonus).
##   [3] Firefly Lure (40)     golden fireflies round the customer (else the
##       view) for 20 s: waiting customers lose no patience, tips +25 %
##       (CounterCustomers asks lure_active() / tip_factor()).
##   [4] Botanical Sight (20)  for 12 s, a colour-coded badge over every plant
##       of the zone: water (blue), pruning (orange), charm (violet: weak and
##       uncharmed), pests (red), or all well (green).

signal energy_changed(value: float)

const MAX_ENERGY := 100.0
const TREE_REGEN := 4.0
const TREE_RADIUS := 5.5
const SALE_ENERGY := 12.0
const RADIUS := 4.5
const LURE_SECONDS := 20.0
const SIGHT_SECONDS := 12.0
const TIP_BONUS := 1.25
const SUN_KISSED := 0.2

const ABILITIES := [
	{"id": "dew", "key": KEY_1, "name": "Vague de rosée", "icon": "Rosée", "cost": 25.0,
		"tip": "Arrose toutes les plantes à 4,5 m autour de la vue."},
	{"id": "sun", "key": KEY_2, "name": "Rayon de soleil", "icon": "Soleil", "cost": 35.0,
		"tip": "Sur la plante survolée : un stade de croissance, la floraison et +20 % de valeur."},
	{"id": "lure", "key": KEY_3, "name": "Leurre de lucioles", "icon": "Lucioles", "cost": 40.0,
		"tip": "20 s : les clients ne perdent plus patience, pourboires +25 %."},
	{"id": "sight", "key": KEY_4, "name": "Vue botanique", "icon": "Vue", "cost": 20.0,
		"tip": "12 s : un badge de soin au-dessus de chaque plante."},
]

const RING_SHADER := preload("res://shaders/dew_ring.gdshader")
const BEAM_SHADER := preload("res://shaders/fake_sunbeam.gdshader")
const ATMOSPHERE := preload("res://scripts/atmosphere_particles.gd")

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
	if tree and energy < MAX_ENERGY and _view_point().distance_to(Vector3(tree.global_position.x, 0, tree.global_position.z)) < TREE_RADIUS:
		add_energy(TREE_REGEN * delta)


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
		_toast(tr("Pas assez d'énergie de la nature (%d / %d)") % [int(energy), int(cost)])
		return
	var done := false
	match str(ability.id):
		"dew":
			done = _dewburst()
		"sun":
			done = _sunbeam()
		"lure":
			done = _lure()
		"sight":
			done = _sight()
	if done:
		add_energy(-cost)
		_pulse(index)


# --------------------------------------------------------------- abilities --

func _dewburst() -> bool:
	var manager := _manager()
	var centre := _view_point()
	var scene := get_tree().current_scene as Node
	if manager == null or scene == null:
		return false
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(ring)
	ring.global_position = centre + Vector3(0, 0.03, 0)
	var tween := ring.create_tween()
	tween.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.0, 1.0, 1.1)
	tween.tween_callback(ring.queue_free)
	var watered := 0
	for plant in manager.plants():
		var at: Vector3 = plant.global_position
		if Vector2(at.x - centre.x, at.z - centre.z).length() <= RADIUS:
			manager.water(plant)
			var state := RoomState.plant(plant)
			if state.has("humidity"):
				state.humidity = maxf(float(state.humidity), 0.9)
			watered += 1
			_glow(plant, Color(0.35, 0.9, 1.0))
	_spray(centre + Vector3(0, 0.3, 0), Color(0.45, 0.9, 1.0), RADIUS * 0.5)
	_chime("sparkle")
	_toast(tr("Vague de rosée : %d plante(s) arrosée(s)") % watered)
	return true


func _sunbeam() -> bool:
	var plant: Node3D = null
	if is_instance_valid(_last_plant) and Time.get_ticks_msec() - _last_plant_at < 4000:
		plant = _last_plant
	var manager := _manager()
	if plant == null or manager == null:
		_toast(tr("Survole une plante, puis lance le Rayon de soleil (2)."))
		return false
	# The golden beam, from high above onto the plant, fading out.
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.35
	tube.bottom_radius = 0.55
	tube.height = 4.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 12
	tube.rings = 1
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	material.set_shader_parameter("tint", Color(1.0, 0.78, 0.35, 1.0))
	material.set_shader_parameter("intensity", 0.0)
	tube.material = material
	beam.mesh = tube
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(beam)
	beam.position = Vector3(0, 2.0, 0)
	var tween := beam.create_tween()
	tween.tween_method(func(v: float): material.set_shader_parameter("intensity", v), 0.0, 0.45, 0.35)
	tween.tween_interval(0.9)
	tween.tween_method(func(v: float): material.set_shader_parameter("intensity", v), 0.45, 0.0, 0.8)
	tween.tween_callback(beam.queue_free)
	# One stage on, in bloom, and Sun-Kissed once.
	var state := RoomState.plant(plant)
	if int(state.stage) < 3:
		state.stage = int(state.stage) + 1
		state.growth = 0.0
		manager._apply_stage_look(plant, true)
		manager.plant_grew.emit(plant, int(state.stage))
	if not bool(state.get("rare_bloom", false)):
		state.rare_bloom = true
		CareEvents.show_bloom(manager, plant, true)
	var kissed := not bool(state.get("sun_kissed", false))
	if kissed:
		state.sun_kissed = true
		state.value_bonus = float(state.get("value_bonus", 0.0)) + SUN_KISSED
	EventBus.plant_cared.emit(plant, "sunbeam")
	_ring(plant.global_position, Color(1.0, 0.8, 0.35), 1.3)
	_spray(plant.global_position + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.4), 0.4)
	_glow(plant, Color(1.0, 0.82, 0.35), 2.2)
	_chime("harp")
	_toast(tr("Rayon de soleil : %s grandit et fleurit%s") % [_name_of(plant), tr(" · Sun-Kissed +20 % de valeur") if kissed else ""])
	return true


func _lure() -> bool:
	var scene := get_tree().current_scene as Node
	if scene == null:
		return false
	var counter := get_tree().get_first_node_in_group("counter_customers")
	var npc = counter.get("_npc") if counter else null
	var at: Vector3 = (npc as Node3D).global_position if npc is Node3D and is_instance_valid(npc) else _view_point()
	var flies: GPUParticles3D = ATMOSPHERE._make_fireflies(1.4)
	flies.name = "FireflyLure"
	flies.amount = 24
	var holder := Node3D.new()
	scene.add_child(holder)
	holder.global_position = at + Vector3(0, 1.1, 0)
	holder.add_child(flies)
	var spin := holder.create_tween().set_loops(int(LURE_SECONDS / 4.0))
	spin.tween_property(holder, "rotation:y", TAU, 4.0).as_relative()
	get_tree().create_timer(LURE_SECONDS).timeout.connect(func():
		if is_instance_valid(flies):
			flies.emitting = false
		if is_instance_valid(holder):
			get_tree().create_timer(6.5).timeout.connect(holder.queue_free))
	_lure_until = Time.get_ticks_msec() + int(LURE_SECONDS * 1000.0)
	_ring(at, Color(1.0, 0.78, 0.3), 2.2)
	_chime("crystal_bell")
	_toast(tr("Leurre de lucioles : 20 s sans perte de patience, pourboires +25 %"))
	return true


func _sight() -> bool:
	var manager := _manager()
	if manager == null:
		return false
	_clear_badges()
	for plant in manager.plants():
		var badge := Label3D.new()
		var info := _diagnose(manager, plant)
		badge.text = info[0]
		badge.modulate = info[1]
		badge.font_size = 44
		badge.pixel_size = 0.004
		badge.outline_size = 10
		badge.outline_modulate = Color(0.05, 0.08, 0.06, 0.9)
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.no_depth_test = true
		badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		badge.set_meta("hud_keep", true)
		plant.add_child(badge)
		badge.position = Vector3(0, manager._top_of(plant) + 0.55, 0)
		_badges.append(badge)
		_glow(plant, info[1], 2.5)
	_ring(_view_point(), Color(0.55, 1.0, 0.65), 6.0)
	_chime("chime")
	_sight_until = Time.get_ticks_msec() + int(SIGHT_SECONDS * 1000.0)
	_toast(tr("Vue botanique : %d plante(s) diagnostiquée(s)") % _badges.size())
	return true


## [text, colour] of the plant's most urgent care.
func _diagnose(manager: Node, plant: Node3D) -> Array:
	var state := RoomState.plant(plant)
	if float(state.get("pests", 0.0)) > 0.0:
		return [tr("Parasites"), Color(1.0, 0.35, 0.3)]
	if float(state.water) < float(manager.get("thirsty_level")):
		return [tr("Eau"), Color(0.35, 0.7, 1.0)]
	if int(state.get("dead_leaves", 0)) > 0:
		return [tr("Taille"), Color(1.0, 0.62, 0.25)]
	if float(state.get("health", 1.0)) < 0.5 and str(state.get("spell", "")) == "":
		return [tr("Charme"), Color(0.75, 0.55, 1.0)]
	return [tr("En forme"), Color(0.45, 0.95, 0.5)]


# ---------------------------------------------------------------- effects --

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


func _chime(sound: String) -> void:
	Sfx.play(sound, -5.0)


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
		slot.custom_minimum_size = Vector2(76, 48)
		slot.add_theme_font_size_override("font_size", 13)
		slot.text = "%d · %s\n%d" % [i + 1, tr(str(ability.icon)), int(ability.cost)]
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
	_bar_label.text = tr("Énergie de la nature %d / %d") % [int(energy), int(MAX_ENERGY)]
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

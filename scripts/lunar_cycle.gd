extends Node
## LunarCycle (autoload): the Celestial Greenhouse & the moon's phases.
## The moon goes round in eight days of the calendar: New Moon, waxing
## Crescent, Full Moon, waning moon. At night it shows through the glass
## roof (assets/models/props/moon_orb.glb, its phase drawn by
## shaders/moon_phase.gdshader, with a halo). On Full Moon nights a silver
## and turquoise halo washes over the shop, the enchanted plants float up a
## little, and ultra-rare astral seeds go on sale at the botanical astrolabe
## or the wall moon dial (Blender models; click either to open the lunar
## panel). The astrolabe's rings turn, the moon dial's hands follow the clock
## and its phase disc turns with the moon. Saved ("lunar").
## At dusk, and on Full Moon nights all the stronger, a silver moonbeam falls
## through the great glass window onto the floor (a spot light, a soft cone
## of light with drifting motes) and the enchanted plants light up silver
## (magic kinds and charmed ones); the mysterious night customers come
## (GoldenHour).

const MOON_MODEL := "res://assets/models/props/moon_orb.glb"
const MOON_SHADER := "res://shaders/moon_phase.gdshader"
const DAYS := 8
const FULL := 4
const ASTRAL_SEEDS := ["crystal_tree", "moon_flower", "star_fern", "moon_lavender", "star_cactus", "floating_fern"]
const SEED_PRICE := 140
const SEEDS_PER_MOON := 3
const HALO_COLOR := Color(0.62, 0.95, 1.0)

## -1: follow the calendar; 0..7: forced (tests).
var forced_phase := -1
## The day the astral seeds were last bought, and how many that night.
var sold_day := -1
var sold := 0

var _tick := 0.0
var _time := 0.0
var _was_full_night := false
var _lift := 0.0
var _moon: Node3D
var _moon_material: ShaderMaterial
var _halo: Sprite3D
var _glow: Array = []
var _beam: Node3D
var _beam_light: SpotLight3D
var _beam_material: StandardMaterial3D
var _moonlit: Array = []
var _layer: CanvasLayer
var _info: Label
var _buttons: VBoxContainer


func get_state() -> Dictionary:
	return {"sold_day": sold_day, "sold": sold}


func set_state(state: Dictionary) -> void:
	sold_day = int(state.get("sold_day", -1))
	sold = int(state.get("sold", 0))


# ------------------------------------------------------------ phases ----

func day() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 1


## 0..7 (0 New Moon, 4 Full Moon).
func phase() -> int:
	return forced_phase if forced_phase >= 0 else posmod(day() - 1, DAYS)


func phase_name(p := -1) -> String:
	p = phase() if p < 0 else p
	if p == 0:
		return "Nouvelle Lune"
	if p == FULL:
		return "Pleine Lune"
	return "Croissant de lune" if p < FULL else "Lune décroissante"


func days_to_full() -> int:
	return posmod(FULL - phase(), DAYS)


func is_night() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	return weather != null and int(weather.mode) == 2


func full_moon_night() -> bool:
	return phase() == FULL and is_night()


# --------------------------------------------------------- each frame ----

func _process(delta: float) -> void:
	_time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_update_sky()
	var full := full_moon_night()
	_lift = move_toward(_lift, 1.0 if full else 0.0, delta * 0.4)
	_float_plants()
	_turn_instruments(delta, full)


func _room() -> Node:
	var scene := get_tree().current_scene
	return scene.find_child("RoomBuilder", true, false) if scene else null


func _update_sky() -> void:
	var rb := _room()
	if rb == null:
		return
	var night := is_night()
	if night and not is_instance_valid(_moon):
		_make_moon(rb)
	if is_instance_valid(_moon):
		_moon.visible = night
		_moon_material.set_shader_parameter("phase", float(phase()) / DAYS)
		var strength := 1.0 if phase() == FULL else 0.35 + 0.1 * (FULL - absi(FULL - phase()))
		_halo.modulate = Color(HALO_COLOR, 0.55 * strength)
	var full := full_moon_night()
	if full and _glow.is_empty():
		_make_glow(rb)
	elif not full and not _glow.is_empty():
		for node in _glow:
			if is_instance_valid(node):
				node.queue_free()
		_glow.clear()
	_update_beam(rb, AmbienceDirector.evening_in(get_tree()) > 0.45 or night, full)
	if full and not _was_full_night:
		Sfx.play("harp", -8.0, 0.8)
		_toast(tr("Pleine Lune : un halo d'argent sur la boutique, et des graines astrales en vente à l'astrolabe."))
	_was_full_night = full


## The moonbeam through the biggest window, and the enchanted plants lit.
func _update_beam(rb: Node, on: bool, full: bool) -> void:
	if not on:
		if is_instance_valid(_beam):
			_beam.queue_free()
		_beam = null
		for light in _moonlit:
			if is_instance_valid(light):
				light.queue_free()
		_moonlit.clear()
		return
	if not is_instance_valid(_beam):
		_make_beam(rb)
	if is_instance_valid(_beam_light):
		_beam_light.light_energy = 2.4 if full else 1.2
		_beam_material.albedo_color.a = 0.13 if full else 0.07
	# Enchanted plants light up in the moonlight.
	for light in _moonlit:
		if is_instance_valid(light):
			light.light_energy = 0.8 if full else 0.45
	if _moonlit.size() < 40:
		for node in get_tree().get_nodes_in_group("draggable"):
			if not (node is Node3D) or not Catalog.is_plant(node) or node.has_node("MoonGlow"):
				continue
			if not (Synergy.is_magic(Catalog.by_scene(node.scene_file_path)) or Spells.active(node) != ""):
				continue
			var glow := OmniLight3D.new()
			glow.name = "MoonGlow"
			glow.light_color = Color(0.78, 0.88, 1.0)
			glow.light_energy = 0.8 if full else 0.45
			glow.omni_range = 1.1
			glow.shadow_enabled = false
			glow.position = Vector3(0, 0.6, 0)
			glow.set_meta("own_evening", true)
			node.add_child(glow)
			_moonlit.append(glow)


func _make_beam(rb: Node) -> void:
	var windows: Array = rb.get("windows") if rb.get("windows") is Array else []
	if windows.is_empty():
		return
	var best: Dictionary = windows[0]
	for window in windows:
		var size: Vector2 = window.get("size", Vector2.ONE)
		var best_size: Vector2 = best.get("size", Vector2.ONE)
		if size.x * size.y > best_size.x * best_size.y:
			best = window
	var basis: Basis = best.basis
	var centre: Vector3 = best.center
	var target := Vector3(float(rb.x_min) + float(rb.width) * 0.5, 0.0, float(rb.z_min) + float(rb.depth) * 0.5).lerp(centre, 0.45)
	target.y = 0.0
	var origin := centre - basis.z * 1.5 + Vector3(0, 1.4, 0)
	_beam = Node3D.new()
	_beam.name = "MoonBeam"
	rb.add_child(_beam)
	_beam_light = SpotLight3D.new()
	_beam_light.light_color = Color(0.75, 0.85, 1.0)
	_beam_light.spot_range = origin.distance_to(target) + 2.0
	_beam_light.spot_angle = 16.0
	_beam_light.shadow_enabled = false
	_beam_light.set_meta("own_evening", true)
	_beam.add_child(_beam_light)
	_beam_light.global_position = origin
	_beam_light.look_at(target, Vector3.UP)
	# The visible shaft: a soft, additive cone with drifting motes.
	var length := origin.distance_to(target)
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.18
	mesh.bottom_radius = 0.9
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	_beam_material = StandardMaterial3D.new()
	_beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_material.albedo_color = Color(0.7, 0.82, 1.0, 0.08)
	mesh.material = _beam_material
	cone.mesh = mesh
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.add_child(cone)
	var dir := (target - origin).normalized()
	cone.global_position = origin.lerp(target, 0.5)
	var axis := Vector3.DOWN.cross(dir)
	if axis.length() > 0.001:
		cone.global_basis = Basis(axis.normalized(), Vector3.DOWN.angle_to(dir))
	var motes := CPUParticles3D.new()
	motes.amount = 30
	motes.lifetime = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.35, length * 0.45, 0.35)
	motes.gravity = Vector3(0, -0.02, 0)
	motes.initial_velocity_min = 0.0
	motes.initial_velocity_max = 0.03
	motes.spread = 180.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.95, 1.0, 0.8)
	m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = m
	motes.mesh = quad
	cone.add_child(motes)


func _make_moon(rb: Node) -> void:
	if not ResourceLoader.exists(MOON_MODEL):
		return
	var centre := Vector3(float(rb.x_min) + float(rb.width) * 0.5, 0.0, float(rb.z_min) + float(rb.depth) * 0.5)
	_moon = Node3D.new()
	_moon.name = "LunarMoon"
	var orb := (load(MOON_MODEL) as PackedScene).instantiate() as Node3D
	_moon_material = ShaderMaterial.new()
	_moon_material.shader = load(MOON_SHADER)
	for mesh in orb.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = _moon_material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_moon.add_child(orb)
	_halo = Sprite3D.new()
	_halo.texture = _soft_disc()
	_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.shaded = false
	_halo.transparent = true
	_halo.pixel_size = 0.04
	_halo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_halo.render_priority = -1
	_moon.add_child(_halo)
	get_tree().current_scene.add_child(_moon)
	_moon.global_position = centre + Vector3(-2.5, 9.0, -6.0)
	_moon.scale = Vector3.ONE * 0.9


func _soft_disc() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.9))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.add_point(0.25, Color(1, 1, 1, 0.45))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 128
	return texture


## The full moon's silver and turquoise halo over the shop.
func _make_glow(rb: Node) -> void:
	var scene := get_tree().current_scene
	var centre := Vector3(float(rb.x_min) + float(rb.width) * 0.5, 0.0, float(rb.z_min) + float(rb.depth) * 0.5)
	for spec in [[Color(0.82, 0.88, 1.0), Vector3(-1.5, 2.6, 0.0)], [Color(0.45, 0.95, 0.9), Vector3(1.8, 2.4, 0.5)]]:
		var light := OmniLight3D.new()
		light.light_color = spec[0]
		light.light_energy = 1.4
		light.omni_range = maxf(float(rb.width), float(rb.depth)) * 0.75
		light.shadow_enabled = false
		light.set_meta("own_evening", true)
		scene.add_child(light)
		light.global_position = centre + spec[1]
		_glow.append(light)
	var motes := CPUParticles3D.new()
	motes.amount = 70
	motes.lifetime = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(float(rb.width) * 0.45, 0.4, float(rb.depth) * 0.45)
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.gravity = Vector3(0, 0.03, 0)
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.15
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.4, 1))
	curve.add_point(Vector2(1, 0))
	motes.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.75, 0.95, 1.0)
	quad.material = m
	motes.mesh = quad
	scene.add_child(motes)
	motes.global_position = centre + Vector3(0, 0.6, 0)
	motes.emitting = true
	_glow.append(motes)


## On full moon nights the enchanted plants float up a little.
func _float_plants() -> void:
	for plant in get_tree().get_nodes_in_group("draggable"):
		if not (plant is Node3D) or not Catalog.is_plant(plant):
			continue
		var model := plant.get_node_or_null("Model") as Node3D
		if model == null:
			continue
		var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
		if not Synergy.MAGIC.has(id):
			continue
		if not model.has_meta("_lunar_y"):
			if _lift <= 0.0:
				continue
			model.set_meta("_lunar_y", model.position.y)
		var base := float(model.get_meta("_lunar_y"))
		var seed := float(plant.get_instance_id() % 97)
		model.position.y = base + _lift * (0.09 + 0.03 * sin(_time * 1.4 + seed))
		if _lift <= 0.0:
			model.position.y = base
			model.remove_meta("_lunar_y")


## The astrolabe's rings turn; the moon dial follows the clock and the moon.
func _turn_instruments(delta: float, full: bool) -> void:
	var weather := get_tree().get_first_node_in_group("weather")
	var clock := float(weather.clock) if weather else 12.0
	for prop in get_tree().get_nodes_in_group("lunar_instrument"):
		var model := prop.get_node_or_null("Model")
		if model == null:
			continue
		var rings := model.find_child("Rings", true, false) as Node3D
		if rings:
			rings.rotation.y += delta * (0.6 if full else 0.15)
		var hour := model.find_child("HandHour", true, false) as Node3D
		if hour:
			hour.rotation.z = -fmod(clock, 12.0) / 12.0 * TAU
		var minute := model.find_child("HandMinute", true, false) as Node3D
		if minute:
			minute.rotation.z = -fmod(clock, 1.0) * TAU
		var disc := model.find_child("PhaseDisc", true, false) as Node3D
		if disc:
			disc.rotation.z = lerp_angle(disc.rotation.z, PI - float(phase()) / DAYS * TAU, minf(1.0, delta * 2.0))


# ------------------------------------------------------------ panel ----

func open_panel() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true
	Sfx.play("sparkle", -10.0, 0.7)


func close_panel() -> void:
	if _layer:
		_layer.visible = false


func buy_seed() -> bool:
	if not full_moon_night():
		return false
	if sold_day != day():
		sold_day = day()
		sold = 0
	if sold >= SEEDS_PER_MOON:
		return false
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null or not economy.spend(SEED_PRICE, tr("Pas assez d'argent pour une graine astrale")):
		return false
	var id := str(ASTRAL_SEEDS[randi() % ASTRAL_SEEDS.size()])
	economy.stock[id] = economy.stock_of(id) + 1
	sold += 1
	Sfx.play("harp", -6.0, 1.2)
	var item := Catalog.get_item(id)
	_toast(tr("Graine astrale : %s, dans l'inventaire") % tr(str(item.get("name", id))))
	if _layer and _layer.visible:
		_refresh()
	return true


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.13, 0.26, 0.92)
	style.border_color = Color(0.79, 0.64, 0.31)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(380, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Serre céleste")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.93, 0.84, 0.55))
	column.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0))
	column.add_child(_info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _refresh() -> void:
	var lines := [tr(phase_name())]
	if phase() == FULL:
		lines.append(tr("Cette nuit, les plantes enchantées lévitent et les graines astrales sont en vente.") if is_night() else
			tr("Pleine Lune ce soir : reviens à la nuit tombée pour les graines astrales."))
	else:
		lines.append(tr("Prochaine pleine lune dans %d jours.") % days_to_full())
	_info.text = "\n".join(lines)
	for child in _buttons.get_children():
		child.queue_free()
	if full_moon_night():
		var left := SEEDS_PER_MOON - (sold if sold_day == day() else 0)
		var b := Button.new()
		b.text = tr("Acheter une graine astrale · %d $ (%d restantes)") % [SEED_PRICE, left]
		b.disabled = left <= 0
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(buy_seed)
		_buttons.add_child(b)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	_buttons.add_child(close)


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

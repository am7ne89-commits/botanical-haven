extends "res://scripts/objects/model_prop.gd"
## Cozy firefly lighting (Blender: assets/models/furniture/rattan_pendant.glb,
## amber_lantern.glb, shelf_fairy_lights.glb): a woven rattan pendant from a
## beam, an amber glass lantern with its candle and fireflies, a string of
## fairy lights for the shelves.
## Click one to switch it off, dim it or light it fully, alone or with every
## cozy light of its zone (within ZONE_RADIUS). In the evening the lit amber
## lanterns draw fireflies, open the night bloomers near them (NightBloom)
## and bring in special night customers for longer (GoldenHour). Saved
## with the object.

enum Level { OFF, DIM, FULL }
const LEVEL_FACTOR := [0.0, 0.4, 1.0]
const LEVEL_NAMES := ["Éteinte", "Tamisée", "Allumée"]
const ZONE_RADIUS := 4.0
## kind: light colour, energy, range, light height (local).
const KINDS := {
	"pendant": [Color(1.0, 0.8, 0.55), 1.4, 4.0, -0.62],
	"lantern": [Color(1.0, 0.68, 0.32), 0.9, 2.6, 0.18],
	"fairy": [Color(1.0, 0.82, 0.5), 0.5, 1.6, 0.1],
}

@export var kind := "lantern"
var level := Level.FULL
## Automatic lighting: the lights come on by themselves at dusk (the amber
## lanterns and fairy lights go out by day, the pendants dim) until the
## player sets one by hand; the hand setting holds until the next dusk or
## dawn.
var manual := false
var _was_evening := -1

var _lamp: OmniLight3D
var _glows: Array = []
var _flies: CPUParticles3D
var _layer: CanvasLayer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"level": int(level)}


func set_state(state: Dictionary) -> void:
	level = clampi(int(state.get("level", Level.FULL)), 0, 2) as Level
	_apply()


func _ready() -> void:
	super._ready()
	add_to_group("cozy_light")
	var spec: Array = KINDS.get(kind, KINDS.lantern)
	_lamp = OmniLight3D.new()
	_lamp.light_color = spec[0]
	_lamp.omni_range = spec[2]
	_lamp.shadow_enabled = false
	_lamp.position.y = spec[3]
	_lamp.set_meta("own_evening", true)
	add_child(_lamp)
	set_process(true)
	_apply()


func _process(delta: float) -> void:
	super._process(delta)


func _slow_update() -> void:
	var evening := 1 if AmbienceDirector.evening_in(get_tree()) > 0.35 else 0
	if evening != _was_evening:
		if _was_evening != -1:
			manual = false
		_was_evening = evening
	if not manual:
		var wanted: int = Level.FULL if evening == 1 else (Level.DIM if kind == "pendant" else Level.OFF)
		if int(level) != wanted:
			level = wanted as Level
	_apply()


## The light and the glowing parts follow the level and the evening.
func _apply() -> void:
	if _lamp == null:
		return
	var evening := AmbienceDirector.evening_in(get_tree()) if is_inside_tree() else 0.0
	var spec: Array = KINDS.get(kind, KINDS.lantern)
	var factor: float = LEVEL_FACTOR[int(level)]
	_lamp.visible = factor > 0.0
	_lamp.light_energy = float(spec[1]) * factor * (0.35 + 0.65 * evening)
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
						material.set_meta("_day_glow", material.emission_energy_multiplier)
						_glows.append(material)
	for material in _glows:
		material.emission_energy_multiplier = float(material.get_meta("_day_glow")) * (0.05 + 0.95 * factor)
	# Fireflies dance round a lit amber lantern once evening falls.
	var flies_on := kind == "lantern" and factor > 0.0 and evening > 0.4
	if flies_on and _flies == null:
		_flies = _make_flies()
		add_child(_flies)
	if _flies:
		_flies.emitting = flies_on


func _make_flies() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	p.gravity = Vector3.ZERO
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 1.0, 0.45, 0.9)
	quad.material = m
	p.mesh = quad
	p.position.y = 0.35
	return p


func set_level(value: int) -> void:
	level = clampi(value, 0, 2) as Level
	manual = true
	_apply()
	Sfx.play("click", -10.0, 1.2)


## Every cozy light of this one's zone.
func zone_lights() -> Array:
	var out := []
	for node in get_tree().get_nodes_in_group("cozy_light"):
		if node is Node3D and Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length() <= ZONE_RADIUS:
			out.append(node)
	return out


func set_zone(value: int) -> void:
	for node in zone_lights():
		node.set_level(value)
	_toast(tr("Zone lumineuse : %s (%d lumière(s))") % [tr(str(LEVEL_NAMES[clampi(value, 0, 2)])), zone_lights().size()])
	_refresh()


## Lit amber lanterns in the shop (GoldenHour, NightBloom).
static func lit_lanterns(tree: SceneTree) -> Array:
	var out := []
	for node in tree.get_nodes_in_group("cozy_light"):
		if str(node.get("kind")) == "lantern" and int(node.get("level")) > 0:
			out.append(node)
	return out


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.16, 0.12, 0.94)
	style.border_color = Color(0.85, 0.62, 0.3)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(400, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Éclairage d'ambiance"), 20, Color(1.0, 0.82, 0.5)))
	_body.add_child(_label(tr("Cette lumière : %s") % tr(str(LEVEL_NAMES[int(level)])), 15, Color(0.95, 0.9, 0.82)))
	_body.add_child(_row([_button(tr("Éteindre"), set_level.bind(0)), _button(tr("Tamiser"), set_level.bind(1)), _button(tr("Allumer"), set_level.bind(2))], true))
	_body.add_child(_label(tr("Toute la zone (%d lumière(s) autour)") % zone_lights().size(), 15, Color(0.95, 0.9, 0.82)))
	_body.add_child(_row([_button(tr("Éteindre"), set_zone.bind(0)), _button(tr("Tamiser"), set_zone.bind(1)), _button(tr("Allumer"), set_zone.bind(2))], false))
	if kind == "lantern":
		_body.add_child(_label(tr("Le soir, une lanterne ambrée allumée attire les lucioles, ouvre les fleurs de nuit voisines et fait venir les clients nocturnes."),
			13, Color(0.85, 0.78, 0.62)))
	_body.add_child(_button(tr("Fermer"), _close))


func _close() -> void:
	_layer.visible = false


func _row(buttons: Array, refresh: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for b in buttons:
		if refresh:
			(b as Button).pressed.connect(_refresh)
		row.add_child(b)
	return row


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

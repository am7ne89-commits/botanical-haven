extends "res://scripts/objects/wall_prop.gd"
## The Living Water Circuit: a bamboo, copper and glass irrigation cascade on
## the wall (assets/models/furniture/water_cascade.glb, Blender): an engraved
## copper basin at the top, split-bamboo chutes, two brass tipping cups and
## a little copper water wheel.
## Click it and fill the basin with the watering can (or pour in enchanted
## rain water from the infusion corner): the water runs down stage by stage
## ("Flow_0..3"), the first cup fills and tips, the wheel spins, the last cup
## tips over the plants lined up below, and every one of them is watered with
## a glowing splash (enchanted water also nudges their growth).

const STAGE_TIME := 0.9
## Plants watered: in front of the cascade, within its width (local space).
const REACH_X := 0.75
const REACH_Z := 1.3

var _running := false
var _dried := false
var _wheel_speed := 0.0
var _flow_material: StandardMaterial3D
var _flow_time := 0.0
var _layer: CanvasLayer
var _buttons: VBoxContainer


func _ready() -> void:
	super()
	set_process(true)


func _part(node_name: String) -> Node3D:
	var model := get_node_or_null("Model")
	return model.find_child(node_name, true, false) as Node3D if model else null


## The cascade at rest: no water anywhere.
func _dry() -> void:
	for i in 4:
		var flow := _part("Flow_%d" % i)
		if flow:
			flow.visible = false
	var basin := _part("BasinWater")
	if basin:
		basin.visible = false


func _process(delta: float) -> void:
	super(delta)
	_flow_time += delta
	if not _dried and has_node("Model"):
		_dried = true
		_dry()
	var wheel := _part("Wheel")
	if wheel:
		wheel.rotation.z -= _wheel_speed * delta
	_wheel_speed = move_toward(_wheel_speed, 0.0, delta * (0.0 if _running else 1.5))
	if _flow_material:
		_flow_material.emission_energy_multiplier = 1.4 + 0.6 * sin(_flow_time * 9.0)


func interact() -> void:
	if _running:
		return
	_ensure_panel()
	for child in _buttons.get_children():
		child.queue_free()
	_add(tr("Remplir la vasque à l'arrosoir"), fill.bind(false))
	var brewing := get_node_or_null("/root/Brewing")
	var rain := int(brewing.stock.get("rain_water", 0)) if brewing else 0
	var enchanted := _add(tr("Verser de l'eau de pluie enchantée (%d)") % rain, fill.bind(true))
	enchanted.disabled = rain <= 0
	_add(tr("Fermer"), func(): _layer.visible = false)
	_layer.visible = true


## Fills the basin and runs the whole cascade. Enchanted water (one rain
## water from the infusion corner) also makes the plants grow a little.
func fill(enchanted := false) -> void:
	if _running:
		return
	if enchanted:
		var brewing := get_node_or_null("/root/Brewing")
		if brewing == null or int(brewing.stock.get("rain_water", 0)) <= 0:
			return
		brewing.stock.rain_water = int(brewing.stock.rain_water) - 1
	if _layer:
		_layer.visible = false
	_running = true
	_prepare_water(enchanted)
	Sfx.play("glug", -6.0, 1.1)
	var basin := _part("BasinWater")
	if basin:
		basin.visible = true
		basin.scale = Vector3(1, 0.2, 1)
		basin.create_tween().tween_property(basin, "scale", Vector3.ONE, 0.6)
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_callback(_show_flow.bind(0))
	tween.tween_interval(STAGE_TIME)
	tween.tween_callback(_tip.bind(0))
	tween.tween_callback(_show_flow.bind(1))
	tween.tween_interval(STAGE_TIME * 0.6)
	tween.tween_callback(func(): _wheel_speed = 7.0)
	tween.tween_interval(STAGE_TIME * 0.6)
	tween.tween_callback(_show_flow.bind(2))
	tween.tween_interval(STAGE_TIME)
	tween.tween_callback(_tip.bind(1))
	tween.tween_callback(_show_flow.bind(3))
	tween.tween_interval(0.4)
	tween.tween_callback(_water_plants.bind(enchanted))
	tween.tween_interval(1.2)
	tween.tween_callback(_drain)


func _prepare_water(enchanted: bool) -> void:
	if _flow_material == null:
		_flow_material = StandardMaterial3D.new()
		_flow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flow_material.roughness = 0.05
		_flow_material.emission_enabled = true
		for name in ["BasinWater", "Flow_0", "Flow_1", "Flow_2", "Flow_3"]:
			var node := _part(name)
			for mesh in ([node] if node is MeshInstance3D else []) + (node.find_children("*", "MeshInstance3D", true, false) if node else []):
				(mesh as MeshInstance3D).material_override = _flow_material
	var color := Color(1.0, 0.85, 0.45) if enchanted else Color(0.55, 0.85, 1.0)
	_flow_material.albedo_color = Color(color, 0.72)
	_flow_material.emission = color


func _show_flow(index: int) -> void:
	var flow := _part("Flow_%d" % index)
	if flow == null:
		return
	flow.visible = true
	flow.scale = Vector3(1, 1, 0.3)
	flow.create_tween().tween_property(flow, "scale", Vector3.ONE, 0.35)
	Sfx.play("glug", -14.0, 1.4 + index * 0.15)


## A brass cup fills, tips its water on, and swings back.
func _tip(index: int) -> void:
	var cup := _part("Cup_%d" % index)
	if cup == null:
		return
	var side := 1.0 if index == 0 else -1.0
	var tween := cup.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(cup, "rotation:z", side * 1.1, 0.35)
	tween.tween_interval(0.5)
	tween.tween_property(cup, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC)
	Sfx.play("clink", -10.0, 1.3 if index == 0 else 1.1)


func _drain() -> void:
	for i in 4:
		var flow := _part("Flow_%d" % i)
		if flow:
			get_tree().create_timer(0.25 * i).timeout.connect(func(): flow.visible = false)
	var basin := _part("BasinWater")
	if basin:
		basin.visible = false
	_running = false


## The plants lined up below the cascade, in front of it.
func plants_below() -> Array:
	var out := []
	for plant in get_tree().get_nodes_in_group("draggable"):
		if not (plant is Node3D) or not Catalog.is_plant(plant) or not plant.is_inside_tree():
			continue
		var local := global_transform.affine_inverse() * (plant as Node3D).global_position
		if absf(local.x) <= REACH_X and local.z >= -0.2 and local.z <= REACH_Z and local.y <= 0.3:
			out.append(plant)
	return out


func _water_plants(enchanted: bool) -> void:
	var manager := get_tree().get_first_node_in_group("plant_manager")
	var plants := plants_below()
	for plant in plants:
		if manager:
			manager.water(plant)
		if enchanted:
			var state := RoomState.plant(plant)
			state.growth = minf(0.99, float(state.get("growth", 0.0)) + 0.15)
		_splash(plant, enchanted)
	if not plants.is_empty():
		Sfx.play("sparkle", -8.0, 1.2)
		_toast(tr("Cascade : %d plantes arrosées") % plants.size())


## A glowing splash of water round a watered plant.
func _splash(plant: Node3D, enchanted: bool) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 28
	p.lifetime = 1.2
	p.explosiveness = 0.7
	p.position = Vector3(0, 0.35, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, -2.5, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.85, 0.45) if enchanted else Color(0.55, 0.88, 1.0)
	quad.material = m
	p.mesh = quad
	plant.add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.24, 0.26, 0.92)
	style.border_color = Color(0.78, 0.48, 0.28)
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
	column.custom_minimum_size = Vector2(340, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Cascade d'arrosage")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	column.add_child(title)
	var info := Label.new()
	info.text = tr("L'eau descend de godet en roue et arrose toutes les plantes alignées en dessous.")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Color(0.9, 0.95, 0.95))
	column.add_child(info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _add(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	_buttons.add_child(b)
	return b


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

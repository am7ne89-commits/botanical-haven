extends StaticBody3D
## A signature elixir distilled at the living alembic (CopperAlembic), shown
## on the counter shelf (Blender: assets/models/props/elixir_<kind>.glb):
##   growth   Élixir de Croissance   a plant grows a whole stage at once
##   harmony  Philtre d'Harmonie     full care, and the Charm of Serenity
##   stars    Brume d'Étoiles        the Bioluminescent Aura on the plant
## Click it to pour it on the nearest plant (a stream of glowing drops), or
## to sell it boxed as a magic gift set to the customers.

const MODELS := {"growth": "res://assets/models/props/elixir_growth.glb", "harmony": "res://assets/models/props/elixir_harmony.glb",
	"stars": "res://assets/models/props/elixir_stars.glb"}
const COLORS := {"growth": Color(0.6, 0.95, 0.4), "harmony": Color(1.0, 0.6, 0.72), "stars": Color(0.55, 0.48, 1.0)}
const NAMES := {"growth": "Élixir de Croissance", "harmony": "Philtre d'Harmonie", "stars": "Brume d'Étoiles"}
const GIFT_PRICE := {"growth": 160, "harmony": 190, "stars": 220}
const REACH := 2.5

@export var kind := "growth"
## Pure-Grade (the alembic's heat gauge): twice the value, a golden aura.
@export var pure := false

const STYLIZED := preload("res://scripts/stylized_materials.gd")
var _liquid: Array = []
var _time := randf() * 6.0
var _layer: CanvasLayer
var _body: VBoxContainer


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.09, 0.2, 0.09)
	shape.shape = box
	shape.position.y = 0.1
	add_child(shape)
	if ResourceLoader.exists(MODELS.get(kind, "")):
		var model := (load(MODELS[kind]) as PackedScene).instantiate() as Node3D
		model.name = "Model"
		add_child(model)
		var node := model.find_child("Liquid", true, false)
		if node:
			for mesh in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
				var instance := mesh as MeshInstance3D
				if instance.mesh == null:
					continue
				for i in instance.mesh.get_surface_count():
					var material := instance.mesh.surface_get_material(i) as StandardMaterial3D
					if material and material.emission_enabled:
						# The elixir's Magic Charm pulse (StylizedMaterials).
						var glow_material: Material = STYLIZED.magic(material) if STYLIZED.is_magic(material) else material.duplicate()
						instance.set_surface_override_material(i, glow_material)
						_liquid.append(glow_material)
	var glow := OmniLight3D.new()
	glow.light_color = COLORS.get(kind, Color.WHITE)
	glow.light_energy = 0.25
	glow.omni_range = 0.5
	glow.shadow_enabled = false
	glow.position.y = 0.08
	glow.set_meta("own_evening", true)
	add_child(glow)
	if pure:
		_pure_aura()


func get_state() -> Dictionary:
	return {"pure": pure}


func set_state(state: Dictionary) -> void:
	pure = bool(state.get("pure", false))
	if pure and is_inside_tree() and not has_node("PureAura"):
		_pure_aura()


func _display_name() -> String:
	return (tr("✦ %s (Pure)") % tr(str(NAMES[kind]))) if pure else tr(str(NAMES[kind]))


func _gift_price() -> int:
	return int(GIFT_PRICE.get(kind, 150)) * (2 if pure else 1)


## A slowly turning golden ring and a warm halo round a Pure-Grade vial.
func _pure_aura() -> void:
	var aura := Node3D.new()
	aura.name = "PureAura"
	add_child(aura)
	var ring := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.36, 0.36)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/dew_ring.gdshader")
	material.set_shader_parameter("color", Color(1.0, 0.8, 0.35, 0.9))
	material.set_shader_parameter("progress", 0.7)
	material.set_shader_parameter("width", 0.1)
	quad.material = material
	ring.mesh = quad
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.01
	aura.add_child(ring)
	var spin := ring.create_tween().set_loops()
	spin.tween_property(ring, "rotation:y", TAU, 6.0).from(0.0)
	var halo := OmniLight3D.new()
	halo.light_color = Color(1.0, 0.8, 0.4)
	halo.light_energy = 0.5
	halo.omni_range = 0.7
	halo.shadow_enabled = false
	halo.position.y = 0.25
	halo.set_meta("own_evening", true)
	aura.add_child(halo)


func _process(delta: float) -> void:
	_time += delta
	var breathe := 0.8 + 0.2 * sin(_time * 1.6)
	for material in _liquid:
		STYLIZED.set_strength(material, breathe)


func _nearest_plant() -> Node3D:
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.has_meta("plant_state"):
			var d := (node as Node3D).global_position.distance_to(global_position)
			if d <= REACH and (best == null or d < best.global_position.distance_to(global_position)):
				best = node
	return best


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


## Pours the elixir on a plant: a stream of glowing drops, then its effect.
func pour(plant: Node3D) -> void:
	if not is_instance_valid(plant):
		return
	_layer.visible = false
	var colour: Color = COLORS.get(kind, Color.WHITE)
	var drops := CPUParticles3D.new()
	drops.amount = 40
	drops.lifetime = 0.9
	drops.one_shot = true
	drops.explosiveness = 0.2
	drops.local_coords = false
	var to := plant.global_position + Vector3(0, 0.45, 0)
	var from := global_position + Vector3(0, 0.2, 0)
	drops.direction = (to - from).normalized() + Vector3(0, 0.6, 0)
	drops.spread = 6.0
	drops.initial_velocity_min = from.distance_to(to) * 1.4
	drops.initial_velocity_max = from.distance_to(to) * 1.6
	drops.gravity = Vector3(0, -3.5, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = colour
	m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = m
	drops.mesh = quad
	get_tree().current_scene.add_child(drops)
	drops.global_position = from
	drops.emitting = true
	get_tree().create_timer(2.0).timeout.connect(drops.queue_free)
	Sfx.play("glug", -4.0, 1.3)
	var state := RoomState.plant(plant)
	var manager := get_tree().get_first_node_in_group("plant_manager")
	match kind:
		"growth":
			if int(state.stage) < 3:
				state.stage = int(state.stage) + 1
				state.growth = 0.0
				if manager:
					manager._apply_stage_look(plant, true)
					manager.plant_grew.emit(plant, int(state.stage))
		"harmony":
			state.health = 1.0
			state.water = 1.0
			state.soil = 1.0
			state.dust = 0.0
			state.pests = 0.0
			Spells.cast(plant, "serenity")
		"stars":
			Spells.cast(plant, "aura")
	preload("res://scripts/objects/spell_fx.gd").burst(plant, colour, colour.lightened(0.4))
	_toast(tr("%s versé sur %s") % [tr(str(NAMES[kind])), tr(str(Catalog.by_scene(plant.scene_file_path).get("name", "")))])
	_used()


## Sold boxed as a magic gift set.
func sell_gift() -> void:
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(_gift_price())
	Sfx.play("coin", -4.0)
	_toast(tr("Coffret magique vendu : %s, +%d $") % [_display_name(), _gift_price()])
	_layer.visible = false
	_used()


func _used() -> void:
	var fade := create_tween()
	fade.tween_property(self, "scale", Vector3.ONE * 0.01, 0.35)
	fade.tween_callback(queue_free)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit.call_deferred()


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.88, 0.96)
	style.border_color = COLORS.get(kind, Color.WHITE).darkened(0.3)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(380, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	for child in _body.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = _display_name()
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLORS.get(kind, Color.WHITE).darkened(0.35))
	_body.add_child(title)
	var plant := _nearest_plant()
	var pour_button := Button.new()
	pour_button.focus_mode = Control.FOCUS_NONE
	if plant:
		pour_button.text = tr("Verser sur %s") % tr(str(Catalog.by_scene(plant.scene_file_path).get("name", "")))
		pour_button.pressed.connect(pour.bind(plant))
	else:
		pour_button.text = tr("Aucune plante assez proche pour verser")
		pour_button.disabled = true
	_body.add_child(pour_button)
	var sell := Button.new()
	sell.focus_mode = Control.FOCUS_NONE
	sell.text = tr("Vendre en coffret magique · %d $") % _gift_price()
	sell.pressed.connect(sell_gift)
	_body.add_child(sell)
	var close := Button.new()
	close.focus_mode = Control.FOCUS_NONE
	close.text = tr("Fermer")
	close.pressed.connect(_close)
	_body.add_child(close)


func _close() -> void:
	_layer.visible = false


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

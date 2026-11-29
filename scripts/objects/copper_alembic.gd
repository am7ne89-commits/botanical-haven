extends "res://scripts/objects/model_prop.gd"
## The copper & glass alembic (assets/models/furniture/copper_alembic.glb,
## Blender): a brass burner under a borosilicate flask, a hammered copper
## still-head, a glass spiral condenser and a receiving flask.
## Click it, pick two grown plants of the shop to harvest, and distil: the
## burner flares, fine bubbles rise in the flask, fragrant vapour curls from
## the still-head and the liquid changes colour in real time as it runs down
## the coil, from the first plant's colour to the second's. The result is a
## one-of-a-kind « Élixir Signature » named after the two plants (its words
## come from what they are: magic, humid, rare...), kept on the shelf until
## it is sold. Saved with the object (get_state / set_state).
## The living alembic also distils two harvested ingredients (Brewing: an
## enchanted moon-mint leaf, a golden petal, rain-dew): the liquid visibly
## runs down the glass coil in moving bands as it changes colour, glowing
## bubbles rise and a cloud of scented vapour escapes, and a real vial
## comes out and stands on the counter shelf (ElixirVial: Élixir de
## Croissance, Philtre d'Harmonie, Brume d'Étoiles), to pour on a plant or
## sell boxed as a magic gift set.

const SECONDS := 12.0
const PLANT_REST := 240.0
const MAX_SHELF := 8
const NOUNS := ["Souffle", "Nectar", "Esprit", "Murmure", "Songe", "Éclat"]
## Rich colours of the ingredients in the glass (moon-mint leaf, golden
## petal, rain-dew).
const TINTS := {"moon_mint": Color(0.2, 0.9, 0.5), "golden_petal": Color(1.0, 0.62, 0.12), "rain_water": Color(0.25, 0.6, 1.0),
	"compost": Color(0.5, 0.35, 0.2)}
## Ingredient recipes -> the vial they give.
const RECIPES := {"growth": ["golden_petal", "rain_water"], "harmony": ["moon_mint", "golden_petal"], "stars": ["moon_mint", "rain_water"]}
const VIAL_SCENES := {"growth": "res://scenes/decor/elixir_growth.tscn", "harmony": "res://scenes/decor/elixir_harmony.tscn",
	"stars": "res://scenes/decor/elixir_stars.tscn"}
const FLOW_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform vec4 colour : source_color = vec4(0.6, 1.0, 0.5, 1.0);
uniform float glow = 1.5;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float band = smoothstep(0.35, 0.65, fract(world_pos.y * 9.0 + TIME * 1.6));
	ALBEDO = colour.rgb * (0.35 + 0.3 * band);
	EMISSION = colour.rgb * glow * (0.25 + band);
	ROUGHNESS = 0.1;
	ALPHA = 0.55 + 0.4 * band;
}
"""

## [{"name": ..., "plants": [id, id], "color": [r, g, b], "value": n}]
var elixirs: Array = []

var _picked: Array = []
var _running := 0.0
var _colors: Array = []
var _pending: Dictionary = {}
var _liquid_materials := {}
var _bubbles: CPUParticles3D
var _vapour: CPUParticles3D
var _flame: Node3D
var _layer: CanvasLayer
var _info: Label
var _buttons: VBoxContainer


func get_state() -> Dictionary:
	return {"elixirs": elixirs.duplicate(true)}


func set_state(state: Dictionary) -> void:
	var saved = state.get("elixirs", [])
	if saved is Array:
		elixirs = saved


func _ready() -> void:
	super()
	set_process(true)


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true
	Sfx.play("clink", -8.0)


# ---------------------------------------------------------- the plants ----

## The grown, healthy plants of the room that can give a harvest now.
func available_plants() -> Array:
	var out := []
	var seen := {}
	for plant in get_tree().get_nodes_in_group("draggable"):
		if not (plant is Node3D) or not Catalog.is_plant(plant) or not plant.is_inside_tree():
			continue
		var state := RoomState.plant(plant)
		if int(state.get("stage", 0)) < 2 or float(state.get("health", 0.0)) < 0.6:
			continue
		if Time.get_ticks_msec() < int(plant.get_meta("_alembic_until", 0)):
			continue
		var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append(plant)
	return out


func plant_color(id: String) -> Color:
	var item := Catalog.get_item(id)
	var hue := fposmod(float(hash(id) % 1000) / 1000.0, 1.0)
	var color := Color.from_hsv(hue, 0.6, 0.95)
	if Synergy.is_magic(item):
		color = color.lerp(Color(0.55, 0.85, 1.0), 0.35)
	return color


## The elixir's name, from what the two plants are.
func signature_name(a: String, b: String) -> String:
	var item_a := Catalog.get_item(a)
	var item_b := Catalog.get_item(b)
	var noun: String = NOUNS[absi(hash(a + b)) % NOUNS.size()]
	var adjective := "velouté"
	if Synergy.is_magic(item_a) or Synergy.is_magic(item_b):
		adjective = "astral" if (absi(hash(b)) % 2) == 0 else "lunaire"
	elif bool(item_b.get("needs", {}).get("humid", false)):
		adjective = "brumeux"
	elif int(item_a.get("price", 0)) + int(item_b.get("price", 0)) >= 200:
		adjective = "doré"
	elif str(item_b.get("needs", {}).get("light", "")) == "full":
		adjective = "solaire"
	var words := [tr(noun), tr(adjective)] if get_node("/root/I18n").language() != "en" else [tr(adjective), tr(noun)]
	return "%s %s : %s & %s" % [words[0], words[1], tr(str(item_a.get("name", a))), tr(str(item_b.get("name", b)))]


func signature_value(a: String, b: String) -> int:
	var item_a := Catalog.get_item(a)
	var item_b := Catalog.get_item(b)
	var value := 30.0 + (int(item_a.get("price", 30)) + int(item_b.get("price", 30))) * 0.35
	if Synergy.is_magic(item_a) or Synergy.is_magic(item_b):
		value *= 1.3
	return int(round(value))


# -------------------------------------------------------- distillation ----

func distill() -> bool:
	if _running > 0.0 or _picked.size() != 2 or elixirs.size() >= MAX_SHELF:
		return false
	var ids := []
	for plant in _picked:
		if not is_instance_valid(plant):
			return false
		plant.set_meta("_alembic_until", Time.get_ticks_msec() + int(PLANT_REST * 1000.0))
		ids.append(str(Catalog.by_scene(plant.scene_file_path).get("id", "")))
	_picked.clear()
	_colors = [plant_color(ids[0]), plant_color(ids[1])]
	_pending = {"plants": ids}
	_running = SECONDS
	_start_effects()
	_heat_game()
	Sfx.play("glug", -4.0, 0.9)
	_refresh()
	return true


## Distils two harvested ingredients into a vial (RECIPES).
func can_brew(kind: String) -> bool:
	if _running > 0.0:
		return false
	for id in RECIPES[kind]:
		if int(Brewing.stock.get(id, 0)) < 1:
			return false
	return true


func brew(kind: String) -> bool:
	if not can_brew(kind):
		return false
	for id in RECIPES[kind]:
		Brewing.stock[id] = int(Brewing.stock.get(id, 0)) - 1
	var a: String = RECIPES[kind][0]
	var b: String = RECIPES[kind][1]
	_colors = [TINTS.get(a, Color.WHITE), TINTS.get(b, Color.WHITE)]
	_pending = {"recipe": kind}
	_running = SECONDS
	_start_effects()
	_heat_game()
	_flow(true)
	Sfx.play("glug", -4.0, 0.9)
	_refresh()
	return true


## The tactile heat-balancing gauge (HeatGauge) during the first seconds of
## the run: kept in the golden zone, the batch comes out Pure-Grade.
func _heat_game() -> void:
	if _layer:
		_layer.visible = false
	var batch := _pending
	preload("res://scripts/heat_gauge.gd").run(self, func(pure: bool, _score: float):
		if is_instance_valid(self) and batch == _pending and not _pending.is_empty():
			_pending["pure"] = pure
			if pure and _flame:
				_flame.create_tween().tween_property(_flame, "scale", Vector3.ONE * 1.8, 0.4)
				var juice := get_node_or_null("/root/Juice")
				if juice:
					juice.glow(self, Color(1.0, 0.8, 0.35), 2.0))


## The coil: moving bands of liquid while it distils, plain afterwards.
func _flow(on: bool) -> void:
	var model := _model()
	var coil := model.find_child("CoilLiquid", true, false) as MeshInstance3D if model else null
	if coil == null:
		return
	if on:
		var shader := Shader.new()
		shader.code = FLOW_SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		material.render_priority = 10
		coil.material_override = material
		_liquid_materials["_flow"] = material
	else:
		_liquid_materials.erase("_flow")
		_liquid_materials.erase("CoilLiquid")
		coil.material_override = null


func _process(delta: float) -> void:
	super(delta)
	if _running <= 0.0:
		return
	var flow: ShaderMaterial = _liquid_materials.get("_flow")
	if flow:
		var u0 := 1.0 - _running / SECONDS
		flow.set_shader_parameter("colour", (_colors[0] as Color).lerp(_colors[1], smoothstep(0.1, 0.9, u0)))
		flow.set_shader_parameter("glow", 1.2 + u0 * 1.5)
	_running = maxf(0.0, _running - delta)
	var u := 1.0 - _running / SECONDS
	var a: Color = _colors[0]
	var b: Color = _colors[1]
	var mixed := a.lerp(b, 0.5)
	var shimmer := 0.85 + 0.15 * sin(u * 40.0)
	# The flask warms with the first plant, the coil turns from one colour to
	# the other as the distillate runs down, the receiver gathers the blend.
	_tint("FlaskLiquid", a.lerp(mixed, u * 0.5), 0.5 + u)
	if not _liquid_materials.has("_flow"):
		_tint("CoilLiquid", a.lerp(b, smoothstep(0.1, 0.9, u)) * shimmer, 1.2 + u * 1.5)
	_tint("ReceiverLiquid", Color(0.85, 0.9, 0.9).lerp(mixed, smoothstep(0.3, 1.0, u)), 0.4 + u * 1.2)
	if _flame:
		_flame.scale = Vector3.ONE * (1.3 + 0.2 * sin(u * 60.0))
	if _running <= 0.0:
		_finish()


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


func _tint(node_name: String, color: Color, glow: float) -> void:
	var model := _model()
	if model == null:
		return
	var node := model.find_child(node_name, true, false) as MeshInstance3D
	if node == null:
		return
	var material: StandardMaterial3D = _liquid_materials.get(node_name)
	if material == null:
		material = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.1
		material.emission_enabled = true
		# Drawn after the glass around it, so the colour shows through.
		material.render_priority = 10
		node.material_override = material
		_liquid_materials[node_name] = material
	# Deep, saturated colour (the glass around it already lightens it).
	material.albedo_color = Color(color.darkened(0.35), 0.92)
	material.emission = color
	material.emission_energy_multiplier = glow


func _start_effects() -> void:
	var model := _model()
	if model == null:
		return
	_flame = model.find_child("Flame", true, false) as Node3D
	var flask_x := -0.25 * model.scale.x
	# Glowing bubbles in the mixture's colour.
	_bubbles = _particles(Vector3(flask_x, 0.17 * model.scale.y, 0), Vector3(0.05, 0.02, 0.05), 0.016, Color(_colors[0].lerp(_colors[1], 0.5).lightened(0.3), 0.9),
		48, 1.0, 0.1)
	_vapour = _particles(Vector3(flask_x + 0.04, 0.6 * model.scale.y, 0), Vector3(0.02, 0.01, 0.02), 0.07, Color(_colors[0].lerp(Color.WHITE, 0.6), 0.25),
		18, 3.0, 0.12)
	_vapour.scale_amount_curve = _grow_curve()


func _particles(at: Vector3, box: Vector3, size: float, color: Color, amount: int, life: float, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.02, 0)
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
	quad.material = m
	p.mesh = quad
	p.position = at
	add_child(p)
	p.emitting = true
	return p


func _grow_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.6))
	return curve


func _finish() -> void:
	if _pending.has("recipe"):
		_finish_vial(str(_pending.recipe))
		return
	var ids: Array = _pending.plants
	var color: Color = _colors[0].lerp(_colors[1], 0.5)
	var elixir := {"name": signature_name(ids[0], ids[1]), "plants": ids, "color": [color.r, color.g, color.b],
		"value": signature_value(ids[0], ids[1])}
	# Pure-Grade (HeatGauge): twice the value.
	if bool(_pending.get("pure", false)):
		elixir.name = tr("✦ %s (Pure)") % str(elixir.name)
		elixir.value = int(elixir.value) * 2
		elixir["pure"] = true
	elixirs.append(elixir)
	_pending = {}
	for p in [_bubbles, _vapour]:
		if is_instance_valid(p):
			p.emitting = false
			get_tree().create_timer(3.0).timeout.connect(p.queue_free)
	if _flame:
		_flame.create_tween().tween_property(_flame, "scale", Vector3.ONE, 1.0)
	Sfx.play("chord", -6.0)
	_toast(tr("Élixir Signature distillé : %s") % str(elixir.name))
	_refresh()
	_save()


func _finish_vial(kind: String) -> void:
	var pure := bool(_pending.get("pure", false))
	_pending = {}
	_flow(false)
	for p in [_bubbles, _vapour]:
		if is_instance_valid(p):
			p.emitting = false
			get_tree().create_timer(3.0).timeout.connect(p.queue_free)
	if _flame:
		_flame.create_tween().tween_property(_flame, "scale", Vector3.ONE, 1.0)
	var vial := (load(VIAL_SCENES[kind]) as PackedScene).instantiate() as Node3D
	vial.set("pure", pure)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	var parent: Node = controller.plant_parent if controller and controller.plant_parent else get_parent()
	parent.add_child(vial)
	vial.global_position = _shelf_spot()
	var pop := vial.create_tween().set_trans(Tween.TRANS_BACK)
	vial.scale = Vector3.ONE * 0.01
	pop.tween_property(vial, "scale", Vector3.ONE, 0.4)
	Sfx.play("chord", -6.0)
	_toast(tr("%s distillé : la fiole t'attend sur l'étagère du comptoir.") % tr(str(preload("res://scripts/objects/elixir_vial.gd").NAMES[kind])))
	_refresh()
	_save()


## A free place on the shelf nearest the counter (or on the alembic's board).
func _shelf_spot() -> Vector3:
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
	var near := desk.global_position if desk else global_position
	var shelves := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and (node.scene_file_path.ends_with("/shelf.tscn") or node.scene_file_path.ends_with("/urban_shelf.tscn")):
			shelves.append(node)
	shelves.sort_custom(func(a, b): return a.global_position.distance_to(near) < b.global_position.distance_to(near))
	for shelf in shelves:
		for i in 9:
			var at: Vector3 = (shelf as Node3D).global_transform * Vector3(-0.48 + i * 0.12, 0, 0.0)
			var top := PlantLayout.surface_height(get_world_3d(), at, shelf)
			if top < 0.3 or top > 2.0:
				continue
			var spot := Vector3(at.x, top, at.z)
			if _spot_free(spot):
				return spot
	return global_transform * Vector3(0.38, 0.05, 0.1)


func _spot_free(spot: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and absf((node as Node3D).global_position.y - spot.y) < 0.15 \
				and Vector2((node as Node3D).global_position.x - spot.x, (node as Node3D).global_position.z - spot.z).length() < 0.1:
			return false
	return true


func sell(index: int) -> void:
	if index < 0 or index >= elixirs.size():
		return
	var value := int(elixirs[index].get("value", 0))
	elixirs.remove_at(index)
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(value)
	Sfx.play("coin", -4.0)
	_refresh()
	_save()


# --------------------------------------------------------------- panel ----

func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.24, 0.15, 0.1, 0.92)
	style.border_color = Color(0.78, 0.48, 0.28)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(380, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Alambic en cuivre")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.98, 0.8, 0.55))
	column.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.97, 0.92, 0.85))
	column.add_child(_info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _toggle(plant: Node3D) -> void:
	if _picked.has(plant):
		_picked.erase(plant)
	elif _picked.size() < 2:
		_picked.append(plant)
	_refresh()


func _refresh() -> void:
	if _info == null:
		return
	for child in _buttons.get_children():
		child.queue_free()
	if _running > 0.0:
		_info.text = tr("Distillation en cours… le serpentin change de couleur.")
	else:
		_info.text = tr("Choisis deux plantes adultes de la boutique à récolter, puis distille-les en un Élixir Signature unique.")
		var plants := available_plants()
		if plants.is_empty():
			var none := Label.new()
			none.text = tr("Aucune plante prête à récolter (adulte et en bonne santé).")
			none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_buttons.add_child(none)
		var row := HFlowContainer.new()
		for plant in plants.slice(0, 10):
			var b := Button.new()
			var item := Catalog.by_scene(plant.scene_file_path)
			b.text = ("✓ " if _picked.has(plant) else "") + tr(str(item.get("name", "")))
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_color_override("font_color", plant_color(str(item.get("id", ""))).lerp(Color.WHITE, 0.4))
			b.pressed.connect(_toggle.bind(plant))
			row.add_child(b)
		_buttons.add_child(row)
		# Or two harvested ingredients: a vial for the counter shelf.
		var head := Label.new()
		head.text = tr("Ingrédients récoltés : %s %d · %s %d · %s %d") % [tr("Menthe lunaire"), int(Brewing.stock.get("moon_mint", 0)),
			tr("Pétale doré"), int(Brewing.stock.get("golden_petal", 0)), tr("Eau de pluie"), int(Brewing.stock.get("rain_water", 0))]
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_buttons.add_child(head)
		var recipes := HFlowContainer.new()
		for kind in RECIPES:
			var rb := Button.new()
			var parts: Array = RECIPES[kind]
			rb.text = "%s (%s + %s)" % [tr(str(preload("res://scripts/objects/elixir_vial.gd").NAMES[kind])), tr(str(Brewing.INGREDIENTS[parts[0]].name)),
				tr(str(Brewing.INGREDIENTS[parts[1]].name))]
			rb.disabled = not can_brew(kind)
			rb.focus_mode = Control.FOCUS_NONE
			rb.pressed.connect(brew.bind(kind))
			recipes.add_child(rb)
		_buttons.add_child(recipes)
		var go := Button.new()
		go.text = tr("Distiller") if elixirs.size() < MAX_SHELF else tr("L'étagère est pleine : vends un élixir")
		go.disabled = _picked.size() != 2 or elixirs.size() >= MAX_SHELF
		go.focus_mode = Control.FOCUS_NONE
		go.pressed.connect(distill)
		_buttons.add_child(go)
	for i in elixirs.size():
		var elixir: Dictionary = elixirs[i]
		var c: Array = elixir.get("color", [1, 1, 1])
		var b := Button.new()
		b.text = "%s · %s (+%d $)" % [str(elixir.name), tr("Vendre"), int(elixir.value)]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_color_override("font_color", Color(c[0], c[1], c[2]).lerp(Color.WHITE, 0.35))
		b.pressed.connect(sell.bind(i))
		_buttons.add_child(b)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _layer.visible = false)
	_buttons.add_child(close)


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

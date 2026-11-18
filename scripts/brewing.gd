extends Node
## Brewing (autoload): Botanical Elixir Brewing at the infusion corner on
## the counter (a copper kettle, three ingredient jars).
##
## Ingredients come from the shop's own plants:
##   moon_mint     Menthe lunaire: secateurs on a healthy grown plant that
##                 likes humid air (once every few minutes per plant)
##   golden_petal  Pétale doré: secateurs on a blooming plant or magic flora
##   rain_water    Eau de pluie: collected by itself while it rains
##   compost       Compost: from yellowed leaves cut off (PlantCareEvents)
## Two ingredients make an elixir, used at once:
##   Brume de Croissance       mint + rain    every plant grows x1.6 (3 min)
##   Rosée Anti-Flétrissement  petal + rain   plants drink half as fast and
##                                            don't wilt below 70 % (4 min)
##   Parfum Apaisant           mint + petal   calms the waiting room: the
##                                            customers' patience drains at
##                                            half speed (2 min 30)
## Saved in the save file ("brewing").

const STATION_MODEL := "res://assets/models/props/infusion_station.glb"
## On the counter (desk.tscn), on the side away from the till.
const STATION_SPOT := Vector3(-0.42, 0.75, 0.18)
const HARVEST_REST := 180.0
const MAX_RAIN := 6

const INGREDIENTS := {
	"moon_mint": {"name": "Menthe lunaire", "color": Color(0.5, 0.85, 0.65)},
	"golden_petal": {"name": "Pétale doré", "color": Color(0.95, 0.77, 0.35)},
	"rain_water": {"name": "Eau de pluie", "color": Color(0.66, 0.84, 0.95)},
	"compost": {"name": "Compost", "color": Color(0.45, 0.33, 0.22)},
}
const RECIPES := {
	"growth_mist": {"name": "Brume de Croissance", "needs": ["moon_mint", "rain_water"], "seconds": 180.0,
		"text": "Toutes les plantes poussent 1,6 fois plus vite pendant 3 minutes."},
	"anti_wilt": {"name": "Rosée Anti-Flétrissement", "needs": ["golden_petal", "rain_water"], "seconds": 240.0,
		"text": "Les plantes boivent deux fois moins vite et ne flétrissent pas pendant 4 minutes."},
	"calm_scent": {"name": "Parfum Apaisant", "needs": ["moon_mint", "golden_petal"], "seconds": 150.0,
		"text": "Un parfum calme la salle d'attente : la patience des clients baisse deux fois moins vite."},
}

var stock := {"moon_mint": 1, "golden_petal": 1, "rain_water": 2, "compost": 0}
## Elixir id -> msec when its effect ends.
var effects := {}

var _tick := 0.0
var _rain := 0.0
var _station: Node3D
var _layer: CanvasLayer
var _panel: PanelContainer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"stock": stock.duplicate()}


func set_state(state: Dictionary) -> void:
	var saved = state.get("stock", {})
	if saved is Dictionary:
		for id in INGREDIENTS:
			stock[id] = int(saved.get(id, stock.get(id, 0)))


## Is this elixir working right now?
func active(id: String) -> bool:
	return Time.get_ticks_msec() < int(effects.get(id, 0))


## Growth multiplier for every plant (PlantManager).
func growth_factor() -> float:
	return 1.6 if active("growth_mist") else 1.0


func add(id: String, amount := 1) -> void:
	stock[id] = int(stock.get(id, 0)) + amount


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	_place_station()
	# Rain water fills the jar while it rains.
	var weather := get_tree().get_first_node_in_group("weather")
	if weather and int(weather.mode) == 1 and int(stock.rain_water) < MAX_RAIN:
		_rain += 1.0
		if _rain >= 20.0:
			_rain = 0.0
			add("rain_water")
	# The calming scent keeps the waiting room soothed.
	if active("calm_scent"):
		var counter := get_tree().get_first_node_in_group("counter_customers")
		if counter and counter.has_method("comfort"):
			counter.comfort(2.0)
	if _panel and _panel.visible:
		_refresh()


## Secateurs on a plant: an ingredient now and then (PlantManager.prune).
func harvest_from(plant: Node3D) -> String:
	if Time.get_ticks_msec() < int(plant.get_meta("_brew_harvest_until", 0)):
		return ""
	var state := RoomState.plant(plant)
	if int(state.get("stage", 0)) < 2 or float(state.get("health", 0.0)) < 0.75:
		return ""
	var item := Catalog.by_scene(plant.scene_file_path)
	var id := ""
	if int(state.stage) >= 3 or Synergy.is_magic(item):
		id = "golden_petal"
	elif bool(item.get("needs", {}).get("humid", false)):
		id = "moon_mint"
	if id == "":
		return ""
	plant.set_meta("_brew_harvest_until", Time.get_ticks_msec() + int(HARVEST_REST * 1000.0))
	add(id)
	_toast(tr("Récolté : %s (poste d'infusion)") % tr(str(INGREDIENTS[id].name)))
	return id


# ------------------------------------------------------------ station ----

func _place_station() -> void:
	if is_instance_valid(_station):
		return
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	if desk == null or not ResourceLoader.exists(STATION_MODEL):
		return
	_station = StaticBody3D.new()
	_station.set_script(preload("res://scripts/objects/infusion_station.gd"))
	_station.name = "InfusionStation"
	_station.collision_layer = 2
	_station.collision_mask = 0
	desk.add_child(_station)
	_station.position = STATION_SPOT
	_station.rotation.y = PI
	var model := (load(STATION_MODEL) as PackedScene).instantiate()
	_station.add_child(model)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.25, 0.3)
	shape.shape = box
	shape.position.y = 0.12
	_station.add_child(shape)


func open() -> void:
	_ensure_panel()
	_refresh()
	_panel.visible = true


func brew(id: String) -> void:
	var recipe: Dictionary = RECIPES[id]
	for need in recipe.needs:
		if int(stock.get(need, 0)) <= 0:
			_toast(tr("Il manque : %s") % tr(str(INGREDIENTS[need].name)))
			return
	for need in recipe.needs:
		stock[need] = int(stock[need]) - 1
	effects[id] = Time.get_ticks_msec() + int(float(recipe.seconds) * 1000.0)
	Sfx.play("glug", -4.0)
	Sfx.play("sparkle", -8.0, 1.1)
	_steam()
	if id == "calm_scent":
		for npc in get_tree().get_nodes_in_group("people"):
			if npc.has_method("set_expression") and not npc.info.has("role"):
				npc.set_expression("smile")
	_toast(tr("%s infusé : %s") % [tr(str(recipe.name)), tr(str(recipe.text))])
	_refresh()
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()


## A puff of fragrant steam over the kettle.
func _steam() -> void:
	if not is_instance_valid(_station):
		return
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.amount = 24
	puff.lifetime = 2.2
	puff.explosiveness = 0.4
	puff.position = Vector3(0.12, 0.24, 0)
	puff.direction = Vector3.UP
	puff.spread = 20.0
	puff.initial_velocity_min = 0.1
	puff.initial_velocity_max = 0.25
	puff.gravity = Vector3(0, 0.05, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.5))
	puff.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.35)
	quad.material = m
	puff.mesh = quad
	_station.add_child(puff)
	puff.emitting = true
	get_tree().create_timer(3.0).timeout.connect(puff.queue_free)


# -------------------------------------------------------------- panel ----

func _ensure_panel() -> void:
	if _panel and is_instance_valid(_panel):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(460, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.93, 0.85, 0.97)
	style.border_color = Color(0.72, 0.48, 0.3)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 7)
	_panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	var header := HBoxContainer.new()
	var title := _label(tr("Poste d'infusion"), 21, Color(0.55, 0.32, 0.18))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	_body.add_child(header)
	var have := []
	for id in INGREDIENTS:
		have.append("%s : %d" % [tr(str(INGREDIENTS[id].name)), int(stock.get(id, 0))])
	_body.add_child(_label("  ·  ".join(have), 14, Color(0.35, 0.27, 0.2)))
	_body.add_child(_label(tr("Récolte au sécateur sur des plantes en pleine forme ; l'eau de pluie se remplit seule quand il pleut."), 12, Color(0.5, 0.42, 0.34)))
	_body.add_child(HSeparator.new())
	for id in RECIPES:
		var recipe: Dictionary = RECIPES[id]
		var names := []
		var possible := true
		for need in recipe.needs:
			names.append(tr(str(INGREDIENTS[need].name)))
			possible = possible and int(stock.get(need, 0)) > 0
		var line := _label("%s  —  %s" % [tr(str(recipe.name)), " + ".join(names)], 16, Color(0.3, 0.42, 0.28))
		_body.add_child(line)
		var info := tr(str(recipe.text))
		if active(id):
			info += "  (" + tr("actif : %d s") % int((int(effects[id]) - Time.get_ticks_msec()) / 1000.0) + ")"
		_body.add_child(_label(info, 13, Color(0.4, 0.32, 0.24)))
		var button := Button.new()
		button.text = tr("Infuser")
		button.disabled = not possible
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(brew.bind(id))
		_body.add_child(button)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 420
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

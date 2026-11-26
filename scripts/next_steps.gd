extends Node
## NextSteps (autoload, release clarity): a small "Que faire maintenant ?"
## card on the left of the HUD, under the money pill, so the player always
## knows what the shop needs. Once a second it reads the game and lists at
## most three things, most urgent first; a click on a line takes the camera
## there (and opens the customer when one is waiting):
##   a customer at the counter / a client in the office, plants that are
##   thirsty or have pests, a delivery waiting on the dock, packed crates
##   for the truck, a job site in progress. With nothing urgent, a hint of
##   what to do next. Hidden behind windows (group "hud_floating") and in
##   scenes without a shop.

const MAX_LINES := 3

var _layer: CanvasLayer
var _panel: PanelContainer
var _title: Label
var _lines: VBoxContainer
var _tick := 0.5


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	var manager := get_tree().get_first_node_in_group("plant_manager")
	if manager == null:
		if _layer:
			_layer.visible = false
		return
	if _layer == null:
		_build()
	_layer.visible = true
	_refresh(manager)


func _refresh(manager: Node) -> void:
	var steps := _steps(manager)
	for child in _lines.get_children():
		child.queue_free()
	for step in steps.slice(0, MAX_LINES):
		var line := Button.new()
		line.flat = true
		line.focus_mode = Control.FOCUS_NONE
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.text = "•  " + str(step.text)
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", Color("#2B2620"))
		line.add_theme_color_override("font_hover_color", Color("#3E6B48"))
		if step.has("target"):
			line.tooltip_text = tr("Clic : y aller")
			line.pressed.connect(_go.bind(step))
		else:
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lines.add_child(line)


## What the shop needs, most urgent first: [{"text", "target"?, "open"?}].
func _steps(manager: Node) -> Array:
	var steps := []
	var counter := get_tree().get_first_node_in_group("counter_customers")
	if counter:
		var current = counter.get("current")
		var npc = counter.get("_npc")
		if current is Dictionary and not current.is_empty() and npc is Node3D and is_instance_valid(npc):
			steps.append({"text": tr("Un client attend au comptoir : clique-le pour le servir"), "target": npc, "open": counter})
		var waiting = counter.get("waiting")
		if waiting is Array and not waiting.is_empty():
			steps.append({"text": tr("%d client(s) patientent dans le coin salon") % waiting.size()})
	var visitors := get_tree().get_first_node_in_group("visitor_manager")
	if visitors:
		var client = visitors.get("visitor")
		var offer = visitors.get("offer")
		if client is Node3D and is_instance_valid(client) and offer is Dictionary and not offer.is_empty():
			steps.append({"text": tr("Un client de décoration est au bureau : clique-le"), "target": client})
	var thirsty := []
	var pests := []
	var limit := float(manager.get("thirsty_level")) if manager.get("thirsty_level") != null else 0.25
	for plant in manager.plants():
		var state := RoomState.plant(plant)
		if float(state.get("water", 1.0)) < limit:
			thirsty.append(plant)
		if float(state.get("pests", 0.0)) > 0.0:
			pests.append(plant)
	if not pests.is_empty():
		steps.append({"text": tr("%d plante(s) ont des parasites : spray bio") % pests.size(), "target": pests[0]})
	if not thirsty.is_empty():
		steps.append({"text": tr("%d plante(s) ont soif : arrosoir, ou touche 1") % thirsty.size(), "target": thirsty[0]})
	var shop := get_tree().get_first_node_in_group("online_shop")
	if shop:
		var now := Time.get_unix_time_from_system()
		var arrived := 0
		for delivery in shop.get("deliveries"):
			if float(delivery.get("arrive", now + 1.0)) <= now:
				arrived += 1
		if arrived > 0:
			steps.append({"text": tr("Une livraison t'attend sur le quai : clique les caisses"), "target": _door_point()})
	var van := get_tree().get_first_node_in_group("delivery_van")
	if van:
		var packed = van.get("packed")
		if packed is Array and not packed.is_empty():
			steps.append({"text": tr("%d colis prêts : clique le camion, puis « Envoyer »") % packed.size(), "target": _door_point()})
	if visitors:
		var contracts = visitors.get("contracts")
		if contracts is Array and not contracts.is_empty():
			steps.append({"text": tr("%d chantier(s) de décoration en cours (bouton Chantiers)") % contracts.size()})
	if steps.is_empty():
		steps.append({"text": tr("Tout est calme : achète des plantes au Marché et décore la boutique")})
		steps.append({"text": tr("Les clients arrivent tout seuls ; la cloche du comptoir en appelle un")})
	return steps


func _door_point():
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) if get_tree().current_scene else null
	var door = builder.get("door") if builder else null
	if door is Dictionary and door.has("outside"):
		return door.outside
	return null


## The camera goes there; a waiting customer opens at once.
func _go(step: Dictionary) -> void:
	var target = step.get("target")
	var point := Vector3.ZERO
	if target is Node3D and is_instance_valid(target):
		point = (target as Node3D).global_position
	elif target is Vector3:
		point = target
	else:
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("focus_on"):
		camera.focus_on("next_step", point, 7.0)
	var counter = step.get("open")
	if counter and is_instance_valid(counter) and counter.has_method("open"):
		counter.open()


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 1
	add_child(_layer)
	_panel = PanelContainer.new()
	var page := StyleBoxFlat.new()
	page.bg_color = Color("#F6EFE2")
	page.border_color = Color("#B5894C")
	page.set_border_width_all(2)
	page.set_corner_radius_all(12)
	page.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", page)
	_panel.position = Vector2(16, 170)
	_panel.custom_minimum_size = Vector2(300, 0)
	_panel.add_to_group("hud_left_stack")
	_panel.add_to_group("hud_floating")
	_panel.set_meta("hud_order", 2)
	_layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	_panel.add_child(column)
	_title = Label.new()
	_title.text = tr("Que faire maintenant ?")
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", Color("#3E6B48"))
	column.add_child(_title)
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 0)
	column.add_child(_lines)

extends "res://scripts/objects/model_prop.gd"
## The Cross-Breeding Greenhouse (assets/models/furniture/hybrid_greenhouse.glb,
## Blender): a table-top glass house with a gilded brass frame, two pollen
## pedestals and a bell jar in the middle.
## Click it and set two different flowering plants of the shop on the
## pedestals (they stay in their pots in the room; their likeness glows in
## the greenhouse). At night their pollen mingles under the bell and a rare
## hybrid seed forms, with a trait of its own: variegated two-tone leaves,
## bioluminescent petals or a magic scent. Gather it from the greenhouse:
## it goes to the inventory as a hybrid. Saved with the object.
## Feature 1 (gameplay expansion): no need to wait for the night, infusing
## the pair with Mother Tree sap (SAP_COST, NatureMagic) forms the seed at
## once (still one cross a day). A hybrid sells for 2.5 x its parents'
## average price (CounterCustomers) and is recorded in the Compendium.

const SAP_COST := 30.0

const TRAITS := {
	"variegated": {"name": "panachée", "label": "Feuillage panaché bicolore"},
	"glowing": {"name": "lumineuse", "label": "Pétales bioluminescents"},
	"scented": {"name": "parfumée", "label": "Parfum magique"},
}

## The two parent species on the pedestals ("" = empty).
var parents: Array = ["", ""]
## The ripe seed waiting under the bell: {"a", "b", "feature"} or {}.
var ripe := {}
## The day the last cross happened (one a night).
var crossed_day := -1

var _cross_tick := 0.0
var _ghosts: Array = [null, null]
var _layer: CanvasLayer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"parents": parents.duplicate(), "ripe": ripe.duplicate(), "crossed_day": crossed_day}


func set_state(state: Dictionary) -> void:
	if state.get("parents") is Array and state.parents.size() == 2:
		parents = state.parents
	ripe = state.get("ripe", {}) if state.get("ripe") is Dictionary else {}
	crossed_day = int(state.get("crossed_day", -1))


func _ready() -> void:
	super()
	set_process(true)


func _process(delta: float) -> void:
	super(delta)
	_cross_tick -= delta
	if _cross_tick > 0.0:
		return
	_cross_tick = 1.0
	_show_parents()
	_show_seed()
	if ripe.is_empty() and parents[0] != "" and parents[1] != "" and _night() and crossed_day != _today():
		_cross()


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


func _night() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	return weather != null and (int(weather.mode) == 2 or (weather.has_method("is_night_time") and weather.is_night_time()))


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 0


## Flowering plants of the room (Floraison), by species.
func flowering_species() -> Array:
	var out := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.is_inside_tree() and int(RoomState.plant(node).get("stage", 0)) >= 3:
			var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
			if id != "" and id != "hybrid" and not out.has(id):
				out.append(id)
	return out


func set_parent(slot: int, id: String) -> void:
	parents[slot] = id
	if parents[0] == parents[1]:
		parents[1 - slot] = ""
	Sfx.play("sparkle", -10.0, 1.3)
	_show_parents(true)
	_refresh()
	_save()


## The two pollens mingle under the bell: a hybrid seed with a trait.
## Sap infusion: the seed forms now instead of tonight.
func _infuse() -> void:
	var magic := get_node_or_null("/root/NatureMagic")
	if magic == null or float(magic.energy) < SAP_COST or not ripe.is_empty() or crossed_day == _today():
		return
	magic.add_energy(-SAP_COST)
	Sfx.play("harp_lydian", -4.0)
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.glow(self, Color(0.4, 1.0, 0.6), 2.0)
	_cross()
	_refresh()


func _cross() -> void:
	crossed_day = _today()
	var traits := TRAITS.keys()
	ripe = {"a": parents[0], "b": parents[1], "feature": traits[randi() % traits.size()]}
	Sfx.play("harp", -6.0, 0.9)
	var model := _model()
	if model:
		var bell := model.find_child("BellGlow", true, false) as Node3D
		if bell:
			add_child(MagicSparkles.make(Vector3(0.2, 0.25, 0.2), to_local(bell.global_position) + Vector3(0, 0.1, 0), 18))
	_toast(tr("La nuit a mêlé les pollens : une graine hybride rare est prête dans la serre."))
	_save()


func gather() -> void:
	if ripe.is_empty():
		return
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null:
		return
	var a := Catalog.get_item(str(ripe.a))
	var b := Catalog.get_item(str(ripe.b))
	var first := str(a.get("name", ripe.a)).get_slice(" ", 0)
	var second := str(b.get("name", ripe.b)).get_slice(" ", 0).to_lower()
	var feature_id := str(ripe.feature)
	var info := {"a": str(ripe.a), "b": str(ripe.b), "hue": randf(), "name": "%s-%s %s" % [first, second, TRAITS[feature_id].name]}
	match feature_id:
		"variegated":
			info["sat"] = 0.35
			info["val"] = 1.0
			info["glow"] = 0.0
		"glowing":
			info["glow"] = 1.0
		"scented":
			info["glow"] = 0.35
	economy.add_hybrid(info)
	ripe = {}
	Sfx.play("chime", -6.0)
	_toast(tr("Graine hybride récoltée : %s, dans l'inventaire.") % str(info.name))
	_refresh()
	_save()


# ------------------------------------------------------------ visuals ----

## A small glowing likeness of each parent plant on its pedestal.
func _show_parents(force := false) -> void:
	var model := _model()
	if model == null:
		return
	for i in 2:
		var ghost = _ghosts[i]
		var id: String = parents[i]
		if is_instance_valid(ghost) and (force or str(ghost.get_meta("species", "")) != id):
			ghost.queue_free()
			_ghosts[i] = null
		if id == "" or is_instance_valid(_ghosts[i]):
			continue
		var marker := model.find_child("Pedestal_%d" % i, true, false) as Node3D
		var path := ModelLibrary.path_for(id)
		if marker == null or path == "" or not ResourceLoader.exists(path):
			continue
		var plant := (load(path) as PackedScene).instantiate() as Node3D
		plant.set_meta("species", id)
		plant.scale = Vector3.ONE * 0.32
		add_child(plant)
		plant.global_position = marker.global_position
		_ghosts[i] = plant


func _show_seed() -> void:
	var model := _model()
	var glow := model.find_child("BellGlow", true, false) as Node3D if model else null
	if glow:
		glow.visible = not ripe.is_empty()


# -------------------------------------------------------------- panel ----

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
	style.bg_color = Color(0.96, 0.94, 0.86, 0.96)
	style.border_color = Color(0.78, 0.62, 0.3)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(460, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Serre d'hybridation"), 20, Color(0.32, 0.42, 0.26)))
	_body.add_child(_label(tr("Pose deux plantes fleuries différentes sur les socles : la nuit, leurs pollens se mêlent sous la cloche."), 14, Color(0.4, 0.32, 0.22)))
	var flowering := flowering_species()
	for i in 2:
		var row := HFlowContainer.new()
		var current: String = parents[i]
		row.add_child(_label("%s %d : %s" % [tr("Socle"), i + 1, tr(str(Catalog.get_item(current).get("name", "—"))) if current != "" else "—"], 15, Color(0.3, 0.25, 0.18)))
		for id in flowering.slice(0, 8):
			if id == parents[1 - i]:
				continue
			var b := Button.new()
			b.text = tr(str(Catalog.get_item(id).get("name", id)))
			b.toggle_mode = true
			b.button_pressed = id == current
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(set_parent.bind(i, id))
			row.add_child(b)
		_body.add_child(row)
	if flowering.size() < 2:
		_body.add_child(_label(tr("Il faut au moins deux espèces en fleur dans la boutique."), 13, Color(0.6, 0.4, 0.3)))
	if not ripe.is_empty():
		var feature_label := tr(str(TRAITS[str(ripe.feature)].label))
		_body.add_child(_label(tr("Graine prête : %s") % feature_label, 15, Color(0.55, 0.42, 0.1)))
		var gather_button := Button.new()
		gather_button.text = tr("Récolter la graine hybride")
		gather_button.focus_mode = Control.FOCUS_NONE
		gather_button.pressed.connect(gather)
		_body.add_child(gather_button)
	elif parents[0] != "" and parents[1] != "":
		_body.add_child(_label(tr("Les pollens se mêleront cette nuit.") if crossed_day != _today() else tr("Un croisement par nuit : reviens demain soir."), 14, Color(0.4, 0.35, 0.5)))
		if crossed_day != _today():
			var magic := get_node_or_null("/root/NatureMagic")
			var infuse := Button.new()
			infuse.text = tr("Infuser à la sève de l'Arbre-Mère (%d) : la graine tout de suite") % int(SAP_COST)
			infuse.focus_mode = Control.FOCUS_NONE
			infuse.disabled = magic == null or float(magic.energy) < SAP_COST
			infuse.pressed.connect(_infuse)
			_body.add_child(infuse)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _layer.visible = false)
	_body.add_child(close)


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


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

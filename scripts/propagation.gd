extends Node
## Propagation (autoload): cuttings and magic hybridisation, Urban Jungle.
##
## At the potting table (model_prop action "propagate") the player takes a
## cutting from a healthy grown mother plant (Monstera, Pothos, Ficus,
## Calathéa, Sansevieria). The cutting goes into a little vase of water on
## the sill of the sunny window, where its roots grow live. Once rooted it
## is potted (a few coins) and appears next to the table as a young plant
## to keep or sell.
##
## While it roots, a touch of magic picks a rare variant (PlantVariants):
##   Élixir lunaire (Nectar de Fleur de Lune)  -> Lumineuse
##   a raw crystal (from stock, or one standing near the vase) -> Variegata
##   both                                       -> Variegata lunaire
## An Élixir de Pousse Rapide makes the roots grow much faster. Saved in the
## save file ("propagation"): the vases, by zone.

const VASE_SCENE := "res://assets/models/props/propagation_vase.glb"
## Species that take a cutting -> the cutting in the vase.
const CUTTABLE := {"monstera": "CuttingMonstera", "pothos": "CuttingHeart", "macrame": "CuttingHeart", "ficus_lyrata": "CuttingHeart",
	"calathea": "CuttingHeart", "glow_calathea": "CuttingHeart", "sansevieria": "CuttingBlade", "fern": "CuttingFern", "boston_fern": "CuttingFern"}
## A cutting from a hanging macramé pothos grows into a pothos.
const GROWS_INTO := {"macrame": "pothos", "glow_calathea": "calathea"}
const ROOT_SECONDS := 150.0
const MAX_VASES := 4
## Potting a rooted cutting is free: it multiplies the stock.
const POT_PRICE := 0
## The Propagation Bar (walnut console, four vase rings): when it stands in
## the room, the vases sit on it instead of the window sill.
const BAR_SCENE := "/propagation_bar.tscn"
## A rooted cutting sells for this share of the grown plant's price.
const CUTTING_SHARE := 0.35
## A mother plant rests this long before giving another cutting.
const MOTHER_REST := 240.0
const MOON_ELIXIR := "potion_moonflower_nectar"
const GROWTH_ELIXIR := "potion_growth"
const CRYSTAL := "raw_crystal"
const CRYSTAL_IDS := ["raw_crystal", "arcane_crystal_cluster", "crystal_ball"]

## [{zone, species, progress, moon, crystal, growth}]
var vases: Array = []

var _tick := 0.0
var _holder: Node3D
var _builder: Node
var _layer: CanvasLayer
var _panel: PanelContainer
var _body: VBoxContainer
var _table: Node3D


func get_state() -> Dictionary:
	var out := []
	for vase in vases:
		var clean := {}
		for key in vase:
			if not str(key).begins_with("_"):
				clean[key] = vase[key]
		out.append(clean)
	return {"vases": out}


func set_state(state: Dictionary) -> void:
	vases = []
	for vase in state.get("vases", []):
		if vase is Dictionary and CUTTABLE.has(str(vase.get("species", ""))):
			vases.append(vase)
	_rebuild.call_deferred()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	_hook_room()
	var sunny := _sunny()
	for vase in vases:
		if float(vase.progress) < 1.0:
			var rate := (2.5 if vase.get("growth", false) else 1.0) * (1.25 if sunny else 1.0)
			vase.progress = minf(1.0, float(vase.progress) + rate / ROOT_SECONDS)
			if float(vase.progress) >= 1.0 and vase.zone == _zone():
				_toast(tr("Une bouture de %s a des racines : elle peut être mise en pot !") % _species_name(vase.species))
				Sfx.play("chime", -10.0)
	_update_visuals()
	if _panel and _panel.visible:
		_refresh()


# ------------------------------------------------------------ the table ----

## The potting table was clicked: the propagation panel.
func open_table(table: Node3D) -> void:
	_table = table
	_ensure_panel()
	_refresh()
	_panel.visible = true


func _mothers() -> Array:
	var out := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not node.is_inside_tree() or not Catalog.is_plant(node):
			continue
		var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
		if not CUTTABLE.has(id):
			continue
		out.append(node)
	return out


func _mother_ready(plant: Node3D) -> String:
	var state := RoomState.plant(plant)
	if int(state.get("stage", 2)) < 2:
		return tr("trop jeune")
	if float(state.get("health", 1.0)) < 0.7:
		return tr("pas en assez bonne santé")
	if Time.get_ticks_msec() < int(plant.get_meta("cutting_rest_until", 0)):
		return tr("se repose")
	return ""


func _take_cutting(plant: Node3D) -> void:
	if not is_instance_valid(plant) or _mother_ready(plant) != "" or _zone_vases().size() >= MAX_VASES:
		return
	var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
	plant.set_meta("cutting_rest_until", Time.get_ticks_msec() + int(MOTHER_REST * 1000.0))
	var state := RoomState.plant(plant)
	state.growth = maxf(0.0, float(state.get("growth", 0.0)) - 0.3)
	vases.append({"zone": _zone(), "species": id, "progress": 0.0, "moon": false, "crystal": false, "growth": false})
	Sfx.play("sparkle", -10.0, 1.4)
	_snip(plant)
	var where := tr("Bouture de %s posée dans un vase du présentoir de bouturage.") if _bar() else tr("Bouture de %s posée dans un vase, sur le rebord de la fenêtre ensoleillée.")
	_toast(where % _species_name(id))
	_rebuild()
	_refresh()
	_save()


## A little pop of leaves on the mother plant.
func _snip(plant: Node3D) -> void:
	var base := plant.scale
	var tween := plant.create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(plant, "scale", base * 0.93, 0.1)
	tween.tween_property(plant, "scale", base, 0.25)


# ------------------------------------------------------- vase care -----

func _give(vase: Dictionary, what: String) -> void:
	var economy := get_tree().get_first_node_in_group("economy")
	match what:
		"moon":
			if not _use_stock(MOON_ELIXIR):
				return
			vase.moon = true
			_toast(tr("Élixir lunaire versé : les feuilles commencent à luire…"))
		"growth":
			if not _use_stock(GROWTH_ELIXIR):
				return
			vase.growth = true
			_toast(tr("Élixir de pousse : les racines filent !"))
		"crystal":
			if not _crystal_near(vase) and not _use_stock(CRYSTAL):
				return
			vase.crystal = true
			_toast(tr("Un cristal veille sur la bouture : des panachures apparaissent…"))
	if economy:
		economy.stock_changed.emit()
	Sfx.play("sparkle", -6.0, 1.2)
	_rebuild()
	_refresh()
	_save()


func _use_stock(id: String) -> bool:
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null:
		return false
	if economy.sandbox:
		return true
	if economy.stock_of(id) <= 0:
		_toast(tr("Il te faut : %s (au marché).") % tr(str(Catalog.get_item(id).get("name", id))))
		return false
	economy.stock[id] = economy.stock_of(id) - 1
	return true


## A crystal standing within reach of the vase works as well as one from stock.
func _crystal_near(vase: Dictionary) -> bool:
	var node := vase.get("_node") as Node3D
	if node == null or not is_instance_valid(node):
		return false
	for object in get_tree().get_nodes_in_group("draggable"):
		if object is Node3D and CRYSTAL_IDS.has(str(Catalog.by_scene(object.scene_file_path).get("id", ""))):
			if object.global_position.distance_to(node.global_position) < 2.5:
				return true
	return false


## The rooted cutting goes into a pot and comes out next to the table.
func _pot(vase: Dictionary) -> void:
	if float(vase.progress) < 1.0:
		return
	var economy := get_tree().get_first_node_in_group("economy")
	if economy and not economy.spend(POT_PRICE, tr("Pas assez d'argent pour le pot")):
		return
	var species: String = GROWS_INTO.get(vase.species, vase.species)
	var variant := PlantVariants.from_care(bool(vase.get("moon", false)), bool(vase.get("crystal", false)))
	var plant := _plant_out(species, variant)
	if plant == null:
		if economy:
			economy.add_money(POT_PRICE)
		_toast(tr("Pas de place libre près de la table pour la nouvelle plante."))
		return
	vases.erase(vase)
	var name := _species_name(species) + ("" if variant == "" else " " + PlantVariants.label(variant))
	_toast(tr("Nouvelle plante : %s !") % name)
	Sfx.play("chime", -6.0)
	EventBus.plant_propagated.emit(plant, species, variant)
	_rebuild()
	_refresh()
	_save()


func _cutting_price(vase: Dictionary) -> int:
	var species: String = GROWS_INTO.get(vase.species, vase.species)
	var variant := PlantVariants.from_care(bool(vase.get("moon", false)), bool(vase.get("crystal", false)))
	var price := float(Catalog.get_item(species).get("price", 30)) * CUTTING_SHARE
	if variant != "":
		price *= 1.0 + float(PlantVariants.VARIANTS[variant].value)
	return maxi(5, roundi(price))


## A rooted cutting sold as it is, in its little vase of water.
func _sell_cutting(vase: Dictionary) -> void:
	if float(vase.progress) < 1.0:
		return
	var price := _cutting_price(vase)
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(price)
	EventBus.sale_made.emit(price)
	vases.erase(vase)
	Sfx.play("coin", -4.0)
	_toast(tr("Bouture racinée vendue : +%d $") % price)
	_rebuild()
	_refresh()
	_save()


func _plant_out(species: String, variant: String) -> Node3D:
	var item := Catalog.get_item(species)
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if item.is_empty() or controller == null:
		return null
	var plant := (load(str(item.scene)) as PackedScene).instantiate() as Node3D
	var parent: Node = controller.plant_parent if controller.plant_parent else controller
	parent.add_child(plant)
	var anchor: Node3D = _table if is_instance_valid(_table) else _bar()
	var centre: Vector3 = anchor.global_position if anchor else Vector3.ZERO
	var spot := Vector3.INF
	for ring in [1.0, 1.4, 1.9, 2.5]:
		for k in 12:
			var a := TAU * k / 12.0
			var probe: Vector3 = centre + Vector3(cos(a), 0, sin(a)) * ring
			var at: Vector3 = controller._snap_floor_object(plant, probe)
			if controller._is_free(plant, at, [] as Array[Node3D]):
				spot = at
				break
		if spot != Vector3.INF:
			break
	if spot == Vector3.INF:
		plant.queue_free()
		return null
	plant.global_position = spot
	RoomState.mark_new(plant)
	var state := RoomState.plant(plant)
	state.stage = 1
	state.health = 0.95
	if variant != "":
		state.variant = variant
		state.value_bonus = float(PlantVariants.VARIANTS[variant].value)
	EventBus.object_placed.emit(plant)
	PlantVariants.apply.call_deferred(plant)
	var grow := plant.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	plant.scale = Vector3.ONE * 0.05
	grow.tween_property(plant, "scale", Vector3.ONE, 0.9)
	controller.layout_changed.emit()
	return plant


# --------------------------------------------------------- the vases ----

func _hook_room() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var builder := scene.find_child("RoomBuilder", true, false)
	if builder != _builder:
		_builder = builder
		if _builder and _builder.has_signal("room_changed"):
			_builder.room_changed.connect(_rebuild)
		_rebuild()


func _zone() -> String:
	var save := get_tree().get_first_node_in_group("room_save")
	return str(save.current_zone) if save else "loft"


func _zone_vases() -> Array:
	return vases.filter(func(v): return str(v.get("zone", "loft")) == _zone())


func _sunny() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	return weather != null and weather.mode == weather.Mode.DAY and not weather.is_night_time()


func _bar() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.is_inside_tree() and node.scene_file_path.ends_with(BAR_SCENE):
			return node
	return null


## The vases in the brass rings of the Propagation Bar, else on the sill
## of the sunny window (left wall first).
func _rebuild() -> void:
	if is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null
	var bar := _bar()
	if bar and bar.has_node("Model"):
		_holder = Node3D.new()
		_holder.name = "PropagationVases"
		bar.add_child(_holder)
		var k := 0
		for vase in _zone_vases():
			var slot := bar.get_node("Model").find_child("Slot_%d" % k, true, false) as Node3D
			var origin: Vector3 = slot.global_position if slot else bar.global_transform * Vector3(-0.33 + k * 0.22, 0.83, 0.02)
			var node := _make_vase(vase, Transform3D())
			node.global_transform = Transform3D(bar.global_basis.orthonormalized(), origin)
			vase["_node"] = node
			k += 1
		_update_visuals()
		return
	if _builder == null or not is_instance_valid(_builder) or _builder.windows.is_empty():
		return
	var window: Dictionary = _builder.windows[0]
	for w in _builder.windows:
		if int(w.wall) == 1:
			window = w
			break
	_holder = Node3D.new()
	_holder.name = "PropagationVases"
	_builder.add_child(_holder)
	_builder._tag(_holder, [int(window.wall)])
	var inward: Vector3 = window.basis.z
	var sill_y: float = _builder.WINDOW_BOTTOM if not window.get("panel", false) else 0.4
	var i := 0
	for vase in _zone_vases():
		var spot: Vector3 = Vector3(window.center.x, sill_y, window.center.z) + inward * 0.12 + window.basis.x * (-0.65 + i * 0.28)
		vase["_node"] = _make_vase(vase, Transform3D(window.basis, spot))
		i += 1
	_update_visuals()


func _make_vase(vase: Dictionary, where: Transform3D) -> Node3D:
	var body := StaticBody3D.new()
	body.set_script(preload("res://scripts/objects/propagation_vase.gd"))
	body.collision_layer = 2
	body.collision_mask = 0
	body.set_meta("vase", vase)
	_holder.add_child(body)
	body.transform = where
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.14, 0.3, 0.14)
	shape.shape = box
	shape.position.y = 0.15
	body.add_child(shape)
	if ResourceLoader.exists(VASE_SCENE):
		var model := (load(VASE_SCENE) as PackedScene).instantiate() as Node3D
		model.name = "Model"
		body.add_child(model)
		for cutting in ["CuttingHeart", "CuttingMonstera", "CuttingBlade", "CuttingFern"]:
			var node := model.find_child(cutting, true, false) as Node3D
			if node:
				node.visible = cutting == CUTTABLE.get(vase.species, "CuttingHeart")
		var variant := PlantVariants.from_care(bool(vase.get("moon", false)), bool(vase.get("crystal", false)))
		if variant != "":
			PlantVariants.paint(model, variant)
	var label := Label3D.new()
	label.name = "Progress"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 28
	label.outline_size = 8
	label.pixel_size = 0.004
	label.position.y = 0.36
	label.no_depth_test = true
	body.add_child(label)
	return body


func _update_visuals() -> void:
	for vase in _zone_vases():
		var node := vase.get("_node") as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var roots := node.find_child("Roots", true, false) as Node3D
		var p := float(vase.progress)
		if roots:
			roots.scale = Vector3.ONE * lerpf(0.1, 1.7, p)
		var label := node.get_node_or_null("Progress") as Label3D
		if label:
			label.text = tr("Prête !") if p >= 1.0 else "%d %%" % roundi(p * 100.0)
			label.modulate = Color(0.55, 1.0, 0.6) if p >= 1.0 else Color(1, 1, 1, 0.85)


## A vase was clicked: the same panel.
func open_vase(_vase_node: Node3D) -> void:
	_ensure_panel()
	_refresh()
	_panel.visible = true


# ------------------------------------------------------------- the panel ----

func _ensure_panel() -> void:
	if _panel and is_instance_valid(_panel):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(470, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.93, 0.86, 0.97)
	style.border_color = Color(0.45, 0.58, 0.4)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	scroll.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	var header := HBoxContainer.new()
	header.add_child(_label(tr("Table de bouturage"), 21, Color(0.3, 0.45, 0.28), true))
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	_body.add_child(header)
	_body.add_child(_label(tr("Prélève une bouture sur une plante mère en pleine forme, puis laisse-la s'enraciner dans l'eau, au soleil."), 14, Color(0.4, 0.3, 0.2)))
	_body.add_child(_label(tr("Plantes mères"), 17, Color(0.36, 0.25, 0.17)))
	var full := _zone_vases().size() >= MAX_VASES
	var mothers := _mothers()
	if mothers.is_empty():
		_body.add_child(_label(tr("Aucune Monstera, Pothos, Ficus, Calathéa ou Sansevieria dans la boutique."), 14, Color(0.55, 0.4, 0.3)))
	for plant in mothers.slice(0, 6):
		var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
		var why := _mother_ready(plant)
		var health := roundi(float(RoomState.plant(plant).get("health", 1.0)) * 100.0)
		var text := "%s · %s %d %%" % [_species_name(id), tr("santé"), health]
		var button := _button(tr("Prélever une bouture") if why == "" else why, _take_cutting.bind(plant), why != "" or full)
		_row(text, [button])
	if full:
		_body.add_child(_label(tr("Tous les vases sont occupés : %d au maximum.") % MAX_VASES, 13, Color(0.6, 0.4, 0.3)))
	_body.add_child(_label(tr("Boutures sur le rebord de la fenêtre"), 17, Color(0.36, 0.25, 0.17)))
	var list := _zone_vases()
	if list.is_empty():
		_body.add_child(_label(tr("Aucune bouture pour l'instant."), 14, Color(0.55, 0.4, 0.3)))
	var economy := get_tree().get_first_node_in_group("economy")
	for vase in list:
		var p := float(vase.progress)
		var touches := []
		if vase.get("moon", false):
			touches.append(tr("élixir lunaire"))
		if vase.get("crystal", false):
			touches.append(tr("cristal"))
		if vase.get("growth", false):
			touches.append(tr("pousse rapide"))
		var variant := PlantVariants.from_care(bool(vase.get("moon", false)), bool(vase.get("crystal", false)))
		var text := "%s · %s %d %%" % [_species_name(vase.species), tr("racines"), roundi(p * 100.0)]
		if variant != "":
			text += "  →  " + PlantVariants.label(variant)
		if not touches.is_empty():
			text += "\n(" + ", ".join(touches) + ")"
		var stock := func(id): return economy.stock_of(id) if economy else 0
		var buttons := [
			_button(tr("Élixir lunaire (%d)") % stock.call(MOON_ELIXIR), _give.bind(vase, "moon"), vase.get("moon", false) or p >= 1.0),
			_button(tr("Cristal (%d)") % stock.call(CRYSTAL) if not _crystal_near(vase) else tr("Cristal proche"), _give.bind(vase, "crystal"), vase.get("crystal", false) or p >= 1.0),
			_button(tr("Pousse (%d)") % stock.call(GROWTH_ELIXIR), _give.bind(vase, "growth"), vase.get("growth", false) or p >= 1.0),
			_button(tr("Rempoter (gratuit)"), _pot.bind(vase), p < 1.0),
			_button(tr("Vendre · +%d $") % _cutting_price(vase), _sell_cutting.bind(vase), p < 1.0),
		]
		_row(text, buttons)
	_body.add_child(_label(tr("Recettes magiques"), 17, Color(0.36, 0.25, 0.17)))
	_body.add_child(_label(tr("• Élixir lunaire → variante Lumineuse (feuilles bioluminescentes)\n• Cristal brut (du stock, ou posé près du vase) → Variegata\n• Les deux → Variegata lunaire, la plus rare\n• Élixir de pousse rapide → racines bien plus vite"), 13, Color(0.4, 0.3, 0.2)))


func _row(text: String, buttons: Array) -> void:
	var box := VBoxContainer.new()
	box.add_child(_label(text, 15, Color(0.25, 0.2, 0.15)))
	var line := HFlowContainer.new()
	for button in buttons:
		line.add_child(button)
	box.add_child(line)
	_body.add_child(box)
	_body.add_child(HSeparator.new())


func _label(text: String, size: int, color: Color, expand := false) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 300 if not expand else 0
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(text: String, action: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 32)
	button.pressed.connect(action)
	return button


# ---------------------------------------------------------------- misc ----

func _species_name(id: String) -> String:
	return tr(str(Catalog.get_item(id).get("name", id)))


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

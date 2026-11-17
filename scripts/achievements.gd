extends Node
## Three small goals with a "Succès" button in the top bar, a panel showing
## progress, and a banner with a chime when one is reached.

signal unlocked(id: String)

const GOALS := [
	{"id": "green_thumb", "name": "Main Verte", "description": "Avoir placé 5 plantes."},
	{"id": "high_roller", "name": "Plein aux as", "description": "Accumuler 1 000 $."},
	{"id": "botanist", "name": "Botaniste", "description": "Visiter la Serre ou le Balcon."},
	{"id": "first_hybrid", "name": "Apprenti hybrideur", "description": "Créer une plante hybride à la table de botaniste."},
	{"id": "hybrid_master", "name": "Maître hybrideur", "description": "Créer 5 plantes hybrides."},
	{"id": "collector", "name": "Collectionneur", "description": "Découvrir 10 espèces dans l'encyclopédie."},
	{"id": "encyclopedist", "name": "Encyclopédiste", "description": "Découvrir toutes les espèces."},
]
const COLLECTOR_GOAL := 10
const PLANTS_GOAL := 5
const MONEY_GOAL := 1000
const HYBRID_GOAL := 5

@export var controller: Node3D
@export var economy: Node
@export var room_save: Node
## The economy bar: the button goes in its top row, the panel on top of it.
@export var economy_ui: Control
@export var sound: AudioStream

var done := {}
## Plants put down so far (each plant counts once).
var plants_placed := 0
## Hybrids made so far: [{"name", "a", "b", "hue"}], oldest first.
var hybrids: Array = []

var _button: Button
var _panel: PanelContainer
var _rows: VBoxContainer
var _banner: PanelContainer
var _banner_label: Label
var _player: AudioStreamPlayer


func _ready() -> void:
	add_to_group("achievements")
	_player = AudioStreamPlayer.new()
	_player.stream = sound
	add_child(_player)
	_build_ui.call_deferred()
	if controller:
		controller.object_dropped.connect(_on_dropped)
	EventBus.hybrid_created.connect(_on_hybrid)
	if economy:
		economy.money_changed.connect(func(_a, _d): check())
	if room_save:
		room_save.zones_unlocked_changed.connect(check)
		room_save.zone_changed.connect(func(_z): check())


func get_state() -> Dictionary:
	return {"unlocked": done.keys(), "plants_placed": plants_placed, "hybrids": hybrids.duplicate(true)}


func set_state(state: Dictionary) -> void:
	done.clear()
	for id in state.get("unlocked", []):
		done[str(id)] = true
	plants_placed = int(state.get("plants_placed", 0))
	hybrids = state.get("hybrids", []) if state.get("hybrids") is Array else []
	_refresh()


## Checks every goal; plants already in the room count too.
func check() -> void:
	plants_placed = maxi(plants_placed, _plants_in_room())
	if plants_placed >= PLANTS_GOAL:
		_unlock("green_thumb")
	if economy and economy.money >= MONEY_GOAL:
		_unlock("high_roller")
	if room_save and (room_save.has_visited("greenhouse") or room_save.has_visited("rooftop")):
		_unlock("botanist")
	if hybrids.size() >= 1:
		_unlock("first_hybrid")
	if hybrids.size() >= HYBRID_GOAL:
		_unlock("hybrid_master")
	var book := get_tree().get_first_node_in_group("encyclopedia")
	if book:
		if book.discovered_count() >= COLLECTOR_GOAL:
			_unlock("collector")
		if book.discovered_count() >= book.all_species().size():
			_unlock("encyclopedist")
	_refresh()


func progress_text(id: String) -> String:
	match id:
		"green_thumb":
			return "%d / %d plantes" % [mini(plants_placed, PLANTS_GOAL), PLANTS_GOAL]
		"high_roller":
			return "%d / %d $" % [mini(economy.money if economy else 0, MONEY_GOAL), MONEY_GOAL]
		"botanist":
			return "1 / 1 zone" if done.has("botanist") else "0 / 1 zone"
		"first_hybrid":
			return "%d / 1 hybride" % mini(hybrids.size(), 1)
		"hybrid_master":
			return "%d / %d hybrides" % [mini(hybrids.size(), HYBRID_GOAL), HYBRID_GOAL]
		"collector", "encyclopedist":
			var book := get_tree().get_first_node_in_group("encyclopedia")
			var found: int = book.discovered_count() if book else 0
			var goal: int = COLLECTOR_GOAL if id == "collector" else (book.all_species().size() if book else 16)
			return tr("%d / %d espèces") % [mini(found, goal), goal]
	return ""


func _on_dropped(object: Node) -> void:
	if Catalog.is_plant(object) and not object.has_meta("_counted"):
		object.set_meta("_counted", true)
		plants_placed += 1
	check()


func _on_hybrid(_plant: Node3D, info: Dictionary) -> void:
	hybrids.append(info.duplicate())
	check()


func _plants_in_room() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if Catalog.is_plant(node):
			count += 1
	return count


func _unlock(id: String) -> void:
	if done.has(id):
		return
	done[id] = true
	unlocked.emit(id)
	for goal in GOALS:
		if goal.id == id:
			_show_banner(goal.name)
	if sound:
		_player.volume_db = -4.0 + GameSettings.effects_db()
		_player.play()


func _show_banner(goal_name: String) -> void:
	if _banner == null:
		return
	_banner_label.text = tr("Succès débloqué : %s") % goal_name
	_banner.reset_size()
	_banner.position = Vector2((economy_ui.size.x - _banner.size.x) * 0.5, -80)
	_banner.visible = true
	var tween := _banner.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner, "position:y", 130.0, 0.45)
	tween.tween_interval(2.6)
	tween.tween_property(_banner, "position:y", -80.0, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): _banner.visible = false)


func _refresh() -> void:
	if _button == null:
		return
	_button.text = tr("Succès %d/%d") % [done.size(), GOALS.size()]
	for child in _rows.get_children():
		child.queue_free()
	for goal in GOALS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var mark := Label.new()
		mark.text = "✓" if done.has(goal.id) else "○"
		mark.custom_minimum_size = Vector2(24, 0)
		mark.add_theme_font_size_override("font_size", 22)
		mark.add_theme_color_override("font_color", Color(0.35, 0.6, 0.35) if done.has(goal.id) else Color(0.6, 0.55, 0.5))
		row.add_child(mark)
		var text := Label.new()
		text.text = "%s\n%s  ·  %s" % [goal.name, goal.description, progress_text(goal.id)]
		text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		row.add_child(text)
		_rows.add_child(row)


func _build_ui() -> void:
	if economy_ui == null:
		return
	_button = Button.new()
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(0, 34)
	_button.pressed.connect(func(): _panel.visible = not _panel.visible)
	if economy_ui.top_bar:
		economy_ui.top_bar.add_child(_button)
		economy_ui.top_bar.move_child(_button, 3)

	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Succès"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	column.add_child(_rows)
	_panel.add_child(column)
	economy_ui.add_child(_panel)

	_banner = PanelContainer.new()
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.98, 0.86, 0.5, 0.97)
	style.border_color = Color(0.8, 0.6, 0.25)
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0.35, 0.25, 0.1, 0.3)
	style.shadow_size = 10
	_banner.add_theme_stylebox_override("panel", style)
	_banner_label = Label.new()
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_label.add_theme_color_override("font_color", Color(0.4, 0.27, 0.1))
	_banner.add_child(_banner_label)
	economy_ui.add_child(_banner)
	check()

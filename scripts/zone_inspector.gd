extends Control
## Two buttons in the top bar:
##   Vue libre   toggles the free / orbital camera (right-drag to turn all
##               the way round, middle-drag or WASD to move, wheel to zoom)
##   Inspecteur  a side panel showing at a glance where the customer is and
##               what they need next, the VIP, the wizard, the workbench,
##               with a "Voir" button that flies the camera to each place.
## Refreshed once a second, only while the panel is open.

@export var economy_ui: Control

var _panel: PanelContainer
var _rows: VBoxContainer
var _timer: Timer
var _free: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_refresh)
	add_child(_timer)
	_add_buttons.call_deferred()


func _add_buttons() -> void:
	if economy_ui == null or economy_ui.get("top_bar") == null:
		return
	_free = Button.new()
	_free.text = tr("Vue libre")
	_free.toggle_mode = true
	_free.focus_mode = Control.FOCUS_NONE
	_free.toggled.connect(_toggle_free)
	economy_ui.top_bar.add_child(_free)
	var inspector := Button.new()
	inspector.text = tr("Inspecteur")
	inspector.focus_mode = Control.FOCUS_NONE
	inspector.pressed.connect(toggle)
	economy_ui.top_bar.add_child(inspector)


func _camera() -> Camera3D:
	return get_viewport().get_camera_3d()


func _toggle_free(on: bool) -> void:
	var camera := _camera()
	if camera and camera.has_method("set_free_view"):
		camera.set_free_view(on)
	if economy_ui:
		economy_ui.show_message(tr("Vue libre : clic droit glissé pour tourner, clic molette ou ZQSD pour se déplacer, molette pour zoomer.") if on else tr("Vue normale"))


func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_refresh()
		_timer.start()
	else:
		_timer.stop()


func _find(suffix: String) -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with(suffix):
			return node
	return null


func _refresh() -> void:
	for child in _rows.get_children():
		child.queue_free()
	var customers := get_tree().get_first_node_in_group("counter_customers")
	var status: Dictionary = customers.status() if customers else {}
	if status.is_empty():
		_row(tr("Client"), tr("Personne pour l'instant, le prochain arrive bientôt."), null)
	else:
		var where: String = {"lounge": tr("au salon"), "wizard": tr("chez le Sorcier"), "counter": tr("au comptoir")}.get(status.where, "")
		_row(tr("Client"), "%s · %s\n%s" % [tr(status.who), where, status.step], status.get("node"), true)
	var vip := get_tree().get_first_node_in_group("vip_orders")
	if vip and not vip.active.is_empty():
		_row("VIP", "%s · %d:%02d" % [vip.active.person, int(vip.active.left) / 60, int(vip.active.left) % 60], vip.get("_vip"), true)
	var wizard := get_tree().get_first_node_in_group("elite_wizard")
	var station := _find("wizard_station.tscn")
	_row(tr("Sorcier Élite"), tr("Boutique d'ingrédients, de graines et d'essences") if station else tr("Comptoir à poser (Structures)"), station)
	var bench := _find("botanist_table.tscn")
	var vials := 0
	if customers:
		for id in customers.prepared:
			vials += int(customers.prepared[id])
	_row(tr("Établi"), (tr("Fioles prêtes : %d") % vials) if bench else tr("À poser (Structures)"), bench, bench == null)
	_row(tr("Comptoir d'Inès"), tr("Ventes et clients ordinaires"), _find("/desk.tscn"))
	_row(tr("Bureau de Bernard"), tr("Tableau de bord et ressources humaines"), (_find("director_office.tscn") if _find("director_office.tscn") else _find("manager_desk.tscn")))
	_row(tr("Coin salon"), tr("Les clients y attendent leur tour"), _find("lounge.tscn"))


func _row(title: String, text: String, target, highlight := false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = "%s\n%s" % [title, text]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(230, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.6, 0.3, 0.15) if highlight else Color(0.36, 0.25, 0.17))
	row.add_child(label)
	var go := Button.new()
	go.text = tr("Voir")
	go.focus_mode = Control.FOCUS_NONE
	go.disabled = not (target is Node3D and is_instance_valid(target))
	if not go.disabled:
		go.pressed.connect(_look_at.bind(target))
	row.add_child(go)
	_rows.add_child(row)
	_rows.add_child(HSeparator.new())


func _look_at(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var camera := _camera()
	if camera and camera.has_method("focus_on"):
		camera.focus_on("inspector", target.global_position + Vector3(0, 0.7, 0), 3.6)
		var staff := get_tree().get_first_node_in_group("staff")
		if staff and staff.get("_overview"):
			staff.get("_overview").visible = true


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -320
	_panel.offset_right = -12
	_panel.offset_top = 110
	_panel.custom_minimum_size = Vector2(300, 0)
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Inspecteur de zones"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle)
	header.add_child(close)
	column.add_child(header)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	column.add_child(_rows)

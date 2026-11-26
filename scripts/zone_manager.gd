extends Control
## ZoneManager: the shop's layout and the moves between its zones. Every
## zone in data/rooms.json has a role:
##   office    Bureau d'accueil: clients come here to sign contracts
##   nursery   Pépinière: grow, care for and stage the stock of plants
##   client    a client's room (loft, living room, balcony, patio), opened
##             by a signed contract and decorated as a job site
## The bar at the top right jumps between the office, the nursery and the
## open job sites (with a fade), hands over the job site you're in, and ends
## the working day. The day, the time and the day's event sit under it.

@export var room_save: Node
@export var economy_ui: Control
@export var visitors: Node
@export var event_manager: Node
@export var dialogues: Node

var _buttons := {}
var _site_button: Button
var _deliver_button: Button
var _day_label: Label
var _site_index := 0
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	if room_save:
		room_save.zone_changed.connect(func(_z): _refresh())
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(_code: String): _refresh.call_deferred())
	if visitors:
		visitors.order_changed.connect(_refresh)
	_refresh.call_deferred()


func role_of(zone_id: String) -> String:
	return str(room_save.zone_info(zone_id).get("role", "")) if room_save else ""


func zones_with_role(role: String) -> Array:
	var found := []
	if room_save:
		for zone_id in room_save.zone_order:
			if role_of(zone_id) == role:
				found.append(zone_id)
	return found


## Fades over to a zone (through the map's travel, footsteps included).
func go(zone_id: String) -> void:
	if room_save == null or zone_id == room_save.current_zone:
		return
	if economy_ui and economy_ui.has_method("_travel"):
		economy_ui._travel(zone_id)
	else:
		room_save.switch_zone(zone_id)


func go_role(role: String) -> void:
	var zones := zones_with_role(role)
	if not zones.is_empty():
		go(zones[0])


## The job sites in turn.
func _go_site() -> void:
	# The sites under contract first, then every other job site: all of them
	# can be visited, in turn.
	var sites := _sites()
	for zone_id in zones_with_role("client"):
		if not sites.has(zone_id):
			sites.append(zone_id)
	if sites.is_empty():
		return
	# The next site after the one you're in (the first one from elsewhere).
	var here := sites.find(room_save.current_zone)
	_site_index = (here + 1) % sites.size() if here >= 0 else 0
	go(sites[_site_index])


func _sites() -> Array:
	var sites := []
	if visitors:
		for contract in visitors.contracts:
			sites.append(contract.room)
	return sites


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		if event_manager and _day_label:
			var phase := AmbienceDirector.phase_name(get_tree().get_first_node_in_group("weather"))
			# Phase 7 bookmark ribbon: one short line; the clock and the day's
			# event go to the tooltip.
			_day_label.text = tr("Jour %d") % int(event_manager.day) + " · " + tr(event_manager.season_name()) + ((" · " + tr(phase)) if phase != "" else "")
			_day_label.tooltip_text = event_manager.day_label()


# --------------------------------------------------------------- delivery ----

func _ask_delivery() -> void:
	var contract: Dictionary = visitors.contract_for_zone(room_save.current_zone) if visitors else {}
	if contract.is_empty() or dialogues == null:
		return
	var accuracy: float = OrderManager.evaluate(OrderManager.as_order(contract), get_tree(), visitors.weather, visitors.style).accuracy
	dialogues.tell_key(contract.person, "deliver_ready", {"name": contract.person.get("name", ""), "accuracy": OrderManager.percent(accuracy)}, [
		["Pas encore", Callable()],
		["Livrer le projet", _deliver.bind(contract)],
	])


func _deliver(contract: Dictionary) -> void:
	var outcome: Dictionary = visitors.deliver(contract)
	if economy_ui:
		economy_ui.show_message(tr("Projet livré à %s : %s, %s · +%d $") % [
			contract.person.get("name", ""), OrderManager.percent(float(outcome.accuracy)), "★".repeat(int(outcome.stars)), int(outcome.money)])
	_refresh()


# ------------------------------------------------------------------- UI ----

func _refresh() -> void:
	if room_save == null or _buttons.is_empty():
		return
	var role := role_of(room_save.current_zone)
	for key in _buttons:
		_buttons[key].disabled = key == role
	var sites := _sites()
	_site_button.text = tr("Chantiers (%d)") % sites.size() if not sites.is_empty() else "Chantiers"
	_site_button.disabled = false
	var here: Dictionary = visitors.contract_for_zone(room_save.current_zone) if visitors else {}
	_deliver_button.visible = not here.is_empty()
	if not here.is_empty():
		_deliver_button.text = tr("Livrer à %s") % here.person.get("name", "")


func _build() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	column.offset_right = -118
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.add_to_group("hud_top_band")
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	for entry in [["office", "Bureau"], ["balcony", "Balcon"], ["nursery", "Pépinière"]]:
		var button := _button(entry[1])
		button.pressed.connect(go_role.bind(entry[0]))
		row.add_child(button)
		_buttons[entry[0]] = button
	_site_button = _button("Chantiers")
	_site_button.pressed.connect(_go_site)
	# The client-loft job sites are no longer part of the map or the HUD.
	_site_button.visible = false
	row.add_child(_site_button)
	# The Tools drawer: secondary buttons moved out of the top bar.
	var tools := _button("Outils ☰")
	tools.pressed.connect(func():
		if economy_ui and economy_ui.has_method("toggle_tools"):
			economy_ui.toggle_tools(tools))
	row.add_child(tools)

	var day_row := HBoxContainer.new()
	day_row.add_theme_constant_override("separation", 12)
	day_row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(day_row)
	# The day line in its own framed chip, sized to its text (it can never
	# spill out of it) and kept 12 px from the "Finir la journée" button.
	var chip := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	# A sage bookmark ribbon with an antique brass edge.
	frame.bg_color = Color("#3E6B48")
	frame.border_color = Color("#B5894C")
	frame.set_border_width_all(2)
	frame.corner_radius_bottom_left = 12
	frame.corner_radius_bottom_right = 12
	frame.content_margin_left = 10
	frame.content_margin_right = 10
	frame.content_margin_top = 4
	frame.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", frame)
	# The sage ribbon keeps its colour (BotanicalUI turns dark boxes to parchment).
	chip.set_meta("no_parchment", true)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.custom_minimum_size = Vector2(0, 30)
	day_row.add_child(chip)
	_day_label = Label.new()
	_day_label.add_theme_font_size_override("font_size", 13)
	_day_label.add_theme_color_override("font_color", Color("#F6EFE2"))
	_day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_day_label.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.add_child(_day_label)
	_deliver_button = _button("Livrer")
	_deliver_button.visible = false
	_deliver_button.pressed.connect(_ask_delivery)
	day_row.add_child(_deliver_button)
	var end_day := _button("Finir la journée")
	end_day.pressed.connect(func(): event_manager.end_day())
	day_row.add_child(end_day)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 30)
	return button

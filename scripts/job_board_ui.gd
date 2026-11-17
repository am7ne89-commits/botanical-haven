extends Control
## The job board's panel (opened by clicking the cork board): the offers
## pinned today, each with its room, style, requirements, budget, fee and
## deadline and an "Accepter" button, and the contracts in progress with
## how far along they are.

@export var visitors: Node
@export var room_save: Node
@export var weather: Node
@export var style: Node

var _panel: PanelContainer
var _list: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_panel.visible = false
	EventBus.interaction.connect(_on_interaction)


func _on_interaction(_object: Node3D, action: String) -> void:
	if action == "job_board":
		open()


func open() -> void:
	_refresh()
	_panel.visible = true


func close() -> void:
	_panel.visible = false


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	if visitors == null:
		return
	_list.add_child(_heading("Offres du jour"))
	if visitors.board_offers.is_empty():
		_list.add_child(_text("Plus d'offre affichée aujourd'hui. De nouvelles annonces arrivent demain matin."))
	for offer in visitors.board_offers:
		_list.add_child(_offer_card(offer))
	_list.add_child(_heading("Contrats en cours"))
	if visitors.contracts.is_empty():
		_list.add_child(_text("Aucun contrat en cours."))
	for contract in visitors.contracts:
		_list.add_child(_text(tr("•  %s · %s · à livrer au plus tard le jour %d") % [
			contract.person.get("name", "?"), _zone_name(contract.room), int(contract.get("due_day", 1))]))
	# Timed challenges pinned on the board.
	var challenges := get_tree().get_first_node_in_group("challenges")
	if challenges == null:
		return
	_list.add_child(_heading("Défis chronométrés"))
	if not challenges.active.is_empty():
		_list.add_child(_text(tr("En cours : %s (%d / %d)") % [tr(challenges.active.text), int(challenges.active.progress), int(challenges.active.n)]))
	if challenges.offers.is_empty():
		_list.add_child(_text("Plus de défi aujourd'hui."))
	for challenge in challenges.offers:
		_list.add_child(_challenge_card(challenges, challenge))


func _offer_card(offer: Dictionary) -> Control:
	var card := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var title := Label.new()
	title.text = "%s%s · %s · style %s" % ["★ " if offer.get("vip", false) else "", offer.person.get("name", "?"), _zone_name(offer.room), offer.style]
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(title)
	column.add_child(_text("« %s »" % tr(offer.text)))
	column.add_child(_text(tr("Budget matériel %d $ · Honoraires %d $ · +%d ★ · %d jour(s)") % [offer.budget, offer.money, offer.reputation, offer.days]))
	var accept := Button.new()
	accept.text = "Accepter"
	accept.focus_mode = Control.FOCUS_NONE
	accept.custom_minimum_size = Vector2(110, 40)
	accept.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accept.disabled = visitors.contracts.size() >= OrderManager.MAX_CONTRACTS or not visitors.contract_for_zone(offer.room).is_empty()
	accept.tooltip_text = tr("Déjà %d contrats en cours") % OrderManager.MAX_CONTRACTS if accept.disabled else ""
	accept.pressed.connect(_accept.bind(offer))
	row.add_child(accept)
	return card


func _challenge_card(challenges: Node, challenge: Dictionary) -> Control:
	var card := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var label := _text("⏱  %s\n%s" % [tr(challenge.text), tr("Récompense : %d $ et +%d ★") % [int(challenge.money), int(challenge.reputation)]])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var start := Button.new()
	start.text = tr("Relever le défi")
	start.focus_mode = Control.FOCUS_NONE
	start.custom_minimum_size = Vector2(130, 40)
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	start.disabled = not challenges.active.is_empty()
	start.pressed.connect(_start_challenge.bind(challenges, challenge))
	row.add_child(start)
	return card


func _start_challenge(challenges: Node, challenge: Dictionary) -> void:
	if challenges.accept(challenge):
		_refresh()


func _accept(offer: Dictionary) -> void:
	visitors.accept_board_offer(offer)
	_refresh()


func _zone_name(zone_id: String) -> String:
	return room_save.zone_name(zone_id) if room_save else zone_id


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	return label


func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(520, 0)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	return label


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(720, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Tableau de commandes"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "Fermer"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	column.add_child(header)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	column.add_child(_list)

extends "res://scripts/objects/wall_prop.gd"
## Town Orders: the cork and oak order board by the entrance
## (assets/models/furniture/town_board.glb, Blender). Every morning the
## townsfolk pin three special orders on it (decorate a café, a soothing
## bouquet, a rare plant to deliver...). The player prepares each one in the
## engraved delivery crate (delivery_crate.tscn: click it, or the board):
## the plants and elixirs asked for leave the stock, the crate is packed,
## and the order pays coins and reputation. Every few orders done unlocks an
## exclusive piece of furniture (items with "town_unlock" in items.json,
## counted by the economy). Saved with the board.

const TEMPLATES := [
	{"who": "Café Les Tilleuls", "text": "Décorer la terrasse du café", "items": {"pothos": 1, "fern": 1, "ivy": 1}, "pay": 160, "rep": 2},
	{"who": "Madame Roux", "text": "Un bouquet apaisant pour sa sœur", "items": {"moon_lavender": 1, "potion_calm": 1}, "pay": 220, "rep": 2},
	{"who": "Docteur Vasquez", "text": "Une plante rare pour son cabinet", "items": {"monstera": 1}, "pay": 190, "rep": 2},
	{"who": "Bibliothèque municipale", "text": "Des plantes faciles pour la salle de lecture", "items": {"sansevieria": 1, "pothos": 1}, "pay": 150, "rep": 1},
	{"who": "École des Saules", "text": "Des cactus pour la classe des petits", "items": {"cactus": 2}, "pay": 90, "rep": 1},
	{"who": "Hôtel du Vieux Port", "text": "Un hall d'accueil luxuriant", "items": {"ficus_lyrata": 1, "calathea": 1}, "pay": 280, "rep": 3},
	{"who": "Fleuriste du marché", "text": "Une orchidée pour une vitrine", "items": {"orchid": 1}, "pay": 200, "rep": 2},
	{"who": "Monsieur Lenoir", "text": "Une fougère pour sa salle de bain", "items": {"boston_fern": 1}, "pay": 160, "rep": 1},
]
const PER_DAY := 3

## Today's orders: [{template index, "done": bool}].
var orders: Array = []
var day := -1

var _scan := 0.0
var _layer: CanvasLayer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"orders": orders.duplicate(true), "day": day}


func set_state(state: Dictionary) -> void:
	orders = state.get("orders", []) if state.get("orders") is Array else []
	day = int(state.get("day", -1))


func _ready() -> void:
	super()
	add_to_group("town_board")
	set_process(true)
	EventBus.day_started.connect(func(new_day, _event): _new_day(int(new_day)))


func _process(delta: float) -> void:
	super(delta)
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 1.0
	if day < 0 or orders.is_empty():
		_new_day(_today())
	_show_cards()


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 1


func _new_day(new_day: int) -> void:
	if new_day == day and not orders.is_empty():
		return
	day = new_day
	var picks := range(TEMPLATES.size())
	picks.shuffle()
	orders = []
	for i in PER_DAY:
		orders.append({"template": int(picks[i]), "done": false})
	_show_cards()
	_save()


## The pinned cards: one per order still to do.
func _show_cards() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	for i in PER_DAY:
		var card := model.find_child("Card_%d" % i, true, false) as Node3D
		if card:
			card.visible = i < orders.size() and not bool(orders[i].done)


func _economy() -> Node:
	return get_tree().get_first_node_in_group("economy")


func can_prepare(order: Dictionary) -> bool:
	var economy := _economy()
	if economy == null or bool(order.done):
		return false
	var items: Dictionary = TEMPLATES[int(order.template)].items
	for id in items:
		if int(economy.stock_of(id)) < int(items[id]):
			return false
	return true


## Packs an order in the delivery crate: the items leave the stock, the
## order pays, and the town's goodwill grows (exclusive furniture).
func prepare(index: int) -> void:
	var order: Dictionary = orders[index]
	if not can_prepare(order):
		return
	var economy := _economy()
	var spec: Dictionary = TEMPLATES[int(order.template)]
	for id in spec.items:
		economy.stock[id] = int(economy.stock_of(id)) - int(spec.items[id])
	economy.stock_changed.emit()
	order.done = true
	economy.add_money(int(spec.pay))
	economy.add_reputation(int(spec.rep))
	EventBus.sale_made.emit(int(spec.pay))
	var before: Array = economy.town_unlocked_items()
	economy.town_orders_done = int(economy.town_orders_done) + 1
	var after: Array = economy.town_unlocked_items()
	for crate in get_tree().get_nodes_in_group("delivery_crate"):
		if crate.has_method("pack"):
			crate.pack()
	Sfx.play("chord", -6.0)
	_toast(tr("Commande de %s préparée : +%d $, réputation +%d") % [tr(str(spec.who)), int(spec.pay), int(spec.rep)])
	for id in after:
		if not before.has(id):
			_toast(tr("La ville vous remercie : nouveau meuble exclusif débloqué, %s !") % tr(str(Catalog.get_item(id).get("name", id))))
	_show_cards()
	_refresh()
	_save()


# --------------------------------------------------------------- panel ----

func interact() -> void:
	open_panel()


func open_panel() -> void:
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
	style.bg_color = Color(0.94, 0.88, 0.76, 0.97)
	style.border_color = Color(0.55, 0.38, 0.22)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(520, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Commandes spéciales de la ville"), 20, Color(0.42, 0.28, 0.16)))
	var economy := _economy()
	for i in orders.size():
		var order: Dictionary = orders[i]
		var spec: Dictionary = TEMPLATES[int(order.template)]
		var needs := PackedStringArray()
		for id in spec.items:
			var have := int(economy.stock_of(id)) if economy else 0
			needs.append("%d × %s (%d)" % [int(spec.items[id]), tr(str(Catalog.get_item(id).get("name", id))), have])
		var box := VBoxContainer.new()
		box.add_child(_label("%s · %s" % [tr(str(spec.who)), tr(str(spec.text))], 15, Color(0.3, 0.22, 0.14)))
		box.add_child(_label("%s : %s" % [tr("À préparer"), ", ".join(needs)], 13, Color(0.42, 0.34, 0.24)))
		var row := HBoxContainer.new()
		row.add_child(_label(tr("+%d $ · réputation +%d") % [int(spec.pay), int(spec.rep)], 13, Color(0.45, 0.55, 0.3)))
		if bool(order.done):
			row.add_child(_label(tr("  ✓ livrée"), 13, Color(0.35, 0.55, 0.3)))
		else:
			var b := Button.new()
			b.text = tr("Préparer dans la caisse")
			b.disabled = not can_prepare(order)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(prepare.bind(i))
			row.add_child(b)
		box.add_child(row)
		_body.add_child(box)
	if economy and economy.has_method("next_town_unlock"):
		var next: Dictionary = economy.next_town_unlock()
		if not next.is_empty():
			_body.add_child(_label(tr("Prochain meuble exclusif : %s (%d / %d commandes)") % [tr(str(next.name)), int(economy.town_orders_done), int(next.town_unlock)],
				13, Color(0.5, 0.36, 0.6)))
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

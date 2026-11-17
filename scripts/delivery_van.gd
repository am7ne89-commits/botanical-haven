extends Control
## The delivery van, parked outside the front door. Click it to see the
## day's bulk shipping orders (a florist wants N plants of one kind from
## your inventory): ship one and you're paid on the spot, 30 % above the
## shop price, while the van drives off and comes back. Three orders a day,
## saved with the game. Event-driven: rebuilt on room changes, new orders
## each morning.

const DAILY := 3
const MARKUP := 1.3
## Plants florists buy in bulk.
const BULK_PLANTS := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy", "bamboo", "monstera", "orchid"]

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node
@export var room_builder: Node3D

## [{"id", "n", "pay"}]
var orders: Array = []
var posted_day := -1

var _van: Node3D
var _panel: PanelContainer
var _list: VBoxContainer
var _driving := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel()
	EventBus.day_started.connect(_on_day_started)
	if room_save:
		room_save.zone_changed.connect(func(_z): _place_van.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _place_van.call_deferred())
	_place_van.call_deferred()


func get_state() -> Dictionary:
	return {"orders": orders.duplicate(true), "posted_day": posted_day}


func set_state(state: Dictionary) -> void:
	orders = state.get("orders", []) if state.get("orders") is Array else []
	posted_day = int(state.get("posted_day", -1))


func _on_day_started(day: int, _event: Dictionary) -> void:
	if day == posted_day and not orders.is_empty():
		return
	posted_day = day
	orders.clear()
	var pool := BULK_PLANTS.duplicate()
	pool.shuffle()
	for i in DAILY:
		var item := Catalog.get_item(pool[i])
		var n := randi_range(3, 6) if item.get("rarity", "") == Catalog.COMMON else randi_range(2, 3)
		orders.append({"id": item.id, "n": n, "pay": roundi(float(item.price) * n * MARKUP / 5.0) * 5})


# ------------------------------------------------------------------ van ----

func _place_van() -> void:
	if room_builder == null or room_builder.door.is_empty():
		if is_instance_valid(_van):
			_van.queue_free()
		_van = null
		return
	if not is_instance_valid(_van):
		_van = _build_van()
	# Between the wall and the hedge, just past the door so visitors walk by.
	var outside: Vector3 = room_builder.door.outside
	_van.global_position = Vector3(outside.x + 0.65, 0, outside.z + 2.4)
	_van.rotation.y = 0.0


func _on_van_clicked(_van_node: Node3D) -> void:
	if _driving:
		return
	_refresh()
	_panel.visible = true


func ship(order: Dictionary) -> void:
	if economy == null or economy.stock_of(order.id) < int(order.n):
		economy_ui.show_message(tr("Pas assez de plantes en stock pour cette expédition."))
		return
	economy.stock[order.id] = economy.stock_of(order.id) - int(order.n)
	economy.stock_changed.emit()
	economy.add_money(int(order.pay))
	economy.add_reputation(1)
	orders.erase(order)
	economy_ui.show_message(tr("Expédié : %d × %s · +%d $") % [int(order.n), tr(Catalog.get_item(order.id).name), int(order.pay)])
	_panel.visible = false
	_drive_off()
	if room_save:
		room_save.save_layout()


## The van leaves with the shipment and comes back a few seconds later.
func _drive_off() -> void:
	if not is_instance_valid(_van):
		return
	_driving = true
	var home := _van.global_position
	var tween := _van.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_van, "global_position", home + Vector3(0, 0, 14), 1.6).set_ease(Tween.EASE_IN)
	tween.tween_interval(2.0)
	tween.tween_property(_van, "global_position", home, 1.8).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _driving = false)


func _build_van() -> Node3D:
	var van := StaticBody3D.new()
	van.set_script(preload("res://scripts/objects/van_body.gd"))
	van.name = "DeliveryVan"
	van.clicked.connect(_on_van_clicked)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	parent.add_child(van)
	return van


# ------------------------------------------------------------------- UI ----

func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	if orders.is_empty():
		var none := Label.new()
		none.text = tr("Plus d'expédition aujourd'hui. Revenez demain matin.")
		none.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
		_list.add_child(none)
	for order in orders:
		var item := Catalog.get_item(order.id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var text := Label.new()
		text.text = "%d × %s\n%s : %d" % [int(order.n), tr(item.name), tr("En stock"), economy.stock_of(order.id) if economy else 0]
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		row.add_child(text)
		var button := Button.new()
		button.text = tr("Expédier · +%d $") % int(order.pay)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(150, 36)
		button.disabled = economy == null or economy.stock_of(order.id) < int(order.n)
		button.pressed.connect(ship.bind(order))
		row.add_child(button)
		_list.add_child(row)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Camionnette · expéditions en gros"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	var note := Label.new()
	note.text = "Des fleuristes achètent tes plantes en gros, payées 30 % au-dessus du prix boutique."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(400, 0)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	column.add_child(note)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	column.add_child(_list)

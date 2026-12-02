extends Control
## The delivery truck (Phase 7: Blender model, objects/van_body.gd), parked
## outside the front door by its loading dock. Click it to see the day's
## bulk shipping orders (a florist wants N plants of one kind from your
## inventory):
##   - "Emballer" packs one: the plants leave the stock and a packed crate
##     waits on the loading dock (four at most);
##   - "Envoyer le camion" dispatches every packed crate: the truck drives
##     off (wheels turning, exhaust puffs), comes back a few seconds later
##     and pays them all, 30 % above the shop price, with +1 reputation star
##     per order (DayLedger counts it for the evening journal).
## Morning supply drop: an online order (OnlineShop) is brought by the truck,
## which drives up and parks before its wooden crates appear on the dock
## (supply_drop). Three orders a day, saved with the game (packed crates
## too). Event-driven: rebuilt on room changes, new orders each morning.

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
## Packed orders waiting on the loading dock for the truck.
var packed: Array = []
var posted_day := -1

const CRATE := "res://assets/models/props/supply_crate.glb"
## The truck parks this far from the door; the street runs along +Z.
const PARK_OFFSET := Vector3(0.65, 0, 2.4)
const STREET := 14.0
var _home := Vector3.ZERO
var _dock_crates: Array[Node3D] = []
var _dispatch_button: Button

var _van: Node3D
var _panel: PanelContainer
var _list: VBoxContainer
var _driving := false


func _ready() -> void:
	add_to_group("delivery_van")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel()
	EventBus.day_started.connect(_on_day_started)
	if room_save:
		room_save.zone_changed.connect(func(_z): _place_van.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _place_van.call_deferred())
	_place_van.call_deferred()


## Garage upgrades (the shipping manifest desk, Garage): crate capacity
## (4, 6 then 8 crates a trip) and delivery speed (faster trips).
var capacity_level := 0
var speed_level := 0
const UPGRADE_COSTS := {"capacity": [400, 900], "speed": [500, 1100]}


func capacity() -> int:
	return 4 + 2 * capacity_level


func trip_factor() -> float:
	return 1.0 / (1.0 + 0.5 * speed_level)


## Cost of the next level of "capacity" or "speed" (0: at the top).
func upgrade_cost(kind: String) -> int:
	var level := capacity_level if kind == "capacity" else speed_level
	var costs: Array = UPGRADE_COSTS[kind]
	return int(costs[level]) if level < costs.size() else 0


func upgrade(kind: String) -> bool:
	var cost := upgrade_cost(kind)
	if cost <= 0 or (economy and not economy.spend(cost, tr("Il faut %d $ pour cette amélioration") % cost)):
		return false
	if kind == "capacity":
		capacity_level += 1
	else:
		speed_level += 1
	if room_save:
		room_save.save_layout()
	return true


## The shipping panel (the truck in the garage opens it too).
func open_panel() -> void:
	_on_van_clicked(null)


func is_driving() -> bool:
	return _driving


func get_state() -> Dictionary:
	return {"orders": orders.duplicate(true), "packed": packed.duplicate(true), "posted_day": posted_day,
		"capacity_level": capacity_level, "speed_level": speed_level}


func set_state(state: Dictionary) -> void:
	orders = state.get("orders", []) if state.get("orders") is Array else []
	packed = state.get("packed", []) if state.get("packed") is Array else []
	_place_dock_crates.call_deferred()
	posted_day = int(state.get("posted_day", -1))
	capacity_level = int(state.get("capacity_level", 0))
	speed_level = int(state.get("speed_level", 0))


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
	_home = Vector3(outside.x, 0, outside.z) + PARK_OFFSET
	if not _driving:
		_van.global_position = _home
		_van.rotation.y = 0.0
	_place_dock_crates()
	# The online deliveries' crates move onto the dock now that it is known.
	get_tree().call_group("online_shop", "_place_boxes")


## True once the truck is parked somewhere (its dock exists).
func has_dock() -> bool:
	return is_instance_valid(_van) and _home != Vector3.ZERO


## A spot of the loading dock, beside the parked truck (two rows of four).
func dock_point(index: int) -> Vector3:
	return _home + Vector3(-1.3 - 0.62 * int(index / 4), 0, -1.0 + 0.62 * (index % 4))


## The packed crates of the bulk orders, on the dock's far row.
func _place_dock_crates() -> void:
	for crate in _dock_crates:
		if is_instance_valid(crate):
			crate.queue_free()
	_dock_crates.clear()
	if not is_instance_valid(_van) or not ResourceLoader.exists(CRATE):
		return
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	for i in packed.size():
		var crate := (load(CRATE) as PackedScene).instantiate() as Node3D
		parent.add_child(crate)
		# Online deliveries take the near row, packed orders the far one.
		crate.global_position = dock_point(4 + i)
		crate.rotation.y = randf_range(-0.2, 0.2)
		var tag := Label3D.new()
		tag.text = tr("Colis · %d × %s") % [int(packed[i].n), tr(str(Catalog.get_item(packed[i].id).get("name", packed[i].id)))]
		tag.font_size = 36
		tag.pixel_size = 0.004
		tag.position = Vector3(0, 0.62, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crate.add_child(tag)
		_dock_crates.append(crate)


## The truck brings an online order: it drives up the street and parks,
## then `parked` is called (the crates appear on the dock).
func supply_drop(parked: Callable) -> void:
	if not is_instance_valid(_van) or _driving:
		parked.call()
		return
	_driving = true
	Sfx.play("truck", -6.0)
	_van.global_position = _home + Vector3(0, 0, STREET)
	_van.rotation.y = PI
	_van.set_driving(true, 6.0)
	var tween := _van.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_van, "global_position", _home, 2.2)
	tween.tween_callback(func():
		_van.rotation.y = 0.0
		_van.set_driving(false)
		_driving = false
		Sfx.play("crate", -4.0)
		parked.call())


func _on_van_clicked(_van_node: Node3D) -> void:
	if _driving:
		return
	_refresh()
	_panel.visible = true


## Packs a bulk order: the plants leave the stock, a crate waits on the dock.
func ship(order: Dictionary) -> void:
	if economy == null or economy.stock_of(order.id) < int(order.n):
		economy_ui.show_message(tr("Pas assez de plantes en stock pour cette expédition."))
		return
	if packed.size() >= capacity():
		economy_ui.show_message(tr("Le quai est plein : envoie d'abord le camion."))
		return
	economy.stock[order.id] = economy.stock_of(order.id) - int(order.n)
	economy.stock_changed.emit()
	orders.erase(order)
	packed.append(order)
	economy_ui.show_message(tr("Emballé : %d × %s attend sur le quai de chargement.") % [int(order.n), tr(Catalog.get_item(order.id).name)])
	_place_dock_crates()
	_refresh()
	if room_save:
		room_save.save_layout()


## The truck leaves with every packed crate, comes back and the florists pay.
func dispatch() -> void:
	if packed.is_empty() or _driving or not is_instance_valid(_van):
		return
	_panel.visible = false
	var shipment := packed.duplicate(true)
	packed.clear()
	for crate in _dock_crates:
		if is_instance_valid(crate):
			var shrink := crate.create_tween()
			shrink.tween_property(crate, "scale", Vector3.ONE * 0.05, 0.35)
			shrink.tween_callback(crate.queue_free)
	_dock_crates.clear()
	if room_save:
		room_save.save_layout()
	_driving = true
	Sfx.play("truck", -6.0)
	_van.set_driving(true, 6.0)
	var tween := _van.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_van, "global_position", _home + Vector3(0, 0, STREET), 1.8 * trip_factor()).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): _van.set_driving(false))
	tween.tween_interval(2.5 * trip_factor())
	tween.tween_callback(func():
		_van.rotation.y = PI
		_van.set_driving(true, 6.0))
	tween.tween_property(_van, "global_position", _home, 2.0 * trip_factor()).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		_van.rotation.y = 0.0
		_van.set_driving(false)
		_driving = false
		_paid(shipment))


func _paid(shipment: Array) -> void:
	var total := 0
	for order in shipment:
		total += int(order.pay)
	Sfx.play("register", -4.0)
	if economy:
		economy.add_money(total)
		economy.add_reputation(shipment.size())
	var ledger := get_node_or_null("/root/DayLedger")
	if ledger:
		ledger.note("truck", total)
	economy_ui.show_message(tr("Le camion est de retour : %d colis livrés · +%d $ · +%d ★") % [shipment.size(), total, shipment.size()])
	if room_save:
		room_save.save_layout()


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
	if _dispatch_button:
		var total := 0
		for order in packed:
			total += int(order.pay)
		_dispatch_button.visible = not packed.is_empty()
		_dispatch_button.disabled = _driving
		_dispatch_button.text = tr("Envoyer le camion · %d colis · +%d $") % [packed.size(), total]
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
		button.text = tr("Emballer · +%d $") % int(order.pay)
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
	title.text = "Camion · expéditions en gros"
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
	note.text = "Emballe les commandes des fleuristes : les colis attendent sur le quai, puis envoie le camion. Payé 30 % au-dessus du prix boutique, +1 ★ par colis."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(400, 0)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	column.add_child(note)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	column.add_child(_list)
	_dispatch_button = Button.new()
	_dispatch_button.focus_mode = Control.FOCUS_NONE
	_dispatch_button.custom_minimum_size = Vector2(0, 40)
	_dispatch_button.visible = false
	_dispatch_button.pressed.connect(dispatch)
	column.add_child(_dispatch_button)

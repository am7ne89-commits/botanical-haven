extends Control
## Online orders. A tablet stands on the office counter; clicking it opens
## "Commande en ligne": rare seeds (plants), fertilizer and decor at web
## prices (20 % below the shop), some reserved to the shop's best ratings
## (see Economy.is_locked). An order arrives DELIVERY_SECONDS later as a
## wooden supply crate: the delivery truck (DeliveryVan) drives up and
## parks, and the crates appear on its loading dock by the front door;
## click a crate to unpack it into the inventory. Orders placed while a delivery is on its way join it.
## Everything is event-driven: one one-shot Timer for the next arrival.

const CLICK_TARGET := preload("res://scripts/objects/click_target.gd")
const DELIVERY_SECONDS := 30.0
## Web prices, as a share of the shop price.
const WEB_PRICE := 0.8
## Fertilizer comes in packs.
const FERTILIZER_PACK := {"id": "fertilizer", "name": "Engrais bio (×3)", "price": 45, "doses": 3}
## Where the tablet stands on the desk, in the desk's own space: the front
## left corner, clear of the monitor and the service bell.
const TABLET_OFFSET := Vector3(-0.42, 0.75, 0.16)

@export var economy: Node
@export var room_save: Node
@export var room_builder: Node3D
@export var economy_ui: Control
@export var arrive_sound: AudioStream
## The ShopTablet node of the main scene, moved onto the counter.
@export var tablet: Node3D

## [{"arrive": unix time, "items": {id: count}, "fertilizer": doses}]
var deliveries: Array = []

var _panel: PanelContainer
var _list: VBoxContainer
var _status: Label
var _tab := "plant"
var _timer: Timer
var _tablet: Node3D
var _boxes: Array[Node3D] = []
var _player: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group("online_shop")
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_delivery_due)
	add_child(_timer)
	_player = AudioStreamPlayer.new()
	_player.stream = arrive_sound
	add_child(_player)
	_build()
	_panel.visible = false
	if room_save:
		room_save.zone_changed.connect(func(_z): _refresh_world.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _refresh_world.call_deferred())
	EventBus.object_placed.connect(func(_o): _place_tablet.call_deferred())
	if economy:
		economy.money_changed.connect(func(_a, _d): _refresh_list_if_open())
		economy.reputation_changed.connect(func(_r): _refresh_list_if_open())
	_refresh_world.call_deferred()


# ------------------------------------------------------------------ state ----

func get_state() -> Dictionary:
	return {"deliveries": deliveries.duplicate(true)}


func set_state(state: Dictionary) -> void:
	deliveries = state.get("deliveries", []) if state.get("deliveries") is Array else []
	_schedule()
	_refresh_world.call_deferred()


# ---------------------------------------------------------------- ordering ----

func open() -> void:
	_refresh_list()
	_panel.visible = true


func close() -> void:
	_panel.visible = false


func web_price(item: Dictionary) -> int:
	return maxi(1, roundi(float(item.get("price", 0)) * WEB_PRICE))


func order(item: Dictionary) -> void:
	if economy == null:
		return
	if economy.is_locked(item):
		economy_ui.show_message(tr("Réservé aux jardineries %d★ : améliore ta réputation !") % int(item.get("min_stars", 1)))
		return
	var price: int = item.price if item.id == "fertilizer" else web_price(item)
	if not economy.spend(price, tr("Pas assez d'argent pour %s") % item.name):
		return
	var delivery := _open_delivery()
	if item.id == "fertilizer":
		delivery.fertilizer = int(delivery.get("fertilizer", 0)) + int(item.doses)
	else:
		delivery.items[item.id] = int(delivery.items.get(item.id, 0)) + 1
	var left := maxi(0, int(delivery.arrive - Time.get_unix_time_from_system()))
	economy_ui.show_message(tr("Commande passée : %s · livraison dans %d s") % [item.name, left])
	_schedule()
	_refresh_list()
	_save()


## The delivery still on its way (new orders join it), or a new one.
func _open_delivery() -> Dictionary:
	var now := Time.get_unix_time_from_system()
	for delivery in deliveries:
		if float(delivery.arrive) > now:
			return delivery
	var fresh := {"arrive": now + DELIVERY_SECONDS, "items": {}, "fertilizer": 0}
	deliveries.append(fresh)
	return fresh


## One timer for the next delivery still to come.
func _schedule() -> void:
	var now := Time.get_unix_time_from_system()
	var next := INF
	for delivery in deliveries:
		if float(delivery.arrive) > now:
			next = minf(next, float(delivery.arrive) - now)
	if next < INF:
		_timer.start(maxf(next, 0.1))


func _on_delivery_due() -> void:
	if _player.stream:
		_player.volume_db = -4.0 + GameSettings.effects_db()
		_player.play()
	var at_door: bool = room_builder != null and not room_builder.door.is_empty()
	_schedule()
	# The truck drives up with it (Phase 7), then the crates appear on the dock.
	var van := get_tree().get_first_node_in_group("delivery_van")
	var arrived := func():
		economy_ui.show_message(tr("Livraison arrivée ! %s") % (tr("Les caisses t'attendent sur le quai, près de la porte.") if at_door else tr("Elle t'attend devant la porte du bureau ou d'un loft.")))
		_refresh_world()
	if van and at_door:
		van.supply_drop(arrived)
	else:
		arrived.call()


## Unpacks an arrived delivery into the inventory.
func unpack(delivery: Dictionary) -> void:
	if not deliveries.has(delivery):
		return
	for id in delivery.items:
		economy.stock[id] = economy.stock_of(id) + int(delivery.items[id])
	economy.add_fertilizer(int(delivery.get("fertilizer", 0)))
	economy.stock_changed.emit()
	deliveries.erase(delivery)
	var names := []
	for id in delivery.items:
		names.append("%s ×%d" % [Catalog.get_item(id).get("name", id), int(delivery.items[id])])
	if int(delivery.get("fertilizer", 0)) > 0:
		names.append("engrais ×%d" % int(delivery.fertilizer))
	economy_ui.show_message(tr("Carton déballé : %s (dans ton inventaire)") % ", ".join(names))
	_refresh_world()
	_save()


func _save() -> void:
	if room_save:
		room_save.save_layout()


# ------------------------------------------------------------ 3D props ----

func _refresh_world() -> void:
	_place_tablet()
	_place_boxes()


## The tablet stands on the counter (the desk) of the room you're in. In a
## room without a desk it stands on its own little stand by the door, so
## the shop is always within reach.
func _place_tablet() -> void:
	if not is_instance_valid(_tablet):
		_tablet = tablet
		if _tablet == null:
			_tablet = StaticBody3D.new()
			_tablet.set_script(CLICK_TARGET)
			_tablet.name = "ShopTablet"
			var parent: Node = get_tree().current_scene if get_tree().current_scene else self
			parent.add_child(_tablet)
		if not _tablet.clicked.is_connected(_on_tablet_clicked):
			_tablet.clicked.connect(_on_tablet_clicked)
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	if desk:
		_tablet.set_on_stand(false)
		_tablet.global_transform = desk.global_transform * Transform3D(Basis(), TABLET_OFFSET)
	elif room_builder and not room_builder.door.is_empty():
		_tablet.set_on_stand(true)
		_tablet.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.25), room_builder.door.inside + Vector3(0.2, 0, -0.9))
	else:
		_tablet.visible = false
		return
	_tablet.visible = true


func _on_tablet_clicked(_target: Node3D) -> void:
	open()


## One box per arrived delivery, just inside the front door.
func _place_boxes() -> void:
	for box in _boxes:
		if is_instance_valid(box):
			box.queue_free()
	_boxes.clear()
	if room_builder == null or room_builder.door.is_empty():
		return
	var now := Time.get_unix_time_from_system()
	var index := 0
	for delivery in deliveries:
		if float(delivery.arrive) > now:
			continue
		var box := StaticBody3D.new()
		box.set_script(CLICK_TARGET)
		box.kind = "box"
		box.clicked.connect(func(_b): unpack(delivery))
		var parent: Node = get_tree().current_scene if get_tree().current_scene else self
		parent.add_child(box)
		# On the truck's loading dock (near row), else just inside the door.
		var van := get_tree().get_first_node_in_group("delivery_van")
		if van and index < 4 and van.has_dock():
			box.global_position = van.dock_point(index)
		else:
			box.global_position = room_builder.door.inside + Vector3(0.4 + index * 0.65, 0, 0.7)
		box.rotation.y = randf_range(-0.3, 0.3)
		_boxes.append(box)
		index += 1


# ------------------------------------------------------------------- UI ----

func _refresh_list_if_open() -> void:
	if _panel.visible:
		_refresh_list()


func _refresh_list() -> void:
	for child in _list.get_children():
		child.queue_free()
	var stars: int = economy.stars() if economy else 1
	_status.text = tr("Réputation : %s  ·  Engrais en stock : %d") % ["★".repeat(stars) + "☆".repeat(5 - stars), economy.fertilizer if economy else 0]
	if _tab == "fertilizer":
		_list.add_child(_card(FERTILIZER_PACK, "Accélère la repousse et ravive les plantes flétries. Outil Engrais dans la barre."))
		return
	for item in Catalog.items():
		if item.get("hidden", false):
			continue
		var category: String = item.category
		var tab := category if category in ["plant", "potion"] else "decor"
		if tab != _tab:
			continue
		_list.add_child(_card(item, ""))
	var pending := 0
	for delivery in deliveries:
		if float(delivery.arrive) > Time.get_unix_time_from_system():
			pending += 1
	if pending > 0:
		_status.text += "  ·  1 livraison en route"


func _card(item: Dictionary, note: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if item.has("icon") and ResourceLoader.exists(str(item.icon)):
		var icon := TextureRect.new()
		icon.texture = load(item.icon)
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var text := Label.new()
	var locked: bool = economy != null and economy.is_locked(item)
	var price: int = item.price if item.id == "fertilizer" else web_price(item)
	text.text = "%s%s\n%s" % [tr(item.name), "  🔒 %d★" % int(item.get("min_stars", 1)) if locked else "",
		note if note else "%s · prix boutique %d $" % [item.get("rarity", ""), int(item.get("price", 0))]]
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17) if not locked else Color(0.55, 0.5, 0.45))
	row.add_child(text)
	var buy := Button.new()
	buy.text = "%d $" % price
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(80, 32)
	buy.disabled = locked
	buy.pressed.connect(order.bind(item))
	row.add_child(buy)
	return row


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(560, 420)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = tr("Commande en ligne · livraison en %d s") % int(DELIVERY_SECONDS)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "Fermer"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	column.add_child(header)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.6, 0.45, 0.15))
	column.add_child(_status)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for entry in [["plant", "Graines rares"], ["fertilizer", "Engrais"], ["decor", "Pots & déco"], ["potion", "Potions & Fioles"]]:
		var tab := Button.new()
		tab.text = entry[1]
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_show_tab.bind(entry[0]))
		tabs.add_child(tab)
	column.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func _show_tab(tab: String) -> void:
	_tab = tab
	_refresh_list()

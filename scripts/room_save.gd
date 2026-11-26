extends Node
## Saves the whole game after each change and when the window closes, and
## restores it on start: the wallet and inventory, the ambience, which zones
## are unlocked, and for every zone (loft, greenhouse, rooftop) its size, its
## style and every placed object (position, rotation, state, plant water).
## Also switches between zones: only the current zone is in the scene, the
## others wait in memory (and in the file) until you go back.

signal zone_changed(zone_id: String)
signal zones_unlocked_changed

const SAVE_PATH := "user://save_game.json"
## Phase 7 progress file, written with every save: coins, reputation tier
## (1-5 stars), unlocked plants, recipes and zones, stock and the furniture
## layout of every zone. The full game state stays in SAVE_PATH (loaded from
## there), so existing saves keep working.
const DATA_PATH := "user://save_data.json"
## Older builds saved here; it is moved to SAVE_PATH on first load.
const LEGACY_SAVE_PATH := "user://room_layout.json"
const QUARTER_TURN := PI / 2.0

## The spaces, their role (office, nursery, client room) and how each looks
## the first time, from data/rooms.json. The office and the nursery are
## always open; a client room opens with a signed contract (open_zone).
var zone_order: Array = GameData.rooms().get("order", [])
var _zone_table: Dictionary = GameData.rooms().get("zones", {})

@export var controller: Node3D
@export var plant_parent: Node3D
@export var furniture_parent: Node3D
## Room style (floor, walls) and weather, saved as preferences.
@export var style: Node
@export var weather: Node
@export var economy: Node
@export var room_builder: Node3D
@export var plant_care: Node
@export var achievements: Node
@export var visitors: Node
## The Urban Jungle campaign: its chapters are zones too.
@export var campaign: Node
## The calendar (day, today's event, deliveries waiting for the evening).
@export var event_manager: Node
## Online orders on their way or waiting by the door.
@export var online_shop: Node
## The staff (is the seller on duty).
@export var staff: Node
## Timed challenges (today's offers, the one running).
@export var challenges: Node
## The delivery van's bulk orders, and the collection book.
@export var delivery_van: Node
@export var encyclopedia: Node
## VIP orders and the shop's cleanliness.
@export var vip_orders: Node
@export var maintenance: Node
## The Moonroot & Mortar layout (applied once per save).
@export var shop_layout: Node
## Customers at the counter, extracts and remedies.
@export var counter_customers: Node
## The magical city map (places unlocked, today's gathering).
## Changes are grouped: the file is written this long after the last one.
@export var save_delay := 0.5

var current_zone: String = GameData.rooms().get("start_zone", "loft")
var unlocked_zones: Array = GameData.rooms().get("always_open", zone_order).duplicate()
## Saved contents of the zones that aren't loaded right now.
var zones := {}

var _timer: Timer


func _ready() -> void:
	add_to_group("room_save")
	zone_changed.connect(EventBus.zone_entered.emit)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = save_delay
	_timer.timeout.connect(_on_timer_timeout)
	add_child(_timer)
	load_layout()
	if controller:
		controller.layout_changed.connect(func(): _timer.start())
	for source in [style, weather]:
		if source:
			source.changed.connect(func(): _timer.start())
	if economy:
		economy.money_changed.connect(func(_a, _d): _timer.start())
		economy.stock_changed.connect(func(): _timer.start())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_layout()


func _on_timer_timeout() -> void:
	# Wait until nothing is mid-drag or mid-animation.
	if controller and controller.is_busy():
		_timer.start()
		return
	save_layout()


## The zone's name, type and description, campaign chapters included.
func zone_info(zone_id: String) -> Dictionary:
	if _zone_table.has(zone_id):
		return _zone_table[zone_id]
	var entry := Campaign.chapter(zone_id)
	if entry.is_empty():
		return {}
	return {"name": entry.title, "price": 0, "type": entry.zone.type, "description": entry.summary}


func zone_name(zone_id: String) -> String:
	return zone_info(zone_id).get("name", zone_id)


## Every room of the map is open (no price, no contract needed to visit);
## campaign chapters keep their own story order.
func is_unlocked(zone_id: String) -> bool:
	if Campaign.is_chapter(zone_id):
		return campaign != null and campaign.is_available(zone_id)
	return zone_order.has(zone_id) or unlocked_zones.has(zone_id) or GameData.rooms().get("always_open", []).has(zone_id)


## Opens a client room for free (a contract was signed for it).
func open_zone(zone_id: String) -> void:
	if not unlocked_zones.has(zone_id) and not zone_info(zone_id).is_empty():
		unlocked_zones.append(zone_id)
		zones_unlocked_changed.emit()


## True once the player has been to that zone at least once.
func has_visited(zone_id: String) -> bool:
	return zone_id == current_zone or zones.has(zone_id)


## Pays for a zone. Returns false if it's already open or money is short.
func unlock_zone(zone_id: String) -> bool:
	if is_unlocked(zone_id) or not _zone_table.has(zone_id):
		return false
	var info: Dictionary = _zone_table[zone_id]
	if economy and not economy.spend(info.price, tr("Il faut %d $ pour débloquer %s") % [info.price, info.name]):
		return false
	unlocked_zones.append(zone_id)
	zones_unlocked_changed.emit()
	save_layout()
	return true


## Packs up the current zone and lays out another one.
func switch_zone(zone_id: String) -> void:
	if zone_id == current_zone or not is_unlocked(zone_id):
		return
	if controller:
		controller.watering_mode = false
		controller._select(null)
	zones[current_zone] = _capture_zone()
	current_zone = zone_id
	_apply_zone(zones.get(zone_id, _default_zone(zone_id)))
	zones.erase(zone_id)
	save_layout()
	zone_changed.emit(zone_id)


func save_layout() -> void:
	var all_zones := zones.duplicate()
	all_zones[current_zone] = _capture_zone()
	var data := {
		"version": 5,
		"economy": economy.get_state() if economy else {},
		"current_zone": current_zone,
		"unlocked_zones": unlocked_zones,
		"achievements": achievements.get_state() if achievements else {},
		"story": visitors.get_state() if visitors else {},
		"campaign": campaign.get_state() if campaign else {},
		"calendar": event_manager.get_state() if event_manager else {},
		"shop": online_shop.get_state() if online_shop else {},
		"staff": staff.get_state() if staff else {},
		"challenges": challenges.get_state() if challenges else {},
		"delivery_van": delivery_van.get_state() if delivery_van else {},
		"encyclopedia": encyclopedia.get_state() if encyclopedia else {},
		"vip_orders": vip_orders.get_state() if vip_orders else {},
		"maintenance": maintenance.get_state() if maintenance else {},
		"shop_layout": shop_layout.get_state() if shop_layout else {},
		"counter_customers": counter_customers.get_state() if counter_customers else {},
		"owl_post": get_tree().get_first_node_in_group("owl_post").get_state() if get_tree().get_first_node_in_group("owl_post") else {},
		"familiar": get_tree().get_first_node_in_group("familiar").get_state() if get_tree().get_first_node_in_group("familiar") else {},
		"propagation": Propagation.get_state(),
		"brewing": Brewing.get_state(),
		"signage": Signage.get_state(),
		"soundscape": Soundscape.get_state(),
		"urban_life": UrbanLife.get_state(),
		"photos": PhotoStudio.get_state(),
		"courier": Courier.get_state(),
		"lunar": LunarCycle.get_state(),
		"day_ledger": get_node("/root/DayLedger").get_state() if has_node("/root/DayLedger") else {},
		# Volumes and display, also kept in user://settings.cfg for the menu.
		"settings": {
			"music_volume": GameSettings.music_volume(),
			"effects_volume": GameSettings.effects_volume(),
			"fullscreen": GameSettings.is_fullscreen(),
			"diorama_effect": GameSettings.diorama_effect(),
			"game_mode": GameSettings.game_mode(),
			"language": I18n.language(),
		},
		"ambience": _weather_prefs(),
		"zones": all_zones,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write %s: %s" % [SAVE_PATH, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	_save_progress(all_zones)


## The compact progress file (DATA_PATH).
func _save_progress(all_zones: Dictionary) -> void:
	var unlocked_plants := []
	for item in Catalog.items():
		if str(item.get("category", "")) == "plant" and economy and not economy.is_locked(item):
			unlocked_plants.append(item.id)
	var codex: Dictionary = encyclopedia.get_state() if encyclopedia else {}
	var progress := {
		"version": 1,
		"saved_at": Time.get_datetime_string_from_system(),
		"coins": int(economy.money) if economy else 0,
		"reputation": int(economy.reputation) if economy else 0,
		"reputation_tier": int(economy.stars()) if economy else 1,
		"stock": economy.stock.duplicate() if economy else {},
		"unlocked": {
			"plants": unlocked_plants,
			"recipes": codex.get("hybrid_recipes", []),
			"species": codex.get("species", []),
			"zones": unlocked_zones.duplicate(),
		},
		"current_zone": current_zone,
		"layout": all_zones,
	}
	var out := FileAccess.open(DATA_PATH, FileAccess.WRITE)
	if out == null:
		push_warning("Could not write %s: %s" % [DATA_PATH, error_string(FileAccess.get_open_error())])
		return
	out.store_string(JSON.stringify(progress))


## Restores everything, if a save exists. Saves from before zones existed
## become the loft.
func load_layout() -> void:
	var path := SAVE_PATH
	# Use the old file if it is the only one, or if an older build wrote it last.
	if FileAccess.file_exists(LEGACY_SAVE_PATH) and (not FileAccess.file_exists(SAVE_PATH) \
			or FileAccess.get_modified_time(LEGACY_SAVE_PATH) > FileAccess.get_modified_time(SAVE_PATH)):
		path = LEGACY_SAVE_PATH
	if not FileAccess.file_exists(path):
		# New game: open the shop in the starting zone (the office).
		_apply_zone(_default_zone(current_zone))
		zone_changed.emit(current_zone)
		zones_unlocked_changed.emit()
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_warning("Ignoring unreadable save file %s" % path)
		return
	if data.get("zones") is Dictionary:
		zones = data.zones.duplicate(true)
		current_zone = str(data.get("current_zone", "loft"))
		unlocked_zones = data.get("unlocked_zones", ["loft"])
		_apply_weather_prefs(data.get("ambience", {}))
	elif data.get("objects") is Array:
		var prefs = data.get("preferences", {})
		zones = {"loft": {"type": "loft", "room": data.get("room", {}), "style": prefs, "objects": data.objects}}
		current_zone = "loft"
		unlocked_zones = ["loft"]
		_apply_weather_prefs(prefs)
	else:
		push_warning("Ignoring unreadable save file %s" % path)
		return
	# Saves from before the economy start with the default wallet; what was
	# already placed stays owned.
	if economy and data.get("economy") is Dictionary:
		economy.set_state(data.economy)
	if achievements and data.get("achievements") is Dictionary:
		achievements.set_state(data.achievements)
	if visitors and data.get("story") is Dictionary:
		visitors.set_state(data.story)
	if campaign and data.get("campaign") is Dictionary:
		campaign.set_state(data.campaign)
	if event_manager and data.get("calendar") is Dictionary:
		event_manager.set_state(data.calendar)
	if online_shop and data.get("shop") is Dictionary:
		online_shop.set_state(data.shop)
	if staff and data.get("staff") is Dictionary:
		staff.set_state(data.staff)
	if challenges and data.get("challenges") is Dictionary:
		challenges.set_state(data.challenges)
	if delivery_van and data.get("delivery_van") is Dictionary:
		delivery_van.set_state(data.delivery_van)
	if encyclopedia and data.get("encyclopedia") is Dictionary:
		encyclopedia.set_state(data.encyclopedia)
	if vip_orders and data.get("vip_orders") is Dictionary:
		vip_orders.set_state(data.vip_orders)
	if maintenance and data.get("maintenance") is Dictionary:
		maintenance.set_state(data.maintenance)
	if data.get("propagation") is Dictionary:
		Propagation.set_state(data.propagation)
	if data.get("day_ledger") is Dictionary and has_node("/root/DayLedger"):
		get_node("/root/DayLedger").set_state(data.day_ledger)
	if data.get("brewing") is Dictionary:
		Brewing.set_state(data.brewing)
	if data.get("signage") is Dictionary:
		Signage.set_state(data.signage)
	if data.get("soundscape") is Dictionary:
		Soundscape.set_state(data.soundscape)
	if data.get("urban_life") is Dictionary:
		UrbanLife.set_state(data.urban_life)
	if data.get("photos") is Dictionary:
		PhotoStudio.set_state(data.photos)
	if data.get("courier") is Dictionary:
		Courier.set_state(data.courier)
	if data.get("lunar") is Dictionary:
		LunarCycle.set_state(data.lunar)
	if shop_layout and data.get("shop_layout") is Dictionary:
		shop_layout.set_state(data.shop_layout)
	if counter_customers and data.get("counter_customers") is Dictionary:
		counter_customers.set_state(data.counter_customers)
	# If the settings file was lost, take the volumes back from the save.
	if data.get("settings") is Dictionary and not FileAccess.file_exists(GameSettings.PATH):
		for key in ["music_volume", "effects_volume", "fullscreen", "diorama_effect", "language"]:
			if data.settings.has(key):
				GameSettings.set_value(key, data.settings[key])
	# Every room of the map is open, and saved as such.
	for zone_id in GameData.rooms().get("always_open", []) + zone_order:
		if not unlocked_zones.has(zone_id):
			unlocked_zones.append(zone_id)
	if zone_info(current_zone).is_empty() or not zones.has(current_zone):
		current_zone = "loft"
	if zones.has(current_zone):
		_apply_zone(zones[current_zone])
		zones.erase(current_zone)
	zone_changed.emit(current_zone)
	zones_unlocked_changed.emit()
	_gift_lab_table.call_deferred()
	_gift_care_station.call_deferred()
	if FileAccess.file_exists(LEGACY_SAVE_PATH):
		if path == LEGACY_SAVE_PATH:
			save_layout()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LEGACY_SAVE_PATH))


## The botanist's table, offered once to players who own none: it waits in
## the inventory (Structures tab) to be placed in a corner of the loft.
func _gift_lab_table() -> void:
	if economy == null or bool(GameSettings.get_value("lab_table_gift", false)):
		return
	GameSettings.set_value("lab_table_gift", true)
	var scene := "res://scenes/furniture/botanist_table.tscn"
	for node in get_tree().get_nodes_in_group("draggable"):
		if node.scene_file_path == scene:
			return
	for zone in zones.values():
		for entry in zone.get("objects", []):
			if str(entry.get("scene", "")) == scene:
				return
	if economy.stock_of("botanist_table") > 0:
		return
	economy.stock["botanist_table"] = 1
	economy.stock_changed.emit()


## The care station, offered once the same way.
func _gift_care_station() -> void:
	if economy == null or bool(GameSettings.get_value("care_station_gift", false)):
		return
	GameSettings.set_value("care_station_gift", true)
	var scene := "res://scenes/furniture/care_station.tscn"
	for node in get_tree().get_nodes_in_group("draggable"):
		if node.scene_file_path == scene:
			return
	for zone in zones.values():
		for entry in zone.get("objects", []):
			if str(entry.get("scene", "")) == scene:
				return
	if economy.stock_of("care_station") > 0:
		return
	economy.stock["care_station"] = 1
	economy.stock_changed.emit()


func _capture_zone() -> Dictionary:
	var objects := []
	for object in get_tree().get_nodes_in_group("draggable"):
		if not object is Node3D or object.scene_file_path.is_empty():
			continue
		# Species, place, rotation, colour, pot finish, plant stats: see RoomState.
		objects.append(RoomState.capture(object))
	return {
		"type": room_builder.zone_type if room_builder else "loft",
		"room": _room_state(),
		"style": _style_prefs(),
		"objects": objects,
	}


func _apply_zone(zone: Dictionary) -> void:
	var room = zone.get("room", {})
	# The shop grew: an older, smaller office opens in the new 24 x 18 m
	# building (everything placed keeps its spot; the new space is free).
	if room is Dictionary and str(zone_info(current_zone).get("role", "")) == "office" \
			and (float(room.get("width", 0.0)) < 24.0 or float(room.get("depth", 0.0)) < 18.0):
		room = room.duplicate()
		room["width"] = 24.0
		room["depth"] = 18.0
	if room_builder:
		var type := str(zone.get("type", zone_info(current_zone).get("type", "loft")))
		if room is Dictionary and not room.is_empty():
			room_builder.set_zone(type, float(room.get("width", room_builder.width)), float(room.get("depth", room_builder.depth)), int(room.get("extensions", 0)))
		elif type != room_builder.zone_type:
			room_builder.set_zone(type, room_builder.width, room_builder.depth, 0)
	_apply_style_prefs(zone.get("style", {}))
	if plant_care and plant_care.has_method("clear_coins"):
		plant_care.clear_coins()
	for parent in [plant_parent, furniture_parent]:
		for child in parent.get_children():
			if child.is_in_group("draggable"):
				parent.remove_child(child)
				child.queue_free()
	var objects = zone.get("objects", [])
	if not objects is Array:
		return
	for entry in objects:
		if not entry is Dictionary or not ResourceLoader.exists(str(entry.get("scene", ""))):
			continue
		var scene := load(entry.scene) as PackedScene
		if scene == null:
			continue
		var object := scene.instantiate() as Node3D
		var parent := furniture_parent if _is_decor(object) else plant_parent
		parent.add_child(object)
		RoomState.restore(object, entry)


## What a newly unlocked zone looks like the first time you go there.
func _default_zone(zone_id: String) -> Dictionary:
	if Campaign.is_chapter(zone_id):
		return Campaign.start_zone(zone_id)
	return _zone_table.get(zone_id, {}).get("start", {"type": "loft", "objects": []}).duplicate(true)


func _room_state() -> Dictionary:
	if room_builder == null:
		return {}
	return {"width": room_builder.width, "depth": room_builder.depth, "extensions": room_builder.extensions}


## Furniture, rugs and wall pieces live under furniture_parent; plants elsewhere.
func _is_decor(object: Node) -> bool:
	return object.is_in_group("furniture") or object.is_in_group("rug") or object.is_in_group("wall_mounted")


func _style_prefs() -> Dictionary:
	if style == null:
		return {}
	return {
		"floor_style": style.floor_index, "floor_style_name": style.floor_name(),
		"wallpaper": style.wallpaper_index, "wallpaper_name": style.wallpaper_name(),
		"wall_color": style.wall_index, "wall_color_name": style.wall_name(),
	}


func _weather_prefs() -> Dictionary:
	if weather == null:
		return {}
	return {
		"weather": int(weather.mode), "weather_name": weather.mode_name(),
		"garland_on": weather.garland_on,
		"auto_weather": weather.auto_weather,
		"day_cycle": weather.day_cycle, "clock": weather.clock, "living_day": true, "living_weather": true,
		"garland_color": weather.garland_color, "garland_color_name": weather.garland_color_name(),
	}


func _apply_style_prefs(prefs) -> void:
	if style == null or not prefs is Dictionary:
		return
	style.set_floor(int(prefs.get("floor_style", 0)), false)
	style.set_walls(int(prefs.get("wall_color", 0)), false)
	style.set_wallpaper(int(prefs.get("wallpaper", 0)), false)


func _apply_weather_prefs(prefs) -> void:
	if weather == null or not prefs is Dictionary:
		return
	weather.set_mode(int(prefs.get("weather", 0)), false)
	if prefs.has("garland_on"):
		weather.set_garland(bool(prefs.garland_on), false)
	weather.set_garland_color(int(prefs.get("garland_color", 0)))
	# Living weather (sun, soft rain, morning mist) is on once for older
	# saves; after that, the player's choice is kept.
	weather.set_auto(bool(prefs.get("auto_weather", false)) or not prefs.has("living_weather"))
	weather.set_clock(float(prefs.get("clock", 9.0)))
	# The living day (golden morning, sunny afternoon, magical evening) is on
	# by default; saves from before it existed switch it on once.
	weather.set_day_cycle(bool(prefs.get("day_cycle", true)) or not prefs.has("living_day"))

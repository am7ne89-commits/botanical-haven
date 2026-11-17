class_name GameData
## Reads the game's content from the JSON files in res://data, so new plants,
## furniture, characters, rooms, orders and chapters are added by editing
## data, not code:
##
##   items.json     everything sold in the shop (plants carry their "needs")
##   people.json    visitors: name and colours of their face and clothes
##   orders.json    the requests visitors can make
##   rooms.json     the zones (loft, rooftop...) and how they look at first
##   chapters.json  the campaign chapters, their rooms, goals and stories
##   styles.json    floor, wallpaper and wall colour names
##   events.json    the daily events (heatwave, plant fair, pests, VIP...)
##
## Colours are written "#rrggbb"; whole numbers stay whole numbers.

const DIR := "res://data/"

static var _cache := {}


## The parsed file, cached. Returns {} (with a warning) if it's missing or broken.
static func load_file(file_name: String) -> Dictionary:
	if _cache.has(file_name):
		return _cache[file_name]
	var path := DIR + file_name
	var data = null
	if FileAccess.file_exists(path):
		data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_warning("GameData: could not read %s" % path)
		data = {}
	data = _normalize(data)
	_cache[file_name] = data
	return data


static func items() -> Array:
	return load_file("items.json").get("items", [])


static func people() -> Array:
	return load_file("people.json").get("people", [])


static func orders() -> Array:
	return load_file("orders.json").get("orders", [])


static func chapters() -> Array:
	return load_file("chapters.json").get("chapters", [])


static func events() -> Array:
	return load_file("events.json").get("events", [])


static func rooms() -> Dictionary:
	return load_file("rooms.json")


static func styles() -> Dictionary:
	return load_file("styles.json")


## Forgets cached files, e.g. after editing them while the game runs.
static func reload() -> void:
	_cache.clear()


static func _normalize(value):
	if value is Dictionary:
		var out := {}
		for key in value:
			out[key] = _normalize(value[key])
		return out
	if value is Array:
		var out := []
		for entry in value:
			out.append(_normalize(entry))
		return out
	if value is float and value == floorf(value) and absf(value) < 1e9:
		return int(value)
	if value is String and value.length() == 7 and value.begins_with("#") and value.substr(1).is_valid_hex_number():
		return Color.html(value)
	return value

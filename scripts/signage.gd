extends Node
## Signage (autoload): the chalkboard by the counter.
##   - the Plant of the Day: drawn each morning among the plants customers
##     buy; sold, it brings 30 % more gold and a reputation point, and
##     customers ask for it more often (CounterCustomers)
##   - the day's goal: serve a number of happy customers, for a small reward
## The board itself (assets/models/props/chalkboard.glb) stands on the floor
## beside the counter, written on in chalk (Label3D). Saved ("signage").
## Feature 2, the Daily Market Board:
##   - the day's market trend (TRENDS, drawn each morning; rain brings the
##     rainy-day one): some plants or elixirs sell for more, or tip more;
##   - the shelf markup, changed by clicking the board: Standard, Artisan
##     +20 %, Rare Collector +45 %. Walk-in shoppers react: a heart at
##     Standard, a doubt at Artisan, and at Collector some leave without
##     buying an ordinary plant (CounterCustomers).
##   price_factor(id) and tip_factor(id) give CounterCustomers the numbers.

const MODEL := "res://assets/models/props/chalkboard.glb"
const BONUS := 1.3
const GOAL := 5
const REWARD := 60
## Plants the walk-in customers buy (CounterCustomers.CLASSIC_PLANTS and
## the Urban Jungle plants).
const CANDIDATES := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy", "bamboo", "monstera", "calathea", "sansevieria", "ficus_lyrata", "orchid"]

var plant_of_day := ""
var day := -1
## The shelf markup: 0 Standard, 1 Artisan, 2 Rare Collector.
var markup := 0
## Today's market trend (an id of TRENDS).
var trend := ""
const MARKUPS := [{"name": "Standard", "factor": 1.0}, {"name": "Artisan +20 %", "factor": 1.2}, {"name": "Collection rare +45 %", "factor": 1.45}]
## match: item ids, or "potion" (every elixir), "rare" (Rare and Exotic plants).
const TRENDS := {
	"rainy": {"name": "Jour de pluie : fougères et élixirs +40 %", "match": ["fern", "boston_fern", "glow_fern", "star_fern", "floating_fern", "potion"], "value": 1.4},
	"festival": {"name": "Veille de fête : spécimens enchantés, pourboires +50 %", "match": ["rare"], "tips": 1.5},
	"succulents": {"name": "Folie des cactus : cactus et succulentes +30 %", "match": ["cactus", "mini_cactus", "star_cactus", "sansevieria"], "value": 1.3},
	"jungle": {"name": "Esprit jungle : monstera, palmier et ficus +35 %", "match": ["monstera", "palm", "ficus_lyrata", "hero_monstera"], "value": 1.35},
	"gifts": {"name": "Saison des cadeaux : coffrets plante + élixir +25 %", "match": [], "gift": 1.25},
}
var served := 0
var goal_done := false

var _tick := 0.0
var _board: Node3D
var _text: Label3D


func _ready() -> void:
	EventBus.day_started.connect(func(new_day, _event): _new_day(int(new_day)))


func get_state() -> Dictionary:
	return {"plant": plant_of_day, "day": day, "served": served, "done": goal_done, "markup": markup, "trend": trend}


func set_state(state: Dictionary) -> void:
	plant_of_day = str(state.get("plant", ""))
	day = int(state.get("day", -1))
	served = int(state.get("served", 0))
	goal_done = bool(state.get("done", false))
	markup = clampi(int(state.get("markup", 0)), 0, MARKUPS.size() - 1)
	trend = str(state.get("trend", ""))
	_write()


func _new_day(new_day: int) -> void:
	if new_day == day and plant_of_day != "":
		return
	day = new_day
	var options := CANDIDATES.duplicate()
	options.erase(plant_of_day)
	plant_of_day = str(options[randi() % options.size()])
	# The market trend: rain brings the rainy-day one, else any other.
	var weather := get_tree().get_first_node_in_group("weather")
	var raining: bool = weather != null and int(weather.get("mode")) == 1
	var trends := TRENDS.keys().filter(func(t): return t != "rainy")
	trend = "rainy" if raining or randf() < 0.15 else str(trends[randi() % trends.size()])
	served = 0
	goal_done = false
	_write()


## Clicking the board: the next shelf markup.
func cycle_markup() -> void:
	markup = (markup + 1) % MARKUPS.size()
	Sfx.play("clink", -6.0)
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Prix en rayon : %s (clique le tableau pour changer)") % tr(str(MARKUPS[markup].name)))
	_write()


func _trend_matches(item_id: String) -> bool:
	if trend == "" or not TRENDS.has(trend):
		return false
	var item := Catalog.get_item(item_id)
	for key in TRENDS[trend].match:
		if key == item_id or (key == "potion" and str(item.get("category", "")) == "potion") \
				or (key == "rare" and str(item.get("rarity", "")) in ["Rare", "Exotique"]):
			return true
	return false


## The price multiplier for an item today: the trend and the shelf markup.
func price_factor(item_id: String) -> float:
	var factor := float(MARKUPS[markup].factor)
	if _trend_matches(item_id):
		factor *= float(TRENDS[trend].get("value", 1.0))
	return factor


## The tip multiplier for an item today (the festival trend).
func tip_factor(item_id: String) -> float:
	return float(TRENDS[trend].get("tips", 1.0)) if _trend_matches(item_id) else 1.0


## The gift-set margin today (gift-season trend: more).
func gift_factor() -> float:
	return float(TRENDS[trend].get("gift", 1.15)) if TRENDS.has(trend) and TRENDS[trend].has("gift") else 1.15


func customer_served() -> void:
	if goal_done:
		return
	served += 1
	if served >= GOAL:
		goal_done = true
		var economy := get_tree().get_first_node_in_group("economy")
		if economy:
			economy.add_money(REWARD)
			economy.add_reputation(2)
		Sfx.play("chime", -4.0)
		var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
		if ui and ui.has_method("show_message"):
			ui.show_message(tr("Objectif du jour atteint : %d clients ravis ! +%d $") % [GOAL, REWARD])
	_write()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	if plant_of_day == "":
		var calendar := get_tree().get_first_node_in_group("event_manager")
		_new_day(int(calendar.day) if calendar else 1)
	if not is_instance_valid(_board):
		_place_board()


## Beside the counter, facing the room.
func _place_board() -> void:
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	if desk == null or not ResourceLoader.exists(MODEL):
		return
	_board = StaticBody3D.new()
	_board.set_script(preload("res://scripts/objects/market_board.gd"))
	_board.name = "Chalkboard"
	_board.collision_layer = 2
	_board.collision_mask = 0
	# A child of the counter: it goes away with it (another room).
	desk.add_child(_board)
	_board.transform = Transform3D(Basis(Vector3.UP, -0.35), Vector3(-1.15, 0, 0.55))
	_board.add_child((load(MODEL) as PackedScene).instantiate())
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.62, 1.05, 0.45)
	shape.shape = box
	shape.position.y = 0.52
	_board.add_child(shape)
	_text = Label3D.new()
	_text.font_size = 34
	_text.pixel_size = 0.0011
	_text.outline_size = 0
	_text.modulate = Color(0.95, 0.94, 0.88)
	_text.width = 420
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# On the front slate, leaning back like it.
	_text.position = Vector3(0, 0.62, 0.145)
	_text.rotation.x = 0.2
	_board.add_child(_text)
	_write()


func _write() -> void:
	if not is_instance_valid(_text):
		return
	var name := tr(str(Catalog.get_item(plant_of_day).get("name", plant_of_day)))
	var goal := tr("Objectif atteint !") if goal_done else "%d / %d" % [served, GOAL]
	var trend_line := tr(str(TRENDS[trend].name)) if TRENDS.has(trend) else ""
	_text.text = "%s\n%s · +30 %%\n\n%s\n%s\n\n%s : %s\n%s : %s" % [tr("Plante du jour"), name, tr("Tendance du marché"), trend_line,
		tr("Prix en rayon"), tr(str(MARKUPS[markup].name)), tr("clients ravis"), goal]

extends Control
## The magic map of the wizarding world: a large old parchment drawn in
## ink, with tinted regions, a river, mountains, dotted travel paths, an
## animated compass rose and footprints wandering from the shop to every
## destination. Opened by the "Carte magique" button in the top bar.
## Besides the shop, the forest and the market, four regions are open
## (WorldRegions: Crystal Caverns, Whispering Swamp, Astral Observatory
## Tower, Dragon's Ridge Sanctuary); travelling there is by Floo Powder
## (FlooTravel).
## Places to unlock:
##   Botanical Haven      our apothecary (you are here)
##   Forêt Enchantée      unlock once, then gather extracts once a day
##   Marché des Sorciers  unlock once, then walk into its alley of stalls
##                        (wizards_market.tscn), sell spare vials or buy a
##                        bundle of extracts
## Event-driven: the footprints move on a slow Timer only while the map
## is open. Saved with the game.

const FOREST_PRICE := 200
const MARKET_PRICE := 350
const VIAL_PRICE := 90
const BUNDLE_PRICE := 45
## The market's rare ingredients (the secret recipes need them).
const RARE_PRICE := 120
const INK := Color(0.33, 0.22, 0.13)
const MARKET_SCENE := "res://scenes/wizards_market.tscn"
const FOREST_SCENE := "res://scenes/enchanted_forest.tscn"

@export var economy: Node
@export var economy_ui: Control

## The Enchanted Forest and the Wizards' Market are always open.
var forest := true
var market := true
var gathered_day := -1
## What the forest and the regions keep in this part of the save (daily
## foraging nodes, creatures treated today): kept as it is.
var _extra := {}

var _panel: PanelContainer
var _canvas: Control
var _info: Label
var _actions: HBoxContainer
var _steps := 0
var _step_timer: Timer
var _place := "haven"


func _ready() -> void:
	add_to_group("city_map")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_step_timer = Timer.new()
	_step_timer.wait_time = 0.3
	_step_timer.timeout.connect(_step)
	add_child(_step_timer)
	_open_start_destination.call_deferred()


func get_state() -> Dictionary:
	var state := _extra.duplicate(true)
	state.merge({"forest": forest, "market": market, "gathered_day": gathered_day}, true)
	return state


func set_state(state: Dictionary) -> void:
	# Always open now, whatever older saves said (and saved as open).
	forest = true
	market = true
	gathered_day = int(state.get("gathered_day", -1))
	_extra = {}
	for key in state:
		if not str(key) in ["forest", "market", "gathered_day"]:
			_extra[key] = state[key]


## Arriving from the start map's market or forest: open the map there.
func _open_start_destination() -> void:
	var place := str(GameSettings.get_value("start_destination", ""))
	if place == "":
		return
	GameSettings.set_value("start_destination", "")
	await get_tree().create_timer(1.2).timeout
	_place = place
	open()


func _add_button() -> void:
	if economy_ui == null or economy_ui.get("top_bar") == null:
		return
	var button := Button.new()
	button.text = tr("Carte magique")
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(open)
	economy_ui.top_bar.add_child(button)
	economy_ui.top_bar.move_child(button, mini(4, economy_ui.top_bar.get_child_count() - 1))


func open() -> void:
	Sfx.play("parchment")
	# Above the rest of the interface (the catalogue's tab, the HUD).
	_panel.z_index = 50
	_select(_place)
	_panel.visible = true
	_step_timer.start()


func close() -> void:
	_panel.visible = false
	_step_timer.stop()


func _step() -> void:
	_steps += 1
	_canvas.queue_redraw()


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("calendar")
	return int(calendar.day) if calendar else 0


func _customers() -> Node:
	return get_tree().get_first_node_in_group("counter_customers")


# ------------------------------------------------------------- places ----

func _select(place: String) -> void:
	_place = place
	for child in _actions.get_children():
		child.queue_free()
	match place:
		"forest":
			if not forest:
				_info.text = tr("Forêt Enchantée : des clairières pleines de champignons lumineux et de rosée de lune. Fermée pour l'instant.")
				_action(tr("Débloquer la forêt · %d $") % FOREST_PRICE, _unlock_forest, false)
			else:
				var done := gathered_day == _today()
				_info.text = tr("Bosquet Murmurant : une forêt paisible où cueillir chaque jour les herbes médicinales fraîches dont tes patients ont besoin.") + ("\n" + tr("Déjà cueilli aujourd'hui, reviens demain.") if done else "")
				_action(tr("Entrer dans le bosquet"), _enter_forest, false)
				_action(tr("Cueillir des ingrédients"), _gather, done)
		"market":
			if not market:
				_info.text = tr("Marché des Sorciers : des étals de grimoires, de chaudrons et d'extraits rares. Fermé pour l'instant.")
				_action(tr("Débloquer le marché · %d $") % MARKET_PRICE, _unlock_market, false)
			else:
				var vials := _spare_vials()
				_info.text = tr("Bazar Nocturne : les échoppes d'extraits rares et d'améliorations pour la clinique.") + "\n" + tr("Fioles disponibles : %d") % vials
				_action(tr("Entrer dans le bazar"), _enter_market, false)
				_action(tr("Vendre une fiole · +%d $") % VIAL_PRICE, _sell_vial, vials <= 0)
				_action(tr("Lot de 4 extraits · %d $") % BUNDLE_PRICE, _buy_bundle, false)
				_action(tr("Ingrédients rares · %d $") % RARE_PRICE, _buy_rare, false)
		_:
			# The shop: jump straight to any of its rooms.
			var room_save := get_tree().get_first_node_in_group("room_save")
			var here := ""
			if room_save:
				here = tr(room_save.zone_name(room_save.current_zone))
			_info.text = tr("Clinique de l'apothicaire : le comptoir de consultation où les habitants amènent leurs petites créatures malades, et la serre de plantes médicinales.") + "\n" + tr("Tu es ici : %s") % here
			var zones := _zones()
			var role: String = zones.role_of(room_save.current_zone) if zones and room_save else ""
			_action(tr("Bureau d'accueil"), _go_role.bind("office"), role == "office" or zones == null)
			_action(tr("Pépinière"), _go_role.bind("nursery"), role == "nursery" or zones == null)
	_canvas.queue_redraw()


func _zones() -> Node:
	return get_tree().current_scene.find_child("ZoneManager", true, false) if get_tree().current_scene else null


func _go_role(role: String) -> void:
	var zones := _zones()
	if zones:
		close()
		zones.go_role(role)


func _action(label: String, callable: Callable, disabled: bool) -> void:
	var button := Button.new()
	button.text = label
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callable)
	_actions.add_child(button)


func _unlock_forest() -> void:
	if economy and not economy.spend(FOREST_PRICE, tr("Pas assez d'argent pour la forêt")):
		return
	forest = true
	_message(tr("La Forêt Enchantée est ouverte !"))
	_select("forest")


func _unlock_market() -> void:
	if economy and not economy.spend(MARKET_PRICE, tr("Pas assez d'argent pour le marché")):
		return
	market = true
	_message(tr("Le Marché des Sorciers est ouvert !"))
	_select("market")


## Walks into the market's alley (its own scene): the game is saved
## first, the market reads and updates the same save, and its "Carte"
## button leads back here.
func _enter_market() -> void:
	_enter_scene(MARKET_SCENE, tr("Bazar Nocturne"))


## Walks into the forest clearing (its own scene, same save handling).
func _enter_forest() -> void:
	_enter_scene(FOREST_SCENE, tr("Bosquet Murmurant"))


## Travels to one of the regions (WorldRegions) by Floo Powder.
func enter_region(id: String) -> void:
	var info := WorldRegions.region(id)
	if info.is_empty():
		return
	_enter_scene(str(info.scene), WorldRegions.name_of(id))


## The game is saved first (the place reads and updates the same save),
## then a swirl of green Floo flames carries you there.
func _enter_scene(scene: String, place_name: String) -> void:
	var room_save := get_tree().get_first_node_in_group("room_save")
	if room_save:
		room_save.save_layout()
	close()
	FlooTravel.go(get_tree(), scene, place_name)


## A day's gathering: two kinds of extract, one or two of each.
func _gather() -> void:
	var customers := _customers()
	if customers == null or gathered_day == _today():
		return
	gathered_day = _today()
	var kinds: Array = customers.EXTRACTS.keys()
	kinds.shuffle()
	var found := []
	for id in kinds.slice(0, 2):
		var n := randi_range(1, 2)
		customers.extracts[id] = int(customers.extracts[id]) + n
		found.append("%d × %s" % [n, tr(customers.EXTRACTS[id].name)])
	# Now and then a rare herb of the grove.
	if randf() < 0.35:
		var rare: String = ["bogmoss", "stardew"][randi() % 2]
		customers.extracts[rare] = int(customers.extracts.get(rare, 0)) + 1
		found.append("1 × %s" % tr(customers.RARE_EXTRACTS[rare].name))
	_message(tr("Cueillette : %s") % ", ".join(found))
	_select("forest")


func _spare_vials() -> int:
	var customers := _customers()
	if customers == null:
		return 0
	var total := 0
	for id in customers.prepared:
		total += int(customers.prepared[id])
	return total


func _sell_vial() -> void:
	var customers := _customers()
	if customers == null:
		return
	# Mythic potions first: they sell for five times the price.
	var ids: Array = customers.prepared.keys()
	ids.sort_custom(func(a, b): return bool(customers.REMEDIES.get(a, {}).get("mythic", false)) and not bool(customers.REMEDIES.get(b, {}).get("mythic", false)))
	for id in ids:
		if int(customers.prepared[id]) > 0:
			var price: int = VIAL_PRICE * (customers.MYTHIC_FACTOR if bool(customers.REMEDIES.get(id, {}).get("mythic", false)) else 1)
			customers.prepared[id] = int(customers.prepared[id]) - 1
			if economy:
				economy.add_money(price)
			_message(tr("Fiole vendue au marché : %s · +%d $") % [tr(customers.REMEDIES[id].name), price])
			break
	_select("market")


func _buy_bundle() -> void:
	var customers := _customers()
	if customers == null or (economy and not economy.spend(BUNDLE_PRICE, tr("Pas assez d'argent pour ce lot"))):
		return
	for id in customers.EXTRACTS:
		customers.extracts[id] = int(customers.extracts[id]) + 1
	_message(tr("Lot d'extraits acheté : +1 de chaque"))
	_select("market")


## One of each rare ingredient from the merchant (crystal dust, glowing
## moss, starlight dew, ember scale): the secret recipes need them.
func _buy_rare() -> void:
	var customers := _customers()
	if customers == null or (economy and not economy.spend(RARE_PRICE, tr("Pas assez d'argent pour ce lot"))):
		return
	for id in customers.RARE_EXTRACTS:
		customers.extracts[id] = int(customers.extracts.get(id, 0)) + 1
	_message(tr("Ingrédients rares achetés : +1 de chaque"))
	_select("market")


func _message(text: String) -> void:
	if economy_ui:
		economy_ui.show_message(text)
	var room_save := get_tree().get_first_node_in_group("room_save")
	if room_save:
		room_save.save_layout()


# --------------------------------------------------------------- drawing ----

## Map points, in the canvas' 0..1 space.
const HAVEN := Vector2(0.46, 0.52)
const FOREST := Vector2(0.24, 0.27)
const MARKET := Vector2(0.66, 0.76)
## The three places of the game, in the order a new apothecary discovers
## them: 1 the clinic, 2 the grove (herbs for the patients), 3 the market.
const PLACES := {"haven": Vector2(0.42, 0.55), "forest": Vector2(0.2, 0.28), "market": Vector2(0.72, 0.7)}
const STEPS := {"haven": 1, "forest": 2, "market": 3}


func _draw_map() -> void:
	var size := _canvas.size
	var ink := INK
	var faded := Color(INK, 0.35)
	var p := func(v: Vector2) -> Vector2: return v * size
	# Tinted regions, like watercolour washes on the parchment.
	var washes := {"forest": Color(0.36, 0.55, 0.32), "market": Color(0.75, 0.55, 0.8), "haven": Color(0.95, 0.8, 0.45)}
	for id in washes:
		var at: Vector2 = p.call(PLACES[id])
		for k in 3:
			_canvas.draw_circle(at + Vector2(sin(k * 2.1) * 18.0, cos(k * 1.7) * 10.0), 62.0 - k * 12.0, Color(washes[id], 0.07 + k * 0.03))
	# Border and corner ornaments.
	_canvas.draw_rect(Rect2(Vector2(8, 8), size - Vector2(16, 16)), Color(INK, 0.6), false, 2.0)
	_canvas.draw_rect(Rect2(Vector2(14, 14), size - Vector2(28, 28)), Color(INK, 0.3), false, 1.0)
	for corner in [Vector2(14, 14), Vector2(size.x - 14, 14), Vector2(14, size.y - 14), Vector2(size.x - 14, size.y - 14)]:
		_canvas.draw_circle(corner, 5.0, Color(INK, 0.5))
	# The river, from the mountains to the swamp.
	var river := PackedVector2Array()
	for i in 31:
		var t := i / 30.0
		river.append(p.call(Vector2(0.56 + sin(t * 5.0) * 0.05 - t * 0.2, t)))
	_canvas.draw_polyline(river, Color(0.35, 0.5, 0.6, 0.55), 6.0, true)
	_canvas.draw_polyline(river, Color(0.25, 0.35, 0.45, 0.5), 1.5, true)
	# Mountains in the north-east and the west.
	for m in [Vector2(0.84, 0.4), Vector2(0.95, 0.36), Vector2(0.78, 0.44), Vector2(0.06, 0.5), Vector2(0.15, 0.5)]:
		var c: Vector2 = p.call(m)
		var peak := PackedVector2Array([c + Vector2(-22, 14), c + Vector2(0, -18), c + Vector2(22, 14)])
		_canvas.draw_colored_polygon(peak, Color(0.62, 0.55, 0.45, 0.5))
		_canvas.draw_polyline(peak, faded, 1.5)
		_canvas.draw_line(c + Vector2(0, -18), c + Vector2(6, -6), Color(1, 1, 1, 0.5), 2.0)
	# Dotted paths from the shop to every place, and between neighbours.
	var pairs := []
	for id in PLACES:
		if id != "haven":
			pairs.append([PLACES.haven, PLACES[id]])
	for pair in pairs:
		var a: Vector2 = p.call(pair[0])
		var b: Vector2 = p.call(pair[1])
		var mid := (a + b) * 0.5 + Vector2(0, -24)
		var last := a
		for i in range(1, 25):
			var t := i / 24.0
			var point := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
			if i % 2 == 0:
				_canvas.draw_line(last, point, faded, 2.0)
			last = point
	# Footprints wandering from the shop to each place in turn.
	var targets := PLACES.keys().filter(func(id): return id != "haven")
	var a2: Vector2 = p.call(PLACES.haven)
	var b2: Vector2 = p.call(PLACES[targets[int(_steps / 24) % targets.size()]])
	var mid2 := (a2 + b2) * 0.5 + Vector2(0, -24)
	for k in 4:
		var t := fposmod((_steps - k * 2) / 24.0, 1.0)
		var foot := a2.lerp(mid2, t).lerp(mid2.lerp(b2, t), t) + Vector2(0, 5 if (_steps - k) % 2 == 0 else -5)
		_canvas.draw_circle(foot, 3.5 - k * 0.5, Color(INK, 0.7 - k * 0.15))
	# Places.
	_draw_haven(p.call(PLACES.haven))
	_draw_forest(p.call(PLACES.forest), forest)
	_draw_market(p.call(PLACES.market), market)
	# Step numbers: the order to discover them in.
	for id in PLACES:
		var badge: Vector2 = p.call(PLACES[id]) + Vector2(-40, -30)
		_canvas.draw_circle(badge, 12, Color(0.98, 0.93, 0.8))
		_canvas.draw_arc(badge, 12, 0, TAU, 24, INK, 2.0)
		_canvas.draw_string(get_theme_default_font(), badge + Vector2(-4, 5), str(STEPS[id]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	_draw_compass(p.call(Vector2(0.07, 0.16)))
	# Selection ring.
	var chosen: Vector2 = p.call(PLACES.get(_place, PLACES.haven))
	_canvas.draw_arc(chosen, 50 + sin(_steps * 0.6) * 3.0, 0, TAU, 32, Color(0.7, 0.2, 0.15, 0.7), 2.0)


## A compass rose whose needle trembles, as if it felt the magic.
func _draw_compass(at: Vector2) -> void:
	var ink := INK
	_canvas.draw_circle(at, 30, Color(INK, 0.06))
	_canvas.draw_arc(at, 30, 0, TAU, 32, Color(INK, 0.4), 1.5)
	_canvas.draw_arc(at, 24, 0, TAU, 32, Color(INK, 0.25), 1.0)
	for k in 8:
		var angle := k * TAU / 8.0
		var length := 30.0 if k % 2 == 0 else 18.0
		var tip := at + Vector2(sin(angle), -cos(angle)) * length
		var left := at + Vector2(sin(angle - 0.5), -cos(angle - 0.5)) * 6.0
		var right := at + Vector2(sin(angle + 0.5), -cos(angle + 0.5)) * 6.0
		_canvas.draw_colored_polygon(PackedVector2Array([left, tip, right, at]), Color(INK, 0.5 if k % 2 == 0 else 0.25))
	var wobble := sin(_steps * 0.55) * 0.35 + sin(_steps * 1.7) * 0.08
	var north := at + Vector2(sin(wobble), -cos(wobble)) * 26.0
	var south := at - Vector2(sin(wobble), -cos(wobble)) * 18.0
	_canvas.draw_line(south, north, Color(0.2, 0.2, 0.25), 2.0)
	_canvas.draw_circle(north, 3.5, Color(0.75, 0.2, 0.15))
	_canvas.draw_circle(at, 3.0, ink)
	_canvas.draw_string(get_theme_default_font(), at + Vector2(-5, -36), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)


func _label(at: Vector2, text: String) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_canvas.draw_string(font, at - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


func _draw_haven(at: Vector2) -> void:
	var walls := PackedVector2Array([at + Vector2(-26, 0), at + Vector2(26, 0), at + Vector2(26, 26), at + Vector2(-26, 26)])
	_canvas.draw_colored_polygon(walls, Color(0.95, 0.88, 0.72))
	_canvas.draw_polyline(walls + PackedVector2Array([walls[0]]), INK, 2.0)
	var roof := PackedVector2Array([at + Vector2(-32, 0), at + Vector2(0, -26), at + Vector2(32, 0)])
	_canvas.draw_colored_polygon(roof, Color(0.6, 0.69, 0.57))
	_canvas.draw_polyline(roof + PackedVector2Array([roof[0]]), INK, 2.0)
	_canvas.draw_rect(Rect2(at + Vector2(-6, 10), Vector2(12, 16)), INK, false, 1.5)
	_label(at + Vector2(0, 44), tr("Clinique de l'apothicaire"))


func _draw_forest(at: Vector2, open: bool) -> void:
	for offset in [Vector2(-22, 6), Vector2(0, -6), Vector2(22, 6), Vector2(-10, 18), Vector2(12, 18)]:
		var c: Vector2 = at + offset
		var tree := PackedVector2Array([c + Vector2(-11, 12), c + Vector2(0, -16), c + Vector2(11, 12)])
		_canvas.draw_colored_polygon(tree, Color(0.36, 0.52, 0.32, 0.9 if open else 0.35))
		_canvas.draw_polyline(tree + PackedVector2Array([tree[0]]), INK, 1.5)
	if open:
		_canvas.draw_circle(at + Vector2(-2, 28), 4, Color(0.5, 0.9, 1.0))
	_label(at + Vector2(0, 46), tr("Bosquet Murmurant"))


func _draw_market(at: Vector2, open: bool) -> void:
	var colors := [Color(0.72, 0.64, 0.81), Color(0.95, 0.78, 0.38), Color(0.61, 0.69, 0.57)]
	for i in 3:
		var c := at + Vector2(-26 + i * 26, 0)
		var awning := PackedVector2Array([c + Vector2(-12, -6), c + Vector2(12, -6), c + Vector2(14, 4), c + Vector2(-14, 4)])
		_canvas.draw_colored_polygon(awning, Color(colors[i], 0.9 if open else 0.35))
		_canvas.draw_polyline(awning + PackedVector2Array([awning[0]]), INK, 1.5)
		_canvas.draw_line(c + Vector2(-11, 4), c + Vector2(-11, 20), INK, 1.5)
		_canvas.draw_line(c + Vector2(11, 4), c + Vector2(11, 20), INK, 1.5)
	_label(at + Vector2(0, 40), tr("Bazar Nocturne"))


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position / _canvas.size
		var best := "haven"
		var best_distance := INF
		for id in PLACES:
			var d: float = local.distance_to(PLACES[id])
			if d < best_distance:
				best_distance = d
				best = id
		if best_distance < 0.12:
			_select(best)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.set_meta("no_glass", true)
	_panel.custom_minimum_size = Vector2(900, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var paper := StyleBoxTexture.new()
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.015
	noise.fractal_octaves = 5
	grain.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 0.66, 0.46))
	ramp.set_color(1, Color(0.95, 0.88, 0.7))
	grain.color_ramp = ramp
	paper.texture = grain
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", paper)
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Carte du monde des sorciers"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "Fermer"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	column.add_child(header)
	var motto := Label.new()
	motto.text = "« Je jure solennellement que mes intentions sont botaniques. »"
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.add_theme_font_size_override("font_size", 12)
	motto.add_theme_color_override("font_color", Color(INK, 0.7))
	column.add_child(motto)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(856, 370)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_canvas_input)
	column.add_child(_canvas)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(856, 0)
	_info.add_theme_color_override("font_color", INK)
	column.add_child(_info)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	column.add_child(_actions)

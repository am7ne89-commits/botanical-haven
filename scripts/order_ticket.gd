class_name OrderTicket
extends CanvasLayer
## The illustrated botanical order ticket at the counter. A classic
## customer states a precise need (« Une plante qui purifie l'air pour un
## coin ombragé + un élixir apaisant », « Une Monstera en pot céramique avec
## un charme porte-bonheur »); the player assembles the order on the counter
## (the right plant from the stock, the pot / elixir / charm asked for),
## then wraps it in kraft paper (CounterCustomers plays the parcel), and the
## customer pays with a tip that follows accuracy and speed.
## Orders: OrderTicket.make(item) builds one; score() rates an assembly.

signal wrapped(result: Dictionary)
signal dismissed

## The needs a customer can express, and the plants that answer them.
const NEEDS := {
	"purify": {"text": "qui purifie l'air", "plants": ["pothos", "sansevieria", "ficus_lyrata", "monstera", "fern", "boston_fern", "ivy", "bamboo",
		"calathea", "palm", "orchid"]},
	"shade": {"text": "pour un coin ombragé", "light": ["shade", "half"]},
	"sun": {"text": "pour un rebord en plein soleil", "light": ["sun"]},
	"humid": {"text": "qui aime l'air humide d'une salle de bain", "humid": true},
	"easy": {"text": "facile à vivre, pour débuter", "plants": ["cactus", "mini_cactus", "sansevieria", "pothos", "bush", "ivy", "star_cactus"]},
}
const EXTRAS := {
	"ceramic": {"name": "Pot en céramique", "text": "en pot céramique", "price": 25},
	"elixir": {"name": "Élixir apaisant", "text": "avec un élixir apaisant", "price": 30, "stock": ["potion_calm", "potion_infusion"]},
	"charm": {"name": "Charme porte-bonheur", "text": "avec un charme porte-bonheur", "price": 20},
}
const FAST_SECONDS := 90.0

var order := {}
var _picked_plant := ""
var _picked_extras: Array = []
var _opened_ms := 0
var _economy: Node
var _panel: PanelContainer
var _title: Label
var _request: Label
var _plants: GridContainer
var _extras: HBoxContainer
var _summary: Label
var _wrap: Button


## A new order for a classic customer wanting `item` (a plant id): a precise
## need, sometimes extras ("custom"), else just the plant ("express").
static func make(item: String, crush := false) -> Dictionary:
	var o := {"kind": "express", "plant": "", "needs": [], "extras": []}
	if crush or randf() < 0.35:
		o.plant = item
	else:
		var keys := NEEDS.keys()
		keys.shuffle()
		o.needs = [keys[0]] if randf() < 0.6 else [keys[0], keys[1]]
		# Two needs must have at least one plant answering both.
		if o.needs.size() == 2 and _answers_for(o.needs).is_empty():
			o.needs = [keys[0]]
	if randf() < (0.35 if crush else 0.6):
		var extras := EXTRAS.keys()
		extras.shuffle()
		o.extras = [extras[0]] if randf() < 0.7 else [extras[0], extras[1]]
	o.kind = "custom" if not o.extras.is_empty() else "express"
	return o


## The plants (catalogue ids, buyable) answering every need.
static func _answers_for(needs: Array) -> Array:
	var out := []
	for item in Catalog.items():
		if str(item.get("category", "")) != "plant" or bool(item.get("hidden", false)):
			continue
		if needs.all(func(n): return plant_answers(str(item.id), n)):
			out.append(str(item.id))
	return out


static func plant_answers(id: String, need: String) -> bool:
	var spec: Dictionary = NEEDS.get(need, {})
	var item := Catalog.get_item(id)
	var item_needs: Dictionary = item.get("needs", {})
	if spec.has("plants"):
		return spec.plants.has(id)
	if spec.has("light"):
		return spec.light.has(str(item_needs.get("light", "")))
	if spec.has("humid"):
		return bool(item_needs.get("humid", false)) == bool(spec.humid)
	return false


## The customer's words for an order.
static func request_text(o: Dictionary) -> String:
	var tr_ := func(s): return String(TranslationServer.translate(s))
	var text := ""
	if str(o.plant) != "":
		text = tr_.call("Une %s") % tr_.call(str(Catalog.get_item(o.plant).get("name", o.plant)))
	else:
		var parts := []
		for n in o.needs:
			parts.append(tr_.call(str(NEEDS[n].text)))
		text = tr_.call("Une plante %s") % " ".join(PackedStringArray(parts))
	for e in o.extras:
		text += (" + " if e == "elixir" else " ") + tr_.call(str(EXTRAS[e].text))
	return "« %s »" % text


## Tags shown on a plant card, so the player can reason about the need.
static func tags_of(id: String) -> String:
	var tags := PackedStringArray()
	for n in ["purify", "easy"]:
		if plant_answers(id, n):
			tags.append(String(TranslationServer.translate("dépolluante" if n == "purify" else "facile")))
	var item_needs: Dictionary = Catalog.get_item(id).get("needs", {})
	var light := {"sun": "plein soleil", "half": "mi-ombre", "shade": "ombre"}.get(str(item_needs.get("light", "")), "") as String
	if light != "":
		tags.append(String(TranslationServer.translate(light)))
	if bool(item_needs.get("humid", false)):
		tags.append(String(TranslationServer.translate("humidité")))
	return " · ".join(tags)


## 0..1 for the plant, 0..1 for the extras, the base price.
static func score(o: Dictionary, plant: String, extras: Array) -> Dictionary:
	var plant_ok := 0.0
	if plant != "":
		if str(o.plant) != "":
			plant_ok = 1.0 if plant == str(o.plant) else 0.25
		else:
			var met: int = o.needs.filter(func(n): return plant_answers(plant, n)).size()
			plant_ok = float(met) / maxf(1.0, float(o.needs.size()))
	var extras_ok := 1.0
	if not o.extras.is_empty():
		extras_ok = float(o.extras.filter(func(e): return extras.has(e)).size()) / float(o.extras.size())
	var price := int(Catalog.get_item(plant).get("price", 20)) if plant != "" else 0
	for e in extras:
		price += int(EXTRAS[e].price)
	return {"plant": plant_ok, "extras": extras_ok, "accuracy": plant_ok * 0.65 + extras_ok * 0.35, "price": price}


# ------------------------------------------------------------------- UI ----

func _ready() -> void:
	layer = 12
	visible = false
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.86, 0.97)
	style.border_color = Color(0.55, 0.42, 0.26)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(600, 0)
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	_title = _label(20, Color(0.32, 0.4, 0.26))
	column.add_child(_title)
	_request = _label(17, Color(0.36, 0.25, 0.17))
	column.add_child(_request)
	column.add_child(_label(14, Color(0.45, 0.36, 0.26), TranslationServer.translate("1 · Choisis la plante (en stock)")))
	_plants = GridContainer.new()
	_plants.columns = 4
	_plants.add_theme_constant_override("h_separation", 6)
	_plants.add_theme_constant_override("v_separation", 6)
	column.add_child(_plants)
	column.add_child(_label(14, Color(0.45, 0.36, 0.26), TranslationServer.translate("2 · Ajoute le pot, l'élixir ou le charme demandés")))
	_extras = HBoxContainer.new()
	_extras.add_theme_constant_override("separation", 6)
	column.add_child(_extras)
	_summary = _label(14, Color(0.3, 0.26, 0.2))
	column.add_child(_summary)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_wrap = Button.new()
	_wrap.text = TranslationServer.translate("Emballer dans du papier kraft")
	_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wrap.focus_mode = Control.FOCUS_NONE
	_wrap.pressed.connect(_on_wrap)
	row.add_child(_wrap)
	var later := Button.new()
	later.text = TranslationServer.translate("Plus tard")
	later.focus_mode = Control.FOCUS_NONE
	later.pressed.connect(func():
		visible = false
		dismissed.emit())
	row.add_child(later)


func _label(size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func open(new_order: Dictionary, who: String, economy: Node) -> void:
	if order != new_order:
		_picked_plant = ""
		_picked_extras = []
		_opened_ms = Time.get_ticks_msec()
	order = new_order
	_economy = economy
	_title.text = "%s · %s" % [TranslationServer.translate("Fiche botanique"), who]
	_request.text = request_text(order)
	visible = true
	_refresh()


func _refresh() -> void:
	for child in _plants.get_children():
		child.queue_free()
	for child in _extras.get_children():
		child.queue_free()
	var shown := 0
	for item in Catalog.items():
		if str(item.get("category", "")) != "plant" or bool(item.get("hidden", false)):
			continue
		var stock := int(_economy.stock_of(str(item.id))) if _economy else 0
		if stock <= 0 and str(item.id) != str(order.get("plant", "")):
			continue
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = _picked_plant == str(item.id)
		b.disabled = stock <= 0
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(140, 64)
		b.text = "%s (%d)\n%s" % [TranslationServer.translate(str(item.name)), stock, tags_of(str(item.id))]
		b.add_theme_font_size_override("font_size", 12)
		if ResourceLoader.exists(str(item.get("icon", ""))):
			b.icon = load(str(item.icon))
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 28)
		b.pressed.connect(func():
			_picked_plant = str(item.id) if _picked_plant != str(item.id) else ""
			_refresh())
		_plants.add_child(b)
		shown += 1
		if shown >= 12:
			break
	for e in EXTRAS:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = _picked_extras.has(e)
		var available := _extra_available(e)
		b.disabled = not available
		b.text = "%s · %d $%s" % [TranslationServer.translate(str(EXTRAS[e].name)), int(EXTRAS[e].price), "" if available else " " + TranslationServer.translate("(rupture)")]
		b.pressed.connect(func():
			if _picked_extras.has(e):
				_picked_extras.erase(e)
			else:
				_picked_extras.append(e)
			_refresh())
		_extras.add_child(b)
	var lines := []
	lines.append("%s : %s" % [TranslationServer.translate("Sur le comptoir"),
		(TranslationServer.translate(str(Catalog.get_item(_picked_plant).get("name", ""))) if _picked_plant != "" else "—")
		+ ("" if _picked_extras.is_empty() else " + " + ", ".join(PackedStringArray(_picked_extras.map(func(x): return String(TranslationServer.translate(str(EXTRAS[x].name))))))))])
	var seconds := (Time.get_ticks_msec() - _opened_ms) / 1000.0
	lines.append(TranslationServer.translate("Rapide = meilleur pourboire") + " · %d s" % int(seconds))
	_summary.text = "\n".join(lines)
	_wrap.disabled = _picked_plant == ""


func _extra_available(e: String) -> bool:
	if not EXTRAS[e].has("stock") or _economy == null:
		return true
	for id in EXTRAS[e].stock:
		if int(_economy.stock_of(id)) > 0:
			return true
	return false


func _on_wrap() -> void:
	if _picked_plant == "":
		return
	var result := score(order, _picked_plant, _picked_extras)
	result["plant_id"] = _picked_plant
	result["extras_used"] = _picked_extras.duplicate()
	result["seconds"] = (Time.get_ticks_msec() - _opened_ms) / 1000.0
	result["speed"] = clampf(1.0 - float(result.seconds) / FAST_SECONDS, 0.0, 1.0)
	visible = false
	wrapped.emit(result)

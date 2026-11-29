extends Node
## The Field Compendium (key K): an illustrated parchment guide of the shop's
## species, each with its picture, foliage, light, glow and magical effect.
## Mystery clients (CounterCustomers, "riddle" walk-ins) describe what they
## want with a riddle instead of a name: the compendium then opens on their
## riddle, listing the specimens in stock, and the player hands over the one
## they deduce ("Remettre"). The right one pays a big bonus; the wrong one
## sends the client away (the compendium tells which it was).
## Added by RoomBuilder with every room. Solved riddles are counted for the
## session (shown in the header).

const INK := Color("#2B2620")
const SAGE := Color("#3E6B48")
const BRASS := Color("#B5894C")

## id -> [foliage, light, glow, effect, riddle]
const TRAITS := {
	"glow_fern": ["Frondes argent-bleuté", "Mi-ombre", "Luit dans la pénombre", "Apaise l'insomnie",
		"Je cherche un spécimen aux feuilles argentées, qui apaise l'insomnie et luit dans la pénombre."],
	"moon_lavender": ["Épis mauves argentés", "Plein soleil", "Scintille sous la lune", "Chasse les angoisses du soir",
		"Il me faut des épis mauves qui scintillent sous la lune et chassent les angoisses du soir."],
	"crystal_rose": ["Pétales de cristal violet", "Lumineux", "Éclat d'améthyste", "Attire la chance en amour",
		"Une fleur aux pétales durs comme le verre, couleur d'améthyste, qui attire la chance en amour."],
	"bonsai": ["Petit arbre noueux, feuilles vert sombre", "Lumineux", "Aucune lueur", "Aide l'esprit à se concentrer",
		"Un arbre minuscule et noueux, vieux comme un sage, qui aide l'esprit à se concentrer."],
	"monstera": ["Grandes feuilles découpées comme de la dentelle", "Mi-ombre", "Aucune lueur", "Purifie l'air des pièces",
		"De grandes feuilles trouées comme de la dentelle, pour purifier l'air de mon salon."],
	"cactus": ["Tiges charnues hérissées d'épines", "Plein soleil", "Aucune lueur", "Garde la maison des mauvais esprits",
		"Il boit à peine, se hérisse d'épines et garde la maison des mauvais esprits."],
	"star_cactus": ["Étoile charnue tachetée de blanc", "Plein soleil", "Étincelle la nuit", "Porte bonheur aux voyageurs",
		"Une petite étoile charnue, tachetée de blanc, qui porte bonheur à ceux qui partent en voyage."],
	"calathea": ["Feuilles peintes rose et vert, repliées le soir", "Ombre", "Aucune lueur", "Favorise les rêves paisibles",
		"Ses feuilles peintes se replient comme des mains le soir venu, et mes rêves deviennent paisibles."],
	"glow_calathea": ["Feuilles peintes phosphorescentes", "Ombre", "Luit d'un vert doux", "Guide les rêveurs perdus",
		"Des feuilles peintes qui luisent d'un vert doux quand on éteint la lampe, pour guider les rêveurs."],
	"pothos": ["Lianes de feuilles en cœur marbrées d'or", "Mi-ombre", "Aucune lueur", "Attire la prospérité",
		"Une liane aux feuilles en cœur, marbrées d'or, qui fait entrer la prospérité dans une boutique."],
	"sansevieria": ["Longues feuilles dressées comme des épées", "Ombre", "Aucune lueur", "Protège le sommeil",
		"Des feuilles raides et dressées comme des épées, qui veillent sur le sommeil de toute la maison."],
	"enchanted_citrus": ["Petit agrume aux fruits dorés", "Plein soleil", "Fruits lumineux", "Redonne de l'énergie",
		"Un petit arbre aux fruits dorés qui brillent, pour me redonner de l'énergie le matin."],
	"moon_flower": ["Fleurs blanches ouvertes la nuit", "Mi-ombre", "Luit d'un blanc laiteux", "Révèle les secrets",
		"Ses fleurs blanches ne s'ouvrent que la nuit, et dit-on, elles révèlent les secrets."],
	"neon_flytrap": ["Pièges dentés couleur néon", "Lumineux", "Bords fluorescents", "Chasse les nuisibles",
		"Elle a des mâchoires dentées aux bords fluorescents et chasse tous les nuisibles de la cuisine."],
	"star_fern": ["Frondes ouvertes en étoile", "Mi-ombre", "Pointes scintillantes", "Chante doucement à l'aube",
		"Une fougère aux frondes en étoile qui, paraît-il, chante doucement à l'aube."],
	"boston_fern": ["Frondes vertes retombantes", "Ombre", "Aucune lueur", "Humidifie l'air",
		"De longues frondes vertes qui retombent en cascade et rendent l'air bien humide."],
	"string_of_hearts": ["Chapelet de petits cœurs argentés", "Mi-ombre", "Aucune lueur", "Réconcilie les amoureux fâchés",
		"Un chapelet de petits cœurs argentés qui pend, pour réconcilier deux amoureux fâchés."],
	"orchid": ["Fleurs délicates aux pétales mouchetés", "Mi-ombre", "Aucune lueur", "Inspire l'élégance",
		"Des fleurs délicates aux pétales mouchetés, qui inspirent l'élégance à qui les regarde."],
	"floating_fern": ["Fougère qui flotte au-dessus du pot", "Mi-ombre", "Halo bleuté", "Allège les cœurs lourds",
		"Une fougère qui flotte au-dessus de son pot, dans un halo bleuté, pour alléger un cœur lourd."],
}

static var solved := 0

var _layer: CanvasLayer
var _panel: PanelContainer
var _list: VBoxContainer
var _header: Label
var _riddle: Label
var _counter: Node
var _answer: Callable


static func has_riddle(id: String) -> bool:
	return TRAITS.has(id)


static func note_solved() -> void:
	solved += 1


static func riddle_of(id: String) -> String:
	return str(TRAITS[id][4]) if TRAITS.has(id) else ""


func _ready() -> void:
	name = "FieldCompendium"
	add_to_group("field_compendium")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_K:
		if _layer and _layer.visible:
			close()
		else:
			open_browse()
		get_viewport().set_input_as_handled()


## Just the guide (key K), or the waiting mystery client's riddle.
func open_browse() -> void:
	var counter := get_tree().get_first_node_in_group("counter_customers")
	if counter and counter.has_method("riddle_waiting") and counter.riddle_waiting():
		counter.reopen_riddle()
		return
	_counter = null
	_answer = Callable()
	_show("", false)


## Opened by a mystery client: their riddle and the specimens in stock.
func open_riddle(counter: Node, riddle: String, answer: Callable) -> void:
	_counter = counter
	_answer = answer
	_show(riddle, true)


func close() -> void:
	if _layer:
		_layer.visible = false


func _process(_delta: float) -> void:
	# The client left (out of patience): the riddle page closes.
	if _layer and _layer.visible and _answer.is_valid() and _counter and not _counter.riddle_waiting():
		close()


func _show(riddle: String, answering: bool) -> void:
	_ensure_panel()
	_layer.visible = true
	_header.text = tr("❦ Compendium de terrain") + ("   ·   " + tr("énigmes résolues : %d") % solved)
	_riddle.visible = answering
	_riddle.text = "« %s »\n%s" % [tr(riddle), tr("Compare feuillage, lumière, lueur et effet, puis remets le bon spécimen.")]
	for child in _list.get_children():
		child.queue_free()
	var economy := get_tree().get_first_node_in_group("economy")
	var ids := TRAITS.keys()
	ids.sort_custom(func(a, b): return tr(_name(a)) < tr(_name(b)))
	var shown := 0
	for id in ids:
		var stock: int = int(economy.stock_of(id)) if economy else 0
		if answering and stock <= 0:
			continue
		_list.add_child(_entry(str(id), stock, answering))
		shown += 1
	if shown == 0:
		var none := Label.new()
		none.text = tr("Aucun spécimen du compendium en stock… commande-en au catalogue.")
		none.add_theme_color_override("font_color", INK)
		_list.add_child(none)
	Sfx.play("clink", -10.0)


func _name(id: String) -> String:
	return str(Catalog.get_item(id).get("name", id))


func _entry(id: String, stock: int, answering: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon_path := str(Catalog.get_item(id).get("icon", ""))
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(56, 56)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if icon_path != "" and ResourceLoader.exists(icon_path):
		picture.texture = load(icon_path)
	row.add_child(picture)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var title := Label.new()
	title.text = "%s   (%s)" % [tr(_name(id)), tr("en stock : %d") % stock]
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", SAGE)
	text.add_child(title)
	var traits: Array = TRAITS[id]
	var details := Label.new()
	details.text = "%s : %s\n%s : %s  ·  %s : %s\n%s : %s" % [tr("Feuillage"), tr(traits[0]), tr("Lumière"), tr(traits[1]),
		tr("Lueur"), tr(traits[2]), tr("Effet magique"), tr(traits[3])]
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size", 13)
	details.add_theme_color_override("font_color", INK)
	text.add_child(details)
	if answering:
		var give := Button.new()
		give.text = tr("Remettre")
		give.focus_mode = Control.FOCUS_NONE
		give.custom_minimum_size = Vector2(110, 40)
		give.pressed.connect(func():
			close()
			if _answer.is_valid():
				_answer.call(id))
		row.add_child(give)
	return row


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 14
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.theme = preload("res://ui/botanical_theme.tres")
	_panel.custom_minimum_size = Vector2(640, 520)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	_header = Label.new()
	_header.add_theme_font_size_override("font_size", 21)
	_header.add_theme_color_override("font_color", SAGE)
	column.add_child(_header)
	_riddle = Label.new()
	_riddle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_riddle.add_theme_font_size_override("font_size", 15)
	_riddle.add_theme_color_override("font_color", BRASS.darkened(0.35))
	column.add_child(_riddle)
	var rule := ColorRect.new()
	rule.color = BRASS
	rule.custom_minimum_size = Vector2(0, 2)
	column.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	var close_button := Button.new()
	close_button.text = tr("Fermer (K)")
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	column.add_child(close_button)

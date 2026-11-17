extends Control
## The Enchanted Grimoire: a leather-bound book opened from the "Grimoire"
## button of the top bar.
##   left page   every species of magical creature, healed ones with their
##               portrait and how many were healed, the others still "???"
##   right page  the chosen creature's lore, symptoms and preferred remedies,
##               or the "Recettes" page: every potion recipe discovered
## Reads counter_customers (healed, known recipes); nothing to save here.
## Created by economy_ui.

const LEATHER := Color(0.36, 0.2, 0.12)
const PAGE := Color(0.96, 0.9, 0.76)
const INK := Color(0.28, 0.18, 0.1)
## A line of lore for each bestiary family (hand-written customers use their
## own words).
const LORE := {
	"dryad": "Esprits nés des vieilles forêts, ils se nourrissent de lumière et de sève. Leur feuillage s'éteint quand la magie de la lune leur manque.",
	"gargoyle": "Petites sentinelles de pierre des toits de la ville. Elles s'éveillent la nuit et tiennent beaucoup à l'éclat de leur granit.",
	"alchemist": "Sorciers et alchimistes excentriques, toujours au bord d'une grande découverte… ou d'une explosion.",
	"alchemist_blob": "Apprentis pressés, renverseurs de chaudrons professionnels. Leur grimoire a souvent plus de caractère qu'eux.",
	"fairy": "Fées et lutins des éléments : feu, eau, vent, terre, givre. Leur poussière brille tant qu'ils trouvent des essences de plantes rares.",
	"owl": "Hiboux et chouettes enchantés, messagers infatigables des sorciers. Ils voient dans le noir… tant qu'on veille sur leur sommeil.",
	"frog": "Grenouilles géantes et crapauds magiques des marais de lune. Leur peau a besoin d'une sève toujours fraîche.",
	"fox": "Renards mystiques à deux queues : la seconde, spectrale, brûle d'un feu qui ne réchauffe pas. Maîtres des illusions.",
	"legendary": "Créatures légendaires, rarissimes. Elles ne viennent qu'aux boutiques les plus réputées, et seul l'Élixir légendaire peut les soigner.",
}

var customers: Node
var _book: PanelContainer
var _list: VBoxContainer
var _title: Label
var _portrait: TextureRect
var _text: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func toggle() -> void:
	_book.visible = not _book.visible
	if _book.visible:
		Sfx.play("parchment")
		_refresh()
		# Centred on the screen, whatever its size.
		_book.reset_size()
		_book.global_position = (get_viewport().get_visible_rect().size - _book.size) * 0.5


## The species: each bestiary family, and each hand-written customer.
func _species() -> Array:
	var list := []
	if customers == null:
		return list
	var seen := {}
	for i in customers._strange().size():
		var profile: Dictionary = customers._strange()[i]
		var key := str(profile.get("family", profile.who))
		if key == "legendary":
			key = str(profile.who)
		if seen.has(key):
			continue
		seen[key] = true
		list.append({"key": key, "profile": profile})
	return list


func _healed(key: String) -> int:
	if customers == null:
		return 0
	return int(customers.get("healed").get(key, 0)) if customers.get("healed") is Dictionary else 0


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var recipes := Button.new()
	recipes.text = "• " + tr("Recettes de potions")
	recipes.flat = true
	recipes.alignment = HORIZONTAL_ALIGNMENT_LEFT
	recipes.add_theme_color_override("font_color", Color(0.5, 0.25, 0.1))
	recipes.pressed.connect(_show_recipes)
	_list.add_child(recipes)
	var healed_count := 0
	var species := _species()
	for entry in species:
		var count := _healed(entry.key)
		var button := Button.new()
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color", INK if count > 0 else Color(0.55, 0.5, 0.42))
		if count > 0:
			healed_count += 1
			button.text = "%s  ×%d" % [_species_name(entry), count]
			button.pressed.connect(_show_species.bind(entry))
		else:
			button.text = "???"
			button.pressed.connect(_show_unknown)
		_list.add_child(button)
	_title.text = tr("Grimoire enchanté") + " · %d / %d" % [healed_count, species.size()]
	_show_recipes()


func _species_name(entry: Dictionary) -> String:
	var profile: Dictionary = entry.profile
	if profile.has("family") and profile.family != "legendary":
		# "Mousse, l'esprit de la forêt" -> "l'esprit de la forêt"
		var who := str(profile.who)
		var comma := who.find(", ")
		return tr(who.substr(comma + 2) if comma >= 0 else who)
	return tr(str(profile.who))


func _show_species(entry: Dictionary) -> void:
	var profile: Dictionary = entry.profile
	var icon := "res://assets/icons/creature_%s.svg" % str(profile.get("portrait", "person"))
	_portrait.texture = load(icon) if ResourceLoader.exists(icon) else null
	_portrait.visible = true
	var lore := str(LORE.get(str(profile.get("family", "")), ""))
	if lore == "":
		lore = tr(str(profile.say))
	var remedies := []
	for id in profile.get("remedies", [profile.get("remedy", "")]):
		if customers.REMEDIES.has(id):
			remedies.append(tr(customers.REMEDIES[id].name))
	_text.text = "%s\n\n%s\n\n%s : %s\n\n%s : %s\n\n%s : %d" % [_species_name(entry).to_upper(), tr(lore),
		tr("Symptômes"), tr(str(profile.symptoms)), tr("Remèdes préférés"), ", ".join(remedies),
		tr("Soignés"), _healed(entry.key)]
	Sfx.play("sparkle", -10.0)


func _show_unknown() -> void:
	_portrait.visible = false
	_text.text = tr("Cette page est encore vierge. Soigne une créature de cette espèce pour que le grimoire révèle ses secrets.")


func _show_recipes() -> void:
	_portrait.visible = false
	var lines := [tr("RECETTES DE POTIONS"), ""]
	if customers:
		for id in customers.REMEDIES:
			if bool(customers.REMEDIES[id].get("mythic", false)):
				continue
			var known: bool = customers.known.has(id)
			lines.append("%s %s\n    %s" % ["•" if known else "·", customers.recipe_name(id), customers._formula(id) if known else "???"])
	# The hidden pages: mythic potions, three rare ingredients from three
	# different regions.
	if customers:
		lines.append("")
		lines.append(tr("PAGES INTERDITES"))
		for id in customers.REMEDIES:
			if not bool(customers.REMEDIES[id].get("mythic", false)):
				continue
			var found: bool = customers.known.has(id)
			lines.append("%s %s\n    %s" % ["✦" if found else "·", customers.recipe_name(id),
				customers._formula(id) if found else tr("Trois ingrédients rares de trois régions différentes…")])
	_text.text = "\n".join(lines)


func _build() -> void:
	_book = PanelContainer.new()
	_book.visible = false
	_book.z_index = 25
	var leather := StyleBoxFlat.new()
	leather.bg_color = LEATHER
	leather.set_corner_radius_all(16)
	leather.set_content_margin_all(18)
	leather.border_color = Color(0.75, 0.55, 0.25)
	leather.set_border_width_all(4)
	leather.shadow_color = Color(0, 0, 0, 0.5)
	leather.shadow_size = 14
	_book.add_theme_stylebox_override("panel", leather)
	_book.custom_minimum_size = Vector2(860, 520)
	_book.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_book.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_book.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_book)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_book.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle)
	header.add_child(close)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 6)
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(pages)
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAGE
	paper.set_corner_radius_all(6)
	paper.set_content_margin_all(14)
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", paper)
	left.custom_minimum_size = Vector2(300, 0)
	pages.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", paper)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(right)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 10)
	right.add_child(right_box)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(96, 96)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_box.add_child(_portrait)
	var text_scroll := ScrollContainer.new()
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_box.add_child(text_scroll)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("font_color", INK)
	_text.add_theme_font_size_override("font_size", 15)
	text_scroll.add_child(_text)

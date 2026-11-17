extends Node
## I18n (autoload): the game in four languages. French is the source; the
## English, Spanish and Arabic texts come from data/i18n.json (the central
## translation dictionary, built by tools/build_translations.py plus the
## additions merged into it) and are registered with Godot's
## TranslationServer, so interface texts translate themselves and code
## passes formatted texts through tr(). NPC lines have their own versions in
## data/dialogues.json ("lines_en", "lines_es", "lines_ar"). The choice is
## kept in the settings and in save_game.json.
##
## Switching language refreshes everything already on screen, live: every
## label, button, tooltip and 3D sign whose text is a known translation is
## put back into the new language (retranslate()), then language_changed
## lets the panels that build formatted texts rebuild them. Arabic turns the
## whole interface right-to-left (the root window's layout direction), with
## connected letter shaping by the text server.

signal language_changed(code: String)

## [code, name in its own language]
const LANGUAGES := [["fr", "Français"], ["en", "English"], ["ar", "العربية"], ["es", "Español"]]

## Any translated text (in any language) -> its French source.
var _source_of := {}


func _ready() -> void:
	var data := GameData.load_file("i18n.json")
	# French is the source, but Godot falls back to English for a locale
	# without its own table: French gets an identity table so the texts stay
	# French.
	var french := Translation.new()
	french.locale = "fr"
	var sources := {}
	for code in data:
		for source in data[code]:
			sources[source] = true
	for source in sources:
		french.add_message(source, source)
	_add_bestiary_names(french)
	TranslationServer.add_translation(french)
	for code in data:
		var translation := Translation.new()
		translation.locale = code
		var table: Dictionary = data[code]
		for source in table:
			translation.add_message(source, str(table[source]))
			_source_of[str(table[source])] = source
			_source_of[source] = source
		_add_bestiary_names(translation)
		TranslationServer.add_translation(translation)
	set_language(str(GameSettings.get_value("language", "fr")), false)
	# Panels built later (popups, other scenes) read in the right direction too.
	get_tree().node_added.connect(_on_node_added)


func language() -> String:
	return str(GameSettings.get_value("language", "fr"))


func language_name(code := "") -> String:
	var wanted := code if code else language()
	for entry in LANGUAGES:
		if entry[0] == wanted:
			return entry[1]
	return wanted


func is_rtl(code := "") -> bool:
	return (code if code else language()) == "ar"


func set_language(code: String, remember := true) -> void:
	TranslationServer.set_locale(code)
	if remember:
		GameSettings.set_value("language", code)
	_apply_direction()
	language_changed.emit(code)
	if is_inside_tree():
		retranslate.call_deferred()


## The next language in the list (for a single cycling button).
func cycle() -> void:
	var codes := LANGUAGES.map(func(entry): return entry[0])
	set_language(codes[(codes.find(language()) + 1) % codes.size()])


## The French source of a text shown on screen ("" if unknown).
func source_of(text: String) -> String:
	return str(_source_of.get(text, ""))


## The bestiary's visitors are named "Name, title" from two translated
## parts: each language gets the whole name too.
func _add_bestiary_names(translation: Translation) -> void:
	var comma := "، " if translation.locale == "ar" else ", "
	for profile in Bestiary.variants():
		if not profile.has("who_name"):
			continue
		var name := str(translation.get_message(str(profile.who_name)))
		var title := str(translation.get_message(str(profile.who_title)))
		var whole := (name if name != "" else str(profile.who_name)) + comma + (title if title != "" else str(profile.who_title))
		translation.add_message(str(profile.who), whole)
		_source_of[whole] = str(profile.who)


## Arabic reads right to left: every text panel and parchment (each
## PanelContainer, with what it holds) is laid out right to left; the
## screen layout itself (where the HUD pieces stand) stays as designed.
func _apply_direction() -> void:
	if not is_inside_tree():
		return
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_LTR)
	for node in get_tree().root.find_children("*", "PanelContainer", true, false):
		_set_panel_direction(node)


## The panel's contents read right to left; the panel itself keeps its
## place on screen (an RTL control mirrors its own position too).
func _set_panel_direction(panel: Control) -> void:
	panel.layout_direction = Control.LAYOUT_DIRECTION_INHERITED
	for child in panel.get_children():
		if child is Control:
			child.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_rtl() else Control.LAYOUT_DIRECTION_INHERITED


## Puts every text already on screen into the current language.
func retranslate() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().root.find_children("*", "", true, false):
		_retranslate_node(node)


func _retranslate_node(node: Node) -> void:
	if node is Label or node is Button or node is Label3D or node is LineEdit and node.placeholder_text != "":
		if node is LineEdit:
			node.placeholder_text = _translated(node.placeholder_text)
		else:
			node.text = _translated(node.text)
	elif node is RichTextLabel and not node.bbcode_enabled:
		node.text = _translated(node.text)
	if node is Control and node.tooltip_text != "":
		node.tooltip_text = _translated(node.tooltip_text)
	if node is OptionButton:
		for i in node.item_count:
			node.set_item_text(i, _translated(node.get_item_text(i)))


## `text` in the current language, if it is a known text (line by line for
## several lines); otherwise unchanged.
func _translated(text: String) -> String:
	if text == "":
		return text
	var source := source_of(text)
	if source != "":
		return str(TranslationServer.translate(source))
	if text.contains("\n"):
		var lines := text.split("\n")
		var changed := false
		for i in lines.size():
			var line_source := source_of(lines[i])
			if line_source != "":
				lines[i] = str(TranslationServer.translate(line_source))
				changed = true
		if changed:
			return "\n".join(lines)
	return text


func _on_node_added(node: Node) -> void:
	if node is Control and node.get_parent() is PanelContainer:
		node.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_rtl() else Control.LAYOUT_DIRECTION_INHERITED

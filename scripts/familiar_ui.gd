extends Node
## The familiar's adoption card: three companions side by side (Calico
## Witch-Cat, Pocket Ember-Dragon, Starlight Barn Owl), each with what it
## does for the shop. Opened by the "Familier" button of the top bar, and
## once by itself a little after the first arrival. Created by economy_ui.

const OFFER_AFTER := 25.0

var _layer: CanvasLayer


func _ready() -> void:
	get_tree().create_timer(OFFER_AFTER).timeout.connect(_offer)


func _familiar() -> Node:
	return get_tree().get_first_node_in_group("familiar")


## First visit: the card opens by itself once.
func _offer() -> void:
	var familiar := _familiar()
	if familiar == null or familiar.offered or str(familiar.kind) != "":
		return
	var ui := get_parent() as Control
	if ui and ui.modulate.a < 0.99:
		get_tree().create_timer(10.0).timeout.connect(_offer)
		return
	familiar.offered = true
	if not is_instance_valid(_layer):
		toggle()


func toggle() -> void:
	if is_instance_valid(_layer):
		_close()
		return
	var familiar := _familiar()
	if familiar == null:
		return
	Sfx.play("parchment")
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.96, 0.91, 0.78)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(20)
	paper.border_color = Color(0.62, 0.42, 0.2)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.35)
	paper.shadow_size = 12
	panel.add_theme_stylebox_override("panel", paper)
	_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = tr("Adopter un familier")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.42, 0.22, 0.1))
	box.add_child(title)
	var intro := Label.new()
	intro.text = tr("Ton familier se promène dans la boutique, fait la sieste sur les tapis et rend les créatures plus patientes et plus généreuses.") \
		if str(familiar.kind) == "" else tr("Ton familier : %s. Tu peux en changer à tout moment.") % familiar.familiar_name()
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(720, 0)
	intro.add_theme_color_override("font_color", Color(0.38, 0.27, 0.18))
	box.add_child(intro)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var accents := {"cat": Color(0.55, 0.35, 0.7), "dragon": Color(0.85, 0.38, 0.15), "owl": Color(0.3, 0.42, 0.7)}
	for id in familiar.FAMILIARS:
		var info: Dictionary = familiar.FAMILIARS[id]
		var card := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1.0, 0.97, 0.9)
		style.set_corner_radius_all(8)
		style.set_content_margin_all(12)
		style.border_color = accents[id]
		style.set_border_width_all(4 if str(familiar.kind) == id else 2)
		card.add_theme_stylebox_override("panel", style)
		card.custom_minimum_size = Vector2(232, 0)
		row.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		card.add_child(column)
		var name_label := Label.new()
		name_label.text = tr(str(info.name))
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.add_theme_font_size_override("font_size", 18)
		name_label.add_theme_color_override("font_color", accents[id])
		column.add_child(name_label)
		var text := Label.new()
		text.text = tr(str(info.text))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(208, 0)
		text.add_theme_font_size_override("font_size", 13)
		text.add_theme_color_override("font_color", Color(0.35, 0.26, 0.18))
		column.add_child(text)
		var perk := Label.new()
		perk.text = tr("Patience des clients +%d %%\nPourboires +%d %%") % [
			roundi((float(info.patience) - 1.0) * 100.0), roundi((float(info.tips) - 1.0) * 100.0)]
		perk.add_theme_font_size_override("font_size", 13)
		perk.add_theme_color_override("font_color", Color(0.25, 0.45, 0.25))
		column.add_child(perk)
		var adopt := Button.new()
		adopt.text = tr("Ton familier") if str(familiar.kind) == id else tr("Adopter")
		adopt.disabled = str(familiar.kind) == id
		adopt.focus_mode = Control.FOCUS_NONE
		adopt.custom_minimum_size = Vector2(0, 38)
		adopt.pressed.connect(_adopt.bind(id))
		column.add_child(adopt)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	box.add_child(close)
	# Centred on screen (anchors), growing both ways from the centre, and
	# re-centred once the wrapped texts know their height: nothing clipped.
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_recenter.call_deferred(panel)


func _recenter(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var wanted := panel.get_combined_minimum_size()
	# Too tall for a small window: scaled down to fit, with a margin.
	var fit := minf(1.0, minf((screen.x - 40.0) / wanted.x, (screen.y - 40.0) / wanted.y))
	panel.scale = Vector2.ONE * fit
	panel.position = (screen - wanted * fit) * 0.5


func _adopt(id: String) -> void:
	var familiar := _familiar()
	if familiar == null:
		return
	familiar.adopt(id)
	_close()
	var ui := get_parent()
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Bienvenue à %s, le nouveau familier de la boutique !") % familiar.familiar_name())


func _close() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null

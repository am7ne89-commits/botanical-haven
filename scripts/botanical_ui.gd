extends Node
## Phase 7 "Tactile Botanical Apothecary" look (ui/botanical_theme.tres):
## warm cream parchment panels (#F6EFE2), linen cards and buttons (#EAE0CE),
## charcoal ink (#2B2620), forest sage accents (#3E6B48), antique brass
## borders (#B5894C, 2 px, 12 px corners, 16 px padding).
##   - The theme is the window's default and replaces the main scene's old
##     menu theme, so every panel, button and label without its own style
##     takes it.
##   - Panels built in code with a dark "glass" box become field-journal
##     parchment pages, and their light text turns to ink.
##   - Close buttons ("Fermer", "X", "×", "✕") become round red wax seals
##     with an X, at the panel's top-right.
##   - The "Vue d'ensemble" camera button moves to the bottom-right corner,
##     out of the HUD's way.
## Watches new nodes too (panels opened later). Created by UIManager.

const THEME := preload("res://ui/botanical_theme.tres")
const INK := Color("#2B2620")
const PARCHMENT := Color("#F6EFE2")
const BRASS := Color("#B5894C")
const WAX := Color("#8E2F3A")
const CLOSE_TEXTS := ["Fermer", "X", "x", "×", "✕", "✖", "Close"]

var _seal: StyleBoxFlat
var _seal_hover: StyleBoxFlat


func _ready() -> void:
	_seal = _wax(WAX)
	_seal_hover = _wax(WAX.lightened(0.12))
	get_tree().root.theme = THEME
	get_tree().node_added.connect(func(node): _check.call_deferred(node))
	_restyle_all.call_deferred()
	print("📜 Thème apothicaire botanique appliqué (parchemin, lin, encre, sauge, laiton)")


func _restyle_all() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	for node in root.find_children("*", "Control", true, false):
		_check(node)


func _check(node) -> void:
	if not is_instance_valid(node) or not (node is Control):
		return
	var control := node as Control
	# The old in-scene menu theme gives way to the botanical one.
	if control.theme != null and control.theme != THEME and control.theme.resource_path.contains("::"):
		control.theme = THEME
	if control is PanelContainer or control is Panel:
		_parchment(control)
	elif control is Button:
		_button(control as Button)
	elif control is Label:
		_ink(control as Label)


## A dark code-built box becomes a parchment page.
func _parchment(panel: Control) -> void:
	if panel.has_meta("no_parchment"):
		return
	if not panel.has_theme_stylebox_override("panel"):
		return
	var box: StyleBox = panel.get_theme_stylebox("panel")
	if not (box is StyleBoxFlat):
		return
	var flat := box as StyleBoxFlat
	if flat.bg_color.get_luminance() > 0.45 or flat.bg_color.a < 0.3:
		return
	var page := (THEME.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	page.content_margin_left = maxf(flat.content_margin_left, 8.0)
	page.content_margin_right = maxf(flat.content_margin_right, 8.0)
	page.content_margin_top = maxf(flat.content_margin_top, 6.0)
	page.content_margin_bottom = maxf(flat.content_margin_bottom, 6.0)
	panel.add_theme_stylebox_override("panel", page)
	panel.material = null
	panel.set_meta("parchment", true)
	for label in panel.find_children("*", "Label", true, false):
		_ink(label)


## Light text on a parchment page becomes ink (or sage for coloured titles).
func _ink(label: Label) -> void:
	if not label.has_theme_color_override("font_color") or not _on_parchment(label):
		return
	var color := label.get_theme_color("font_color")
	if color.get_luminance() < 0.6:
		return
	var tinted := color.s > 0.35
	label.add_theme_color_override("font_color", Color("#3E6B48") if tinted else INK)


func _on_parchment(control: Control) -> bool:
	var node := control.get_parent()
	while node:
		if node.has_meta("parchment"):
			return true
		node = node.get_parent()
	return false


func _button(button: Button) -> void:
	if button.text == "Vue d'ensemble" and not button.has_meta("moved"):
		button.set_meta("moved", true)
		button.anchor_left = 1.0
		button.anchor_right = 1.0
		button.anchor_top = 1.0
		button.anchor_bottom = 1.0
		button.offset_left = -196
		button.offset_right = -16
		button.offset_top = -52
		button.offset_bottom = -16
		return
	if not CLOSE_TEXTS.has(button.text.strip_edges()) or button.has_meta("wax_seal"):
		return
	button.set_meta("wax_seal", true)
	button.text = "X"
	button.tooltip_text = tr("Fermer")
	button.custom_minimum_size = Vector2(36, 36)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for state in ["normal", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, _seal)
	button.add_theme_stylebox_override("hover", _seal_hover)
	button.add_theme_stylebox_override("pressed", _seal_hover)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, PARCHMENT)
	button.add_theme_font_size_override("font_size", 16)


func _wax(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.set_border_width_all(2)
	box.border_color = BRASS
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	box.shadow_color = Color(0.17, 0.15, 0.12, 0.3)
	box.shadow_size = 3
	return box

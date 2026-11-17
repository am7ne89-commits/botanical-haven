extends Control
## The contract, as an illustrated apothecary parchment: the client's name
## and story, the requirements with their pictures, the reward and the
## deadline. Sign it by dragging the mouse across the line at the bottom:
## once the signature is long enough a red wax seal is pressed, the sheet
## flies off to the job board and `signed` is emitted. (Negotiating happens
## in the conversation before.)
## The sheet has a fixed width: wrapped text inside a panel with no width
## used to stretch it off screen and the page looked blank.

signal signed(contract: Dictionary)
signal declined(contract: Dictionary)

## Ink needed (in pixels of stroke) for the signature to count.
const SIGNATURE_LENGTH := 160.0


## The signature line: drag the mouse to draw, strokes stay until cleared.
class SignaturePad extends Control:
	signal finished

	var strokes: Array[PackedVector2Array] = []
	var ink := 0.0
	var locked := false
	var _drawing := false

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 90)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS

	func clear() -> void:
		strokes.clear()
		ink = 0.0
		locked = false
		_drawing = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if locked:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_drawing = event.pressed
			if event.pressed:
				strokes.append(PackedVector2Array([event.position]))
			elif ink >= SIGNATURE_LENGTH:
				finished.emit()
			accept_event()
		elif event is InputEventMouseMotion and _drawing and not strokes.is_empty():
			var point: Vector2 = event.position.clamp(Vector2.ZERO, size)
			var stroke := strokes[-1]
			# Skip tiny moves: fewer points to draw, same look.
			if stroke[-1].distance_to(point) < 2.0:
				return
			ink += stroke[-1].distance_to(point)
			stroke.append(point)
			strokes[-1] = stroke
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var line_y := size.y - 18.0
		draw_line(Vector2(12, line_y), Vector2(size.x - 12, line_y), Color(0.45, 0.36, 0.28, 0.6), 1.5)
		if strokes.is_empty():
			draw_string(get_theme_default_font(), Vector2(16, line_y - 10), tr("Signez ici en glissant la souris"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 0.36, 0.28, 0.55))
		for stroke in strokes:
			if stroke.size() > 1:
				draw_polyline(stroke, Color(0.12, 0.16, 0.42), 2.5, true)

## Used to word the requirements.
@export var weather: Node
@export var style: Node

const WIDTH := 600.0
const INK := Color(0.33, 0.22, 0.13)
const INK_SOFT := Color(0.46, 0.35, 0.24)
const SEPIA_GREEN := Color(0.3, 0.42, 0.28)
## Pictures for requirements that are not a catalogue item.
const CHECK_ICONS := {
	"plants": "res://assets/icons/bush.svg", "stage": "res://assets/icons/fern.svg", "healthy": "res://assets/icons/water_drop.svg",
	"happy": "res://assets/icons/water_drop.svg", "rarity": "res://assets/icons/orchid.svg", "ceiling": "res://assets/icons/ceiling_ivy.svg",
	"garland": "res://assets/icons/lamp.svg", "weather": "res://assets/icons/sun_need.svg", "floor": "res://assets/icons/rug.svg",
	"tint": "res://assets/icons/palette.svg",
}

var _panel: PanelContainer
var _title: Label
var _story: Label
var _body: Label
var _list: VBoxContainer
var _reward: Label
var _pad: SignaturePad
var _stamp: Control
var _clear_button: Button
var _decline_button: Button
var _contract := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_panel.visible = false


func show_contract(contract: Dictionary, zone_name: String) -> void:
	Sfx.play("parchment")
	_contract = contract
	var who := str(contract.person.get("name", "?"))
	_title.text = (tr("Contrat VIP de %s") if contract.get("vip", false) else tr("Contrat de %s")) % who
	_story.text = "« %s »" % tr(str(contract.get("text", "")))
	_body.text = "%s : %s   ·   %s : %s   ·   %s : %d %s" % [tr("Pièce"), tr(zone_name), tr("Style"), tr(str(contract.style)),
		tr("Délai"), int(contract.days), tr("jour(s)")]
	for child in _list.get_children():
		child.queue_free()
	var progress := Orders.progress({"checks": contract.checks}, get_tree(), weather, style)
	for i in progress.size():
		var check: Dictionary = progress[i]
		var spec: Dictionary = contract.checks[i] if i < contract.checks.size() else {}
		# "Plantes suspendues : 0 / 3" reads "Plantes suspendues : 3" here.
		var label := String(check.label)
		var parts := label.rsplit(": ", true, 1)
		if parts.size() == 2 and parts[1].contains(" / "):
			label = "%s: %s" % [parts[0], parts[1].get_slice(" / ", 1)]
		_list.add_child(_requirement_row(label, _icon_for(spec)))
	_reward.text = "%s : %d $   ·   %s : %d $   ·   +%d ★" % [tr("Budget versé à la signature"), int(contract.budget),
		tr("Récompense à la livraison"), int(contract.money), int(contract.reputation)]
	_pad.clear()
	_stamp.visible = false
	_clear_button.disabled = false
	_decline_button.disabled = false
	# Back in the middle, the previous signing animation undone.
	_panel.modulate.a = 1.0
	_panel.rotation = 0.0
	_panel.visible = true
	_panel.reset_size()
	_center.call_deferred()
	_panel.scale = Vector2(0.96, 0.96)
	create_tween().set_trans(Tween.TRANS_BACK).tween_property(_panel, "scale", Vector2.ONE, 0.2)


func _center() -> void:
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5
	_panel.pivot_offset = _panel.size * 0.5


func _icon_for(spec: Dictionary) -> String:
	var id := str(spec.get("id", ""))
	if not id.is_empty():
		var item := Catalog.get_item(id)
		if not item.is_empty():
			return str(item.icon)
	return CHECK_ICONS.get(str(spec.get("type", "")), "res://assets/icons/palette.svg")


func _requirement_row(text: String, icon_path: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var frame := PanelContainer.new()
	frame.set_meta("no_glass", true)
	var round := StyleBoxFlat.new()
	round.bg_color = Color(0.96, 0.91, 0.78)
	round.border_color = Color(0.62, 0.48, 0.3)
	round.set_border_width_all(1)
	round.set_corner_radius_all(16)
	round.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", round)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	frame.add_child(icon)
	row.add_child(frame)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 110, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", INK)
	row.add_child(label)
	return row


func close() -> void:
	_panel.visible = false


func is_open() -> bool:
	return _panel.visible


func _decline() -> void:
	close()
	declined.emit(_contract)


## Signature done: wax seal, then the sheet flies off to the job board.
func _on_signed() -> void:
	_pad.locked = true
	_clear_button.disabled = true
	_decline_button.disabled = true
	_stamp.visible = true
	_stamp.scale = Vector2(2.2, 2.2)
	_stamp.modulate.a = 0.0
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_stamp, "scale", Vector2.ONE, 0.25)
	tween.parallel().tween_property(_stamp, "modulate:a", 1.0, 0.15)
	tween.tween_interval(0.7)
	tween.tween_property(_panel, "scale", Vector2(0.15, 0.15), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_panel, "rotation", -0.3, 0.5)
	tween.parallel().tween_property(_panel, "position", _panel.position + Vector2(-size.x * 0.3, -size.y * 0.35), 0.5)
	tween.parallel().tween_property(_panel, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_finish_signing)


func _finish_signing() -> void:
	close()
	signed.emit(_contract)


func _build() -> void:
	# A burnt-brown frame around a parchment page (real paper, not glass).
	_panel = PanelContainer.new()
	_panel.set_meta("no_glass", true)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color(0.5, 0.34, 0.18)
	edge.set_corner_radius_all(6)
	edge.set_content_margin_all(5)
	edge.shadow_color = Color(0, 0, 0, 0.35)
	edge.shadow_size = 16
	_panel.add_theme_stylebox_override("panel", edge)
	add_child(_panel)
	var page := PanelContainer.new()
	page.set_meta("no_glass", true)
	_panel.add_child(page)
	var paper := StyleBoxTexture.new()
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	grain.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.86, 0.76, 0.58))
	ramp.set_color(1, Color(0.97, 0.92, 0.8))
	grain.color_ramp = ramp
	paper.texture = grain
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.set_content_margin_all(26)
	page.add_theme_stylebox_override("panel", paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(WIDTH - 56, 0)
	page.add_child(column)
	var crest := Label.new()
	crest.text = "✦  Botanical Haven · Apothicaire & Jardins  ✦"
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_font_size_override("font_size", 13)
	crest.add_theme_color_override("font_color", INK_SOFT)
	column.add_child(crest)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", SEPIA_GREEN)
	column.add_child(_title)
	column.add_child(_rule())
	_story = Label.new()
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size = Vector2(WIDTH - 56, 0)
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.add_theme_font_size_override("font_size", 16)
	_story.add_theme_color_override("font_color", INK)
	column.add_child(_story)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(WIDTH - 56, 0)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_theme_font_size_override("font_size", 14)
	_body.add_theme_color_override("font_color", INK_SOFT)
	column.add_child(_body)
	var needs := Label.new()
	needs.text = "Ce qui est demandé"
	needs.add_theme_font_size_override("font_size", 16)
	needs.add_theme_color_override("font_color", SEPIA_GREEN)
	column.add_child(needs)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	column.add_child(_list)
	column.add_child(_rule())
	_reward = Label.new()
	_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward.custom_minimum_size = Vector2(WIDTH - 56, 0)
	_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward.add_theme_font_size_override("font_size", 15)
	_reward.add_theme_color_override("font_color", Color(0.55, 0.38, 0.08))
	column.add_child(_reward)
	_pad = SignaturePad.new()
	_pad.finished.connect(_on_signed)
	column.add_child(_pad)
	# The red wax seal pressed when signed.
	_stamp = Control.new()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.custom_minimum_size = Vector2(84, 84)
	_stamp.size = Vector2(84, 84)
	_stamp.pivot_offset = Vector2(42, 42)
	_stamp.position = Vector2(WIDTH - 56 - 100, -6)
	var wax := Panel.new()
	wax.set_meta("no_glass", true)
	wax.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal := StyleBoxFlat.new()
	seal.bg_color = Color(0.68, 0.14, 0.12)
	seal.set_corner_radius_all(42)
	seal.border_color = Color(0.5, 0.08, 0.07)
	seal.set_border_width_all(4)
	wax.add_theme_stylebox_override("panel", seal)
	wax.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stamp.add_child(wax)
	var mark := Label.new()
	mark.text = "BH"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.add_theme_font_size_override("font_size", 26)
	mark.add_theme_color_override("font_color", Color(0.95, 0.72, 0.62))
	_stamp.add_child(mark)
	_pad.add_child(_stamp)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	_decline_button = _button("Refuser", _decline)
	_clear_button = _button("Effacer la signature", _pad.clear)
	buttons.add_child(_decline_button)
	buttons.add_child(_clear_button)


func _rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.55, 0.38, 0.2, 0.5)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 40)
	button.pressed.connect(action)
	return button

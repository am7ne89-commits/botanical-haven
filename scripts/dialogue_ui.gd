extends Control
## Visual-novel style dialogue box: a portrait of the visitor's face (drawn
## from their skin, hair and eye colours), their name, the text typed out
## letter by letter, and answer buttons. Click the text to show it all at once.

const CHARS_PER_SECOND := 45.0


## The speaker's face, drawn in 2D: cheap, and matches their 3D look.
class Face extends Control:
	var skin := Color(0.95, 0.8, 0.68)
	var hair := Color(0.3, 0.2, 0.14)
	var eyes := Color(0.25, 0.3, 0.35)
	var hair_style := "short"

	func show_person(person: Dictionary) -> void:
		# Colours may come back from the save as "#rrggbb" strings.
		skin = Color(person.get("skin", skin))
		hair = Color(person.get("hair", hair))
		eyes = Color(person.get("eyes", eyes))
		hair_style = str(person.get("hair_style", "short"))
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.34
		# Hair behind the head for long styles, a bun on top.
		if hair_style in ["long", "bob", "curly"]:
			draw_rect(Rect2(c + Vector2(-r * 1.08, -r * 0.4), Vector2(r * 2.16, r * (1.75 if hair_style == "long" else 1.25))), hair)
		if hair_style == "bun":
			draw_circle(c + Vector2(0, -r * 1.15), r * 0.42, hair)
		draw_circle(c + Vector2(-r, r * 0.1), r * 0.22, skin)
		draw_circle(c + Vector2(r, r * 0.1), r * 0.22, skin)
		draw_circle(c + Vector2(0, r * 0.08), r, skin)
		# Fringe: the top of the head.
		draw_arc(c + Vector2(0, r * 0.08), r * 0.93, PI * 1.05, PI * 1.95, 24, hair, r * 0.42)
		if hair_style == "curly":
			for i in 5:
				draw_circle(c + Vector2(-r * 0.8 + i * r * 0.4, -r * 0.62), r * 0.24, hair)
		for side in [-1.0, 1.0]:
			var eye := c + Vector2(side * r * 0.38, r * 0.12)
			draw_circle(eye, r * 0.17, Color(1, 1, 1))
			draw_circle(eye + Vector2(0, r * 0.02), r * 0.11, eyes)
			draw_circle(eye + Vector2(r * 0.04, -r * 0.04), r * 0.035, Color(1, 1, 1))
			draw_circle(c + Vector2(side * r * 0.6, r * 0.45), r * 0.12, Color(0.95, 0.55, 0.55, 0.35))
		draw_arc(c + Vector2(0, r * 0.42), r * 0.25, PI * 0.15, PI * 0.85, 12, skin.darkened(0.45), r * 0.07)

var _panel: PanelContainer
var _portrait: PanelContainer
var _initial: Label
var _face: Face
var _name: Label
var _text: Label
var _choices: HBoxContainer
var _typing := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


## speaker: {"name", "shirt", ...}; choices: [[label, Callable], ...].
func say(speaker: Dictionary, text: String, choices: Array) -> void:
	visible = true
	_name.text = speaker.get("name", "")
	_initial.text = String(speaker.get("name", "?")).substr(0, 1)
	var style := _portrait.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.bg_color = speaker.get("shirt", Color(0.6, 0.7, 0.6))
	_portrait.add_theme_stylebox_override("panel", style)
	# A face when we know what they look like, else their initial.
	var has_face := speaker.has("skin")
	_face.visible = has_face
	_initial.visible = not has_face
	if has_face:
		_face.show_person(speaker)
	_text.text = text
	_text.visible_ratio = 0.0
	_typing = true
	for child in _choices.get_children():
		child.queue_free()
	for choice in choices:
		var button := Button.new()
		button.text = choice[0]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 40)
		button.pressed.connect(_choose.bind(choice[1]))
		_choices.add_child(button)
	_choices.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_text, "visible_ratio", 1.0, text.length() / CHARS_PER_SECOND)
	tween.tween_callback(_finish_typing)
	_panel.scale = Vector2(0.96, 0.96)
	create_tween().set_trans(Tween.TRANS_BACK).tween_property(_panel, "scale", Vector2.ONE, 0.2)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func _finish_typing() -> void:
	_typing = false
	_text.visible_ratio = 1.0
	create_tween().tween_property(_choices, "modulate:a", 1.0, 0.15)


func _choose(action: Callable) -> void:
	if _typing:
		return
	close()
	if action.is_valid():
		action.call()


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _typing:
		_finish_typing()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 250)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.gui_input.connect(_on_panel_input)
	_panel.pivot_offset = Vector2(380, 80)
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_panel.add_child(row)

	_portrait = PanelContainer.new()
	_portrait.custom_minimum_size = Vector2(110, 110)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var circle := StyleBoxFlat.new()
	circle.set_corner_radius_all(55)
	circle.border_color = Color(1, 0.97, 0.9)
	circle.set_border_width_all(4)
	_portrait.add_theme_stylebox_override("panel", circle)
	_initial = Label.new()
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_initial.add_theme_font_size_override("font_size", 44)
	_initial.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	_portrait.add_child(_initial)
	_face = Face.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_child(_face)
	row.add_child(_portrait)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	column.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(600, 56)
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_text)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	_choices.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_choices)

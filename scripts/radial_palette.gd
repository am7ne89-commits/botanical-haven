extends Control
## The paint brush's radial menu: with the brush in hand (tool "paint"),
## clicking a pot or a paintable piece of furniture opens a ring of finishes
## around the cursor (Terracotta, Céramique blanche, Bois sombre, Doré,
## and Origine in the middle). The choice is saved with the object (Tint).

@export var controller: Node3D
@export var paint_sound: AudioStream

const RADIUS := 78.0

var _target: Node3D
var _ring: Control
var _player: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_player = AudioStreamPlayer.new()
	_player.stream = paint_sound
	add_child(_player)
	if controller:
		controller.plant_tool_used.connect(_on_tool_used)
		controller.tool_changed.connect(func(_t): close())


func _on_tool_used(object: Node3D, tool: String) -> void:
	if tool == "paint" and Tint.can_tint(object):
		open(object, get_viewport().get_mouse_position())


func open(object: Node3D, at: Vector2) -> void:
	close()
	_target = object
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.position = at.clamp(Vector2(RADIUS + 40, RADIUS + 40), size - Vector2(RADIUS + 40, RADIUS + 40))
	add_child(_ring)
	var styles := Tint.STYLES.keys()
	for i in styles.size():
		var angle := -PI * 0.5 + i * TAU / styles.size()
		var button := _swatch(styles[i], Tint.STYLES[styles[i]].color)
		button.position = Vector2(cos(angle), sin(angle)) * RADIUS - button.custom_minimum_size * 0.5
		_ring.add_child(button)
	var reset := Button.new()
	reset.text = "↺"
	reset.tooltip_text = "Origine"
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(38, 38)
	reset.position = -reset.custom_minimum_size * 0.5
	reset.pressed.connect(_choose.bind(""))
	_ring.add_child(reset)
	# Pop open.
	_ring.scale = Vector2(0.4, 0.4)
	_ring.modulate.a = 0.0
	var tween := _ring.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_ring, "scale", Vector2.ONE, 0.22)
	tween.tween_property(_ring, "modulate:a", 1.0, 0.15)


func close() -> void:
	if _ring:
		_ring.queue_free()
	_ring = null
	_target = null


func _input(event: InputEvent) -> void:
	# A click anywhere else, or Esc / right click, closes the menu.
	if _ring == null:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		close()
		get_viewport().set_input_as_handled()


func _choose(style_name: String) -> void:
	if not is_instance_valid(_target):
		close()
		return
	if style_name.is_empty():
		_target.remove_meta("pot_finish")
		Tint.apply(_target, -1)
	else:
		Tint.apply_style(_target, style_name)
	if _player.stream:
		_player.volume_db = -6.0 + GameSettings.effects_db()
		_player.play()
	var base := float(_target.get_meta("growth_scale", 1.0))
	var tween := _target.create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(_target, "scale", Vector3.ONE * 1.07 * base, 0.08)
	tween.tween_property(_target, "scale", Vector3.ONE * base, 0.15)
	if controller:
		controller.layout_changed.emit()
	close()


func _swatch(style_name: String, color: Color) -> Button:
	var button := Button.new()
	button.tooltip_text = style_name
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(54, 54)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(27)
		style.border_color = Color(1, 1, 1, 0.95) if state != "normal" else Color(1, 1, 1, 0.6)
		style.set_border_width_all(4 if state != "normal" else 3)
		style.shadow_color = Color(0, 0, 0, 0.25)
		style.shadow_size = 6
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(_choose.bind(style_name))
	var label := Label.new()
	label.text = style_name
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	label.add_theme_color_override("font_outline_color", Color(0.25, 0.18, 0.12, 0.9))
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2(-20, 56)
	label.custom_minimum_size = Vector2(94, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	return button

extends Button
## "Mode Photo": hides the interface instantly, frames the picture with a
## thin cream passe-partout and a small "Botanical Haven" caption, saves a
## sharp screenshot of the room to user://screenshots/, then brings the
## interface back with a little flash. F12 does the same.

const FOLDER := "user://screenshots"

## The interface layer to hide while the photo is taken.
@export var ui_layer: CanvasLayer
@export var controller: Node3D

var _overlay: CanvasLayer
var _flash: ColorRect
var _toast: Label
var _frame: Control
var _busy := false


func _ready() -> void:
	pressed.connect(take_photo)
	add_to_group("hud_top_band")
	_build_overlay()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		take_photo()
		get_viewport().set_input_as_handled()


func take_photo() -> void:
	if _busy:
		return
	_busy = true
	var ring: Node3D = controller.selection_ring if controller else null
	var ring_was_visible := ring != null and ring.visible
	if ui_layer:
		ui_layer.visible = false
	if ring:
		ring.visible = false
	_frame.visible = true
	# Let two frames render without the interface before reading the screen.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_frame.visible = false

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/botanical_haven_%s.png" % [FOLDER, stamp]
	var error := image.save_png(path)

	if ui_layer:
		ui_layer.visible = true
	if ring:
		ring.visible = ring_was_visible and is_instance_valid(controller.selected)
	if error == OK:
		print("Photo saved to ", ProjectSettings.globalize_path(path))
		_show_feedback(tr("Photo enregistrée : screenshots/%s") % path.get_file(), true)
	else:
		_show_feedback(tr("Impossible d'enregistrer la photo (%s)") % error_string(error), false)
	_busy = false


func _show_feedback(text: String, flash: bool) -> void:
	if flash:
		_flash.color.a = 0.8
		create_tween().tween_property(_flash, "color:a", 0.0, 0.4)
	_toast.text = text
	_toast.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


## Flash and message live on their own layer so they stay visible while the
## rest of the interface is shown again, and never end up in the photo.
func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 10
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.98, 0.94, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_flash)

	_toast = Label.new()
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 84)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.99, 0.96, 0.9, 0.95)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	_toast.add_theme_stylebox_override("normal", style)
	_toast.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	_overlay.add_child(_toast)
	_frame = _build_frame()
	_overlay.add_child(_frame)
	(controller if controller else get_tree().root).add_child.call_deferred(_overlay)


## The passe-partout: a soft cream border with a fine inner line and a
## caption in the corner. Only shown while the photo is taken.
func _build_frame() -> Control:
	var frame := Control.new()
	frame.visible = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	var border := Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(0.98, 0.95, 0.89, 0.96)
	style.set_border_width_all(18)
	border.add_theme_stylebox_override("panel", style)
	frame.add_child(border)
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 26
	line.offset_top = 26
	line.offset_right = -26
	line.offset_bottom = -26
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color(0, 0, 0, 0)
	inner.border_color = Color(0.72, 0.6, 0.42, 0.7)
	inner.set_border_width_all(1)
	line.add_theme_stylebox_override("panel", inner)
	frame.add_child(line)
	var caption := Label.new()
	caption.text = tr("Botanical Haven  ·  %s") % Time.get_date_string_from_system()
	caption.add_theme_font_size_override("font_size", 13)
	caption.add_theme_color_override("font_color", Color(0.98, 0.95, 0.89))
	caption.add_theme_color_override("font_outline_color", Color(0.3, 0.22, 0.14, 0.7))
	caption.add_theme_constant_override("outline_size", 4)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 36)
	caption.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	frame.add_child(caption)
	return frame

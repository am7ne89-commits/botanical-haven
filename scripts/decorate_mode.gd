extends Node
## Decorate / Rearrange mode: a "Réaménager" button on the HUD, also turned
## on and off with the catalogue drawer (PlantMenu). Outside it, every
## placed object is fixed (DragSnapController). While it is on,
## a click on any furniture, decoration, Blender prop or plant only selects
## it (no shop panel opens), objects follow the mouse on a finer grid for
## smooth placement, and a small panel offers rotation (15° either way, a
## quarter turn), "Ranger" (back to the inventory) and "Terminé". Moving
## itself is the room editor's drag (DragSnapController). Created by
## economy_ui.

const FINE_GRID := 0.25

var controller: Node3D
var _button: Button
var _panel: PanelContainer
var _name: Label
var _normal_grid := 0.5


func _ready() -> void:
	add_to_group("decorate_mode")
	# The room editor is the main scene's root (DragSnapController).
	if controller == null and get_tree().current_scene and get_tree().current_scene.has_method("rotate_object"):
		controller = get_tree().current_scene
	if controller:
		controller.object_picked.connect(_on_picked)
		EventBus.object_selected.connect(_on_picked)
	_build()


func add_button(bar: Control) -> void:
	_button = Button.new()
	_button.text = tr("Réaménager")
	_button.toggle_mode = true
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(0, 34)
	_button.tooltip_text = tr("Mode décoration : clique un meuble ou une décoration pour le déplacer et le tourner.")
	_button.toggled.connect(set_active)
	bar.add_child(_button)


func is_active() -> bool:
	return controller != null and bool(controller.get("decorate_mode"))


func set_active(on: bool) -> void:
	if controller == null:
		return
	if bool(controller.decorate_mode) == on and _panel.visible == on:
		return
	controller.decorate_mode = on
	# The catalogue drawer opens and closes with the mode.
	var drawer := get_tree().get_first_node_in_group("hud_drawer")
	if drawer and drawer.has_method("is_open") and drawer.is_open() != on:
		drawer.toggle()
	if on:
		_normal_grid = controller.grid_size
		controller.grid_size = FINE_GRID
		Sfx.play("sparkle", -8.0)
	else:
		controller.grid_size = _normal_grid
		controller._select(null)
	_panel.visible = on
	if _button and _button.button_pressed != on:
		_button.set_pressed_no_signal(on)
	_refresh()


func _on_picked(object: Node) -> void:
	_refresh()


func _selected() -> Node3D:
	if controller == null:
		return null
	var object = controller.get("selected")
	return object if object is Node3D and is_instance_valid(object) else null


func _refresh() -> void:
	if _name == null:
		return
	var object := _selected()
	if object == null:
		_name.text = tr("Clique un meuble, une décoration ou une plante, puis fais-le glisser.")
	else:
		var item := Catalog.by_scene(object.scene_file_path)
		_name.text = tr("Sélection : %s") % tr(str(item.get("name", object.name)))


func _turn(direction: int) -> void:
	var object := _selected()
	if object:
		controller._turn_fine(object, direction)


func _quarter() -> void:
	var object := _selected()
	if object:
		controller.rotate_object(object, false)


func _store() -> void:
	var object := _selected()
	if object:
		controller.remove_object(object)
		_refresh()


func _build() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.98, 0.94, 0.85, 0.95)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(12)
	style.border_color = Color(0.6, 0.45, 0.25)
	style.set_border_width_all(2)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 96)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var title := Label.new()
	title.text = tr("Mode décoration")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.42, 0.25, 0.12))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_color_override("font_color", Color(0.35, 0.27, 0.18))
	column.add_child(_name)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for entry in [[tr("⟲ 15°"), _turn.bind(-1)], [tr("⟳ 15°"), _turn.bind(1)], [tr("Quart de tour"), _quarter],
			[tr("Ranger"), _store], [tr("Terminé"), set_active.bind(false)]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 36)
		button.pressed.connect(entry[1])
		row.add_child(button)
	_refresh()

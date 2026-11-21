extends PanelContainer
## Colour swatches shown when the selected object can be recoloured (pots,
## armchair fabric, rug). Click a swatch to paint it; "Origine" restores it.
## Only in the decoration mode: during play, a selected plant shows just its
## name and the micro-vision button (nothing gets recoloured by a click).

@export var controller: Node3D
## For the "Inspecter" close-up on plants.
@export var camera: Camera3D

var _title: Label
var _shown: Node
var _finish_button: Button
var _inspect_button: Button
var _swatches: GridContainer
var _reset: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_title = Label.new()
	_title.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	_swatches = grid
	for i in Tint.COLORS.size():
		grid.add_child(_swatch(i))
	var reset := Button.new()
	reset.text = "Origine"
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(0, 34)
	reset.pressed.connect(_paint.bind(-1))
	column.add_child(reset)
	_reset = reset
	# Pot style: matte terracotta or glossy glaze.
	_finish_button = Button.new()
	_finish_button.focus_mode = Control.FOCUS_NONE
	_finish_button.custom_minimum_size = Vector2(0, 34)
	_finish_button.pressed.connect(_toggle_finish)
	column.add_child(_finish_button)
	# Micro-vision: a cinematic close-up of the plant.
	_inspect_button = Button.new()
	_inspect_button.text = "Inspecter (micro-vision)"
	_inspect_button.focus_mode = Control.FOCUS_NONE
	_inspect_button.custom_minimum_size = Vector2(0, 34)
	_inspect_button.pressed.connect(_inspect)
	column.add_child(_inspect_button)


func _process(_delta: float) -> void:
	var selected = controller.selected if controller else null
	var decorating: bool = controller != null and bool(controller.get("decorate_mode"))
	var is_plant: bool = selected != null and is_instance_valid(selected) and Catalog.is_plant(selected)
	var wanted: bool = Tint.can_tint(selected) and not controller.is_busy() and (decorating or is_plant)
	if wanted and selected != _shown:
		var item := Catalog.by_scene(selected.scene_file_path)
		var what := "Tissu" if selected.has_meta("tint_parts") else "Pot"
		_title.text = ("%s : %s" % [what, item.get("name", selected.name)]) if decorating else str(item.get("name", selected.name))
	_shown = selected if wanted else null
	visible = wanted
	if wanted:
		_swatches.visible = decorating
		_reset.visible = decorating
		_finish_button.visible = decorating and selected.has_node("Pot")
		_inspect_button.visible = camera != null and is_plant
		_finish_button.text = "Finition du pot : %s" % str(selected.get_meta("pot_finish", "mat"))


func _paint(index: int) -> void:
	var selected = controller.selected
	if not Tint.can_tint(selected):
		return
	Tint.apply(selected, index)
	var base := float(selected.get_meta("growth_scale", 1.0))
	var tween: Tween = selected.create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(selected, "scale", Vector3.ONE * 1.06 * base, 0.08)
	tween.tween_property(selected, "scale", Vector3.ONE * base, 0.14)
	controller.layout_changed.emit()


func _swatch(index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(34, 34)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = Tint.NAMES[index]
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Tint.COLORS[index]
		style.set_corner_radius_all(17)
		style.border_color = Color(1, 1, 1, 0.9) if state != "normal" else Color(0.36, 0.25, 0.17, 0.25)
		style.set_border_width_all(3 if state != "normal" else 2)
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(_paint.bind(index))
	return button


func _toggle_finish() -> void:
	var selected = controller.selected
	if not is_instance_valid(selected) or not selected.has_node("Pot"):
		return
	var finish := "émaillé" if str(selected.get_meta("pot_finish", "mat")) == "mat" else "mat"
	Tint.set_finish(selected, finish)
	controller.layout_changed.emit()


func _inspect() -> void:
	var selected = controller.selected
	if camera and camera.has_method("inspect") and is_instance_valid(selected):
		camera.inspect(selected)

extends Control
## A small card next to the cursor when it rests on a plant: its name and
## two gauges, Eau and Santé. Updated only when the mouse moves (and at
## most every 0.1 s), never every frame.

@export var controller: Node3D

var _card: PanelContainer
var _name: Label
var _water: ProgressBar
var _health: ProgressBar
var _last_check := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		return
	var now := Time.get_ticks_msec()
	if now - _last_check < 100:
		return
	_last_check = now
	_show_for(event.position)


func _show_for(screen_pos: Vector2) -> void:
	var plant: Node3D = null
	if controller and controller.has_method("_object_under") and not controller.is_busy():
		var object = controller._object_under(screen_pos)
		if object and Catalog.is_plant(object):
			plant = object
	if plant == null:
		_card.visible = false
		return
	var stats := RoomState.plant(plant)
	var item := Catalog.by_scene(plant.scene_file_path)
	_name.text = plant.display_name() if plant.has_method("display_name") else str(item.get("name", "Plante"))
	_water.value = float(stats.water) * 100.0
	_health.value = float(stats.health) * 100.0
	_tint(_water, Color(0.4, 0.65, 0.9) if float(stats.water) >= 0.25 else Color(0.85, 0.45, 0.35))
	_tint(_health, Color(0.45, 0.72, 0.4) if float(stats.health) >= 0.5 else Color(0.85, 0.6, 0.3))
	_card.visible = true
	_card.reset_size()
	_card.position = (screen_pos + Vector2(18, 12)).clamp(Vector2.ZERO, size - _card.size)


func _tint(bar: ProgressBar, color: Color) -> void:
	var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = color


func _build() -> void:
	_card = PanelContainer.new()
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_meta("no_glass", true)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.99, 0.97, 0.92, 0.92)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(8)
	_card.add_theme_stylebox_override("panel", style)
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	_card.add_child(column)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 13)
	_name.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_name)
	_water = _gauge(column, "Eau")
	_health = _gauge(column, "Santé")


func _gauge(parent: Container, title: String) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(40, 0)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110, 10)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.6, 0.58, 0.55, 0.3)
	back.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", back)
	row.add_child(bar)
	parent.add_child(row)
	return bar

extends Node
## Accessibility (autoload): the options of the "Accessibilité" section of
## the settings (RoomSettingsUI), kept in user://settings.cfg:
##   text_scale      1.0 or 1.2: every interface grows ("Grand texte")
##   outlines        a soft, always-visible glow on everything clickable
##                   (stations, plants, crates), brighter under the mouse
##   camera_speed    0.6 / 1.0 / 1.5: keyboard and edge panning speed
##   edge_pan        the view scrolls when the mouse touches a screen edge
## Keyboard and click-only play (in the shop scene):
##   Tab / Maj+Tab   the camera visits the next / previous station, which
##                   glows and shows its name
##   Espace / Entrée uses the hovered thing, else the station chosen with Tab,
##                   else the nearest station to the view (E already turns
##                   the camera, with Q)

const CAMERA_SPEEDS := [0.6, 1.0, 1.5]
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.5, 1.0);
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint.rgb * rim * 0.35;
}
"""

signal changed

static var outline_material: ShaderMaterial

var _scan := 1.0
var _stations: Array = []
var _cursor := -1
var _label: Label
var _layer: CanvasLayer


static func text_scale() -> float:
	return float(GameSettings.get_value("text_scale", 1.0))


static func outlines_on() -> bool:
	return bool(GameSettings.get_value("outlines", false))


static func camera_speed() -> float:
	return float(GameSettings.get_value("camera_speed", 1.0))


static func edge_pan() -> bool:
	return bool(GameSettings.get_value("edge_pan", false))


func _ready() -> void:
	_apply_text_scale()
	_layer = CanvasLayer.new()
	_layer.layer = 12
	add_child(_layer)
	_label = Label.new()
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color("#F6EFE2"))
	_label.add_theme_color_override("font_outline_color", Color("#2B2620"))
	_label.add_theme_constant_override("outline_size", 6)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 110)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_label)


func cycle_text_scale() -> void:
	GameSettings.set_value("text_scale", 1.2 if text_scale() < 1.1 else 1.0)
	_apply_text_scale()
	changed.emit()


func toggle_outlines() -> void:
	GameSettings.set_value("outlines", not outlines_on())
	_refresh_outlines()
	changed.emit()


func cycle_camera_speed() -> void:
	var i := CAMERA_SPEEDS.find(camera_speed())
	GameSettings.set_value("camera_speed", CAMERA_SPEEDS[(i + 1) % CAMERA_SPEEDS.size()])
	changed.emit()


func toggle_edge_pan() -> void:
	GameSettings.set_value("edge_pan", not edge_pan())
	changed.emit()


func _apply_text_scale() -> void:
	get_tree().root.content_scale_factor = text_scale()


func _controller() -> Node:
	return get_tree().get_first_node_in_group("drag_controller")


func _process(delta: float) -> void:
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 2.0
	if _controller() == null:
		_stations.clear()
		return
	_stations = _find_stations()
	_refresh_outlines()


## Everything clickable that does something: stations and plants.
func _find_stations() -> Array:
	var out := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.is_inside_tree() and (node.has_method("interact") or Interactable.of(node) or Catalog.is_plant(node)):
			out.append(node)
	return out


func _refresh_outlines() -> void:
	if outline_material == null:
		var shader := Shader.new()
		shader.code = OUTLINE_SHADER
		outline_material = ShaderMaterial.new()
		outline_material.shader = shader
	var on := outlines_on()
	var hovered = _controller().get_meta("_hovered") if _controller() and _controller().has_meta("_hovered") else null
	for station in _stations:
		if not is_instance_valid(station):
			continue
		station.set_meta("_a11y_outline", on)
		if station == hovered:
			continue
		for mesh in station.find_children("*", "MeshInstance3D", true, false):
			var instance := mesh as MeshInstance3D
			if on and instance.material_overlay == null:
				instance.material_overlay = outline_material
			elif not on and instance.material_overlay == outline_material:
				instance.material_overlay = null


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var controller := _controller()
	if controller == null or bool(Engine.get_meta("modal_open", false)):
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var key: int = (event as InputEventKey).keycode
	if key == KEY_TAB:
		_cycle(-1 if (event as InputEventKey).shift_pressed else 1)
		get_viewport().set_input_as_handled()
	elif key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
		_use()
		get_viewport().set_input_as_handled()


## The camera visits the next station.
func _cycle(direction: int) -> void:
	if _stations.is_empty():
		_stations = _find_stations()
	_stations = _stations.filter(func(s): return is_instance_valid(s))
	if _stations.is_empty():
		return
	_cursor = posmod(_cursor + direction, _stations.size())
	var station: Node3D = _stations[_cursor]
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("focus_on"):
		camera.focus_on(str(station.name), station.global_position, 7.0)
	PlacementGhost.hover(_controller(), station)
	_label.text = "%s · %s" % [_name_of(station), tr("Espace ou Entrée pour utiliser · Tab : suivant")]
	_label.visible = true
	var timer := get_tree().create_timer(3.0)
	timer.timeout.connect(func(): _label.visible = false)


## Uses the hovered thing, else the Tab station, else the nearest one.
func _use() -> void:
	var controller := _controller()
	var target: Node3D = null
	var hovered = controller.get_meta("_hovered") if controller.has_meta("_hovered") else null
	if hovered is Node3D and is_instance_valid(hovered):
		target = hovered
	elif _cursor >= 0 and _cursor < _stations.size() and is_instance_valid(_stations[_cursor]):
		target = _stations[_cursor]
	else:
		var camera := get_viewport().get_camera_3d()
		var pivot = camera.get("pivot") if camera else null
		var best := INF
		for station in _find_stations():
			var d: float = station.global_position.distance_to(pivot) if pivot is Vector3 else 0.0
			if d < best:
				best = d
				target = station
	if target == null or not controller.has_method("_play_click"):
		return
	var camera := get_viewport().get_camera_3d()
	var screen := camera.unproject_position(target.global_position) if camera else Vector2.ZERO
	controller._play_click(target, screen)


func _name_of(node: Node3D) -> String:
	var item := Catalog.by_scene(node.scene_file_path)
	return tr(str(item.get("name", node.name)))

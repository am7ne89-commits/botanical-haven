extends Node3D
## The "Vue générale": the whole Botanical Haven estate as a sunlit diorama
## (assets/models/architecture/estate_overview.glb, tools/blender_estate.py),
## seen from high up at a 3/4 angle that slowly circles it. Every place is a
## little building with its name floating above it: the mouse over one
## lifts it and makes it glow, a click glides the camera down into it
## (1 s, ease in and out) and opens that room. A locked place shows its
## price and is unlocked on a second click (RoomSave.unlock_zone).
## Opened at the start (under the title card, LiveTitle) and at any time
## with the "Vue générale" button of the top bar or the M key.
## Built far from the rooms (ORIGIN) with its own camera. Created by
## UIManager.

const MODEL := "res://assets/models/architecture/estate_overview.glb"
const ORIGIN := Vector3(0, 0, -600)
const PICK_LAYER := 1 << 19
const ZONES := ["office", "greenhouse", "balcony", "loft", "garage"]
const VIEW_FROM := Vector3(7.2, 7.0, 7.2)
const GLIDE := 1.0

var is_open := false
var _camera: Camera3D
var _game_camera: Camera3D
var _buildings := {}
var _labels := {}
var _hovered := ""
var _angle := 0.0
var _gliding := false
var _layer: CanvasLayer
var _hint: Label
var _locked_tap := ""


func _ready() -> void:
	name = "EstateOverview"
	add_to_group("estate_overview")
	_build()
	_add_hud_button.call_deferred()
	# A new game (LiveTitle) starts on the overview.
	if Engine.has_meta("open_overview"):
		Engine.remove_meta("open_overview")
		# At once: the camera never shows the shop from above its roof.
		open.call_deferred()


func _build() -> void:
	var holder := Node3D.new()
	holder.name = "Diorama"
	add_child(holder)
	holder.global_position = ORIGIN
	if ResourceLoader.exists(MODEL):
		var model := (load(MODEL) as PackedScene).instantiate() as Node3D
		holder.add_child(model)
		for mesh in model.find_children("Zone_*", "MeshInstance3D", true, false):
			var id := String(mesh.name).trim_prefix("Zone_")
			_buildings[id] = mesh
			var body := StaticBody3D.new()
			body.collision_layer = PICK_LAYER
			body.collision_mask = 0
			body.set_meta("zone", id)
			var shape := CollisionShape3D.new()
			shape.shape = (mesh as MeshInstance3D).mesh.create_convex_shape()
			body.add_child(shape)
			mesh.add_child(body)
			var label := Label3D.new()
			label.font_size = 64
			label.pixel_size = 0.006
			label.outline_size = 14
			label.modulate = Color("#F6EFE2")
			label.outline_modulate = Color("#2B2620")
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.set_meta("hud_keep", true)
			mesh.add_child(label)
			label.position = Vector3(0, ((mesh as MeshInstance3D).get_aabb().end.y) + 0.45, 0)
			_labels[id] = label
	# Warm light over the diorama (it lies far from the rooms' own lights).
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.visible = false
	sun.name = "OverviewSun"
	holder.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.far = 200.0
	add_child(_camera)
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	_hint = Label.new()
	_hint.text = "❦ " + tr("Vue générale") + "  ·  " + tr("clique sur un lieu pour y entrer (M pour revenir ici)")
	_hint.theme = preload("res://ui/botanical_theme.tres")
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color("#F6EFE2"))
	_hint.add_theme_color_override("font_outline_color", Color("#2B2620"))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 110)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(_hint)


## The "Vue générale" button in the top bar.
func _add_hud_button() -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	var bar = ui.get("top_bar") if ui else null
	if not (bar is Control):
		return
	var button := Button.new()
	button.text = tr("Vue générale")
	button.tooltip_text = tr("Tout le domaine vu d'en haut (touche M)")
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func(): toggle())
	(bar as Control).add_child(button)


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	if is_open or _camera == null:
		return
	is_open = true
	_game_camera = get_viewport().get_camera_3d()
	_angle = 0.0
	_place_camera(0.0)
	_camera.make_current()
	(get_node("Diorama/OverviewSun") as Node3D).visible = true
	_layer.visible = true
	_refresh_labels()
	Engine.set_meta("overview_open", true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_gliding = false
	_layer.visible = false
	(get_node("Diorama/OverviewSun") as Node3D).visible = false
	if is_instance_valid(_game_camera):
		_game_camera.make_current()
	Engine.set_meta("overview_open", false)
	_unhover()


func _refresh_labels() -> void:
	var save := get_tree().get_first_node_in_group("room_save")
	for id in _labels:
		var name_text: String = str(save.zone_name(id)) if save else str(id)
		var label: Label3D = _labels[id]
		var open_zone: bool = save == null or save.is_unlocked(id)
		if open_zone:
			label.text = tr(name_text)
			label.modulate = Color("#F6EFE2")
		else:
			label.text = "🔒 %s\n%d $" % [tr(name_text), int(save.zone_info(id).get("price", 0))]
			label.modulate = Color("#E8D9B8")
		if save and str(save.current_zone) == id:
			label.text = "★ " + label.text


func _place_camera(angle: float) -> void:
	var offset := VIEW_FROM.rotated(Vector3.UP, angle)
	_camera.look_at_from_position(ORIGIN + offset, ORIGIN + Vector3(0, 0.3, 0.4), Vector3.UP)


func _process(delta: float) -> void:
	if not is_open or _gliding:
		return
	# A slow circle round the estate, swaying back and forth.
	_angle += delta * 0.05
	_place_camera(sin(_angle) * 0.45)
	var t := Time.get_ticks_msec() / 1000.0
	for id in _buildings:
		var mesh: Node3D = _buildings[id]
		var lift := 0.12 if id == _hovered else 0.0
		mesh.position.y = lerpf(mesh.position.y, lift + (sin(t * 3.0) * 0.02 if id == _hovered else 0.0), clampf(delta * 10.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_M \
			and not (get_viewport().gui_get_focus_owner() is LineEdit) and not bool(Engine.get_meta("modal_open", false)):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not is_open or _gliding:
		return
	if event is InputEventMouseMotion:
		var id := _zone_under(event.position)
		if id != _hovered:
			_unhover()
			_hovered = id
			if id != "":
				var juice := get_node_or_null("/root/Juice")
				if juice:
					juice.glow(_buildings[id], Color(1.0, 0.88, 0.55), 0.6)
				Sfx.play("tap", -10.0)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _zone_under(event.position)
		if id != "":
			_enter(id)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _unhover() -> void:
	_hovered = ""


func _zone_under(screen: Vector2) -> String:
	var from := _camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen) * 100.0, PICK_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("zone"):
		return ""
	return str(hit.collider.get_meta("zone"))


## Glides down into the place clicked, then opens that room.
func _enter(id: String) -> void:
	var save := get_tree().get_first_node_in_group("room_save")
	if save == null:
		return
	if not save.is_unlocked(id):
		if _locked_tap != id:
			_locked_tap = id
			_toast(tr("%s est fermé : %d $ pour l'ouvrir. Clique encore pour l'acheter.") % [tr(str(save.zone_name(id))), int(save.zone_info(id).get("price", 0))])
			return
		_locked_tap = ""
		if not save.unlock_zone(id):
			return
		_refresh_labels()
	Sfx.play("chord", -8.0)
	_gliding = true
	var building: Node3D = _buildings[id]
	var target := building.global_position + Vector3(0, 0.4, 0)
	var start := _camera.global_transform
	var end_pos := target + (start.origin - target).normalized() * 1.6
	var end := Transform3D(Basis.looking_at(target - end_pos, Vector3.UP), end_pos)
	var fade := ColorRect.new()
	fade.color = Color(0.98, 0.95, 0.89, 0.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(fade)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(w: float): _camera.global_transform = start.interpolate_with(end, w), 0.0, 1.0, GLIDE)
	tween.parallel().tween_property(fade, "color:a", 1.0, GLIDE * 0.5).set_delay(GLIDE * 0.5)
	tween.tween_callback(func():
		close()
		if str(save.current_zone) != id:
			save.switch_zone(id)
		fade.reparent(_fade_layer(), false)
		var out := fade.create_tween()
		out.tween_property(fade, "color:a", 0.0, 0.5)
		out.tween_callback(fade.queue_free))


## A layer that stays visible after the overview closes, for the fade out.
func _fade_layer() -> CanvasLayer:
	var layer := get_node_or_null("FadeLayer") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "FadeLayer"
		layer.layer = 7
		add_child(layer)
	return layer


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

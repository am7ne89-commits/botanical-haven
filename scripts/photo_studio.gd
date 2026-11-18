extends Node
## PhotoStudio (autoload): Cozy Photo Mode and the Polaroid album.
##   - the vintage instant camera on the counter (click it, or P) opens the
##     photo mode: the interface hides, the camera moves freely (right-drag
##     to turn, wheel to zoom, WASD to glide), a soft depth of field and a
##     warm filter (F) frame the shot; click or Enter takes the picture,
##     Escape leaves
##   - every shot is saved to user://screenshots/ and added to the in-game
##     album (the 30 latest); up to 6 can be pinned on the cork board (a wall
##     item: click it to open the album). Pinned photos add charm to the shop
##     (Harmony)
## Saved in the save file ("photos").

const FOLDER := "user://screenshots"
const CAMERA_MODEL := "res://assets/models/props/polaroid_camera.glb"
const CAMERA_SPOT := Vector3(-0.6, 0.75, -0.2)
const MAX_PHOTOS := 30
const MAX_PINNED := 6

## [{"path": "user://...", "pinned": bool}]
var photos: Array = []
var active := false

var _warm := true
var _hidden: Array = []
var _hint_layer: CanvasLayer
var _warm_rect: ColorRect
var _flash: ColorRect
var _album_layer: CanvasLayer
var _album: PanelContainer
var _grid: GridContainer
var _prop: Node3D
var _tick := 0.0
var _textures := {}


func get_state() -> Dictionary:
	return {"photos": photos.duplicate(true)}


func set_state(state: Dictionary) -> void:
	photos = []
	for entry in state.get("photos", []):
		if entry is Dictionary and FileAccess.file_exists(str(entry.get("path", ""))):
			photos.append({"path": str(entry.path), "pinned": bool(entry.get("pinned", false))})
	refresh_boards.call_deferred()


func pinned_count() -> int:
	return photos.filter(func(p): return p.pinned).size()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	if not is_instance_valid(_prop):
		_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if active or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_P and get_tree().current_scene and get_tree().current_scene.find_child("RoomBuilder", true, false):
		enter()
		get_viewport().set_input_as_handled()


## In photo mode the studio reads the input first (before the shop's own).
func _input(event: InputEvent) -> void:
	if not active or not (event is InputEventKey or event is InputEventMouseButton) or not event.pressed:
		return
	if event is InputEventKey and event.echo:
		return
	if event is InputEventKey:
		match event.keycode:
			KEY_ESCAPE:
				leave()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				shoot()
			KEY_F:
				_warm = not _warm
				_warm_rect.visible = _warm
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		shoot()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ photo mode --

func enter() -> void:
	if active:
		return
	active = true
	_build_overlay()
	_hidden.clear()
	for layer in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		if layer.visible:
			layer.visible = false
			_hidden.append(layer)
	for path in ["/root/Harmony"]:
		var node := get_node_or_null(path)
		if node and node.get("_layer"):
			node._layer.visible = false
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("set_free_view"):
		camera.set_free_view(true)
	if camera:
		var attributes := CameraAttributesPractical.new()
		attributes.dof_blur_far_enabled = true
		attributes.dof_blur_far_distance = 22.0
		attributes.dof_blur_far_transition = 10.0
		attributes.dof_blur_near_enabled = true
		attributes.dof_blur_near_distance = 6.0
		attributes.dof_blur_near_transition = 4.0
		attributes.dof_blur_amount = 0.05
		camera.attributes = attributes
	_hint_layer.visible = true
	_warm_rect.visible = _warm


func leave() -> void:
	if not active:
		return
	active = false
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.visible = true
	_hidden.clear()
	var harmony := get_node_or_null("/root/Harmony")
	if harmony and harmony.get("_layer"):
		harmony._layer.visible = true
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("set_free_view"):
		camera.set_free_view(false)
	if camera:
		camera.attributes = null
	_hint_layer.visible = false


## The picture: the warm filter stays, the hints go, then the flash.
func shoot() -> void:
	var hint: Control = _hint_layer.get_node("Hint")
	hint.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	hint.visible = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/polaroid_%s_%d.png" % [FOLDER, stamp, Time.get_ticks_msec() % 1000]
	if image.save_png(path) != OK:
		return
	photos.push_front({"path": path, "pinned": false})
	while photos.size() > MAX_PHOTOS:
		photos.pop_back()
	_flash.color.a = 0.85
	create_tween().tween_property(_flash, "color:a", 0.0, 0.45)
	Sfx.play("sparkle", -6.0, 1.6)
	_save()


# ---------------------------------------------------------------- album --

func open_album() -> void:
	_build_album()
	_refresh_album()
	_album.visible = true


func toggle_pin(index: int) -> void:
	var entry: Dictionary = photos[index]
	if not entry.pinned and pinned_count() >= MAX_PINNED:
		return
	entry.pinned = not entry.pinned
	_refresh_album()
	refresh_boards()
	_save()


## The pinned photos on every cork board in the room, as little Polaroids.
func refresh_boards() -> void:
	var pinned := photos.filter(func(p): return p.pinned)
	for board in get_tree().get_nodes_in_group("draggable"):
		if not (board is Node3D) or str(board.get("action")) != "corkboard":
			continue
		var old := board.get_node_or_null("Pinned")
		if old:
			board.remove_child(old)
			old.queue_free()
		var holder := Node3D.new()
		holder.name = "Pinned"
		board.add_child(holder)
		for i in mini(pinned.size(), MAX_PINNED):
			var texture := _texture(str(pinned[i].path))
			if texture == null:
				continue
			var x := -0.27 + (i % 3) * 0.27
			var y := 0.44 - int(i / 3) * 0.27
			var frame := MeshInstance3D.new()
			var paper := QuadMesh.new()
			paper.size = Vector2(0.2, 0.22)
			frame.mesh = paper
			var white := StandardMaterial3D.new()
			white.albedo_color = Color(0.98, 0.97, 0.93)
			frame.material_override = white
			frame.position = Vector3(x, y, 0.035)
			frame.rotation.z = randf_range(-0.12, 0.12)
			holder.add_child(frame)
			var picture := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.17, 0.17 * float(texture.get_height()) / maxf(texture.get_width(), 1.0))
			picture.mesh = quad
			var material := StandardMaterial3D.new()
			material.albedo_texture = texture
			picture.material_override = material
			picture.position = Vector3(0, 0.012, 0.002)
			frame.add_child(picture)
			var pin := MeshInstance3D.new()
			var dot := SphereMesh.new()
			dot.radius = 0.012
			dot.height = 0.024
			pin.mesh = dot
			var red := StandardMaterial3D.new()
			red.albedo_color = Color(0.8, 0.25, 0.22)
			pin.material_override = red
			pin.position = Vector3(0, 0.1, 0.01)
			frame.add_child(pin)


func _texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	image.resize(256, int(256.0 * image.get_height() / maxf(image.get_width(), 1.0)), Image.INTERPOLATE_BILINEAR)
	var texture := ImageTexture.create_from_image(image)
	_textures[path] = texture
	return texture


# ------------------------------------------------------------ the camera --

func _place_camera() -> void:
	var desk: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node
			break
	if desk == null or not ResourceLoader.exists(CAMERA_MODEL):
		return
	_prop = StaticBody3D.new()
	_prop.set_script(preload("res://scripts/objects/photo_camera.gd"))
	_prop.name = "PolaroidCamera"
	_prop.collision_layer = 2
	desk.add_child(_prop)
	_prop.position = CAMERA_SPOT
	_prop.rotation.y = PI + 0.4
	_prop.add_child((load(CAMERA_MODEL) as PackedScene).instantiate())
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.18, 0.16, 0.14)
	shape.shape = box
	shape.position.y = 0.07
	_prop.add_child(shape)


# --------------------------------------------------------------- the UI --

func _build_overlay() -> void:
	if _hint_layer:
		return
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 14
	add_child(_hint_layer)
	_warm_rect = ColorRect.new()
	_warm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warm_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float vignette = smoothstep(0.35, 0.85, length(d * vec2(1.0, 0.8)));
	COLOR = vec4(mix(vec3(1.0, 0.78, 0.5), vec3(0.25, 0.15, 0.08), vignette), 0.1 + vignette * 0.35);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	_warm_rect.material = material
	_hint_layer.add_child(_warm_rect)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = tr("Mode photo · clic ou Entrée : photo · clic droit : tourner · molette : zoom · ZQSD : glisser · F : filtre chaud · Échap : quitter")
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	hint.add_theme_color_override("font_outline_color", Color(0.3, 0.2, 0.12))
	hint.add_theme_constant_override("outline_size", 6)
	_hint_layer.add_child(hint)
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.98, 0.94, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint_layer.add_child(_flash)
	_hint_layer.visible = false


func _build_album() -> void:
	if _album and is_instance_valid(_album):
		return
	_album_layer = CanvasLayer.new()
	_album_layer.layer = 13
	add_child(_album_layer)
	_album = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.71, 0.54, 0.35, 0.98)
	style.border_color = Color(0.45, 0.32, 0.2)
	style.set_border_width_all(5)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	_album.add_theme_stylebox_override("panel", style)
	_album.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_album.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_album.grow_vertical = Control.GROW_DIRECTION_BOTH
	_album_layer.add_child(_album)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_album.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = tr("Album Polaroid")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _album.visible = false)
	header.add_child(close)
	column.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 420)
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)


func _refresh_album() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	if photos.is_empty():
		var empty := Label.new()
		empty.text = tr("Aucune photo : clique sur l'appareil photo du comptoir (ou P) pour en prendre.")
		empty.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
		_grid.add_child(empty)
		return
	for i in photos.size():
		var entry: Dictionary = photos[i]
		var card := PanelContainer.new()
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color(0.98, 0.97, 0.93)
		paper.set_content_margin_all(6)
		paper.content_margin_bottom = 4
		card.add_theme_stylebox_override("panel", paper)
		var box := VBoxContainer.new()
		card.add_child(box)
		var picture := TextureRect.new()
		picture.custom_minimum_size = Vector2(150, 100)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.texture = _texture(str(entry.path))
		box.add_child(picture)
		var pin := Button.new()
		pin.text = ("📌 " + tr("Épinglée")) if entry.pinned else tr("Épingler au liège")
		pin.focus_mode = Control.FOCUS_NONE
		pin.disabled = not entry.pinned and pinned_count() >= MAX_PINNED
		pin.pressed.connect(toggle_pin.bind(i))
		box.add_child(pin)
		_grid.add_child(card)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

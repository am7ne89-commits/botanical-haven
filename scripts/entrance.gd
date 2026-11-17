extends Node3D
## Start screen: the shop front seen from a cozy street, with the glowing
## "Botanical Haven" sign, display windows full of plants, and a greeter at
## the door. The camera drifts slowly over the scene (sunny or rainy). Click
## the door or talk to the greeter to open the Logbook (choose a mode, read
## client requests and reviews), then enter the shop.

const GAME_SCENE := "res://scenes/main.tscn"
const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const BRICK_SHADER := preload("res://shaders/wallpaper.gdshader")
const DIALOGUE_SCRIPT := preload("res://scripts/dialogue_ui.gd")
const GLASS_SHADER := preload("res://shaders/glass_panel.gdshader")

@export var music: AudioStream
@export var rain_sound: AudioStream
@export var doorbell: AudioStream

var _camera: Camera3D
var _time := 0.0
var _raining := false
var _door_pivot: Node3D
var _door_body: StaticBody3D
var _greeter: Node3D
var _sign: Label3D
var _entering := false

var _ui: CanvasLayer
var _dialogue: Control
var _logbook: PanelContainer
var _options: PanelContainer
var _confirm: PanelContainer
var _fade: ColorRect
var _hint: Label
var _mode_cards := {}
var _glass: ShaderMaterial
var _serif: SystemFont
var _music_player: AudioStreamPlayer


func _ready() -> void:
	GameSettings.apply_window_mode()
	_raining = randf() < 0.4
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman", "serif"])
	_build_world()
	_build_ui()
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = music
	_music_player.volume_db = -40.0
	_music_player.finished.connect(_music_player.play)
	add_child(_music_player)
	if music:
		_music_player.play()
		create_tween().tween_property(_music_player, "volume_db", -12.0 + GameSettings.music_db(), 2.5)
	if _raining and rain_sound:
		var rain := AudioStreamPlayer.new()
		rain.stream = rain_sound
		rain.volume_db = -12.0 + GameSettings.effects_db()
		rain.finished.connect(rain.play)
		add_child(rain)
		rain.play()


func _process(delta: float) -> void:
	_time += delta
	if not _entering:
		# Slow cinematic drift across the shop front.
		var a := sin(_time * 0.08) * 0.32
		var pos := Vector3(sin(a) * 11.0, 2.6 + sin(_time * 0.13) * 0.3, cos(a) * 11.0 + 1.0)
		_camera.look_at_from_position(pos, Vector3(0, 2.4, 0), Vector3.UP)
	# Neon flicker.
	var flicker := 1.0 if fmod(_time, 7.3) > 0.12 else 0.55
	_sign.modulate = Color(1.7, 1.35, 0.95) * flicker


func _unhandled_input(event: InputEvent) -> void:
	if _entering or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var from := _camera.project_ray_origin(event.position)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(event.position) * 100.0))
	if hit.is_empty():
		return
	var body: Node = hit.collider
	if body == _door_body:
		_open_logbook()
	elif body == _greeter:
		_greet()


func _greet() -> void:
	_greeter.set_expression("smile")
	_dialogue.say(_greeter.info, "Bienvenue chez Botanical Haven ! Le loft et la serre t'attendent. Jette d'abord un œil au Carnet de Bord : tu y choisis ton mode et tu vois ce que demandent nos clients.", [
		["Ouvrir le Carnet de Bord", _open_logbook],
	])


func _open_logbook() -> void:
	_refresh_logbook()
	_logbook.visible = true
	_logbook.modulate.a = 0.0
	create_tween().tween_property(_logbook, "modulate:a", 1.0, 0.25)


## Door swings open, the camera walks in, fade, then the shop.
func _enter() -> void:
	if _entering:
		return
	_entering = true
	_logbook.visible = false
	if doorbell:
		var bell := AudioStreamPlayer.new()
		bell.stream = doorbell
		bell.volume_db = -6.0 + GameSettings.effects_db()
		add_child(bell)
		bell.play()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_door_pivot, "rotation:y", -1.5, 0.8)
	var start := _camera.global_transform
	var target := Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(0, 1.6, 0.6))
	tween.tween_method(func(t: float): _camera.global_transform = start.interpolate_with(target, t), 0.0, 1.0, 1.8).set_delay(0.3)
	tween.tween_property(_fade, "color:a", 1.0, 0.6).set_delay(1.5)
	tween.chain().tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))


# ---------------------------------------------------------------- world ----

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	if _raining:
		sky_material.sky_top_color = Color(0.45, 0.5, 0.58)
		sky_material.sky_horizon_color = Color(0.68, 0.7, 0.74)
		sky_material.ground_horizon_color = Color(0.5, 0.52, 0.55)
	else:
		sky_material.sky_top_color = Color(0.5, 0.7, 0.92)
		sky_material.sky_horizon_color = Color(0.98, 0.86, 0.72)
		sky_material.ground_horizon_color = Color(0.85, 0.75, 0.65)
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.ssao_enabled = false  # TEMP perf: disabled (was true)
	environment.ssil_enabled = false  # TEMP perf: disabled (was true)
	environment.glow_enabled = true
	environment.glow_intensity = 0.7
	environment.glow_bloom = 0.08
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.8, 0.82, 0.86) if _raining else Color(0.98, 0.9, 0.8)
	environment.fog_density = 0.012 if _raining else 0.005
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.88, 0.95) if _raining else Color(1, 0.88, 0.72)
	sun.light_energy = 0.5 if _raining else 1.5
	sun.shadow_enabled = true
	sun.light_angular_distance = 2.0
	add_child(sun)
	sun.look_at_from_position(Vector3(8, 12, 10), Vector3.ZERO, Vector3.UP)

	_camera = Camera3D.new()
	_camera.fov = 45.0
	var attributes := CameraAttributesPractical.new()
	attributes.dof_blur_far_enabled = false  # TEMP perf: disabled (was true)
	attributes.dof_blur_far_distance = 16.0
	attributes.dof_blur_far_transition = 10.0
	attributes.dof_blur_near_enabled = false  # TEMP perf: disabled (was true)
	attributes.dof_blur_near_distance = 4.0
	attributes.dof_blur_near_transition = 2.0
	attributes.dof_blur_amount = 0.08
	_camera.attributes = attributes
	add_child(_camera)
	_camera.current = true

	var wet := 0.15 if _raining else 0.85
	# Street, curb and sidewalk.
	_box(Vector3(60, 0.1, 14), Color(0.28, 0.28, 0.3), Vector3(0, -0.05, 12), wet)
	for i in 8:
		_box(Vector3(1.6, 0.02, 0.18), Color(0.92, 0.9, 0.85), Vector3(-14 + i * 4.0, 0.01, 12), wet)
	_box(Vector3(60, 0.22, 0.25), Color(0.6, 0.6, 0.6), Vector3(0, 0.06, 5.1), 0.8)
	_box(Vector3(60, 0.12, 6), Color(0.78, 0.74, 0.68), Vector3(0, 0.0, 2.0), wet + 0.05)

	# Building: brick facade with a warm interior behind big windows.
	var brick := ShaderMaterial.new()
	brick.shader = BRICK_SHADER
	brick.set_shader_parameter("pattern", 3)
	brick.set_shader_parameter("previous_pattern", 3)
	brick.set_shader_parameter("transition", 1.0)
	brick.set_shader_parameter("wall_color", Color(0.75, 0.48, 0.38))
	for part in [[Vector3(3.2, 7, 0.4), Vector3(-5.6, 3.5, -0.8)], [Vector3(3.2, 7, 0.4), Vector3(5.6, 3.5, -0.8)],
			[Vector3(8.0, 3.6, 0.4), Vector3(0, 5.2, -0.8)], [Vector3(8.0, 0.5, 0.4), Vector3(0, 0.25, -0.8)],
			[Vector3(1.0, 3.0, 0.4), Vector3(-1.1, 1.9, -0.8)], [Vector3(1.0, 3.0, 0.4), Vector3(1.1, 1.9, -0.8)]]:
		var wall := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		wall.mesh = mesh
		wall.material_override = brick
		add_child(wall)
		wall.position = part[1]
	# Inside the shop: back wall, floor and ceiling (seen through the glass).
	_box(Vector3(14, 6, 0.2), Color(0.94, 0.88, 0.78), Vector3(0, 3.0, -4.1), 0.9)
	_box(Vector3(14, 0.3, 3.4), Color(0.62, 0.45, 0.3), Vector3(0, 0.05, -2.4), 0.8)
	_box(Vector3(14, 0.2, 3.4), Color(0.9, 0.85, 0.76), Vector3(0, 3.75, -2.4), 0.9)
	var inside := OmniLight3D.new()
	inside.light_color = Color(1, 0.78, 0.5)
	inside.light_energy = 2.2
	inside.omni_range = 7.0
	add_child(inside)
	inside.position = Vector3(0, 2.6, -2.5)

	# Display windows (steel frames) with plants behind them.
	var steel := Color(0.13, 0.13, 0.14)
	for x in [-2.85, 2.85]:
		_box(Vector3(2.5, 0.08, 0.12), steel, Vector3(x, 3.38, -0.62), 0.4)
		_box(Vector3(2.5, 0.08, 0.12), steel, Vector3(x, 0.52, -0.62), 0.4)
		for dx in [-1.22, -0.4, 0.4, 1.22]:
			_box(Vector3(0.06, 2.9, 0.1), steel, Vector3(x + dx, 1.95, -0.62), 0.4)
		_box(Vector3(2.5, 0.05, 0.08), steel, Vector3(x, 2.5, -0.62), 0.4)
		var glass := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.4, 2.8)
		glass.mesh = quad
		var glass_material := StandardMaterial3D.new()
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.albedo_color = Color(0.8, 0.9, 0.95, 0.12)
		glass_material.roughness = 0.03
		glass_material.metallic_specular = 1.0
		glass.material_override = glass_material
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)
		glass.position = Vector3(x, 1.95, -0.6)
	for plant in [["palm", Vector3(-3.6, 0.2, -1.6)], ["monstera", Vector3(-2.3, 0.2, -1.4)], ["fern", Vector3(-2.9, 0.2, -2.4)],
			["bamboo", Vector3(2.2, 0.2, -1.5)], ["orchid", Vector3(3.3, 0.9, -1.3)], ["bush", Vector3(3.9, 0.2, -1.8)],
			["plant_stand", Vector3(3.3, 0.2, -1.4)], ["pothos", Vector3(3.0, 1.75, -1.4)], ["ivy", Vector3(-3.0, 3.1, -1.6)],
			["boston_fern", Vector3(2.6, 3.1, -1.6)], ["bamboo", Vector3(-1.6, 0.0, 0.9)], ["palm", Vector3(1.7, 0.0, 0.9)]]:
		_place(plant[0], plant[1])

	# Door: glazed wooden door that swings in.
	_door_pivot = Node3D.new()
	add_child(_door_pivot)
	_door_pivot.position = Vector3(-0.6, 0.4, -0.62)
	var wood := Color(0.4, 0.28, 0.18)
	for part in [[Vector3(0.1, 2.9, 0.08), Vector3(0.05, 1.45, 0)], [Vector3(0.1, 2.9, 0.08), Vector3(1.15, 1.45, 0)],
			[Vector3(1.2, 0.12, 0.08), Vector3(0.6, 2.85, 0)], [Vector3(1.2, 0.9, 0.08), Vector3(0.6, 0.45, 0)]]:
		var piece := _box(part[0], wood, Vector3.ZERO, 0.7)
		piece.reparent(_door_pivot, false)
		piece.position = part[1]
	var pane := MeshInstance3D.new()
	var pane_quad := QuadMesh.new()
	pane_quad.size = Vector2(1.0, 1.8)
	pane.mesh = pane_quad
	var pane_material := StandardMaterial3D.new()
	pane_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane_material.albedo_color = Color(1, 0.85, 0.6, 0.25)
	pane_material.emission_enabled = true
	pane_material.emission = Color(1, 0.75, 0.45)
	pane_material.emission_energy_multiplier = 0.4
	pane.material_override = pane_material
	_door_pivot.add_child(pane)
	pane.position = Vector3(0.6, 1.8, 0.0)
	_door_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(1.3, 3.0, 0.4)
	shape.shape = door_shape
	_door_body.add_child(shape)
	add_child(_door_body)
	_door_body.position = Vector3(0, 1.9, -0.5)
	_box(Vector3(1.6, 0.25, 0.9), Color(0.55, 0.52, 0.5), Vector3(0, 0.12, -0.2), 0.9)

	# Striped awning and the glowing sign.
	for i in 16:
		var stripe := _box(Vector3(0.5, 0.06, 1.6), Color(0.38, 0.58, 0.45) if i % 2 == 0 else Color(0.96, 0.93, 0.85), Vector3(-3.75 + i * 0.5, 3.62, 0.0), 0.9)
		stripe.rotation.x = -0.32
	_box(Vector3(5.0, 0.9, 0.12), Color(0.18, 0.2, 0.18), Vector3(0, 4.45, -0.55), 0.6)
	_sign = Label3D.new()
	_sign.text = "Botanical Haven"
	_sign.font = _serif
	_sign.font_size = 140
	_sign.pixel_size = 0.0045
	_sign.outline_size = 0
	_sign.modulate = Color(1.7, 1.35, 0.95)
	_sign.shaded = false
	add_child(_sign)
	_sign.position = Vector3(0, 4.47, -0.47)
	var sign_light := OmniLight3D.new()
	sign_light.light_color = Color(1, 0.8, 0.55)
	sign_light.light_energy = 1.2
	sign_light.omni_range = 4.0
	add_child(sign_light)
	sign_light.position = Vector3(0, 4.4, 0.6)

	# Street furniture: lamp posts and a bench.
	for x in [-7.5, 7.5]:
		_box(Vector3(0.12, 3.6, 0.12), Color(0.15, 0.16, 0.16), Vector3(x, 1.8, 4.4), 0.4)
		_box(Vector3(0.5, 0.25, 0.5), Color(0.15, 0.16, 0.16), Vector3(x, 3.7, 4.4), 0.4)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1, 0.8, 0.5)
		lamp.light_energy = 1.6 if _raining else 0.6
		lamp.omni_range = 6.0
		add_child(lamp)
		lamp.position = Vector3(x, 3.4, 4.4)
	_box(Vector3(2.0, 0.08, 0.5), Color(0.5, 0.36, 0.24), Vector3(-4.5, 0.5, 3.6), 0.8)
	_box(Vector3(2.0, 0.5, 0.08), Color(0.5, 0.36, 0.24), Vector3(-4.5, 0.8, 3.85), 0.8)

	# The greeter at the door.
	_greeter = StaticBody3D.new()
	_greeter.set_script(VISITOR_SCRIPT)
	_greeter.setup({"name": "Léa", "shirt": Color(0.4, 0.6, 0.5), "hair": Color(0.35, 0.22, 0.15), "skin": Color(0.96, 0.82, 0.7),
		"trousers": Color(0.3, 0.32, 0.4), "eyes": Color(0.3, 0.45, 0.3), "hair_style": "bob", "static": true}, Vector3(1.6, 0.0, 0.6))
	add_child(_greeter)
	_greeter.rotation.y = 0.35
	_greeter.set_marker("!")

	if _raining:
		var process := ParticleProcessMaterial.new()
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		process.emission_box_extents = Vector3(16, 0.2, 8)
		process.direction = Vector3(0.05, -1, 0)
		process.spread = 2.0
		process.initial_velocity_min = 9.0
		process.initial_velocity_max = 11.0
		var drop := QuadMesh.new()
		drop.size = Vector2(0.015, 0.35)
		var drop_material := StandardMaterial3D.new()
		drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drop_material.albedo_color = Color(0.85, 0.9, 1.0, 0.35)
		drop_material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		drop.material = drop_material
		var rain := GPUParticles3D.new()
		rain.amount = 800  # TEMP perf: reduced (was 2500)
		rain.lifetime = 1.0
		rain.process_material = process
		rain.draw_pass_1 = drop
		rain.visibility_aabb = AABB(Vector3(-18, -12, -10), Vector3(36, 14, 20))
		add_child(rain)
		rain.position = Vector3(0, 9, 4)


func _box(size: Vector3, color: Color, pos: Vector3, roughness := 0.85) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	box.material = material
	mesh.mesh = box
	add_child(mesh)
	mesh.position = pos
	return mesh


func _place(id: String, pos: Vector3) -> void:
	var item := Catalog.get_item(id)
	if item.is_empty():
		return
	var object := (load(item.scene) as PackedScene).instantiate() as Node3D
	add_child(object)
	object.position = pos
	object.rotation.y = randf() * TAU


# ------------------------------------------------------------------- UI ----

func _build_ui() -> void:
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS_SHADER
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	_ui.add_child(root)

	var title := Label.new()
	title.text = "Botanical Haven"
	title.add_theme_font_override("font", _serif)
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	title.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.05, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 6)
	title.position = Vector2(48, 36)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Jardinerie urbaine  ·  loft  ·  serre"
	subtitle.add_theme_font_override("font", _serif)
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Color(1, 0.96, 0.88, 0.9))
	subtitle.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.05, 0.6))
	subtitle.position = Vector2(52, 118)
	root.add_child(subtitle)

	_hint = Label.new()
	_hint.text = "Clique sur la porte ou parle à Léa pour entrer"
	_hint.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	_hint.add_theme_color_override("font_shadow_color", Color(0.1, 0.08, 0.05, 0.7))
	_hint.add_theme_constant_override("shadow_outline_size", 6)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(_hint)
	create_tween().set_loops().tween_property(_hint, "modulate:a", 0.45, 1.2).from(1.0)

	var menu := _panel()
	menu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 32)
	menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	menu.add_child(column)
	for entry in [["Carnet de Bord", _open_logbook], ["Options", _toggle_options], ["Nouvelle partie", _ask_new_game], ["Quitter", func(): get_tree().quit()]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(220, 42)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(entry[1])
		column.add_child(button)

	_build_logbook(root)
	_build_options(root)
	_build_confirm(root)

	_dialogue = Control.new()
	_dialogue.set_script(DIALOGUE_SCRIPT)
	_dialogue.theme = root.theme
	root.add_child(_dialogue)

	_fade = ColorRect.new()
	_fade.color = Color(0.98, 0.95, 0.89, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_fade)
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.material = _glass
	return panel


## Logbook: pick the mode, see client requests and recent reviews, enter.
func _build_logbook(root: Control) -> void:
	_logbook = _panel()
	_logbook.visible = false
	_logbook.custom_minimum_size = Vector2(820, 0)
	_logbook.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_logbook.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_logbook.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(_logbook)


func _refresh_logbook() -> void:
	for child in _logbook.get_children():
		child.queue_free()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_logbook.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Carnet de Bord"
	title.add_theme_font_override("font", _serif)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.25, 0.36, 0.24))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _logbook.visible = false)
	header.add_child(close)
	column.add_child(header)

	var save := _read_save()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	column.add_child(columns)

	# Left: mode.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	left.add_child(_heading("Ton rôle"))
	for mode in [["story", "Histoire · Gérant", "Des clients passent avec des commandes, laissent des avis. Prix, revenus et réputation."],
			["sandbox", "Créatif libre", "Tout est gratuit et toutes les zones sont ouvertes : décore sans limite."]]:
		var card := Button.new()
		card.toggle_mode = true
		card.button_pressed = GameSettings.game_mode() == mode[0]
		card.focus_mode = Control.FOCUS_NONE
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size = Vector2(330, 86)
		card.text = "%s\n%s" % [mode[1], mode[2]]
		card.pressed.connect(_choose_mode.bind(mode[0]))
		left.add_child(card)
		_mode_cards[mode[0]] = card
	var economy: Dictionary = save.get("economy", {})
	var stats := Label.new()
	stats.text = tr("Portefeuille : %d $   ·   Réputation : ★ %d") % [int(economy.get("money", 500)), int(economy.get("reputation", 0))]
	left.add_child(stats)

	# Right: requests and reviews.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)
	right.add_child(_heading("Demandes des clients"))
	var story: Dictionary = save.get("story", {})
	var requests := []
	for contract in story.get("contracts", []):
		requests.append(tr("%s — %s  (contrat en cours, jour %d max)") % [contract.get("person", {}).get("name", "?"), contract.get("text", ""), int(contract.get("due_day", 1))])
	var pool := Orders.templates().duplicate(true)
	pool.shuffle()
	var names := ["Malik", "Yuki", "Sofia", "Omar", "Chloé"]
	for i in 2:
		requests.append("%s — %s" % [names[(i + int(_time)) % names.size()], pool[i].text])
	for request in requests:
		right.add_child(_wrapped(request))
	var reviews: Array = story.get("reviews", [])
	var average := 0.0
	for review in reviews:
		average += float(review.get("stars", 0))
	right.add_child(_heading("Avis récents" + ("  ·  moyenne %.1f ★" % (average / reviews.size()) if not reviews.is_empty() else "")))
	if reviews.is_empty():
		right.add_child(_wrapped("Pas encore d'avis : ouvre la boutique pour accueillir tes premiers clients."))
	for i in mini(3, reviews.size()):
		var review: Dictionary = reviews[i]
		var stars := int(review.get("stars", 0))
		right.add_child(_wrapped("%s %s — « %s »" % ["★".repeat(stars) + "☆".repeat(5 - stars), review.get("name", ""), review.get("text", "")]))

	var enter := Button.new()
	enter.text = "Ouvrir la boutique et entrer  →"
	enter.custom_minimum_size = Vector2(0, 52)
	enter.focus_mode = Control.FOCUS_NONE
	enter.pressed.connect(_enter)
	column.add_child(enter)


func _choose_mode(mode: String) -> void:
	GameSettings.set_value("game_mode", mode)
	for key in _mode_cards:
		_mode_cards[key].set_pressed_no_signal(key == mode)


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.4, 0.36, 0.3, 0.85))
	return label


func _wrapped(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 0)
	return label


func _read_save() -> Dictionary:
	if not FileAccess.file_exists(GameSettings.SAVE_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(GameSettings.SAVE_PATH))
	return data if data is Dictionary else {}


func _build_options(root: Control) -> void:
	_options = _panel()
	_options.visible = false
	_options.custom_minimum_size = Vector2(420, 0)
	_options.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_options.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_options.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(_options)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_options.add_child(column)
	column.add_child(_heading("Options"))
	# Language: Français, English, العربية, Español.
	var languages := HBoxContainer.new()
	languages.add_theme_constant_override("separation", 6)
	for entry in I18n.LANGUAGES:
		var button := Button.new()
		button.text = entry[1]
		button.toggle_mode = true
		button.button_pressed = I18n.language() == entry[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_pick_language.bind(entry[0], languages))
		languages.add_child(button)
	column.add_child(languages)
	column.add_child(_wrapped("Volume de la musique"))
	var music_slider := HSlider.new()
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = GameSettings.music_volume()
	music_slider.value_changed.connect(_on_music_volume)
	column.add_child(music_slider)
	column.add_child(_wrapped("Volume des effets"))
	var effects_slider := HSlider.new()
	effects_slider.max_value = 1.0
	effects_slider.step = 0.05
	effects_slider.value = GameSettings.effects_volume()
	effects_slider.value_changed.connect(func(v: float): GameSettings.set_value("effects_volume", v))
	column.add_child(effects_slider)
	var fullscreen := CheckButton.new()
	fullscreen.text = "Plein écran"
	fullscreen.button_pressed = GameSettings.is_fullscreen()
	fullscreen.toggled.connect(_on_fullscreen)
	column.add_child(fullscreen)
	var close := Button.new()
	close.text = "Fermer"
	close.pressed.connect(func(): _options.visible = false)
	column.add_child(close)


func _on_music_volume(value: float) -> void:
	GameSettings.set_value("music_volume", value)
	_music_player.volume_db = -12.0 + GameSettings.music_db()


func _on_fullscreen(on: bool) -> void:
	GameSettings.set_value("fullscreen", on)
	GameSettings.apply_window_mode()


func _toggle_options() -> void:
	_options.visible = not _options.visible


func _build_confirm(root: Control) -> void:
	_confirm = _panel()
	_confirm.visible = false
	_confirm.custom_minimum_size = Vector2(440, 0)
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_confirm.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_confirm.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(_confirm)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_confirm.add_child(column)
	column.add_child(_wrapped("Commencer une nouvelle partie ? Toute ta progression sera effacée : les zones, tes achats, ton argent et tes avis."))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	var no := Button.new()
	no.text = "Annuler"
	no.pressed.connect(func(): _confirm.visible = false)
	var yes := Button.new()
	yes.text = "Oui, recommencer"
	yes.pressed.connect(_new_game)
	row.add_child(no)
	row.add_child(yes)
	column.add_child(row)


func _ask_new_game() -> void:
	if GameSettings.has_save():
		_confirm.visible = true
	else:
		_open_logbook()


func _new_game() -> void:
	GameSettings.delete_save()
	_confirm.visible = false
	_open_logbook()


func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(1, 0.98, 0.95, 0.5)
	panel.set_border_width_all(1)
	panel.border_color = Color(1, 1, 1, 0.65)
	panel.set_corner_radius_all(22)
	panel.set_content_margin_all(22)
	theme.set_stylebox("panel", "PanelContainer", panel)
	var button := StyleBoxFlat.new()
	button.bg_color = Color(1, 1, 1, 0.45)
	button.set_border_width_all(1)
	button.border_color = Color(1, 1, 1, 0.6)
	button.set_corner_radius_all(14)
	button.content_margin_left = 14
	button.content_margin_right = 14
	button.content_margin_top = 8
	button.content_margin_bottom = 8
	var hover := button.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.86, 0.95, 0.82, 0.8)
	var pressed := button.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.78, 0.9, 0.74, 0.9)
	pressed.border_color = Color(0.45, 0.62, 0.42)
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("focus", "Button", button)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", Color(0.3, 0.22, 0.15))
	theme.set_color("font_color", "Label", Color(0.3, 0.22, 0.15))
	theme.set_color("font_color", "CheckButton", Color(0.3, 0.22, 0.15))
	return theme


func _pick_language(code: String, row: HBoxContainer) -> void:
	I18n.set_language(code)
	for i in row.get_child_count():
		(row.get_child(i) as Button).button_pressed = I18n.LANGUAGES[i][0] == code

extends Node3D
## The opening of Botanical Haven, at twilight:
##   1. outside the crooked, lantern-lit wooden front of the shop; fireflies
##      drift and magical leaves fall; the celesta theme plays;
##   2. a wax-sealed letter from the Arcane Apothecary Guild glides in;
##      clicking its glowing seal breaks it (golden sparkles, a chord);
##   3. the heavy oak door creaks open, the camera glides inside, and the
##      game (main.tscn) takes over: the HUD fades in and the floating
##      candles light up one by one (economy_ui reads "intro_arrival").
## Before the door, a parchment setup scroll: the language (Français,
## English, العربية), the game mode (Histoire, Libre & Détente, Défi Maître
## Alchimiste: GameState), "Continuer la partie" (straight through the
## door), "Nouvelle apothicairerie" (the sealed letter first), the sound,
## and "Options" (an Options panel over the intro: Magic Charm music, sound
## effects, overall volume, mute; "Fermer" closes only the panel). This is
## the game's only title screen. "Passer l'intro" goes straight
## in. Built from simple meshes in code.

const GAME_SCENE := "res://scenes/main.tscn"
const PARCHMENT := Color(0.96, 0.9, 0.74)
const INK := Color(0.3, 0.18, 0.1)

var _camera: Camera3D
## The opening glide, then the slow drift (stopped when the door opens).
var _cam_tween: Tween
var _door: Node3D
var _letter: PanelContainer
var _seal: Button
var _title: Label
var _fade: ColorRect
var _busy := false
var _sparkles: CanvasLayer
var _root: Control
## The Options overlay (modal, over the intro) and the intro's music player.
var _options: Control
var _music: AudioStreamPlayer
var _setup: PanelContainer
var _confirm: PanelContainer
var _continue: Button
var _sound_panel: HBoxContainer
var _language_buttons := {}
var _mode_cards := {}

## The three game modes on the setup scroll (French source texts).
const MODE_TEXTS := {
	"story": {"title": "Mode Histoire", "color": Color(0.35, 0.55, 0.32),
		"text": "Une progression guidée : contrats rares de sorciers, créatures VIP et rangs de la Guilde, jour après jour."},
	"sandbox": {"title": "Mode Libre & Détente", "color": Color(0.4, 0.6, 0.8),
		"text": "Or illimité, plantes, potions et décor 3D débloqués dès le départ. Aucune course, aucun minuteur : décorer et soigner en paix."},
	"challenge": {"title": "Défi Maître Alchimiste", "color": Color(0.75, 0.3, 0.25),
		"text": "Des clients deux fois plus fréquents et moins patients, les remèdes les plus complexes, et une réputation qui compte double."},
}


func _ready() -> void:
	# Legacy opening: only "Nouvelle partie" on the live title screen comes
	# here now. Launched any other way (an editor still starting this old
	# scene, F6 on it...), it hands over at once to the shop and its live
	# cinematic title (LiveTitle).
	# Retired: the game never opens this old intro any more (the title's
	# "Nouvelle partie" starts afresh on the estate overview). Anything that
	# still loads this scene goes straight to the shop.
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
	return
	print("✅ Refonte graphique activée sur la scène principale")
	print("   (%s · qualité %s · %s)" % [scene_file_path, GraphicsQuality.level(), RenderingServer.get_current_rendering_method()])
	AudioManager.apply_saved()
	_build_world()
	_build_shopfront()
	_build_verriere()
	_build_particles()
	_build_camera()
	_build_ui()
	_music = AudioManager.play_scene_music(self, "res://assets/audio/music_magic_charm_day.wav", -8.0)
	# The scene fades in, the title appears, then the letter glides down.
	_fade.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 0.0, 1.6)
	tween.tween_property(_title, "modulate:a", 1.0, 1.2)
	tween.tween_interval(0.4)
	tween.tween_callback(_show_setup)


# --------------------------------------------------------------- world ----

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := _mat(color, 0.5)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(size: Vector3, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _cyl(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	mesh.mesh = cylinder
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _build_world() -> void:
	var environment := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.12, 0.1, 0.3)
	sky.sky_horizon_color = Color(0.95, 0.55, 0.45)
	sky.ground_horizon_color = Color(0.3, 0.2, 0.25)
	sky.ground_bottom_color = Color(0.08, 0.06, 0.1)
	var sky_resource := Sky.new()
	sky_resource.sky_material = sky
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky_resource
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.42, 0.65)
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.45, 0.35, 0.55)
	environment.fog_density = 0.012
	# The same "Next-Gen Cozy" look as the shop (GraphicsQuality): ACES, the
	# warm grade, SSAO, restrained glow, volumetric fog; then a light
	# twilight haze of its own so the lanterns and the verrière glow in it.
	GraphicsQuality.style_environment(environment, GraphicsQuality.level())
	environment.tonemap_exposure = 1.15
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = 0.012
		environment.volumetric_fog_albedo = Color(0.9, 0.82, 0.95)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.8, 0.75, 1.0)
	moon.light_energy = 0.4
	moon.rotation = Vector3(-0.8, 0.6, 0)
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.light_volumetric_fog_energy = 1.5
	add_child(moon)
	# Cobbled lane.
	_box(Vector3(30, 0.1, 30), Vector3(0, -0.05, 4), _mat(Color(0.3, 0.27, 0.3), 0.95))
	var stones := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var stone := BoxMesh.new()
	stone.size = Vector3(0.36, 0.05, 0.26)
	multi.mesh = stone
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var spots := []
	for row in 40:
		for col in 30:
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), Vector3(-6.0 + col * 0.4 + (0.2 if row % 2 else 0.0), 0.01, 0.3 + row * 0.29)))
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
		var shade := rng.randf_range(0.36, 0.5)
		multi.set_instance_color(i, Color(shade, shade * 0.95, shade))
	stones.multimesh = multi
	var stone_material := _mat(Color.WHITE, 0.9)
	stone_material.vertex_color_use_as_albedo = true
	stones.material_override = stone_material
	add_child(stones)


## The crooked wooden shopfront: leaning timber frame, glowing round
## windows, a hanging sign, two lanterns and the heavy oak door.
func _build_shopfront() -> void:
	var plaster := _mat(Color(0.62, 0.52, 0.42))
	var timber := _mat(Color(0.3, 0.18, 0.1))
	var oak := _mat(Color(0.45, 0.28, 0.15), 0.7)
	var iron := _mat(Color(0.15, 0.15, 0.17), 0.4)
	var window := _glow(Color(1.0, 0.7, 0.35), 1.5)
	var front := Node3D.new()
	front.rotation.z = 0.03
	add_child(front)
	# Two leaning storeys, each jutting a little further out.
	for floor_index in 2:
		var y := 1.6 + floor_index * 3.0
		var jut := floor_index * 0.35
		_box(Vector3(7.0 + floor_index * 0.4, 3.0, 0.5), Vector3(0, y, -jut * -1.0 + 0.0), plaster, front).rotation.z = -0.02 * floor_index
		_box(Vector3(7.4 + floor_index * 0.4, 0.18, 0.6), Vector3(0, y - 1.5, jut), timber, front)
		for x in [-3.4, -1.2, 1.2, 3.4]:
			_box(Vector3(0.18, 3.0, 0.56), Vector3(x + floor_index * 0.1, y, jut + 0.02), timber, front)
		for x in [-2.3, 2.3]:
			var glass := _cyl(0.55, 0.55, 0.05, Vector3(x, y + 0.2, jut + 0.28), window, front)
			glass.rotation.x = PI * 0.5
			var frame := _cyl(0.62, 0.62, 0.06, Vector3(x, y + 0.2, jut + 0.26), timber, front)
			frame.rotation.x = PI * 0.5
	var roof := _box(Vector3(8.6, 0.25, 3.6), Vector3(0, 7.6, -0.6), _mat(Color(0.25, 0.18, 0.22)), front)
	roof.rotation.x = -0.45
	# The sign.
	var board := _box(Vector3(2.6, 0.6, 0.08), Vector3(0, 3.55, 0.75), _mat(Color(0.2, 0.32, 0.22)), front)
	var sign := Label3D.new()
	sign.text = "Botanical Haven"
	sign.font_size = 72
	sign.pixel_size = 0.0045
	sign.modulate = Color(1.0, 0.85, 0.45)
	sign.outline_size = 8
	sign.outline_modulate = Color(0.15, 0.1, 0.05)
	sign.position = Vector3(0, 0, 0.05)
	board.add_child(sign)
	# The door frame and the heavy oak door (hinged on its left).
	_box(Vector3(1.9, 0.2, 0.4), Vector3(0, 2.55, 0.3), timber, front)
	for x in [-0.9, 0.9]:
		_box(Vector3(0.2, 2.5, 0.4), Vector3(x, 1.25, 0.3), timber, front)
	_box(Vector3(1.6, 2.4, 0.05), Vector3(0, 1.2, 0.2), _glow(Color(1.0, 0.7, 0.4), 1.5), front)
	_door = Node3D.new()
	_door.position = Vector3(-0.78, 0, 0.35)
	front.add_child(_door)
	_box(Vector3(1.56, 2.38, 0.1), Vector3(0.78, 1.19, 0), oak, _door)
	for y in [0.5, 1.9]:
		_box(Vector3(1.5, 0.08, 0.12), Vector3(0.78, y, 0.02), iron, _door)
	_cyl(0.05, 0.05, 0.06, Vector3(1.35, 1.15, 0.08), _mat(Color(0.85, 0.66, 0.32), 0.3), _door).rotation.x = PI * 0.5
	# Lanterns either side of the door, and potted plants.
	for x in [-1.5, 1.5]:
		_box(Vector3(0.05, 0.05, 0.4), Vector3(x, 2.4, 0.55), iron, front)
		_cyl(0.13, 0.13, 0.32, Vector3(x, 2.2, 0.75), _glow(Color(1.0, 0.72, 0.4), 2.8), front)
		_cyl(0.0, 0.17, 0.14, Vector3(x, 2.43, 0.75), iron, front)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.45)
		light.light_energy = 1.4
		light.omni_range = 4.5
		light.position = Vector3(x, 2.2, 1.0)
		front.add_child(light)
		_cyl(0.22, 0.16, 0.35, Vector3(x * 1.4, 0.18, 0.9), _mat(Color(0.75, 0.42, 0.28)), front)
		for k in 5:
			var leaf := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.18
			sphere.height = 0.36
			leaf.mesh = sphere
			leaf.material_override = _mat(Color(0.3, 0.55, 0.3))
			leaf.position = Vector3(x * 1.4 + cos(k * 1.3) * 0.12, 0.5 + k * 0.06, 0.9 + sin(k * 1.3) * 0.12)
			leaf.scale = Vector3(1.0, 0.6, 1.3)
			front.add_child(leaf)


## Fireflies and falling magical leaves.
## The luminous stained-glass verrière over the door, on the upper storey:
## a leaded arch of warm coloured panes lit from inside the shop, golden
## motes drifting in front of it.
func _build_verriere() -> void:
	var holder := Node3D.new()
	holder.rotation.z = 0.03
	add_child(holder)
	var lead := _mat(Color(0.12, 0.1, 0.1), 0.5)
	var colours := [Color(1.0, 0.72, 0.3), Color(0.55, 0.85, 0.45), Color(1.0, 0.55, 0.6), Color(0.45, 0.8, 0.85), Color(1.0, 0.88, 0.5), Color(0.75, 0.6, 1.0)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var centre := Vector3(0, 4.55, 0.66)
	var w := 2.2
	var h := 1.5
	var cols := 6
	var rows := 4
	for c in cols:
		for r in rows:
			var pane := _box(Vector3(w / cols - 0.03, h / rows - 0.03, 0.02), centre + Vector3(-w / 2 + (c + 0.5) * w / cols, -h / 2 + (r + 0.5) * h / rows, 0),
				_glow(colours[rng.randi() % colours.size()], 1.6), holder)
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The arched top: a fan of panes on a half circle.
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		var pane := _box(Vector3(0.36, 0.42, 0.02), centre + Vector3(cos(a) * 0.72, h / 2 + sin(a) * 0.5, 0), _glow(colours[(k + 2) % colours.size()], 1.8), holder)
		pane.rotation.z = a - PI * 0.5
	# Leading: the frame, mullions and transoms.
	_box(Vector3(w + 0.12, 0.08, 0.06), centre + Vector3(0, -h / 2 - 0.04, 0.01), lead, holder)
	_box(Vector3(w + 0.12, 0.05, 0.05), centre + Vector3(0, h / 2, 0.01), lead, holder)
	for c in cols + 1:
		_box(Vector3(0.035, h, 0.04), centre + Vector3(-w / 2 + c * w / cols, 0, 0.012), lead, holder)
	for r in range(1, rows):
		_box(Vector3(w, 0.03, 0.04), centre + Vector3(0, -h / 2 + r * h / rows, 0.012), lead, holder)
	var spill := OmniLight3D.new()
	spill.light_color = Color(1.0, 0.8, 0.5)
	spill.light_energy = 1.6
	spill.omni_range = 5.0
	spill.position = centre + Vector3(0, 0, 0.8)
	holder.add_child(spill)
	add_child(_particles(40, 6.0, Vector3(1.6, 1.2, 0.6), centre + Vector3(0, 0.2, 0.9), 0.025, Color(1.0, 0.85, 0.4), Vector3(0, 0.05, 0), 5.0))
	# A warm glowing haze in front of the verrière (volumetric fog box).
	var haze := FogVolume.new()
	haze.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	haze.size = Vector3(3.2, 2.8, 2.2)
	var fog := FogMaterial.new()
	fog.density = 0.07
	fog.albedo = Color(1.0, 0.85, 0.6)
	fog.edge_fade = 0.8
	haze.material = fog
	holder.add_child(haze)
	haze.position = centre + Vector3(0, -0.2, 1.3)


func _build_particles() -> void:
	add_child(_particles(60, 7.0, Vector3(6, 2, 4), Vector3(0, 2.0, 3.0), 0.03, Color(1.0, 0.92, 0.45), Vector3.ZERO, 4.0))
	add_child(_particles(28, 9.0, Vector3(6, 0.2, 4), Vector3(0, 6.5, 3.0), 0.06, Color(1.0, 0.6, 0.3), Vector3(0.1, -0.35, 0.0), 0.8))


func _particles(amount: int, life: float, extent: Vector3, at: Vector3, size: float, color: Color, gravity: Vector3, glow: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.preprocess = life
	particles.position = at
	particles.visibility_aabb = AABB(Vector3(-8, -8, -6), Vector3(16, 12, 12))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extent
	process.gravity = gravity
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.2
	process.angular_velocity_min = -90.0
	process.angular_velocity_max = 90.0
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.4
	particles.process_material = process
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * (2.0 if glow > 2.0 else 0.6)
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _glow(color, glow)
	particles.draw_pass_1 = mesh
	return particles


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 55.0
	add_child(_camera)
	# The camera glides along the glowing verrière, then settles before the door.
	_camera.position = Vector3(2.6, 4.7, 5.2)
	_camera.look_at(Vector3(0, 4.6, 0))
	_camera.current = true
	_cam_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_method(_glide_camera, 0.0, 1.0, 5.5)
	_cam_tween.tween_callback(_drift_camera)


func _glide_camera(t: float) -> void:
	var from := Vector3(2.6, 4.7, 5.2)
	var to := Vector3(0.8, 2.2, 9.0)
	_camera.position = from.lerp(to, t) + Vector3(-sin(t * PI) * 2.4, 0, 0)
	_camera.look_at(Vector3(0, lerpf(4.6, 2.2, t), 0))


func _drift_camera() -> void:
	_cam_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_cam_tween.tween_property(_camera, "position:x", -0.6, 8.0)
	_cam_tween.tween_property(_camera, "position:x", 0.8, 8.0)


# ------------------------------------------------------------------ UI ----

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_root)
	_title = Label.new()
	_title.text = "Botanical Haven"
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.add_theme_font_size_override("font_size", 52)
	_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_title.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.15))
	_title.add_theme_constant_override("outline_size", 12)
	# Centred across the whole width, whatever the window size.
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 18
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	_root.add_child(_title)
	# Texts are given as their French source: Godot translates them live, so
	# switching language changes everything on screen at once.
	var skip := Button.new()
	skip.text = "Passer l'intro"
	skip.focus_mode = Control.FOCUS_NONE
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-170, 16)
	skip.pressed.connect(_enter.bind(false))
	_root.add_child(skip)
	_build_setup()
	_build_letter()
	_build_confirm()
	_build_options()
	_sparkles = CanvasLayer.new()
	_sparkles.layer = 5
	add_child(_sparkles)
	_fade = ColorRect.new()
	_fade.color = Color(0.04, 0.02, 0.05)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	_apply_direction()


func _paper(margin := 22) -> StyleBoxFlat:
	var paper := StyleBoxFlat.new()
	paper.bg_color = PARCHMENT
	paper.set_corner_radius_all(8)
	paper.set_content_margin_all(margin)
	paper.border_color = Color(0.7, 0.55, 0.32)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.45)
	paper.shadow_size = 16
	return paper


func _label(text: String, size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The parchment setup scroll: language stamps, the three game modes, then
## continue / new apothecary, the sound and the classic menu.
func _build_setup() -> void:
	_setup = PanelContainer.new()
	_setup.add_theme_stylebox_override("panel", _paper(20))
	_setup.custom_minimum_size = Vector2(860, 0)
	_setup.visible = false
	_root.add_child(_setup)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_setup.add_child(box)
	# Language stamps.
	var languages := HBoxContainer.new()
	languages.alignment = BoxContainer.ALIGNMENT_CENTER
	languages.add_theme_constant_override("separation", 14)
	box.add_child(languages)
	for entry in [["fr", "Français"], ["en", "English"], ["ar", "العربية"]]:
		var stamp := Button.new()
		stamp.text = entry[1]
		stamp.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		stamp.focus_mode = Control.FOCUS_NONE
		stamp.custom_minimum_size = Vector2(130, 44)
		stamp.add_theme_color_override("font_color", Color(1.0, 0.9, 0.75))
		stamp.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.85))
		stamp.pressed.connect(_choose_language.bind(entry[0]))
		languages.add_child(stamp)
		_language_buttons[entry[0]] = stamp
	box.add_child(_label("Choisis ton mode de jeu", 20, Color(0.45, 0.2, 0.1)))
	# Mode cards.
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	box.add_child(cards)
	for mode in MODE_TEXTS:
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(266, 190)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_choose_mode.bind(mode))
		cards.add_child(card)
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 12
		inner.offset_right = -12
		inner.offset_top = 10
		inner.offset_bottom = -10
		inner.add_theme_constant_override("separation", 6)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)
		var band := ColorRect.new()
		band.color = MODE_TEXTS[mode].color
		band.custom_minimum_size = Vector2(0, 8)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(band)
		inner.add_child(_label(MODE_TEXTS[mode].title, 18, Color(0.35, 0.16, 0.08)))
		inner.add_child(_label(MODE_TEXTS[mode].text, 13, INK, true))
		_mode_cards[mode] = card
	# Continue / new apothecary / sound / classic menu.
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	_continue = _action_button("Continuer la partie", func(): _enter(true))
	_continue.visible = GameSettings.has_save()
	actions.add_child(_continue)
	actions.add_child(_action_button("Nouvelle apothicairerie", _ask_new))
	var sound := _action_button("Son", func():
		_sound_panel.visible = not _sound_panel.visible)
	actions.add_child(sound)
	# Options open a panel over the intro (never another screen).
	actions.add_child(_action_button("Options", _open_options))
	# The little sound panel (mute and master volume, shared with the game).
	_sound_panel = HBoxContainer.new()
	_sound_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_sound_panel.add_theme_constant_override("separation", 12)
	_sound_panel.visible = false
	box.add_child(_sound_panel)
	var mute := CheckButton.new()
	mute.text = "Muet"
	mute.focus_mode = Control.FOCUS_NONE
	mute.add_theme_color_override("font_color", INK)
	mute.button_pressed = bool(GameSettings.get_value("muted", false))
	mute.toggled.connect(func(on: bool):
		GameSettings.set_value("muted", on)
		AudioManager.apply_saved())
	_sound_panel.add_child(mute)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameSettings.get_value("master_volume", 1.0))
	slider.custom_minimum_size = Vector2(220, 24)
	slider.value_changed.connect(func(value: float):
		GameSettings.set_value("master_volume", value)
		AudioManager.apply_saved())
	_sound_panel.add_child(slider)
	_refresh_stamps()
	_refresh_cards()


# -------------------------------------------------------------- options ----

## The Options overlay: a dimmed backdrop that catches every click, and a
## parchment panel with the volumes. Built once, shown over the intro.
func _build_options() -> void:
	_options = Control.new()
	_options.name = "OptionsPanel"
	_options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options.mouse_filter = Control.MOUSE_FILTER_STOP
	_options.visible = false
	_options.z_index = 50
	_root.add_child(_options)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.08, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_options.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper(22))
	panel.custom_minimum_size = Vector2(460, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_options.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := _label(tr("Options"), 26, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_volume_row(tr("Musique Magic Charm"), GameSettings.music_volume(), _set_music))
	box.add_child(_volume_row(tr("Bruitages"), GameSettings.effects_volume(), _set_effects))
	box.add_child(_volume_row(tr("Volume général"), float(GameSettings.get_value("master_volume", 1.0)), _set_master))
	var mute := CheckButton.new()
	mute.text = tr("Muet")
	mute.focus_mode = Control.FOCUS_NONE
	mute.add_theme_color_override("font_color", INK)
	mute.button_pressed = bool(GameSettings.get_value("muted", false))
	mute.toggled.connect(_set_muted)
	box.add_child(mute)
	var close := _action_button(tr("Fermer"), _close_options)
	box.add_child(close)


func _volume_row(text: String, value: float, setter: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := _label(text, 17, INK)
	label.custom_minimum_size = Vector2(190, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(220, 24)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(setter)
	row.add_child(slider)
	return row


func _open_options() -> void:
	_options.visible = true
	Sfx.play("parchment", -8.0)


func _close_options() -> void:
	_options.visible = false


func _set_music(value: float) -> void:
	GameSettings.set_value("music_volume", value)
	# The intro's own music follows at once (-8 dB is its base level).
	if is_instance_valid(_music):
		_music.volume_db = -8.0 + GameSettings.music_db()


func _set_effects(value: float) -> void:
	GameSettings.set_value("effects_volume", value)
	Sfx.play("chime", -6.0)


func _set_master(value: float) -> void:
	GameSettings.set_value("master_volume", value)
	AudioManager.apply_saved()


func _set_muted(on: bool) -> void:
	GameSettings.set_value("muted", on)
	AudioManager.apply_saved()


func _unhandled_key_input(event: InputEvent) -> void:
	# Escape closes the Options panel (and only it).
	if _options and _options.visible and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		_close_options()
		get_viewport().set_input_as_handled()


func _action_button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 42)
	button.pressed.connect(callable)
	return button


## The wax-sealed letter (shown for a new apothecary).
func _build_letter() -> void:
	_letter = PanelContainer.new()
	_letter.add_theme_stylebox_override("panel", _paper(26))
	_letter.custom_minimum_size = Vector2(560, 0)
	_letter.visible = false
	_root.add_child(_letter)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_letter.add_child(box)
	box.add_child(_label("Guilde des Apothicaires Arcanes", 24, Color(0.45, 0.2, 0.1)))
	var body := _label("Par ordre de la Guilde des Apothicaires Arcanes, les clés de Botanical Haven sont désormais les vôtres. Que vos plantes poussent, que vos potions guérissent, et que chaque créature qui franchira votre porte en reparte le cœur léger.", 17, INK, true)
	body.custom_minimum_size = Vector2(500, 0)
	box.add_child(body)
	box.add_child(_label("Brisez le sceau pour entrer.", 15, Color(0.5, 0.35, 0.2)))
	var row := CenterContainer.new()
	box.add_child(row)
	_seal = Button.new()
	_seal.text = "BH"
	_seal.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_seal.focus_mode = Control.FOCUS_NONE
	_seal.custom_minimum_size = Vector2(84, 84)
	_seal.add_theme_font_size_override("font_size", 26)
	_seal.add_theme_color_override("font_color", Color(1.0, 0.85, 0.6))
	var wax := _wax(42, Color(0.62, 0.1, 0.12), 12)
	for state in ["normal", "hover", "pressed"]:
		_seal.add_theme_stylebox_override(state, wax)
	_seal.pressed.connect(_break_seal)
	row.add_child(_seal)
	var pulse := _seal.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(wax, "shadow_size", 22, 0.8)
	pulse.tween_property(wax, "shadow_size", 10, 0.8)


func _wax(radius: int, color: Color, glow: int) -> StyleBoxFlat:
	var wax := StyleBoxFlat.new()
	wax.bg_color = color
	wax.set_corner_radius_all(radius)
	wax.border_color = color.lightened(0.25)
	wax.set_border_width_all(4)
	wax.shadow_color = Color(1.0, 0.75, 0.3, 0.6)
	wax.shadow_size = glow
	return wax


## "Start over?" when a save already exists.
func _build_confirm() -> void:
	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override("panel", _paper(22))
	_confirm.visible = false
	_root.add_child(_confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_confirm.add_child(box)
	var text := _label("Une apothicairerie existe déjà. La remplacer par une toute nouvelle ? Ta partie actuelle sera effacée.", 17, INK, true)
	text.custom_minimum_size = Vector2(420, 0)
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_action_button("Oui, recommencer", _start_new))
	row.add_child(_action_button("Annuler", func():
		_confirm.visible = false
		_setup.visible = true))


func _center(panel: Control) -> void:
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var size := panel.get_combined_minimum_size()
	panel.position = (screen - size) * 0.5 + Vector2(0, 30)


## The setup scroll unrolls (after the title).
func _show_setup() -> void:
	_setup.visible = true
	_center(_setup)
	_setup.modulate.a = 0.0
	Sfx.play("parchment")
	create_tween().tween_property(_setup, "modulate:a", 1.0, 0.6)


# -------------------------------------------------------------- choices ----

func _choose_language(code: String) -> void:
	GameState.set_language(code)
	Sfx.play("sparkle", -10.0, 1.2)
	_refresh_stamps()
	_apply_direction()
	_center.call_deferred(_setup)


func _refresh_stamps() -> void:
	var current := GameState.selected_language()
	for code in _language_buttons:
		var chosen: bool = code == current
		var wax := _wax(22, Color(0.62, 0.1, 0.12) if chosen else Color(0.45, 0.22, 0.18), 14 if chosen else 0)
		if chosen:
			wax.border_color = Color(1.0, 0.82, 0.4)
		for state in ["normal", "hover", "pressed"]:
			_language_buttons[code].add_theme_stylebox_override(state, wax)


## Arabic reads right to left.
func _apply_direction() -> void:
	if _root:
		_root.layout_direction = Control.LAYOUT_DIRECTION_RTL if GameState.selected_language() == "ar" else Control.LAYOUT_DIRECTION_LTR


func _choose_mode(mode: String) -> void:
	GameState.set_game_mode(mode)
	Sfx.play("sparkle", -8.0)
	_refresh_cards()


## The chosen card glows gold.
func _refresh_cards() -> void:
	var current := GameState.game_mode()
	for mode in _mode_cards:
		var chosen: bool = mode == current
		var card := StyleBoxFlat.new()
		card.bg_color = Color(1.0, 0.95, 0.82) if chosen else Color(0.93, 0.86, 0.7)
		card.set_corner_radius_all(10)
		card.border_color = Color(1.0, 0.75, 0.25) if chosen else Color(0.65, 0.5, 0.3)
		card.set_border_width_all(4 if chosen else 2)
		card.shadow_color = Color(1.0, 0.8, 0.3, 0.75) if chosen else Color(0, 0, 0, 0.15)
		card.shadow_size = 16 if chosen else 4
		for state in ["normal", "hover", "pressed"]:
			_mode_cards[mode].add_theme_stylebox_override(state, card)


func _ask_new() -> void:
	if GameSettings.has_save():
		_setup.visible = false
		_confirm.visible = true
		_center(_confirm)
	else:
		_start_new()


## A new apothecary: the old save goes, and the Guild's letter glides in.
func _start_new() -> void:
	GameSettings.delete_save()
	_confirm.visible = false
	_setup.visible = false
	_show_letter()


## The letter glides down onto the screen with a parchment rustle.
func _show_letter() -> void:
	var screen := get_viewport().get_visible_rect().size
	_letter.visible = true
	_letter.reset_size()
	var size := _letter.get_combined_minimum_size()
	_letter.position = Vector2((screen.x - size.x) * 0.5, -size.y - 40)
	_letter.rotation = -0.05
	Sfx.play("parchment")
	var glide := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	glide.tween_property(_letter, "position:y", (screen.y - size.y) * 0.5 + 30, 1.4)
	glide.parallel().tween_property(_letter, "rotation", 0.0, 1.4)


## The seal breaks: golden sparkles, a chord, the letter flies away, the
## door creaks open and the camera glides inside.
func _break_seal() -> void:
	if _busy:
		return
	_seal.disabled = true
	Sfx.play("sparkle")
	Sfx.play("chord", -3.0)
	_burst(_seal.global_position + _seal.size * 0.5)
	var away := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	away.tween_interval(0.5)
	away.tween_property(_letter, "position:y", get_viewport().get_visible_rect().size.y + 40, 0.9)
	away.parallel().tween_property(_letter, "rotation", 0.12, 0.9)
	away.parallel().tween_property(_title, "modulate:a", 0.0, 0.9)
	away.tween_callback(_enter.bind(true))


func _burst(at: Vector2) -> void:
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.amount = 60
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.lifetime = 1.2
	sparks.spread = 180.0
	sparks.initial_velocity_min = 80.0
	sparks.initial_velocity_max = 320.0
	sparks.gravity = Vector2(0, 160)
	sparks.scale_amount_min = 3.0
	sparks.scale_amount_max = 6.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
	fade.set_color(1, Color(1.0, 0.6, 0.2, 0.0))
	sparks.color_ramp = fade
	_sparkles.add_child(sparks)
	sparks.emitting = true


## Into the shop: with the door and the camera glide (after the seal), or
## straight away (skip).
func _enter(with_glide: bool) -> void:
	if _busy:
		return
	_busy = true
	if _setup:
		_setup.visible = false
	GameSettings.set_value("intro_arrival", with_glide)
	# The shop's live title screen (LiveTitle) is skipped after this opening.
	Engine.set_meta("came_from_intro", true)
	if not with_glide:
		_go(GAME_SCENE)
		return
	Sfx.play("bell", -6.0)
	var open := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	open.tween_property(_door, "rotation:y", -1.6, 1.6)
	_play_creak()
	if _cam_tween:
		_cam_tween.kill()
	var glide := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	glide.tween_interval(0.8)
	glide.tween_property(_camera, "position", Vector3(0, 1.5, 0.6), 2.2)
	glide.parallel().tween_property(_camera, "rotation", Vector3.ZERO, 2.2)
	glide.tween_callback(func(): _go(GAME_SCENE))


func _play_creak() -> void:
	if not ResourceLoader.exists("res://assets/audio/door_creak.wav"):
		return
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/audio/door_creak.wav")
	player.volume_db = -4.0 + GameSettings.effects_db()
	add_child(player)
	player.play()


func _go(scene: String) -> void:
	_busy = true
	var tween := create_tween()
	_fade.color = Color(1.0, 0.82, 0.55) if scene == GAME_SCENE else Color(0.04, 0.02, 0.05)
	tween.tween_property(_fade, "modulate:a", 1.0, 0.7)
	tween.tween_callback(func(): get_tree().change_scene_to_file(scene))

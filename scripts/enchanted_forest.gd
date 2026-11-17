extends Node3D
## The Enchanted Forest: a foraging clearing at dusk. Ancient gnarled trees
## ring it, mossy boulders and ferns cover the ground, fireflies drift
## about; in the middle a fairy ring of glowing mushrooms, a pool of moon
## dew, a patch of apothecary herbs and a clump of neon flowers. A wooden
## signpost and a foraging camp table (basket, jars, a lantern) by the path.
##
## Once a day (the shop's calendar day, as on the magic map), clicking one of
## the four spots gathers its extract (two of them, plus one other), straight
## into the save's workbench extracts. Same save handling as the Wizards'
## Market: the shop saves before coming, every gathering is written at once,
## and "Carte" leads back.

const GAME_SCENE := "res://scenes/main.tscn"
const MARKET_SCENE := "res://scenes/wizards_market.tscn"
const SAVE_PATH := "user://save_game.json"
const BACKUP_PATH := "user://save_game.before_forest.json"
const EXTRACT_NAMES := {"mushroom": "Champignon lumineux", "neon": "Pétale néon", "herb": "Herbe d'apothicaire", "dew": "Rosée de lune"}
const INK := Color(0.24, 0.16, 0.1)
const PARCHMENT := Color(0.96, 0.9, 0.76)
## Where each extract grows in the clearing.
const SPOTS := {
	"mushroom": Vector3(0, 0, -0.5),
	"dew": Vector3(-3.0, 0, 1.0),
	"herb": Vector3(3.0, 0, 0.8),
	"neon": Vector3(1.6, 0, -3.2),
}

var _data := {}
var _dirty := false
var _busy := false
var _camera: Camera3D
var _hovered := ""
var _rng := RandomNumberGenerator.new()

var _money_label: Label
var _hint: Label
var _toast: Label
var _toast_tween: Tween
var _fade: ColorRect
var _map_panel: PanelContainer
## The small glowing ingredient nodes (ForageNodes), picked one by one.
var _forage: Array = []


func _ready() -> void:
	_rng.seed = 2026
	_load_save()
	_build_world()
	_build_ground()
	_build_trees()
	_build_spots()
	_build_camp()
	_build_camera()
	_build_ui()
	# Airy wind and wind chimes (original, AudioManager).
	AudioManager.play_scene_music(self, "res://assets/audio/forest_chimes_loop.wav", -8.0)
	_fade.visible = true
	_fade.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 0.0, 0.8)
	tween.tween_callback(func(): _fade.visible = false)
	_show_toast(tr("Bienvenue dans la Forêt Enchantée !") + " " + (tr("Clique sur un coin de cueillette.") if _can_gather() else tr("Déjà cueilli aujourd'hui, reviens demain.")))


# ---------------------------------------------------------------- save ----

func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			_data = parsed
	for key in ["city_map", "counter_customers", "calendar"]:
		if not _data.get(key) is Dictionary:
			_data[key] = {}
	if not _data.counter_customers.get("extracts") is Dictionary:
		_data.counter_customers["extracts"] = {"mushroom": 3, "neon": 3, "herb": 3, "dew": 3}


func _write_save() -> void:
	if FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(BACKUP_PATH):
		var copy := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if copy:
			copy.store_string(FileAccess.get_file_as_string(SAVE_PATH))
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(_data, "\t"))


func _today() -> int:
	return int(_data.calendar.get("day", 0))


func _can_gather() -> bool:
	return int(_data.city_map.get("gathered_day", -1)) != _today()


# --------------------------------------------------------------- world ----

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := _mat(color, 0.6)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 6
	return sphere


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 10
	return cylinder


func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _many(mesh: Mesh, transforms: Array, colors: Array, roughness := 0.9) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
		multi.set_instance_color(i, colors[i % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	node.material_override = material
	add_child(node)


func _build_world() -> void:
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.1, 0.12, 0.28)
	sky_material.sky_horizon_color = Color(0.55, 0.45, 0.6)
	sky_material.ground_horizon_color = Color(0.2, 0.25, 0.22)
	sky_material.ground_bottom_color = Color(0.08, 0.1, 0.08)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.55, 0.65)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.8
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.3, 0.4, 0.45)
	environment.fog_density = 0.03
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.75, 0.85, 1.0)
	moon.light_energy = 0.55
	moon.rotation = Vector3(-1.0, 0.7, 0)
	moon.shadow_enabled = true
	add_child(moon)


## Mossy ground, a path, boulders, ferns and fireflies.
func _build_ground() -> void:
	_add(_cylinder(16.0, 16.0, 0.2), Vector3(0, -0.1, 0), _mat(Color(0.22, 0.36, 0.2), 1.0))
	var path := _add(_box(Vector3(1.4, 0.02, 9.0)), Vector3(0.4, 0.01, 5.0), _mat(Color(0.42, 0.34, 0.24), 1.0))
	path.rotation.y = 0.15
	# Moss patches and boulders.
	var stone := _sphere(1.0)
	var boulders := []
	var moss := []
	for i in 16:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(4.5, 9.5)
		var at := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		if at.z > 2.0 and absf(at.x) < 1.5:
			continue
		var size := _rng.randf_range(0.3, 0.8)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size * 1.3, size * 0.75, size))
		boulders.append(Transform3D(basis, at + Vector3(0, size * 0.3, 0)))
		moss.append(Transform3D(basis.scaled(Vector3(1.03, 0.4, 1.03)), at + Vector3(0, size * 0.72, 0)))
	_many(stone, boulders, [Color(0.48, 0.48, 0.47), Color(0.4, 0.42, 0.41), Color(0.55, 0.53, 0.5)])
	_many(stone, moss, [Color(0.3, 0.5, 0.25), Color(0.36, 0.56, 0.28)])
	# Ferns: fans of flattened leaves.
	var fronds := []
	for i in 40:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(2.5, 10.0)
		var at := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		for f in 5:
			var yaw := f * TAU / 5.0 + _rng.randf() * 0.4
			fronds.append(Transform3D(Basis.from_euler(Vector3(0.6, yaw, 0)).scaled(Vector3(0.06, 0.02, 0.32)),
				at + Vector3(sin(yaw) * 0.18, 0.12, cos(yaw) * 0.18)))
	_many(_sphere(1.0), fronds, [Color(0.25, 0.48, 0.25), Color(0.32, 0.56, 0.3)], 0.7)
	# Fireflies.
	var flies := GPUParticles3D.new()
	flies.amount = 70
	flies.lifetime = 7.0
	flies.preprocess = 7.0
	flies.position = Vector3(0, 1.4, 0)
	flies.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 6, 24))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(9, 1.2, 9)
	process.gravity = Vector3.ZERO
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.2
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	flies.process_material = process
	var dot := _sphere(0.03)
	dot.material = _glow(Color(1.0, 0.92, 0.45), 4.0)
	flies.draw_pass_1 = dot
	add_child(flies)


## Ancient gnarled trees in a ring around the clearing.
func _build_trees() -> void:
	var bark := _mat(Color(0.32, 0.23, 0.16), 0.95)
	var crowns := [_mat(Color(0.2, 0.38, 0.22)), _mat(Color(0.26, 0.44, 0.25)), _mat(Color(0.3, 0.42, 0.3))]
	for i in 14:
		var angle := i * TAU / 14.0 + _rng.randf_range(-0.15, 0.15)
		var dist := _rng.randf_range(7.0, 10.5)
		var at := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		if at.z > 4.0 and absf(at.x) < 3.5:
			continue
		var tree := Node3D.new()
		tree.position = at
		tree.rotation.y = _rng.randf() * TAU
		add_child(tree)
		var height := _rng.randf_range(3.0, 4.5)
		var trunk := _add(_cylinder(0.25, 0.5, height), Vector3(0, height * 0.5, 0), bark, tree)
		trunk.rotation.z = _rng.randf_range(-0.12, 0.12)
		for b in 3:
			var branch := _add(_cylinder(0.06, 0.14, 1.6), Vector3(0, height * 0.65 + b * 0.3, 0), bark, tree)
			branch.rotation = Vector3(_rng.randf_range(-1.0, 1.0), b * 2.1, _rng.randf_range(0.6, 1.1))
		for r in 4:
			var root := _add(_cylinder(0.04, 0.14, 0.9), Vector3(cos(r * 1.6) * 0.45, 0.1, sin(r * 1.6) * 0.45), bark, tree)
			root.rotation = Vector3(0, -r * 1.6, PI * 0.42)
		for c in 5:
			var crown := _add(_sphere(_rng.randf_range(0.9, 1.4)), Vector3(_rng.randf_range(-0.9, 0.9), height + _rng.randf_range(-0.2, 0.7), _rng.randf_range(-0.9, 0.9)), crowns[c % crowns.size()], tree)
			crown.scale = Vector3(1.2, 0.8, 1.2)


## The four foraging spots, each clickable.
func _build_spots() -> void:
	var stem := _mat(Color(0.92, 0.9, 0.82))
	# Fairy ring of glowing mushrooms.
	var ring := Node3D.new()
	ring.position = SPOTS.mushroom
	add_child(ring)
	for i in 14:
		var angle := i * TAU / 14.0
		var at := Vector3(cos(angle) * 1.1, 0, sin(angle) * 1.1)
		var tall := _rng.randf_range(0.12, 0.26)
		_add(_cylinder(0.025, 0.035, tall), at + Vector3(0, tall * 0.5, 0), stem, ring)
		var cap := _add(_sphere(_rng.randf_range(0.07, 0.11)), at + Vector3(0, tall, 0), _glow([Color(0.45, 0.85, 1.0), Color(0.75, 0.55, 1.0)][i % 2], 1.6), ring)
		cap.scale = Vector3(1, 0.55, 1)
	ring.add_child(MagicSparkles.make(Vector3(2.4, 0.6, 2.4), Vector3(0, 0.4, 0), 10))
	_light(ring, Color(0.55, 0.8, 1.0), Vector3(0, 0.6, 0))
	_click_zone(ring, "mushroom", Vector3(2.6, 1.0, 2.6))
	# Pool of moon dew among white flowers.
	var pool := Node3D.new()
	pool.position = SPOTS.dew
	add_child(pool)
	_add(_cylinder(0.9, 0.95, 0.04), Vector3(0, 0.02, 0), _glow(Color(0.55, 0.65, 1.0), 0.9), pool).scale = Vector3(1, 1, 0.7)
	for i in 9:
		var angle := i * TAU / 9.0
		_add(_sphere(0.07), Vector3(cos(angle) * 1.1, 0.12, sin(angle) * 0.8), _glow(Color(0.95, 0.95, 1.0), 0.8), pool)
	_click_zone(pool, "dew", Vector3(2.4, 0.8, 2.0))
	# Patch of apothecary herbs.
	var herbs := Node3D.new()
	herbs.position = SPOTS.herb
	add_child(herbs)
	var sage := _mat(Color(0.55, 0.66, 0.5), 0.7)
	for i in 18:
		var at := Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.6, 0.6))
		var sprig := _add(_sphere(0.09), at + Vector3(0, 0.14, 0), sage, herbs)
		sprig.scale = Vector3(0.6, 1.6, 0.6)
	_click_zone(herbs, "herb", Vector3(2.0, 0.8, 1.6))
	# Clump of neon flowers.
	var neon := Node3D.new()
	neon.position = SPOTS.neon
	add_child(neon)
	for i in 10:
		var at := Vector3(_rng.randf_range(-0.7, 0.7), 0, _rng.randf_range(-0.5, 0.5))
		var tall := _rng.randf_range(0.3, 0.55)
		_add(_cylinder(0.012, 0.016, tall), at + Vector3(0, tall * 0.5, 0), _mat(Color(0.3, 0.6, 0.3)), neon)
		_add(_sphere(0.06), at + Vector3(0, tall, 0), _glow([Color(1.0, 0.4, 0.85), Color(0.4, 1.0, 0.6)][i % 2], 1.8), neon)
	_light(neon, Color(1.0, 0.5, 0.9), Vector3(0, 0.7, 0))
	_click_zone(neon, "neon", Vector3(1.8, 1.0, 1.4))
	# Glowing ingredient nodes around the clearing: each picked once a day.
	_forage = ForageNodes.build(self, WorldRegions.FORAGE.forest, ForageNodes.taken_today(_data, "forest"))


func _light(parent: Node3D, color: Color, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.9
	light.omni_range = 3.0
	light.position = at
	parent.add_child(light)


func _click_zone(parent: Node3D, spot: String, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	body.set_meta("spot", spot)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	parent.add_child(body)


## Signpost and foraging camp table by the path.
func _build_camp() -> void:
	var wood := _mat(Color(0.5, 0.35, 0.22))
	var post := Vector3(1.6, 0, 4.4)
	_add(_box(Vector3(0.1, 1.6, 0.1)), post + Vector3(0, 0.8, 0), wood)
	for i in 2:
		var board := _add(_box(Vector3(0.9, 0.18, 0.04)), post + Vector3(0.3 if i == 0 else -0.3, 1.35 - i * 0.26, 0), wood)
		board.rotation.y = 0.25 if i == 0 else -0.35
		var label := Label3D.new()
		label.text = tr("Botanical Haven") if i == 0 else tr("Marché des Sorciers")
		label.font_size = 36
		label.pixel_size = 0.004
		label.modulate = Color(0.95, 0.9, 0.75)
		label.outline_size = 6
		label.outline_modulate = Color(0.2, 0.12, 0.08)
		label.position = Vector3(0, 0, 0.03)
		board.add_child(label)
	var camp := Node3D.new()
	camp.position = Vector3(-2.2, 0, 3.6)
	camp.rotation.y = 0.4
	add_child(camp)
	_add(_box(Vector3(1.2, 0.06, 0.65)), Vector3(0, 0.75, 0), wood, camp)
	for x in [-0.5, 0.5]:
		for z in [-0.26, 0.26]:
			_add(_box(Vector3(0.06, 0.75, 0.06)), Vector3(x, 0.37, z), wood, camp)
	_add(_cylinder(0.2, 0.15, 0.16), Vector3(-0.3, 0.86, 0), _mat(Color(0.72, 0.55, 0.3)), camp)
	for i in 6:
		_add(_sphere(0.045), Vector3(-0.3 + _rng.randf_range(-0.09, 0.09), 0.95, _rng.randf_range(-0.09, 0.09)), _glow([Color(0.45, 0.85, 1.0), Color(1.0, 0.45, 0.85)][i % 2], 1.2), camp)
	var glass := _mat(Color(0.85, 0.95, 1.0, 0.35), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 3:
		_add(_cylinder(0.05, 0.05, 0.16), Vector3(0.15 + i * 0.13, 0.86, 0.12), glass, camp)
	_add(_cylinder(0.06, 0.08, 0.24), Vector3(0.45, 0.9, -0.15), _glow(Color(1.0, 0.75, 0.4), 2.2), camp)
	_light(camp, Color(1.0, 0.75, 0.45), Vector3(0.45, 1.2, -0.15))


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 55.0
	add_child(_camera)
	_camera.position = Vector3(0, 5.5, 8.5)
	_camera.look_at(Vector3(0, 0.3, -0.5))
	_camera.current = true
	# A slow drift for life.
	var drift := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(_camera, "position:x", 0.8, 9.0)
	drift.tween_property(_camera, "position:x", -0.8, 9.0)


# ----------------------------------------------------------- picking ----

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion:
		var spot := _spot_at(event.position)
		if spot != _hovered:
			_hovered = spot
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if spot != "" else Input.CURSOR_ARROW)
			if spot.begins_with("forage:"):
				var spots: Array = WorldRegions.FORAGE.forest
				spot = str(spots[int(spot.trim_prefix("forage:"))][1])
			_hint.text = (tr("Cueillir : %s") % tr(str(EXTRACT_NAMES[spot]))) if spot != "" else tr("Clique sur un coin de cueillette.")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var spot := _spot_at(event.position)
		if spot != "":
			_gather(spot)
	elif event.is_action_pressed("ui_cancel") and _map_panel.visible:
		_map_panel.visible = false


func _spot_at(screen: Vector2) -> String:
	var from := _camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen) * 60.0, 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	if hit.collider.has_meta("forage"):
		return "forage:%d" % int(hit.collider.get_meta("forage"))
	if not hit.collider.has_meta("spot"):
		return ""
	return str(hit.collider.get_meta("spot"))


## The day's gathering: two of this spot's extract and one of another.
## A small glowing node gives its own ingredient, once a day each.
func _gather(spot: String) -> void:
	if spot.begins_with("forage:"):
		var index := int(spot.trim_prefix("forage:"))
		var spots: Array = WorldRegions.FORAGE.forest
		var extract: String = spots[index][1]
		var amount := ForageNodes.gather(_data, "forest", index, extract)
		if amount <= 0:
			_show_toast(tr("Déjà cueilli aujourd'hui : ça repousse demain."))
			return
		_dirty = true
		_write_save()
		Sfx.play("sparkle", -4.0, 1.1)
		var node: Node3D = _forage[index]
		node.add_child(MagicSparkles.make(Vector3(0.6, 0.6, 0.6), Vector3(0, 0.4, 0), 14))
		var shrink := node.create_tween()
		shrink.tween_property(node, "scale", Vector3.ONE * 0.35, 0.5).set_trans(Tween.TRANS_BACK)
		shrink.tween_callback(ForageNodes.set_picked.bind(node))
		_show_toast(tr("Cueillette : %d × %s") % [amount, tr(str(EXTRACT_NAMES[extract]))])
		return
	if not _can_gather():
		_show_toast(tr("Déjà cueilli aujourd'hui, reviens demain."))
		return
	var extracts: Dictionary = _data.counter_customers.extracts
	extracts[spot] = int(extracts.get(spot, 0)) + 2
	var others: Array = EXTRACT_NAMES.keys().filter(func(id): return id != spot)
	var bonus: String = others[_rng.randi() % others.size()]
	extracts[bonus] = int(extracts.get(bonus, 0)) + 1
	_data.city_map["gathered_day"] = _today()
	_dirty = true
	_write_save()
	_show_toast(tr("Cueillette : %s") % ("2 × %s, 1 × %s" % [tr(str(EXTRACT_NAMES[spot])), tr(str(EXTRACT_NAMES[bonus]))]))


# ------------------------------------------------------------------ UI ----

func _style(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(14)
	box.set_content_margin_all(14)
	box.border_color = Color(0.4, 0.5, 0.3)
	box.set_border_width_all(2)
	return box


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(callable)
	return button


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(Color(0.12, 0.18, 0.14, 0.88)))
	bar.position = Vector2(16, 14)
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)
	var title := Label.new()
	title.text = tr("Bosquet Murmurant")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
	row.add_child(title)
	_money_label = Label.new()
	_money_label.text = tr("Réserve : %d") % _total_extracts()
	_money_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.85))
	row.add_child(_money_label)
	row.add_child(_button(tr("Carte"), func(): _map_panel.visible = not _map_panel.visible))
	_hint = Label.new()
	_hint.text = tr("Clique sur un coin de cueillette.")
	_hint.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.05))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-220, -46)
	_hint.custom_minimum_size = Vector2(440, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_hint)
	_map_panel = PanelContainer.new()
	_map_panel.add_theme_stylebox_override("panel", _style(PARCHMENT))
	_map_panel.position = Vector2(16, 78)
	_map_panel.custom_minimum_size = Vector2(300, 0)
	_map_panel.visible = false
	root.add_child(_map_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_map_panel.add_child(box)
	var map_title := Label.new()
	map_title.text = tr("Carte magique · où aller ?")
	map_title.add_theme_color_override("font_color", INK)
	box.add_child(map_title)
	box.add_child(_button(tr("Clinique de l'apothicaire"), _leave.bind(GAME_SCENE)))
	box.add_child(_button(tr("Bazar Nocturne"), _leave.bind(MARKET_SCENE)))
	box.add_child(_button(tr("Rester dans le bosquet"), func(): _map_panel.visible = false))
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-280, 84)
	_toast.custom_minimum_size = Vector2(560, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 17)
	_toast.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.08))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.05, 0.04)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.visible = false
	root.add_child(_fade)


func _total_extracts() -> int:
	var total := 0
	for id in _data.counter_customers.extracts:
		total += int(_data.counter_customers.extracts[id])
	return total


func _show_toast(text: String) -> void:
	_toast.text = text
	if _money_label:
		_money_label.text = tr("Réserve : %d") % _total_extracts()
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _leave(scene: String) -> void:
	if _busy:
		return
	_busy = true
	if _dirty:
		_write_save()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var place := tr("Clinique de l'apothicaire")
	if scene == MARKET_SCENE:
		place = tr("Bazar Nocturne")
	for id in WorldRegions.REGIONS:
		if str(WorldRegions.REGIONS[id].scene) == scene:
			place = WorldRegions.name_of(id)
	FlooTravel.go(get_tree(), scene, place)

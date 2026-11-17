extends Node3D
## A region of the wider wizarding world (see WorldRegions), built in code:
##   caverns      Crystal Caverns: a closed cave (rock walls all round, a
##                rock vault overhead, the camera inside): geodes, crystal
##                clusters, stalactites, an underground pool
##   swamp        Whispering Swamp: a misty bog of cypress trees draped in
##                moss, black water, lily pads, potion reeds, fireflies
##   observatory  Astral Observatory Tower: a closed round tower (stone wall
##                all round, a dome overhead, the camera inside): a great
##                telescope, star charts, an orrery, starlight dew basins
##   ridge        Dragon's Ridge Sanctuary: a volcanic cliff, lava cracks,
##                nests, embers and smoke
## In every region: glowing ingredient nodes to gather once a day
## (ForageNodes), creatures to treat with a remedy brewed at the shop
## (WorldRegions.PATIENTS), and a "Carte" button to travel on by Floo
## Powder. Same save handling as the forest and the market: the shop saves
## before coming, every change is written at once.

const GAME_SCENE := "res://scenes/main.tscn"
const FOREST_SCENE := "res://scenes/enchanted_forest.tscn"
const MARKET_SCENE := "res://scenes/wizards_market.tscn"
const SAVE_PATH := "user://save_game.json"
const BACKUP_PATH := "user://save_game.before_regions.json"
const CC := preload("res://scripts/counter_customers.gd")
const INK := Color(0.24, 0.16, 0.1)
const PARCHMENT := Color(0.96, 0.9, 0.76)
const MUSIC := {"caverns": "res://assets/audio/music_celesta_loop.wav", "swamp": "res://assets/audio/crickets_loop.wav",
	"observatory": "res://assets/audio/music_celesta_loop.wav", "ridge": "res://assets/audio/fireplace_loop.wav"}

@export var region := "caverns"

var _data := {}
var _camera: Camera3D
var _rng := RandomNumberGenerator.new()
var _busy := false
var _forage: Array = []
var _patients: Array = []
var _hint: Label
var _stock: Label
var _toast: Label
var _toast_tween: Tween
var _map_panel: PanelContainer


func _ready() -> void:
	_rng.seed = region.hash()
	_load_save()
	match region:
		"caverns":
			_build_caverns()
		"swamp":
			_build_swamp()
		"observatory":
			_build_observatory()
		_:
			_build_ridge()
	_build_centerpieces()
	_build_forage()
	_build_patients()
	_build_ui()
	if MUSIC.has(region) and ResourceLoader.exists(MUSIC[region]):
		AudioManager.play_scene_music(self, MUSIC[region], -9.0)
	var welcome := tr("Bienvenue : %s !") % WorldRegions.name_of(region)
	if region == "observatory" and not _is_night():
		welcome += " " + tr("La Rosée d'étoile ne perle qu'à la nuit tombée (après 18 h).")
	else:
		welcome += " " + tr("Clique sur les ingrédients lumineux et sur les créatures.")
	_show_toast(welcome)


# ---------------------------------------------------------------- save ----

func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			_data = parsed
	for key in ["city_map", "counter_customers", "calendar", "economy"]:
		if not _data.get(key) is Dictionary:
			_data[key] = {}
	for key in ["extracts", "prepared"]:
		if not _data.counter_customers.get(key) is Dictionary:
			_data.counter_customers[key] = {}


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


func _is_night() -> bool:
	var ambience: Dictionary = _data.get("ambience", {}) if _data.get("ambience") is Dictionary else {}
	var clock := float(ambience.get("clock", 12.0))
	return clock >= 18.0 or clock < 6.0


func _extract_name(id: String) -> String:
	var info: Dictionary = CC.EXTRACTS.get(id, CC.RARE_EXTRACTS.get(id, {"name": id}))
	return tr(str(info.name))


# ------------------------------------------------------------- helpers ----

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


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _sphere(radius: float, hemisphere := false) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * (1.0 if hemisphere else 2.0)
	sphere.is_hemisphere = hemisphere
	sphere.radial_segments = 16 if radius > 2.0 else 10
	sphere.rings = 8 if radius > 2.0 else 5
	return sphere


func _cyl(top: float, bottom: float, height: float, segments := 10) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = segments
	return cylinder


func _box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _many(mesh: Mesh, transforms: Array, colors: Array, material: Material = null) -> void:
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
	if material == null:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.roughness = 0.85
		material = plain
	node.material_override = material
	add_child(node)


func _light(color: Color, at: Vector3, energy := 1.0, reach := 4.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	add_child(light)
	return light


func _environment(background: Color, ambient: Color, ambient_energy: float, fog: Color, fog_density: float, sky := false) -> void:
	var environment := Environment.new()
	if sky:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = background
		sky_material.sky_horizon_color = fog
		sky_material.ground_horizon_color = fog.darkened(0.3)
		sky_material.ground_bottom_color = background.darkened(0.5)
		var world_sky := Sky.new()
		world_sky.sky_material = sky_material
		environment.background_mode = Environment.BG_SKY
		environment.sky = world_sky
	else:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = background
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = ambient_energy
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.fog_enabled = fog_density > 0.0
	environment.fog_light_color = fog
	environment.fog_density = fog_density
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _camera_at(from: Vector3, look: Vector3, fov := 60.0, drift := 0.5) -> void:
	_camera = Camera3D.new()
	_camera.fov = fov
	add_child(_camera)
	_camera.position = from
	_camera.look_at(look)
	_camera.current = true
	var sway := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	sway.tween_property(_camera, "position:x", from.x + drift, 8.0)
	sway.tween_property(_camera, "position:x", from.x - drift, 8.0)


func _particles(amount: int, at: Vector3, extent: Vector3, color: Color, size: float, rise := 0.0) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.position = at
	particles.visibility_aabb = AABB(-extent * 2.0, extent * 4.0)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extent
	process.gravity = Vector3(0, rise, 0)
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.25
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.5
	particles.process_material = process
	var dot := _sphere(size)
	dot.material = _glow(color, 3.0)
	particles.draw_pass_1 = dot
	add_child(particles)
	return particles


## Big rocks (one MultiMesh) in a ring.
func _rock_ring(radius: float, count: int, size: Vector2, height: float, colors: Array) -> void:
	var transforms := []
	for i in count:
		var angle := i * TAU / count + _rng.randf_range(-0.1, 0.1)
		var s := _rng.randf_range(size.x, size.y)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * 1.2, s * height, s))
		transforms.append(Transform3D(basis, Vector3(cos(angle) * radius, s * height * 0.35, sin(angle) * radius)))
	_many(_sphere(1.0), transforms, colors)


# ------------------------------------------------------- the caverns ----

## A closed cave: rock floor, a ring of rock walls and a rock vault, lit by
## crystal clusters and geodes.
func _build_caverns() -> void:
	_environment(Color(0.02, 0.03, 0.06), Color(0.35, 0.45, 0.7), 0.45, Color(0.1, 0.15, 0.3), 0.025)
	var rock := _mat(Color(0.28, 0.27, 0.32), 0.95)
	_add(_cyl(8.0, 8.0, 0.2, 32), Vector3(0, -0.1, 0), _mat(Color(0.24, 0.23, 0.27), 1.0))
	# The wall all round, and the vault: drawn from the inside.
	var inner := rock.duplicate() as StandardMaterial3D
	inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := CylinderMesh.new()
	wall.top_radius = 7.6
	wall.bottom_radius = 8.0
	wall.height = 4.6
	wall.radial_segments = 32
	wall.cap_top = false
	wall.cap_bottom = false
	_add(wall, Vector3(0, 2.3, 0), inner)
	var vault := _add(_sphere(7.6, true), Vector3(0, 4.5, 0), inner)
	vault.scale = Vector3(1, 0.42, 1)
	_rock_ring(7.2, 26, Vector2(0.8, 1.6), 1.4, [Color(0.3, 0.29, 0.34), Color(0.36, 0.34, 0.4), Color(0.25, 0.25, 0.3)])
	# Stalactites and stalagmites.
	var spikes := []
	var spikes_up := []
	for i in 34:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(2.5, 7.0)
		var tall := _rng.randf_range(0.5, 1.5)
		var at := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		if i % 3 == 0 and dist > 4.5:
			spikes_up.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.6, tall, 0.6)), at + Vector3(0, tall * 0.5, 0)))
		else:
			spikes.append(Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(0.5, tall, 0.5)), at + Vector3(0, 5.0 + 1.6 * (1.0 - dist / 7.6) - tall * 0.5, 0)))
	_many(_cyl(0.0, 0.18, 1.0, 6), spikes, [Color(0.36, 0.34, 0.4), Color(0.42, 0.4, 0.46)])
	_many(_cyl(0.0, 0.22, 1.0, 6), spikes_up, [Color(0.33, 0.32, 0.37)])
	# Crystal clusters glowing in blue, violet and teal.
	var crystal_colors := [Color(0.45, 0.8, 1.0), Color(0.7, 0.55, 1.0), Color(0.4, 1.0, 0.85)]
	for c in 7:
		var angle := c * TAU / 7.0 + 0.4
		var cluster := Node3D.new()
		cluster.position = Vector3(cos(angle) * 5.8, 0, sin(angle) * 5.8)
		add_child(cluster)
		var color: Color = crystal_colors[c % 3]
		var shine := _glow(color, 2.2)
		for k in 6:
			var shard := _add(_cyl(0.0, 0.12 + k % 3 * 0.04, 0.7 + k * 0.18, 6), Vector3(cos(k * 1.1) * 0.25, 0.35 + k * 0.08, sin(k * 1.1) * 0.25), shine, cluster)
			shard.rotation = Vector3(sin(k * 2.3) * 0.45, k, cos(k * 1.9) * 0.45)
		_light(color, cluster.position + Vector3(0, 1.0, 0), 1.2, 4.5)
	# A geode split open on the back wall, and an underground pool.
	var geode := Node3D.new()
	geode.position = Vector3(0, 1.6, -6.9)
	add_child(geode)
	_add(_sphere(1.1), Vector3.ZERO, rock, geode).scale = Vector3(1.3, 1.1, 0.5)
	var purple := _glow(Color(0.75, 0.45, 1.0), 2.4)
	for k in 14:
		var tooth := _add(_cyl(0.0, 0.07, 0.35, 5), Vector3(cos(k * 0.45) * 0.7, sin(k * 0.45) * 0.6, 0.35), purple, geode)
		tooth.rotation = Vector3(PI * 0.5, 0, k * 0.45)
	_light(Color(0.75, 0.5, 1.0), Vector3(0, 1.8, -6.0), 1.4, 4.0)
	_add(_cyl(1.6, 1.7, 0.04, 24), Vector3(2.6, 0.02, 2.4), _glow(Color(0.25, 0.55, 0.9), 0.7)).scale = Vector3(1, 1, 0.7)
	_particles(50, Vector3(0, 2.2, 0), Vector3(6, 1.6, 6), Color(0.55, 0.85, 1.0), 0.025)
	_camera_at(Vector3(0, 3.0, 6.4), Vector3(0, 0.8, -1.0))


# --------------------------------------------------------- the swamp ----

func _build_swamp() -> void:
	_environment(Color(0.08, 0.14, 0.16), Color(0.35, 0.5, 0.45), 0.55, Color(0.32, 0.45, 0.4), 0.06, true)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.7, 0.85, 0.8)
	moon.light_energy = 0.45
	moon.rotation = Vector3(-0.9, 0.6, 0)
	add_child(moon)
	_add(_cyl(16.0, 16.0, 0.2, 32), Vector3(0, -0.12, 0), _mat(Color(0.22, 0.26, 0.17), 1.0))
	# Dark still water with mossy islands.
	var water := _mat(Color(0.08, 0.16, 0.14), 0.08)
	water.metallic = 0.3
	_add(_cyl(5.5, 5.5, 0.02, 32), Vector3(0, 0.0, -0.8), water).scale = Vector3(1.3, 1, 0.8)
	var pads := []
	for i in 22:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(1.0, 5.0)
		pads.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.3, 0.02, 0.3) * _rng.randf_range(0.7, 1.3)), Vector3(cos(angle) * dist * 1.2, 0.025, sin(angle) * dist * 0.75 - 0.8)))
	_many(_cyl(1.0, 1.0, 1.0, 10), pads, [Color(0.3, 0.55, 0.3), Color(0.36, 0.6, 0.34)])
	# Cypress trees with knees and hanging moss.
	var bark := _mat(Color(0.3, 0.25, 0.2), 0.95)
	var moss_strands := []
	for i in 12:
		var angle := i * TAU / 12.0 + _rng.randf_range(-0.2, 0.2)
		var dist := _rng.randf_range(6.5, 9.5)
		var at := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		if at.z > 4.0 and absf(at.x) < 3.0:
			continue
		var height := _rng.randf_range(4.0, 6.0)
		_add(_cyl(0.18, 0.55, height), at + Vector3(0, height * 0.5, 0), bark)
		for c in 3:
			var crown := _add(_sphere(_rng.randf_range(1.0, 1.5)), at + Vector3(_rng.randf_range(-0.8, 0.8), height + c * 0.3, _rng.randf_range(-0.8, 0.8)), _mat(Color(0.22, 0.34, 0.24)))
			crown.scale = Vector3(1.4, 0.5, 1.4)
		for m in 6:
			var top := at + Vector3(_rng.randf_range(-1.2, 1.2), height - 0.2, _rng.randf_range(-1.2, 1.2))
			var length := _rng.randf_range(0.8, 1.8)
			moss_strands.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.05, length, 0.05)), top - Vector3(0, length * 0.5, 0)))
	_many(_cyl(0.3, 1.0, 1.0, 5), moss_strands, [Color(0.5, 0.6, 0.45), Color(0.45, 0.55, 0.42)])
	# Potion reeds along the banks, glowing at the tips.
	var reeds := []
	var tips := []
	for i in 60:
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(5.0, 6.5)
		var at := Vector3(cos(angle) * dist * 1.2, 0, sin(angle) * dist * 0.8 - 0.8)
		var tall := _rng.randf_range(0.6, 1.2)
		reeds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.02, tall, 0.02)), at + Vector3(0, tall * 0.5, 0)))
		if i % 3 == 0:
			tips.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.05, 0.12, 0.05)), at + Vector3(0, tall, 0)))
	_many(_cyl(1.0, 1.0, 1.0, 4), reeds, [Color(0.45, 0.55, 0.3), Color(0.5, 0.6, 0.35)])
	var tip_material := StandardMaterial3D.new()
	tip_material.vertex_color_use_as_albedo = true
	tip_material.emission_enabled = true
	tip_material.emission = Color(0.6, 0.95, 0.5)
	tip_material.emission_energy_multiplier = 1.5
	_many(_sphere(1.0), tips, [Color(0.6, 0.95, 0.5), Color(0.8, 0.9, 0.4)], tip_material)
	# Bioluminescent moss and a little wooden landing.
	for i in 6:
		var angle := i * TAU / 6.0
		_add(_sphere(0.5), Vector3(cos(angle) * 4.5, 0.02, sin(angle) * 3.4 - 0.8), _glow(Color(0.35, 0.95, 0.55), 0.9)).scale = Vector3(1.4, 0.12, 1.0)
	var plank := _mat(Color(0.42, 0.32, 0.22))
	for k in 6:
		_add(_box(Vector3(1.6, 0.06, 0.25)), Vector3(0.4, 0.12, 3.4 + k * 0.3), plank)
	_light(Color(0.5, 1.0, 0.6), Vector3(0, 1.2, -0.8), 1.0, 7.0)
	_particles(70, Vector3(0, 1.3, 0), Vector3(7, 1.2, 6), Color(0.75, 1.0, 0.45), 0.03)
	_camera_at(Vector3(0, 4.6, 8.0), Vector3(0, 0.2, -0.6), 58.0, 0.7)


# --------------------------------------------------- the observatory ----

## A closed round tower: flagstone floor, a stone wall all round with tall
## arched windows, and a dome painted with the sky (stars at night).
func _build_observatory() -> void:
	var night := _is_night()
	_environment(Color(0.03, 0.03, 0.08), Color(0.55, 0.5, 0.75) if night else Color(0.8, 0.75, 0.7), 0.55 if night else 0.75, Color(0.1, 0.08, 0.2), 0.0)
	_add(_cyl(6.6, 6.6, 0.2, 32), Vector3(0, -0.1, 0), _mat(Color(0.42, 0.38, 0.36), 0.9))
	# Mosaic star on the floor.
	_add(_cyl(1.8, 1.8, 0.02, 8), Vector3(0, 0.01, 0), _glow(Color(0.35, 0.3, 0.6), 0.4))
	var stone := _mat(Color(0.5, 0.46, 0.44), 0.9)
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := CylinderMesh.new()
	wall.top_radius = 6.5
	wall.bottom_radius = 6.5
	wall.height = 5.0
	wall.radial_segments = 32
	wall.cap_top = false
	wall.cap_bottom = false
	_add(wall, Vector3(0, 2.5, 0), stone)
	# Tall windows (glowing panes) and pillars between them.
	var pane := _glow(Color(0.35, 0.4, 0.8) if night else Color(0.85, 0.9, 1.0), 0.8 if night else 1.2)
	var wood := _mat(Color(0.35, 0.22, 0.14))
	for i in 8:
		var angle := i * TAU / 8.0 + PI / 8.0
		var at := Vector3(cos(angle) * 6.42, 0, sin(angle) * 6.42)
		if i == 2:
			continue
		var window := _add(_box(Vector3(1.0, 2.2, 0.04)), at + Vector3(0, 2.4, 0), pane)
		window.rotation.y = -angle + PI * 0.5
		var pillar := _add(_box(Vector3(0.35, 5.0, 0.35)), Vector3(cos(angle + PI / 8.0) * 6.3, 2.5, sin(angle + PI / 8.0) * 6.3), _mat(Color(0.45, 0.4, 0.38)))
		pillar.rotation.y = -angle
	# The dome: the night sky (or a pale day sky) on its inside.
	var dome_material := StandardMaterial3D.new()
	dome_material.albedo_texture = _sky_texture(night)
	dome_material.emission_enabled = true
	dome_material.emission_texture = dome_material.albedo_texture
	dome_material.emission_energy_multiplier = 1.0 if night else 0.6
	dome_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(_sphere(6.5, true), Vector3(0, 5.0, 0), dome_material)
	# The great telescope, aimed through the dome.
	var brass := _mat(Color(0.8, 0.62, 0.3), 0.3)
	brass.metallic = 0.9
	var scope := Node3D.new()
	scope.position = Vector3(0, 0, -1.2)
	add_child(scope)
	_add(_cyl(0.35, 0.5, 0.6), Vector3(0, 0.3, 0), wood, scope)
	_add(_cyl(0.08, 0.08, 1.4), Vector3(0, 1.2, 0), brass, scope)
	var tube := _add(_cyl(0.22, 0.32, 3.2, 16), Vector3(0, 2.6, -0.5), brass, scope)
	tube.rotation.x = -0.75
	_add(_cyl(0.24, 0.24, 0.05, 16), Vector3(0, 3.8, -1.6), _glow(Color(0.7, 0.8, 1.0), 1.2), scope).rotation.x = -0.75
	# An orrery turning slowly on a table.
	var orrery := Node3D.new()
	orrery.position = Vector3(-3.4, 1.0, -2.6)
	add_child(orrery)
	_add(_cyl(0.6, 0.65, 0.1), Vector3(0, -0.15, 0), wood, orrery)
	_add(_sphere(0.16), Vector3(0, 0.2, 0), _glow(Color(1.0, 0.8, 0.35), 2.0), orrery)
	var rings := Node3D.new()
	orrery.add_child(rings)
	for k in 3:
		var planet := _add(_sphere(0.06 + k * 0.02), Vector3(0.3 + k * 0.17, 0.2, 0), _mat([Color(0.5, 0.7, 1.0), Color(0.9, 0.5, 0.35), Color(0.6, 0.9, 0.6)][k]), rings)
		planet.rotation.y = k * 2.0
	var spin := rings.create_tween().set_loops()
	spin.tween_property(rings, "rotation:y", TAU, 14.0).from(0.0)
	for x in [-0.5, 0.5]:
		for z in [-0.4, 0.4]:
			_add(_box(Vector3(0.06, 0.9, 0.06)), orrery.position + Vector3(x, -0.6, z), wood)
	# Star-chart tables and shelves of rolled charts along the wall.
	var paper := _glow(Color(0.95, 0.9, 0.75), 0.2)
	for side in [-1.0, 1.0]:
		var table := Vector3(side * 3.8, 0, 1.6)
		_add(_box(Vector3(1.6, 0.06, 0.9)), table + Vector3(0, 0.85, 0), wood)
		for x in [-0.7, 0.7]:
			_add(_box(Vector3(0.06, 0.85, 0.06)), table + Vector3(x, 0.42, 0.38), wood)
			_add(_box(Vector3(0.06, 0.85, 0.06)), table + Vector3(x, 0.42, -0.38), wood)
		var chart := _add(_box(Vector3(1.2, 0.01, 0.7)), table + Vector3(0, 0.89, 0), paper)
		chart.rotation.y = side * 0.1
		for k in 5:
			_add(_sphere(0.02), table + Vector3(-0.4 + k * 0.2, 0.9, sin(k * 1.7) * 0.2), _glow(Color(1.0, 0.95, 0.7), 2.0))
	var scrolls := []
	for i in 30:
		var angle := 2.2 + i * 0.07
		scrolls.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(0.06, 0.5, 0.06)), Vector3(cos(angle) * 6.1, 0.6 + (i % 5) * 0.32, sin(angle) * 6.1)))
	_many(_cyl(1.0, 1.0, 1.0, 6), scrolls, [Color(0.92, 0.86, 0.7), Color(0.85, 0.78, 0.6)])
	_light(Color(1.0, 0.8, 0.55), Vector3(0, 3.5, 0), 1.3, 9.0)
	_light(Color(0.6, 0.6, 1.0), Vector3(0, 4.5, -3.0), 0.8 if night else 0.4, 7.0)
	if night:
		_particles(40, Vector3(0, 3.0, 0), Vector3(5, 1.5, 5), Color(0.9, 0.9, 1.0), 0.02)
	_camera_at(Vector3(0, 3.0, 5.6), Vector3(0, 1.2, -1.2), 66.0, 0.4)


## The dome's sky: dark blue with stars and a band of the Milky Way at
## night, a pale gradient by day.
func _sky_texture(night: bool) -> ImageTexture:
	var image := Image.create(512, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		var t := y / 255.0
		var base := Color(0.03, 0.04, 0.12).lerp(Color(0.1, 0.08, 0.25), t) if night else Color(0.55, 0.7, 0.9).lerp(Color(0.9, 0.85, 0.8), t)
		for x in 512:
			image.set_pixel(x, y, base)
	if night:
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for i in 900:
			var x := rng.randi() % 512
			var y := rng.randi() % 256
			var band := absf(y - 128 - sin(x / 80.0) * 40.0) < 30.0
			if band or rng.randf() < 0.5:
				var bright := rng.randf_range(0.6, 1.0)
				image.set_pixel(x, y, Color(bright, bright, bright * rng.randf_range(0.9, 1.1)))
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------- the ridge ----

func _build_ridge() -> void:
	_environment(Color(0.2, 0.08, 0.06), Color(0.7, 0.45, 0.35), 0.6, Color(0.45, 0.22, 0.15), 0.035, true)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.7, 0.5)
	sun.light_energy = 0.8
	sun.rotation = Vector3(-0.7, -0.6, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_add(_cyl(14.0, 15.0, 0.4, 32), Vector3(0, -0.2, 0), _mat(Color(0.22, 0.18, 0.17), 1.0))
	# Cliffs behind the outpost, cracked with glowing lava.
	_rock_ring(9.0, 22, Vector2(1.5, 2.8), 1.8, [Color(0.25, 0.2, 0.19), Color(0.3, 0.23, 0.2), Color(0.2, 0.17, 0.16)])
	var lava := _glow(Color(1.0, 0.4, 0.1), 3.0)
	for i in 9:
		var crack := _add(_box(Vector3(_rng.randf_range(1.5, 3.0), 0.03, 0.12)), Vector3(_rng.randf_range(-6, 6), 0.01, _rng.randf_range(-6, 2)), lava)
		crack.rotation.y = _rng.randf() * TAU
	# Nests of woven branches for the patients, and a healer's tent.
	var twigs := _mat(Color(0.45, 0.32, 0.2))
	for at in [Vector3(-2.4, 0, -1.2), Vector3(2.6, 0, -1.6), Vector3(0.4, 0, -3.0)]:
		_add(_cyl(0.9, 0.7, 0.3, 14), at + Vector3(0, 0.15, 0), twigs).scale = Vector3(1, 1, 0.85)
		_add(_cyl(0.7, 0.7, 0.05, 14), at + Vector3(0, 0.31, 0), _mat(Color(0.65, 0.5, 0.3)))
	var canvas := _mat(Color(0.75, 0.3, 0.2))
	var tent := _add(_cyl(0.0, 1.4, 1.8, 6), Vector3(-4.6, 0.9, -3.6), canvas)
	tent.rotation.y = 0.3
	_add(_cyl(0.05, 0.05, 2.4), Vector3(-4.6, 1.2, -3.6), twigs)
	# A brazier, smoke and embers in the wind.
	_add(_cyl(0.35, 0.25, 0.5), Vector3(4.2, 0.25, 2.4), _mat(Color(0.25, 0.22, 0.2), 0.5))
	_add(_sphere(0.3), Vector3(4.2, 0.6, 2.4), _glow(Color(1.0, 0.55, 0.15), 3.5)).scale = Vector3(1, 0.6, 1)
	_light(Color(1.0, 0.55, 0.25), Vector3(4.2, 1.2, 2.4), 1.6, 6.0)
	_light(Color(1.0, 0.45, 0.2), Vector3(0, 1.0, -1.5), 1.0, 8.0)
	_particles(70, Vector3(0, 1.5, -1.0), Vector3(7, 1.5, 5), Color(1.0, 0.55, 0.2), 0.025, 0.4)
	_camera_at(Vector3(0, 4.8, 7.6), Vector3(0, 0.4, -1.2), 58.0, 0.7)


# -------------------------------------------------------- centerpieces ----

## The Blender centerpieces of each region (if their files are there).
func _build_centerpieces() -> void:
	match region:
		"observatory":
			_place_model("astral_telescope", Vector3(3.4, 0, -2.6), -2.4, 1.15, Color(0.6, 0.75, 1.0))
		"ridge":
			_place_model("dragon_lava_nest", Vector3(-3.4, 0, 0.9), 0.4, 1.5, Color(1.0, 0.45, 0.15))
			_place_model("dragon_lava_nest", Vector3(4.6, 0, -2.4), 2.0, 1.2, Color(1.0, 0.45, 0.15))
		"caverns":
			_place_model("crystal_geode_large", Vector3(-3.6, 0, -3.4), 0.7, 1.7, Color(0.7, 0.5, 1.0))
			_place_model("crystal_geode_large", Vector3(4.4, 0, -2.0), -0.9, 1.3, Color(0.45, 0.85, 1.0))


func _place_model(id: String, at: Vector3, yaw: float, size: float, glow_color: Color) -> void:
	var path := ModelLibrary.path_for(id)
	if path == "":
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.position = at
	model.rotation.y = yaw
	model.scale = Vector3.ONE * size
	add_child(model)
	_light(glow_color, at + Vector3(0, 0.8 * size, 0.4), 0.9, 3.0)


# --------------------------------------------------- forage & patients ----

func _build_forage() -> void:
	var spots: Array = WorldRegions.FORAGE.get(region, [])
	_forage = ForageNodes.build(self, spots, ForageNodes.taken_today(_data, region))


func _treated_today() -> Array:
	var treated: Dictionary = _data.city_map.get("treated", {}) if _data.city_map.get("treated") is Dictionary else {}
	var entry: Dictionary = treated.get(region, {})
	return entry.get("done", []) if int(entry.get("day", -1)) == _today() else []


func _build_patients() -> void:
	var list: Array = WorldRegions.PATIENTS.get(region, [])
	var done := _treated_today()
	for i in list.size():
		var info: Dictionary = list[i]
		var holder := Node3D.new()
		holder.name = "Patient%d" % i
		holder.position = info.at
		holder.rotation.y = atan2(-info.at.x, 6.0 - info.at.z) * 0.6
		add_child(holder)
		var model_root := Node3D.new()
		holder.add_child(model_root)
		if ModelLibrary.apply(model_root, str(info.model), Vector2.ZERO):
			var model := model_root.get_node_or_null("Model") as Node3D
			if model:
				var box := ModelLibrary._bounds(model_root)
				var wanted := 1.5 if str(info.model) == "creature_dragon" else 1.1
				if box.size.y > 0.001:
					model.scale *= wanted / box.size.y
					model.position.y -= ModelLibrary._bounds(model_root).position.y
			ModelLibrary.tint_model(model_root, info.tint, float(info.glow), true)
		else:
			_add(_sphere(0.4), Vector3(0, 0.45, 0), _glow(info.tint, 0.6), model_root)
		if region in ["ridge", "caverns"]:
			holder.position.y = 0.32 if region == "ridge" else 0.0
		var bob := model_root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(model_root, "position:y", 0.08, 1.2 + i * 0.2)
		bob.tween_property(model_root, "position:y", 0.0, 1.2 + i * 0.2)
		var label := Label3D.new()
		label.name = "Tag"
		label.text = tr(str(info.who)) + ("\n♥" if done.has(i) else "\n!")
		label.font_size = 36
		label.pixel_size = 0.004
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = Color(1.0, 0.92, 0.7)
		label.outline_size = 10
		label.outline_modulate = Color(0.15, 0.08, 0.05)
		label.position = Vector3(0, 1.9 if str(info.model) == "creature_dragon" else 1.5, 0)
		holder.add_child(label)
		var body := StaticBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 0
		body.set_meta("patient", i)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(1.2, 1.6, 1.2)
		shape.shape = box_shape
		shape.position.y = 0.8
		body.add_child(shape)
		holder.add_child(body)
		_patients.append(holder)


func _gather(index: int) -> void:
	var spots: Array = WorldRegions.FORAGE.get(region, [])
	if index < 0 or index >= spots.size():
		return
	var extract: String = spots[index][1]
	if extract == "stardew" and not _is_night():
		_show_toast(tr("La Rosée d'étoile ne perle qu'à la nuit tombée (après 18 h)."))
		return
	var amount := ForageNodes.gather(_data, region, index, extract)
	if amount <= 0:
		_show_toast(tr("Déjà cueilli aujourd'hui : ça repousse demain."))
		return
	_write_save()
	Sfx.play("sparkle", -4.0, 1.1)
	var node: Node3D = _forage[index]
	node.add_child(MagicSparkles.make(Vector3(0.6, 0.6, 0.6), Vector3(0, 0.4, 0), 14))
	var shrink := node.create_tween()
	shrink.tween_property(node, "scale", Vector3.ONE * 0.35, 0.5).set_trans(Tween.TRANS_BACK)
	shrink.tween_callback(ForageNodes.set_picked.bind(node))
	_show_toast(tr("Cueillette : %d × %s") % [amount, _extract_name(extract)])


func _treat(index: int) -> void:
	var list: Array = WorldRegions.PATIENTS.get(region, [])
	if index < 0 or index >= list.size():
		return
	var info: Dictionary = list[index]
	var who := tr(str(info.who))
	if _treated_today().has(index):
		_show_toast(tr("%s va déjà bien mieux. Reviens demain !") % who)
		return
	var remedy: String = info.remedy
	var prepared: Dictionary = _data.counter_customers.prepared
	var remedy_name := tr(str(CC.REMEDIES[remedy].name))
	if int(prepared.get(remedy, 0)) <= 0:
		var known: Array = _data.counter_customers.get("known", []) if _data.counter_customers.get("known") is Array else []
		var text := "%s : « %s »\n%s : %s" % [who, tr(str(info.say)), tr("Il lui faut"), remedy_name]
		if bool(CC.REMEDIES[remedy].get("secret", false)) and not known.has(remedy):
			text += "\n" + tr("Indice : %s, et un autre ingrédient… Expérimente au chaudron !") % _extract_name(str(CC.REMEDIES[remedy].mix[0]))
		_show_toast(text)
		Sfx.play("parchment", -6.0)
		return
	prepared[remedy] = int(prepared[remedy]) - 1
	var reward := int(info.reward)
	_data.economy["money"] = int(_data.economy.get("money", 0)) + reward
	_data.economy["reputation"] = int(_data.economy.get("reputation", 0)) + 1
	if not _data.city_map.get("treated") is Dictionary:
		_data.city_map["treated"] = {}
	var done := _treated_today().duplicate()
	done.append(index)
	_data.city_map.treated[region] = {"day": _today(), "done": done}
	_write_save()
	var holder: Node3D = _patients[index]
	var tag := holder.get_node_or_null("Tag") as Label3D
	if tag:
		tag.text = who + "\n♥"
	holder.add_child(MagicSparkles.make(Vector3(1.0, 1.0, 1.0), Vector3(0, 0.8, 0), 20))
	Emotes.heart(holder)
	Sfx.play("coin", -2.0)
	Sfx.play("chime", -4.0)
	_show_toast(tr("%s est soigné(e) avec %s ! +%d $, réputation +1") % [who, remedy_name, reward])


# ----------------------------------------------------------- picking ----

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion:
		var hit := _pick(event.position)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not hit.is_empty() else Input.CURSOR_ARROW)
		if hit.has("forage"):
			var spots: Array = WorldRegions.FORAGE.get(region, [])
			_hint.text = tr("Cueillir : %s") % _extract_name(str(spots[int(hit.forage)][1]))
		elif hit.has("patient"):
			_hint.text = tr("Soigner : %s") % tr(str(WorldRegions.PATIENTS[region][int(hit.patient)].who))
		else:
			_hint.text = tr("Clique sur les ingrédients lumineux et sur les créatures.")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _pick(event.position)
		if hit.has("forage"):
			_gather(int(hit.forage))
		elif hit.has("patient"):
			_treat(int(hit.patient))
	elif event.is_action_pressed("ui_cancel") and _map_panel.visible:
		_map_panel.visible = false


func _pick(screen: Vector2) -> Dictionary:
	if _camera == null:
		return {}
	var from := _camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen) * 60.0, 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var collider: Object = hit.collider
	if collider.has_meta("forage"):
		return {"forage": collider.get_meta("forage")}
	if collider.has_meta("patient"):
		return {"patient": collider.get_meta("patient")}
	return {}


# ------------------------------------------------------------------ UI ----

func _style(color: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(14)
	box.set_content_margin_all(14)
	box.border_color = border
	box.set_border_width_all(2)
	return box


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 36)
	button.pressed.connect(callable)
	return button


func _total(kind: String) -> int:
	return int(_data.counter_customers.extracts.get(kind, 0))


func _build_ui() -> void:
	var accent: Color = WorldRegions.region(region).get("color", Color(0.7, 0.9, 0.7))
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(Color(0.08, 0.08, 0.12, 0.88), accent.darkened(0.3)))
	bar.position = Vector2(16, 14)
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)
	var title := Label.new()
	title.text = WorldRegions.name_of(region)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", accent.lightened(0.3))
	row.add_child(title)
	_stock = Label.new()
	_stock.add_theme_color_override("font_color", Color(0.95, 0.95, 0.85))
	row.add_child(_stock)
	row.add_child(_button(tr("Carte"), func(): _map_panel.visible = not _map_panel.visible))
	_hint = Label.new()
	_hint.text = tr("Clique sur les ingrédients lumineux et sur les créatures.")
	_hint.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-260, -46)
	_hint.custom_minimum_size = Vector2(520, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_hint)
	# The map: every destination, by Floo Powder.
	_map_panel = PanelContainer.new()
	_map_panel.add_theme_stylebox_override("panel", _style(PARCHMENT, Color(0.5, 0.38, 0.22)))
	_map_panel.position = Vector2(16, 78)
	_map_panel.custom_minimum_size = Vector2(320, 0)
	_map_panel.visible = false
	root.add_child(_map_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_map_panel.add_child(box)
	var map_title := Label.new()
	map_title.text = tr("Carte magique · où aller ?")
	map_title.add_theme_color_override("font_color", INK)
	box.add_child(map_title)
	box.add_child(_button(tr("Botanical Haven · l'apothicaire"), _leave.bind(GAME_SCENE, tr("Botanical Haven"))))
	box.add_child(_button(tr("Forêt Enchantée"), _leave.bind(FOREST_SCENE, tr("Forêt Enchantée"))))
	box.add_child(_button(tr("Marché des Sorciers"), _leave.bind(MARKET_SCENE, tr("Marché des Sorciers"))))
	for id in WorldRegions.REGIONS:
		if id != region:
			box.add_child(_button(WorldRegions.name_of(id), _leave.bind(str(WorldRegions.REGIONS[id].scene), WorldRegions.name_of(id))))
	box.add_child(_button(tr("Rester ici"), func(): _map_panel.visible = false))
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 84)
	_toast.custom_minimum_size = Vector2(600, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 17)
	_toast.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)
	_refresh_stock()


func _refresh_stock() -> void:
	var rare: String = str(WorldRegions.region(region).get("rare", ""))
	var money := int(_data.economy.get("money", 0))
	_stock.text = "%s : %d   ·   %d $" % [_extract_name(rare), _total(rare), money]


func _show_toast(text: String) -> void:
	_toast.text = text
	_refresh_stock()
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(4.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _leave(scene: String, place_name: String) -> void:
	if _busy:
		return
	_busy = true
	_write_save()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	FlooTravel.go(get_tree(), scene, place_name)

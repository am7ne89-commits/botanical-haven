extends Node3D
## The Whispering Goblin Vault & Subterranean Night Bazaar: a cozy cavern
## arcade under the city, carved into warm stone with timber arches under a
## barrel vault, lit by hanging stained-glass lanterns and glowing crystal
## clusters. Fully enclosed; the camera stays inside. Three alcoves:
##   Le Cabinet d'Apothicaire Vivant   floor-to-ceiling drawers with brass
##        labels, glowing specimen jars on a turning carousel, hanging
##        terrariums: click a jar, a terrarium or the drawers to inspect and
##        buy that very thing (extracts, magical seeds, bundles)
##   La Verrerie de l'Alchimiste      a brass-and-mahogany cart overflowing
##        with bubbling vials and relics: vials, tools and decor, each one
##        shown turning in 3D before you buy it
##   Le Guichet du Contrebandier      a hooded merchant behind a grated brass
##        window: three rare goods that change every day (20 % off) and
##        mystery crates of ingredients
## It is its own scene: the shop saves before coming, every purchase is
## written to the same save at once, and "Carte" leads back.

const GAME_SCENE := "res://scenes/main.tscn"
const SAVE_PATH := "user://save_game.json"
const BACKUP_PATH := "user://save_game.before_market.json"
const EXTRACT_PRICE := 15
const BUNDLE_PRICE := 45
const MYSTERY_PRICE := 40
const EXTRACT_NAMES := {"mushroom": "Champignon lumineux", "neon": "Pétale néon", "herb": "Herbe d'apothicaire", "dew": "Rosée de lune"}
## Rare forage ingredients the smuggler sells to Guild members (rank 1+).
const RARE_NAMES := {"crystal": "Poussière de cristal", "bogmoss": "Mousse luminescente des marais", "stardew": "Rosée d'étoile", "ember": "Écaille de braise"}
const RARE_PRICE := 65
const GUILD := preload("res://scripts/guild_rank.gd")
const INK := Color(0.24, 0.16, 0.1)
const PARCHMENT := Color(0.96, 0.9, 0.76)
## Where rare goods for the smuggler's window are drawn from.
const RARE_POOL := ["macrame", "string_of_hearts", "palm", "bonsai", "koi_pond", "grandfather_clock", "crystal_ball", "bookcase_carved",
	"moon_flower", "neon_flytrap", "raw_crystal", "magic_lantern", "grimoire_lectern", "iron_chest", "wizard_station"]

const STALLS := [
	{
		"id": "cabinet", "name": "Le Cabinet d'Apothicaire Vivant",
		"hello": "Chaque tiroir murmure son contenu… Touchez un bocal, une serre ou les tiroirs pour les examiner.",
		"goods": ["extract:mushroom", "extract:neon", "extract:herb", "extract:dew", "bundle", "neon_flytrap", "moon_flower",
			"crystal_mushroom", "volatile_herb", "terracotta_pot", "flower_bush", "mushroom_cluster"],
	},
	{
		"id": "glassworks", "name": "La Verrerie de l'Alchimiste",
		"hello": "Fioles qui bouillonnent, mortiers de cristal, reliques et beaux meubles : regardez-les tourner avant d'acheter !",
		"preview": true,
		"goods": ["botanist_table", "cauldron", "care_station", "crystal_ball", "grimoire_lectern", "hourglass", "apothecary_scale",
			"mortar_pestle", "raw_crystal", "scroll_bundle", "candle_set", "magic_lantern", "potion_luck", "potion_growth", "potion_calm",
			"potion_energy", "potion_fluo", "potion_infusion", "potion_spark", "bookcase_carved", "iron_chest", "wooden_stool",
			"grandfather_clock", "notice_board", "shelf", "wall_shelf", "plant_ladder", "plant_stand", "hanging_plant", "ivy",
			"boston_fern", "rug", "armchair", "lamp", "frame", "stone_lantern", "string_of_hearts", "macrame", "palm", "bonsai"],
	},
	{
		"id": "smuggler", "name": "Le Guichet du Contrebandier",
		"hello": "Psst… trois raretés aujourd'hui, et des caisses mystère. Demain, ce sera autre chose.",
		"preview": true,
		"goods": [],
	},
]
## Creatures of the bestiary browsing the bazaar (index in Bestiary.variants()).
const BROWSERS := [3, 27, 44, 58]

var _data := {}
var _camera: Camera3D
var _home_view: Transform3D
var _views := {}
var _hovered := ""
var _open_stall := ""
var _busy := false
var _glows := {}

var _ui: CanvasLayer
var _money_label: Label
var _panel: PanelContainer
var _panel_title: Label
var _panel_hello: Label
var _rows: VBoxContainer
var _map_panel: PanelContainer
var _toast: Label
var _toast_tween: Tween
var _fade: ColorRect
var _hint: Label
var _dirty := false
var _preview_box: SubViewportContainer
var _preview_viewport: SubViewport
var _preview_pivot: Node3D
var _all_button: Button


func _ready() -> void:
	_load_save()
	_build_world()
	if not _build_blender_cavern():
		_build_cavern()
	_build_cabinet()
	_build_cart()
	_build_booth()
	_build_blender_props()
	_build_browsers()
	_build_camera()
	_build_ui()
	AudioManager.play_scene_music(self, "res://assets/audio/market_lute_loop.wav", -10.0)
	_refresh_money()
	_fade.modulate.a = 1.0
	_fade.visible = true
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 0.0, 0.8)
	tween.tween_callback(func(): _fade.visible = false)
	_show_toast(tr("Bienvenue au Bazar Nocturne ! Touche une alcôve, un bocal ou le guichet."))


# ---------------------------------------------------------------- save ----

func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			_data = parsed
	if not _data.get("economy") is Dictionary:
		_data["economy"] = {"money": 0, "stock": {}}
	if not _data.economy.get("stock") is Dictionary:
		_data.economy["stock"] = {}
	if not _data.get("counter_customers") is Dictionary:
		_data["counter_customers"] = {}
	if not _data.counter_customers.get("extracts") is Dictionary:
		_data.counter_customers["extracts"] = {"mushroom": 3, "neon": 3, "herb": 3, "dew": 3}


## Writes the save back (a copy of the save as it was on arrival is kept
## once, just in case).
func _write_save() -> void:
	if FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(BACKUP_PATH):
		var original := FileAccess.get_file_as_string(SAVE_PATH)
		var copy := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if copy:
			copy.store_string(original)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(_data, "\t"))


func _money() -> int:
	return int(_data.economy.get("money", 0))


func _sandbox() -> bool:
	return GameSettings.game_mode() == "sandbox"


func _locked(item: Dictionary) -> bool:
	return not _sandbox() and int(item.get("min_stars", 1)) > int(_data.economy.get("best_stars", 1))




# --------------------------------------------------------------- world ----

func _mat(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var material := _mat(color, 0.6)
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


func _cylinder(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node = self, segments := 12) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = segments
	mesh.mesh = cylinder
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _sphere(radius: float, at: Vector3, material: Material, parent: Node = self) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	mesh.mesh = sphere
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	return mesh


## A click zone (layer 8) for an alcove, or for one good of it.
func _click_zone(parent: Node3D, size: Vector3, at: Vector3, stall: String, good := "") -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	body.set_meta("stall", stall)
	if good != "":
		body.set_meta("good", good)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	parent.add_child(body)


func _light(color: Color, energy: float, reach: float, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	add_child(light)


## Warm amber air, a little haze.
func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.06, 0.04, 0.05)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.48, 0.42)
	environment.ambient_light_energy = 0.45
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.8
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.4, 0.28, 0.2)
	environment.fog_density = 0.02
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## The cavern: a flagstone floor, a stone barrel vault with timber arch
## ribs, stone end walls, stained-glass lanterns and crystal clusters.
func _build_cavern() -> void:
	var stone := _mat(Color(0.5, 0.42, 0.36), 0.95)
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	var timber := _mat(Color(0.32, 0.2, 0.12), 0.8)
	# Flagstones (one MultiMesh).
	_box(Vector3(14, 0.1, 14), Vector3(0, -0.05, 0), _mat(Color(0.25, 0.21, 0.19), 0.95))
	var flags := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var slab := BoxMesh.new()
	slab.size = Vector3(0.9, 0.05, 0.7)
	multi.mesh = slab
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var spots := []
	for row in 19:
		for col in 14:
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)),
				Vector3(-6.3 + col * 0.95 + (0.45 if row % 2 else 0.0), 0.01, -6.4 + row * 0.72)))
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
		var shade := rng.randf_range(0.42, 0.58)
		multi.set_instance_color(i, Color(shade, shade * 0.88, shade * 0.8))
	flags.multimesh = multi
	var flag_material := _mat(Color.WHITE, 0.9)
	flag_material.vertex_color_use_as_albedo = true
	flags.material_override = flag_material
	add_child(flags)
	# Barrel vault (seen from inside) and the timber arches.
	var vault := _cylinder(6.3, 6.3, 13.2, Vector3(0, 1.2, 0), stone, self, 40)
	vault.rotation.x = PI * 0.5
	var z := -6.0
	while z <= 6.01:
		var rib := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 5.95
		torus.outer_radius = 6.28
		torus.rings = 40
		torus.ring_segments = 4
		rib.mesh = torus
		rib.material_override = timber
		rib.position = Vector3(0, 1.2, z)
		rib.rotation.x = PI * 0.5
		add_child(rib)
		z += 2.4
	# Stone end walls closing the vault, with a timber door at the front.
	_box(Vector3(13, 8.2, 0.4), Vector3(0, 4.0, -6.6), stone)
	_box(Vector3(13, 8.2, 0.4), Vector3(0, 4.0, 6.6), stone)
	_box(Vector3(1.6, 2.6, 0.1), Vector3(0, 1.3, 6.38), _mat(Color(0.4, 0.25, 0.14)))
	_box(Vector3(1.9, 0.25, 0.2), Vector3(0, 2.7, 6.35), timber)
	# Stained-glass lanterns hanging from the vault.
	var glass_colors := [Color(1.0, 0.55, 0.3), Color(0.55, 0.75, 1.0), Color(0.75, 0.45, 1.0), Color(0.5, 1.0, 0.6)]
	var chain := _mat(Color(0.2, 0.17, 0.14), 0.5, 0.6)
	var k := 0
	for spot in [Vector3(-2.2, 0, -3.5), Vector3(2.2, 0, -3.5), Vector3(-2.2, 0, 1.0), Vector3(2.2, 0, 1.0), Vector3(0, 0, -1.2), Vector3(0, 0, 3.6)]:
		var color: Color = glass_colors[k % glass_colors.size()]
		var height := 4.2
		_cylinder(0.012, 0.012, 7.4 - height, Vector3(spot.x, (7.4 + height) * 0.5, spot.z), chain)
		var lantern := Node3D.new()
		lantern.position = Vector3(spot.x, height, spot.z)
		add_child(lantern)
		_cylinder(0.05, 0.2, 0.12, Vector3(0, 0.25, 0), chain, lantern, 6)
		_cylinder(0.18, 0.18, 0.36, Vector3.ZERO, _glow_mat(color, 2.2), lantern, 6)
		_cylinder(0.2, 0.06, 0.1, Vector3(0, -0.23, 0), chain, lantern, 6)
		var sway := lantern.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(lantern, "rotation:z", 0.05, randf_range(1.8, 2.6))
		sway.tween_property(lantern, "rotation:z", -0.05, randf_range(1.8, 2.6))
		if k % 2 == 0:
			_light(color.lerp(Color(1, 0.8, 0.55), 0.5), 1.4, 6.5, lantern.position)
		k += 1
	# Glowing crystal clusters along the foot of the walls.
	var crystal_colors := [Color(0.35, 0.95, 0.9), Color(0.7, 0.45, 1.0)]
	k = 0
	for spot in [Vector3(-5.4, 0, 4.5), Vector3(5.4, 0, 4.3), Vector3(-5.3, 0, -4.8), Vector3(5.3, 0, -4.6), Vector3(-1.8, 0, -6.1), Vector3(2.4, 0, -6.1)]:
		var color: Color = crystal_colors[k % 2]
		var cluster := Node3D.new()
		cluster.position = spot
		add_child(cluster)
		for c in 5:
			var tall := rng.randf_range(0.35, 0.9)
			var shard := _cylinder(0.0, rng.randf_range(0.07, 0.13), tall, Vector3(rng.randf_range(-0.2, 0.2), tall * 0.5, rng.randf_range(-0.2, 0.2)), _glow_mat(color, 1.8), cluster, 5)
			shard.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		if k < 2:
			_light(color, 0.9, 4.0, spot + Vector3(0, 0.7, 0))
		k += 1
	add_child(MagicSparkles.make(Vector3(9, 3, 10), Vector3(0, 2.5, 0), 20))


## The living apothecary cabinet, against the left side of the vault.
## The cavern modelled in Blender (room_night_bazaar.glb), with a warm
## light in each of its lanterns and a soft glow from the crystal veins.
## False when the file isn't there (the cavern is then built in code).
func _build_blender_cavern() -> bool:
	var path := "res://assets/models/room_night_bazaar.glb"
	if not ResourceLoader.exists(path):
		return false
	var room := (load(path) as PackedScene).instantiate() as Node3D
	room.name = "BlenderCavern"
	add_child(room)
	for mesh in room.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(mesh.name)
		if part_name.begins_with("Lantern"):
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 0.9
			light.omni_range = 4.5
			light.shadow_enabled = false
			mesh.add_child(light)
			light.position = mesh.get_aabb().get_center()
	for at in [Vector3(-4.5, 4.0, -3.0), Vector3(4.5, 4.0, 0.0), Vector3(-4.5, 4.0, 3.5)]:
		_light(Color(0.65, 0.5, 1.0), 0.6, 5.0, at)
	return true


## The Blender wizarding props in the cavern: a lectern with its open
## grimoire, glowing crystal clusters, brass lanterns hanging from the vault
## and emerald potions on a barrel. Pure decoration.
func _build_blender_props() -> void:
	var placements := [
		["enchanted_lectern", Vector3(-2.3, 0, 1.7), 0.6],
		["arcane_crystal_cluster", Vector3(2.7, 0, -2.6), 0.0],
		["arcane_crystal_cluster", Vector3(-1.4, 0, -4.6), 1.2],
		["arcane_crystal_cluster", Vector3(1.6, 0, -4.4), 2.4],
		["brass_hanging_lantern", Vector3(-2.0, 3.6, 0.8), 0.0],
		["brass_hanging_lantern", Vector3(2.0, 3.6, -1.2), 0.0],
		["brass_hanging_lantern", Vector3(0.0, 3.8, 2.6), 0.0],
	]
	var wood := _mat(Color(0.42, 0.28, 0.16))
	var barrel := _cylinder(0.26, 0.24, 0.62, Vector3(2.6, 0.31, 2.0), wood, self, 12)
	barrel.name = "PotionBarrel"
	for k in 3:
		placements.append(["wizard_potion_emerald", Vector3(2.48 + k * 0.12, 0.62, 2.0 + (k % 2) * 0.06), k * 0.7])
	# The six potion bottles in a row along the front of the Glassworks
	# cart's lower deck (the cart stands at (4, 0, 0.6), turned a quarter).
	var cart := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(4.0, 0, 0.6))
	var bottles := ["potion_emerald_healing", "potion_starlight_crescent", "potion_dragon_fire",
		"potion_moonflower_nectar", "potion_shadow_mist", "potion_golden_phoenix"]
	for i in bottles.size():
		placements.append([bottles[i], cart * Vector3(-0.95 + i * 0.38, 1.145, 0.38), -PI * 0.5 + 0.3])
	var chain := _mat(Color(0.7, 0.55, 0.3), 0.4, 0.8)
	for entry in placements:
		var path := ModelLibrary.path_for(str(entry[0]))
		if path == "":
			continue
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = entry[1]
		model.rotation.y = float(entry[2])
		add_child(model)
		if str(entry[0]) == "arcane_crystal_cluster":
			model.scale = Vector3.ONE * 1.4
			_light(Color(0.7, 0.5, 1.0), 0.6, 2.0, entry[1] + Vector3(0, 0.5, 0))
		elif str(entry[0]) == "brass_hanging_lantern":
			_cylinder(0.01, 0.01, 1.6, entry[1] + Vector3(0, 0.8, 0), chain, self, 4)
			_light(Color(1.0, 0.7, 0.4), 0.9, 3.5, entry[1] + Vector3(0, -0.45, 0))


func _build_cabinet() -> void:
	var root := Node3D.new()
	root.position = Vector3(-4.3, 0, -1.2)
	root.rotation.y = PI * 0.5
	add_child(root)
	var wood := _mat(Color(0.36, 0.22, 0.13), 0.7)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var plate := _mat(Color(0.95, 0.88, 0.7), 0.6)
	# Floor-to-ceiling drawers with brass labels and knobs.
	_box(Vector3(3.6, 3.4, 0.6), Vector3(0, 1.7, -0.3), wood, root)
	for row in 7:
		for col in 8:
			var at := Vector3(-1.58 + col * 0.45, 0.3 + row * 0.44, 0.02)
			_box(Vector3(0.41, 0.4, 0.04), at, _mat(Color(0.42, 0.27, 0.16).lerp(Color(0.5, 0.33, 0.2), randf()), 0.7), root)
			_box(Vector3(0.16, 0.06, 0.012), at + Vector3(0, 0.1, 0.026), plate, root)
			_sphere(0.02, at + Vector3(0, -0.05, 0.035), brass, root)
	_box(Vector3(3.8, 0.12, 0.7), Vector3(0, 3.46, -0.28), wood, root)
	_click_zone(root, Vector3(3.6, 3.4, 0.3), Vector3(0, 1.7, 0.1), "cabinet", "bundle")
	# The turning carousel of glowing specimen jars, in front.
	var carousel := Node3D.new()
	carousel.position = Vector3(-0.9, 0, 0.95)
	root.add_child(carousel)
	_cylinder(0.05, 0.05, 1.2, Vector3(0, 0.6, 0), brass, carousel)
	_cylinder(0.55, 0.55, 0.05, Vector3(0, 0.95, 0), wood, carousel)
	_cylinder(0.2, 0.3, 0.12, Vector3(0, 0.06, 0), wood, carousel)
	var spinning := Node3D.new()
	spinning.position.y = 0.98
	carousel.add_child(spinning)
	var ids := ["mushroom", "neon", "herb", "dew"]
	var colors := [Color(0.45, 0.85, 1.0), Color(1.0, 0.45, 0.85), Color(0.55, 0.8, 0.45), Color(0.75, 0.65, 1.0)]
	var glass := _mat(Color(0.85, 0.95, 1.0, 0.3), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 4:
		var angle := i * TAU / 4.0
		var at := Vector3(cos(angle) * 0.36, 0.16, sin(angle) * 0.36)
		_cylinder(0.09, 0.09, 0.2, at + Vector3(0, -0.02, 0), _glow_mat(colors[i], 1.6), spinning)
		_cylinder(0.11, 0.11, 0.3, at, glass, spinning)
		_cylinder(0.08, 0.08, 0.04, at + Vector3(0, 0.17, 0), brass, spinning)
		_click_zone(spinning, Vector3(0.26, 0.36, 0.26), at, "cabinet", "extract:%s" % ids[i])
	var turn := spinning.create_tween().set_loops()
	turn.tween_property(spinning, "rotation:y", TAU, 16.0).as_relative()
	# Suspended terrariums with the magical seeds' plants inside.
	var plants := ["neon_flytrap", "moon_flower", "crystal_mushroom", "volatile_herb"]
	var leaves := [Color(0.4, 1.0, 0.5), Color(1.0, 0.8, 0.35), Color(0.45, 0.85, 1.0), Color(0.7, 0.9, 0.5)]
	for i in 4:
		var hang := Vector3(-1.2 + i * 0.8, 2.6, 0.75)
		_cylinder(0.008, 0.008, 1.6, hang + Vector3(0, 0.8, 0), _mat(Color(0.2, 0.17, 0.14)), root)
		var orb := _mat(Color(0.85, 1.0, 0.95, 0.25), 0.05)
		orb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sphere(0.24, hang, orb, root)
		_cylinder(0.14, 0.14, 0.04, hang + Vector3(0, -0.18, 0), _mat(Color(0.35, 0.25, 0.18)), root)
		_sphere(0.09, hang + Vector3(0, -0.05, 0), _glow_mat(leaves[i], 1.2), root)
		_click_zone(root, Vector3(0.5, 0.5, 0.5), hang, "cabinet", plants[i])
	# Pots and baskets on the floor.
	_cylinder(0.22, 0.16, 0.36, Vector3(1.2, 0.18, 0.8), _mat(Color(0.78, 0.43, 0.28)), root)
	_cylinder(0.18, 0.13, 0.3, Vector3(1.6, 0.15, 0.6), _mat(Color(0.35, 0.5, 0.62), 0.35), root)
	_click_zone(root, Vector3(1.0, 0.6, 0.6), Vector3(1.4, 0.3, 0.7), "cabinet", "terracotta_pot")
	_label(root, tr("Le Cabinet d'Apothicaire Vivant"), Vector3(0, 3.75, 0.1))
	_click_zone(root, Vector3(4.0, 3.8, 2.0), Vector3(0, 1.9, 0.6), "cabinet")
	_views["cabinet"] = Transform3D(Basis(), Vector3(-0.8, 2.0, 1.6)).looking_at(Vector3(-4.3, 1.3, -1.2), Vector3.UP)


## The alchemist's brass-and-mahogany cart, on the right.
func _build_cart() -> void:
	var root := Node3D.new()
	root.position = Vector3(4.0, 0, 0.6)
	root.rotation.y = -PI * 0.5
	add_child(root)
	var mahogany := _mat(Color(0.4, 0.16, 0.1), 0.5)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	_box(Vector3(2.4, 0.7, 1.0), Vector3(0, 0.75, 0), mahogany, root)
	for side in [-1, 1]:
		var wheel := _cylinder(0.42, 0.42, 0.08, Vector3(0.6, 0.42, side * 0.56), brass, root, 16)
		wheel.rotation.x = PI * 0.5
		var hub := _cylinder(0.08, 0.08, 0.1, Vector3(0.6, 0.42, side * 0.6), mahogany, root)
		hub.rotation.x = PI * 0.5
	_box(Vector3(2.5, 0.05, 1.08), Vector3(0, 1.12, 0), brass, root)
	for x in [-1.15, 1.15]:
		for z in [-0.45, 0.45]:
			_cylinder(0.025, 0.025, 1.4, Vector3(x, 1.8, z), brass, root)
	_box(Vector3(2.4, 0.04, 0.9), Vector3(0, 1.75, 0), mahogany, root)
	var canopy := _box(Vector3(2.7, 0.06, 1.3), Vector3(0, 2.55, 0), _mat(Color(0.45, 0.2, 0.42), 0.9), root)
	canopy.rotation.x = 0.12
	# Bubbling vials, crystal mortars and relics on the two decks.
	var hues := [Color(0.4, 1.0, 0.5), Color(1.0, 0.45, 0.85), Color(0.4, 0.65, 1.0), Color(1.0, 0.8, 0.3), Color(0.45, 1.0, 0.95)]
	for i in 9:
		var deck := 1.17 if i < 5 else 1.8
		var x := -1.0 + (i % 5) * 0.5
		var vial := _glow_mat(hues[i % hues.size()], 1.4)
		_cylinder(0.05, 0.07, 0.22, Vector3(x, deck + 0.11, -0.2 + (i % 2) * 0.35), vial, root)
		var bubble := root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bubble.tween_property(vial, "emission_energy_multiplier", 2.4, 0.6 + i * 0.07)
		bubble.tween_property(vial, "emission_energy_multiplier", 0.9, 0.6 + i * 0.07)
	var crystal := _mat(Color(0.85, 0.95, 1.0, 0.5), 0.05)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cylinder(0.14, 0.1, 0.16, Vector3(0.8, 1.88, 0.2), crystal, root)
	_sphere(0.12, Vector3(-0.8, 1.92, 0.2), _glow_mat(Color(0.6, 0.75, 1.0), 0.8), root)
	root.add_child(MagicSparkles.make(Vector3(2.2, 0.8, 0.8), Vector3(0, 1.6, 0), 10))
	_label(root, tr("La Verrerie de l'Alchimiste"), Vector3(0, 2.9, 0))
	_click_zone(root, Vector3(2.8, 2.8, 1.4), Vector3(0, 1.4, 0), "glassworks")
	_views["glassworks"] = Transform3D(Basis(), Vector3(0.9, 2.0, 2.4)).looking_at(Vector3(4.0, 1.4, 0.6), Vector3.UP)


## The smuggler's curio booth at the back: a timber booth, a grated brass
## window, a hooded merchant, and crates marked with a "?".
func _build_booth() -> void:
	var root := Node3D.new()
	root.position = Vector3(0, 0, -5.4)
	add_child(root)
	var timber := _mat(Color(0.3, 0.19, 0.11), 0.8)
	var brass := _mat(Color(0.75, 0.58, 0.3), 0.35, 0.85)
	_box(Vector3(3.2, 1.1, 0.7), Vector3(0, 0.55, 0.3), timber, root)
	_box(Vector3(3.4, 0.08, 0.8), Vector3(0, 1.14, 0.3), _mat(Color(0.2, 0.12, 0.08)), root)
	for x in [-1.55, 1.55]:
		_box(Vector3(0.18, 3.0, 0.18), Vector3(x, 1.5, 0.3), timber, root)
	_box(Vector3(3.4, 0.25, 0.3), Vector3(0, 3.0, 0.3), timber, root)
	# The grated brass window.
	var x := -1.4
	while x <= 1.41:
		_box(Vector3(0.025, 1.8, 0.025), Vector3(x, 2.05, 0.62), brass, root)
		x += 0.2
	for y in [1.25, 2.05, 2.85]:
		_box(Vector3(2.9, 0.025, 0.025), Vector3(0, y, 0.62), brass, root)
	# The hooded merchant behind the grate.
	var merchant := StaticBody3D.new()
	merchant.set_script(preload("res://scripts/visitor.gd"))
	merchant.setup({"name": "Contrebandier", "skin": Color(0.5, 0.7, 0.4), "shirt": Color(0.2, 0.2, 0.25), "static": true,
		"model": "npc_seller", "model_tint": Color(0.5, 0.46, 0.55), "model_scale": 0.66}, Vector3.ZERO)
	root.add_child(merchant)
	# On a step, so the hooded head shows behind the grate.
	merchant.position = Vector3(0, 0.55, -0.3)
	_box(Vector3(1.4, 0.55, 0.8), Vector3(0, 0.27, -0.3), timber, root)
	merchant.collision_layer = 0
	_light(Color(1.0, 0.7, 0.4), 0.9, 3.0, root.position + Vector3(0, 2.4, 0.2))
	# Mystery crates.
	for spot in [Vector3(-2.3, 0.3, 0.7), Vector3(-2.1, 0.9, 0.6), Vector3(2.3, 0.3, 0.8)]:
		var crate := _box(Vector3(0.6, 0.6, 0.6), spot, _mat(Color(0.55, 0.4, 0.24)), root)
		crate.rotation.y = randf_range(-0.3, 0.3)
		var mark := Label3D.new()
		mark.text = "?"
		mark.font_size = 96
		mark.pixel_size = 0.004
		mark.modulate = Color(1.0, 0.85, 0.35)
		mark.outline_size = 10
		mark.outline_modulate = Color(0.2, 0.1, 0.05)
		mark.position = Vector3(0, 0, 0.31)
		crate.add_child(mark)
	_click_zone(root, Vector3(1.2, 1.2, 1.0), Vector3(-2.2, 0.6, 0.7), "smuggler", "mystery")
	_label(root, tr("Le Guichet du Contrebandier"), Vector3(0, 3.35, 0.4))
	_click_zone(root, Vector3(3.4, 3.2, 1.2), Vector3(0, 1.6, 0.4), "smuggler")
	_views["smuggler"] = Transform3D(Basis(), Vector3(0.9, 2.1, -1.4)).looking_at(Vector3(0, 1.6, -5.4), Vector3.UP)


func _label(parent: Node3D, text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = Color(1.0, 0.88, 0.55)
	label.outline_size = 10
	label.outline_modulate = Color(0.15, 0.08, 0.05)
	label.position = at
	parent.add_child(label)


## A few creatures browsing, idling with their own little animations.
func _build_browsers() -> void:
	var all := Bestiary.variants()
	var spots := [Vector3(-1.9, 0, 0.6), Vector3(2.4, 0, -2.0), Vector3(3.4, 0, 3.4), Vector3(1.4, 0, -3.4)]
	for k in BROWSERS.size():
		if BROWSERS[k] >= all.size():
			continue
		var profile: Dictionary = all[BROWSERS[k]]
		var look := {"name": profile.who, "skin": profile.skin, "shirt": profile.shirt, "static": true, "model": profile.model}
		for key in ["model_tint", "model_glow", "model_scale", "model_hue"]:
			if profile.has(key):
				look[key] = profile[key]
		var npc := StaticBody3D.new()
		npc.set_script(preload("res://scripts/visitor.gd"))
		npc.setup(look, spots[k])
		add_child(npc)
		npc.collision_layer = 0
		npc.rotation.y = randf() * TAU
		Bestiary.add_life(npc, profile)


## Inside the vault, near the door, looking down the arcade.
func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 70.0
	add_child(_camera)
	_camera.position = Vector3(0, 2.7, 5.4)
	_camera.look_at(Vector3(0, 1.3, -3.0))
	_home_view = _camera.transform
	_camera.current = true


# ----------------------------------------------------------- picking ----

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion:
		_set_hover(_pick(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _pick(event.position)
		if hit.is_empty():
			return
		if str(hit.get("good", "")) != "":
			_inspect(str(hit.stall), str(hit.good))
		else:
			_open(str(hit.stall))
	elif event.is_action_pressed("ui_cancel"):
		if _open_stall != "":
			_close()
		elif _map_panel.visible:
			_map_panel.visible = false


## What is under the mouse: {"stall", "good"} or {}.
func _pick(screen: Vector2) -> Dictionary:
	if _camera == null:
		return {}
	var from := _camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen) * 60.0, 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("stall"):
		return {}
	return {"stall": hit.collider.get_meta("stall"), "good": hit.collider.get_meta("good", "")}


func _set_hover(hit: Dictionary) -> void:
	var key := "%s/%s" % [hit.get("stall", ""), hit.get("good", "")] if not hit.is_empty() else ""
	if key == _hovered:
		return
	_hovered = key
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if key != "" else Input.CURSOR_ARROW)
	if hit.is_empty():
		_hint.text = tr("Touche une alcôve, un bocal ou le guichet.")
	elif str(hit.good) != "":
		var good := _good(str(hit.good))
		_hint.text = (str(good.get("label", "")) + " · " + tr("cliquer pour examiner")) if not good.is_empty() else ""
	else:
		_hint.text = tr(str(_stall(str(hit.stall)).name)) + " · " + tr("cliquer pour entrer")


func _stall(id: String) -> Dictionary:
	for stall in STALLS:
		if stall.id == id:
			return stall
	return {}


## The smuggler's goods of the day: three rare things (seeded by the shop's
## calendar day, the same all day) and the mystery crate.
func _smuggler_goods() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (int(_data.get("calendar", {}).get("day", 1)) + 3)
	var pool: Array = RARE_POOL.filter(func(id): return not Catalog.get_item(id).is_empty())
	var picks := []
	while picks.size() < 3 and not pool.is_empty():
		picks.append("daily:" + str(pool.pop_at(rng.randi() % pool.size())))
	# The Guild's rank opens the smuggler's rare ingredients.
	var rank: int = GUILD.rank_for(int(_data.get("economy", {}).get("reputation", 0)))
	var rares: Array = RARE_NAMES.keys()
	for i in mini(int(GUILD.RANKS[rank].rare), rares.size()):
		picks.append("rare:" + str(rares[i]))
	return picks + ["mystery"]


func _goods_of(stall: Dictionary) -> Array:
	return _smuggler_goods() if stall.id == "smuggler" else stall.goods


## Glides to the alcove and opens its goods.
func _open(id: String, only := "") -> void:
	var stall := _stall(id)
	if stall.is_empty():
		return
	_open_stall = id
	_map_panel.visible = false
	if _views.has(id):
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(_camera, "transform", _views[id], 0.8)
	_panel_title.text = tr(str(stall.name))
	_panel_hello.text = "« %s »" % tr(str(stall.hello))
	_fill_rows(stall, only)
	_all_button.visible = only != ""
	_panel.visible = true
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.35)
	# The 3D preview window, when there is something to show in it.
	var goods := _goods_of(stall) if only == "" else [only]
	_preview_box.visible = false
	_clear_preview()
	if bool(stall.get("preview", false)) or only != "":
		for entry in goods:
			if _preview_scene(str(entry)) != "":
				_preview_box.visible = true
				_preview(str(entry))
				break


## One jar, terrarium or crate, looked at closely.
func _inspect(stall: String, entry: String) -> void:
	Sfx.play("sparkle", -10.0)
	_open(stall, entry)


func _close() -> void:
	_open_stall = ""
	_panel.visible = false
	_clear_preview()
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(_camera, "transform", _home_view, 0.8)


# ------------------------------------------------------------- preview ----

## The scene shown turning in the preview window for a good, or "".
func _preview_scene(entry: String) -> String:
	var id := entry.trim_prefix("daily:")
	var item := Catalog.get_item(id)
	return str(item.get("scene", "")) if not item.is_empty() else ""


func _clear_preview() -> void:
	if _preview_pivot:
		for child in _preview_pivot.get_children():
			child.queue_free()


## Shows the good turning slowly in 3D in the preview window.
func _preview(entry: String) -> void:
	var path := _preview_scene(entry)
	if path == "" or not ResourceLoader.exists(path):
		return
	_clear_preview()
	var id := entry.trim_prefix("daily:")
	var node: Node3D = load(path).instantiate()
	for group in node.get_groups():
		node.remove_from_group(group)
	_preview_pivot.add_child(node)
	ModelLibrary.apply(node, id, node.get_meta("footprint", Vector2.ZERO))
	# Fit it in view whatever its size.
	var box := ModelLibrary._bounds(node)
	var biggest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var fit := 2.1 / maxf(biggest, 0.1)
	node.scale = Vector3.ONE * fit
	node.position = -Vector3(box.position.x + box.size.x * 0.5, box.position.y, box.position.z + box.size.z * 0.5) * fit + Vector3(0, -0.7, 0)


# ---------------------------------------------------------------- shop ----

## A good of a stall: {"label", "description", "price", "icon", "owned", "locked"}.
func _good(entry: String) -> Dictionary:
	if entry == "mystery":
		return {"label": tr("Caisse mystère"), "description": tr("Cinq extraits au hasard, emballés dans de la paille par le contrebandier."),
			"price": 0 if _sandbox() else MYSTERY_PRICE, "icon": "res://assets/icons/iron_chest.webp", "owned": "", "locked": false}
	if entry.begins_with("daily:"):
		var daily := _good(entry.trim_prefix("daily:"))
		if daily.is_empty():
			return {}
		daily["label"] = tr("Rareté du jour") + " · " + str(daily.label)
		daily["price"] = int(round(int(daily.price) * 0.8))
		daily["description"] = tr("Ne reste au guichet qu'aujourd'hui (-20 %).")
		return daily
	if entry.begins_with("rare:"):
		var rare := entry.trim_prefix("rare:")
		return {"label": tr(str(RARE_NAMES.get(rare, rare))), "description": tr("Ingrédient rare réservé aux membres de la Guilde."),
			"price": RARE_PRICE, "icon": "res://assets/icons/arcane_crystal_cluster.svg",
			"owned": tr("Réserve : %d") % int(_data.counter_customers.extracts.get(rare, 0)), "locked": false}
	if entry == "bundle":
		return {"label": tr("Lot de 4 extraits"), "description": tr("Un de chaque extrait pour l'établi."), "price": BUNDLE_PRICE,
			"icon": "res://assets/icons/botanist_table.svg", "owned": "", "locked": false}
	if entry.begins_with("extract:"):
		var id := entry.trim_prefix("extract:")
		return {"label": tr(str(EXTRACT_NAMES.get(id, id))), "description": tr("Extrait pour préparer les remèdes."), "price": EXTRACT_PRICE,
			"icon": "res://assets/icons/crystal_mushroom.svg" if id == "mushroom" else "res://assets/icons/neon_flytrap.svg" if id == "neon" else "res://assets/icons/fern.svg" if id == "herb" else "res://assets/icons/moon_flower.svg",
			"owned": tr("Réserve : %d") % int(_data.counter_customers.extracts.get(id, 0)), "locked": false}
	var item := Catalog.get_item(entry)
	if item.is_empty():
		return {}
	var description := ""
	match str(item.get("category", "")):
		"plant":
			description = tr("Plante à faire pousser dans ta boutique.")
		"potion":
			description = tr("Fiole en cristal à exposer sur une étagère.")
		"structure":
			description = tr("Meuble pour présenter tes plantes.")
		_:
			description = tr("Décoration pour ta boutique.")
	if entry == "botanist_table":
		description = tr("Établi et mortier pour broyer les extraits.")
	elif entry == "care_station":
		description = tr("Atelier pour rempoter et soigner les plantes.")
	elif entry == "cauldron":
		description = tr("Chaudron de cuivre où bouillonne une potion verte.")
	return {"label": tr(str(item.name)), "description": description, "price": 0 if _sandbox() else int(item.price),
		"icon": str(item.get("icon", "")), "owned": tr("En stock : %d") % int(_data.economy.stock.get(entry, 0)),
		"locked": _locked(item), "stars": int(item.get("min_stars", 1))}


func _fill_rows(stall: Dictionary, only := "") -> void:
	for child in _rows.get_children():
		child.queue_free()
	var goods: Array = [only] if only != "" else _goods_of(stall)
	for entry in goods:
		var good := _good(str(entry))
		if good.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(str(good.icon)):
			icon.texture = load(str(good.icon))
		row.add_child(icon)
		var text := Label.new()
		text.text = "%s\n%s%s" % [good.label, good.description, ("\n" + str(good.owned)) if str(good.owned) != "" else ""]
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_color_override("font_color", INK)
		text.add_theme_font_size_override("font_size", 14)
		row.add_child(text)
		var buy := Button.new()
		buy.custom_minimum_size = Vector2(110, 38)
		buy.focus_mode = Control.FOCUS_NONE
		if good.locked:
			buy.text = tr("★ %d requis") % int(good.get("stars", 2))
			buy.disabled = true
		else:
			buy.text = tr("Gratuit") if int(good.price) == 0 else "%d $" % int(good.price)
			buy.disabled = int(good.price) > _money()
			buy.pressed.connect(_buy.bind(str(entry)))
		var column := VBoxContainer.new()
		column.add_child(buy)
		if _preview_scene(str(entry)) != "" and stall.get("preview", false):
			var look := Button.new()
			look.text = tr("Aperçu 3D")
			look.focus_mode = Control.FOCUS_NONE
			look.custom_minimum_size = Vector2(110, 28)
			look.pressed.connect(_preview.bind(str(entry)))
			column.add_child(look)
		row.add_child(column)
		_rows.add_child(row)
		_rows.add_child(HSeparator.new())


func _buy(entry: String) -> void:
	var good := _good(entry)
	if good.is_empty() or good.locked:
		return
	var price := int(good.price)
	if price > _money():
		_show_toast(tr("Pas assez d'argent pour %s.") % good.label)
		return
	_data.economy["money"] = _money() - price
	var bought_extracts := entry == "bundle" or entry == "mystery" or entry.begins_with("extract:") or entry.begins_with("rare:")
	if entry == "mystery":
		var found := {}
		for i in 5:
			var id: String = EXTRACT_NAMES.keys()[randi() % EXTRACT_NAMES.size()]
			found[id] = int(found.get(id, 0)) + 1
			_data.counter_customers.extracts[id] = int(_data.counter_customers.extracts.get(id, 0)) + 1
		var parts := []
		for id in found:
			parts.append("%d × %s" % [found[id], tr(str(EXTRACT_NAMES[id]))])
		good["label"] = str(good.label) + " (" + ", ".join(parts) + ")"
	elif entry.begins_with("daily:"):
		var id := entry.trim_prefix("daily:")
		_data.economy.stock[id] = int(_data.economy.stock.get(id, 0)) + 1
	elif entry == "bundle":
		for id in EXTRACT_NAMES:
			_data.counter_customers.extracts[id] = int(_data.counter_customers.extracts.get(id, 0)) + 1
	elif entry.begins_with("extract:") or entry.begins_with("rare:"):
		var id := entry.trim_prefix("extract:").trim_prefix("rare:")
		_data.counter_customers.extracts[id] = int(_data.counter_customers.extracts.get(id, 0)) + 1
	else:
		_data.economy.stock[entry] = int(_data.economy.stock.get(entry, 0)) + 1
	_dirty = true
	_write_save()
	_refresh_money()
	_fill_rows(_stall(_open_stall), entry if _all_button.visible else "")
	Sfx.play("coin", -4.0)
	_show_toast(tr("Acheté : %s · il t'attend dans l'inventaire.") % good.label if not bought_extracts
		else tr("Acheté : %s · rangé avec les extraits de l'établi.") % good.label)


# ------------------------------------------------------------------ UI ----

func _style(color: Color, radius := 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(14)
	box.border_color = Color(0.55, 0.38, 0.2)
	box.set_border_width_all(2)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	return box


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(callable)
	return button


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	# Top bar: the market's name, the money, the map.
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(Color(0.16, 0.11, 0.2, 0.88)))
	bar.position = Vector2(16, 14)
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(row)
	var title := Label.new()
	title.text = tr("Bazar Nocturne")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	row.add_child(title)
	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 18)
	_money_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.85))
	row.add_child(_money_label)
	row.add_child(_button(tr("Carte"), func(): _map_panel.visible = not _map_panel.visible))
	# Hint at the bottom.
	_hint = Label.new()
	_hint.text = tr("Touche une alcôve, un bocal ou le guichet.")
	_hint.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.1))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-220, -46)
	_hint.custom_minimum_size = Vector2(440, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_hint)
	# Map: where to go from here.
	_map_panel = PanelContainer.new()
	_map_panel.add_theme_stylebox_override("panel", _style(PARCHMENT))
	_map_panel.position = Vector2(16, 78)
	_map_panel.custom_minimum_size = Vector2(300, 0)
	_map_panel.visible = false
	root.add_child(_map_panel)
	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 8)
	_map_panel.add_child(map_box)
	var map_title := Label.new()
	map_title.text = tr("Carte magique · où aller ?")
	map_title.add_theme_color_override("font_color", INK)
	map_title.add_theme_font_size_override("font_size", 17)
	map_box.add_child(map_title)
	map_box.add_child(_button(tr("Botanical Haven · l'apothicaire"), _go_home.bind("")))
	# The forest clearing directly when it is open, otherwise via the shop's map.
	if true:  # The forest is always open.
		map_box.add_child(_button(tr("Forêt Enchantée"), _go_scene.bind("res://scenes/enchanted_forest.tscn")))
	else:
		map_box.add_child(_button(tr("Forêt Enchantée · par l'apothicaire"), _go_home.bind("forest")))
	for id in WorldRegions.REGIONS:
		map_box.add_child(_button(WorldRegions.name_of(id), _go_scene.bind(str(WorldRegions.REGIONS[id].scene))))
	map_box.add_child(_button(tr("Rester au marché"), func(): _map_panel.visible = false))
	# The stall's goods, on the right.
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(PARCHMENT))
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -440
	_panel.offset_right = -16
	_panel.offset_top = 16
	_panel.offset_bottom = -16
	_panel.visible = false
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_panel_title = Label.new()
	_panel_title.add_theme_font_size_override("font_size", 24)
	_panel_title.add_theme_color_override("font_color", INK)
	box.add_child(_panel_title)
	_panel_hello = Label.new()
	_panel_hello.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_hello.add_theme_color_override("font_color", Color(0.4, 0.28, 0.18))
	_panel_hello.add_theme_font_size_override("font_size", 14)
	box.add_child(_panel_hello)
	box.add_child(HSeparator.new())
	# The 3D preview: the chosen good, turning slowly.
	_preview_box = SubViewportContainer.new()
	_preview_box.stretch = true
	_preview_box.custom_minimum_size = Vector2(0, 170)
	box.add_child(_preview_box)
	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_box.add_child(_preview_viewport)
	var preview_camera := Camera3D.new()
	_preview_viewport.add_child(preview_camera)
	preview_camera.position = Vector3(0, 0.6, 2.6)
	preview_camera.look_at(Vector3(0, 0.1, 0))
	var preview_light := DirectionalLight3D.new()
	preview_light.rotation = Vector3(-0.7, 0.5, 0)
	_preview_viewport.add_child(preview_light)
	var preview_env := WorldEnvironment.new()
	preview_env.environment = Environment.new()
	preview_env.environment.background_mode = Environment.BG_CLEAR_COLOR
	preview_env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	preview_env.environment.ambient_light_color = Color(1, 0.92, 0.82)
	preview_env.environment.ambient_light_energy = 0.7
	_preview_viewport.add_child(preview_env)
	_preview_pivot = Node3D.new()
	_preview_viewport.add_child(_preview_pivot)
	var spin := _preview_pivot.create_tween().set_loops()
	spin.tween_property(_preview_pivot, "rotation:y", TAU, 9.0).as_relative()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_all_button = _button(tr("Voir toute l'alcôve"), func(): _open(_open_stall))
	box.add_child(_all_button)
	box.add_child(_button(tr("Retour au bazar"), _close))
	# Messages.
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-260, 80)
	_toast.custom_minimum_size = Vector2(520, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 17)
	_toast.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	_toast.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.15))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)
	# Fade to and from black.
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.06)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.visible = false
	root.add_child(_fade)


func _refresh_money() -> void:
	_money_label.text = tr("Mode bac à sable") if _sandbox() else "%d $" % _money()


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _go_scene(scene: String) -> void:
	if _busy:
		return
	_busy = true
	if _dirty:
		_write_save()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	FlooTravel.go(get_tree(), scene, _place_name(scene))


## The name of a destination, for the Floo flames.
func _place_name(scene: String) -> String:
	for id in WorldRegions.REGIONS:
		if str(WorldRegions.REGIONS[id].scene) == scene:
			return WorldRegions.name_of(id)
	return tr("Forêt Enchantée") if scene.ends_with("enchanted_forest.tscn") else tr("Botanical Haven")


## Back to the apothecary (or on to the forest, opened from the shop's map).
func _go_home(destination: String) -> void:
	if _busy:
		return
	_busy = true
	if _dirty:
		_write_save()
	GameSettings.set_value("start_destination", destination)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	FlooTravel.go(get_tree(), GAME_SCENE, tr("Botanical Haven"))

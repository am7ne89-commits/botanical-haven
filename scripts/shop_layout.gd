extends Node3D
## The Moonroot & Mortar look for the front office, applied once per save:
## light oak parquet (#896860), cream walls (#F3E9D8), sage (#9BAF91) and
## soft lavender (#B7A3CE) accents on the armchair and rug, and the big
## centre display table placed near the middle of the room. Every visit it
## adds two brass wall sconces with a warm golden glow, and soft golden
## motes around rare plants. Event-driven: rebuilt on room or furniture
## changes only; the player can still restyle the room afterwards.

const DISPLAY_TABLE := "res://scenes/furniture/display_table.tscn"
const FLOOR_OAK := 9
const SAGE := 1
const LAVENDER := 6
const GOLD := Color(1.0, 0.8, 0.5)

@export var room_save: Node
@export var room_builder: Node3D
@export var style: Node
@export var controller: Node3D
@export var economy: Node

var styled := false
var table_given := false
## Cream brick walls ("Cottage Deluxe"), applied once per save.
var bricks := false
## The three potions set out on the shelf, once per save.
var potions_given := false
## The apothecary refresh (oak parquet, cream walls) re-applied once.
var apothecary := false
## The four crafted flasks shown on top of the shelf, once per save.
var flasks_given := false
## The customers' waiting corner, placed once per save.
var lounge_given := false
## The Elite Wizard's counter, placed once per save.
var station_given := false
## The plants tidied once per save: the office's (door and window framing,
## beams, counter) and the nursery's (species benches). See PlantLayout.
var plants_arranged := false
var nursery_arranged := false
## The Blender wizarding props (potion, crystals, lectern, lantern) set out
## once in each room.
var props_office := false
var props_nursery := false
## The six Blender potion bottles set out once in the office.
var potion_set := false
## The hero cauldron, alembic, herb station and sleeping witch-cat, once.
var hero_props := false
## The big Urban Jungle loft (12 x 14 m), grown once per save.
var big_loft := false
const LOFT_SIZE := Vector2(12.0, 14.0)
## The Urban Jungle centre (once per save): the wizard potions and
## crystals leave the display table for the inventory, real plants
## (Monstera, Ficus lyrata) stand round it on a woven rug, and a light oak
## shelf joins the nearest wall.
var jungle_centre := false
## The bonsai studio, set up once in the shop (no need to buy it).
var bonsai_given := false
## The Propagation Bar, set up once in the shop.
var bar_given := false
var greenhouse_given := false
var basket_given := false
var tea_given := false
var potting_given := false
var canopy_given := false
var craft_given := false
var guide_given := false
var lights_given := false
var prestige_given := false
var magic_given := false
var showcase_given := false
var altar_given := false
var tree_given := false
var terrarium_station_given := false
var lanterns_given := false
var xl_zones_given := false
var hero_plants_given := false
## Zones whose potting and alchemy tables got the Phase 4 storytelling props.
var story_props_zones: Array = []
var town_given := false
const CENTRE_PLANTS := ["monstera", "ficus_lyrata", "monstera", "ficus_lyrata"]
const WIZARD_DECOR := ["wizard_potion_emerald.tscn", "arcane_crystal_cluster.tscn", "potion_"]


func _ready() -> void:
	if room_save:
		room_save.zone_changed.connect(func(_z): rebuild.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): rebuild.call_deferred())
	EventBus.object_placed.connect(_on_placed)
	EventBus.hybrid_created.connect(func(plant, _i): if is_instance_valid(plant): MagicSparkles.decorate_plant(plant))
	rebuild.call_deferred()


func get_state() -> Dictionary:
	return {"styled": styled, "table_given": table_given, "bricks": bricks, "potions_given": potions_given, "apothecary": apothecary, "flasks_given": flasks_given, "lounge_given": lounge_given, "station_given": station_given, "big_loft": big_loft,
		"plants_arranged": plants_arranged, "nursery_arranged": nursery_arranged,
		"props_office": props_office, "props_nursery": props_nursery, "potion_set": potion_set, "hero_props": hero_props, "jungle_centre": jungle_centre, "bonsai_given": bonsai_given, "bar_given": bar_given, "greenhouse_given": greenhouse_given, "basket_given": basket_given, "tea_given": tea_given, "potting_given": potting_given, "canopy_given": canopy_given, "craft_given": craft_given, "guide_given": guide_given, "lights_given": lights_given, "prestige_given": prestige_given, "magic_given": magic_given, "showcase_given": showcase_given, "altar_given": altar_given, "tree_given": tree_given, "terrarium_station_given": terrarium_station_given, "lanterns_given": lanterns_given, "xl_zones_given": xl_zones_given, "hero_plants_given": hero_plants_given, "story_props_zones": story_props_zones.duplicate(), "town_given": town_given}


func set_state(state: Dictionary) -> void:
	styled = bool(state.get("styled", false))
	table_given = bool(state.get("table_given", false))
	bricks = bool(state.get("bricks", false))
	potions_given = bool(state.get("potions_given", false))
	apothecary = bool(state.get("apothecary", false))
	flasks_given = bool(state.get("flasks_given", false))
	lounge_given = bool(state.get("lounge_given", false))
	station_given = bool(state.get("station_given", false))
	big_loft = bool(state.get("big_loft", false))
	jungle_centre = bool(state.get("jungle_centre", false))
	bonsai_given = bool(state.get("bonsai_given", false))
	bar_given = bool(state.get("bar_given", false))
	greenhouse_given = bool(state.get("greenhouse_given", false))
	basket_given = bool(state.get("basket_given", false))
	tea_given = bool(state.get("tea_given", false))
	potting_given = bool(state.get("potting_given", false))
	canopy_given = bool(state.get("canopy_given", false))
	craft_given = bool(state.get("craft_given", false))
	guide_given = bool(state.get("guide_given", false))
	lights_given = bool(state.get("lights_given", false))
	prestige_given = bool(state.get("prestige_given", false))
	magic_given = bool(state.get("magic_given", false))
	showcase_given = bool(state.get("showcase_given", false))
	altar_given = bool(state.get("altar_given", false))
	tree_given = bool(state.get("tree_given", false))
	terrarium_station_given = bool(state.get("terrarium_station_given", false))
	lanterns_given = bool(state.get("lanterns_given", false))
	xl_zones_given = bool(state.get("xl_zones_given", false))
	hero_plants_given = bool(state.get("hero_plants_given", false))
	story_props_zones = state.get("story_props_zones", []) if state.get("story_props_zones") is Array else []
	town_given = bool(state.get("town_given", false))
	plants_arranged = bool(state.get("plants_arranged", false))
	nursery_arranged = bool(state.get("nursery_arranged", false))
	props_office = bool(state.get("props_office", false))
	props_nursery = bool(state.get("props_nursery", false))
	potion_set = bool(state.get("potion_set", false))
	hero_props = bool(state.get("hero_props", false))


func _in_office() -> bool:
	return _role() == "office"


func _role() -> String:
	return str(room_save.zone_info(room_save.current_zone).get("role", "")) if room_save else ""


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	# Nothing small floats or sinks: plants and small decor sit on what is
	# under them (after the physics has the room's new collisions).
	if controller and controller.has_method("settle_small_objects"):
		get_tree().create_timer(0.5).timeout.connect(controller.settle_small_objects)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and _is_rare(node):
			MagicSparkles.decorate_plant(node)
	if _role() == "nursery" and room_builder and not nursery_arranged:
		nursery_arranged = true
		PlantLayout.arrange_nursery(self)
	if _role() == "nursery" and room_builder and not props_nursery:
		props_nursery = true
		_set_out_props_nursery.call_deferred()
	if not _in_office() or room_builder == null:
		return
	# The loft grows to 12 x 14 m once (the back-left corner stays, so
	# everything already placed keeps its spot); this rebuilds the room and
	# calls rebuild() again.
	if not big_loft:
		big_loft = true
		if room_builder.width < LOFT_SIZE.x or room_builder.depth < LOFT_SIZE.y:
			room_builder.set_size(maxf(room_builder.width, LOFT_SIZE.x), maxf(room_builder.depth, LOFT_SIZE.y), room_builder.extensions)
			if controller:
				controller.layout_changed.emit()
			return
	if not styled:
		styled = true
		_apply_palette()
	if not table_given:
		table_given = true
		_place_display_table()
	if not bricks and style:
		bricks = true
		style.set_wallpaper(3)
		var cream: int = style.wall_names.find("Crème Moonroot")
		if cream >= 0:
			style.set_walls(cream)
		if controller:
			controller.layout_changed.emit()
	if not potions_given:
		potions_given = true
		_shelve_potions()
	if not flasks_given:
		flasks_given = true
		_shelve_flasks()
	if not lounge_given:
		lounge_given = true
		_place_lounge()
	if not station_given:
		station_given = true
		_place_station()
	if not plants_arranged:
		plants_arranged = true
		PlantLayout.arrange_office(self)
	if not props_office:
		props_office = true
		_set_out_props_office.call_deferred()
	if not potion_set:
		potion_set = true
		_set_out_potion_set.call_deferred()
	if not hero_props:
		hero_props = true
		_set_out_hero_props.call_deferred()
	if not jungle_centre:
		jungle_centre = true
		_jungle_centre.call_deferred()
	if not bonsai_given:
		bonsai_given = true
		_place_bonsai_studio.call_deferred()
	if not bar_given:
		bar_given = true
		_place_propagation_bar.call_deferred()
	if not town_given:
		town_given = true
		var entrance: Vector3 = room_builder.door.get("inside", Vector3(room_builder.x_max() - 1.0, 0, room_builder.z_max() - 1.0))
		_place_once.call_deferred("delivery_crate", entrance + Vector3(-1.2, 0, -0.6))
		_hang_once.call_deferred("town_board", entrance)
	if not tea_given:
		tea_given = true
		_place_once.call_deferred("tea_cart", _near_lounge() + Vector3(0, 0, 1.0))
	if not basket_given:
		basket_given = true
		_place_once.call_deferred("cat_basket", _near_lounge())
	if not potting_given:
		potting_given = true
		_place_once.call_deferred("artisan_potting_bench", Vector3(room_builder.x_max() - 1.0, 0, room_builder.z_min + room_builder.depth * 0.8))
	if not canopy_given:
		canopy_given = true
		_hang_canopy.call_deferred()
	if not lanterns_given:
		lanterns_given = true
		_hang_brass_lanterns.call_deferred()
	if not terrarium_station_given:
		terrarium_station_given = true
		_place_once.call_deferred("terrarium_station", Vector3(room_builder.x_max() - 1.0, 0, room_builder.z_min + room_builder.depth * 0.25))
	if not tree_given:
		tree_given = true
		_place_mother_tree.call_deferred()
	if not altar_given:
		altar_given = true
		_place_altar.call_deferred()
	if not showcase_given:
		showcase_given = true
		_place_showcase.call_deferred()
	if not magic_given:
		magic_given = true
		_place_magic.call_deferred()
	if not prestige_given:
		prestige_given = true
		_place_prestige.call_deferred()
	if not lights_given:
		lights_given = true
		_place_cozy_lights.call_deferred()
	if not guide_given:
		guide_given = true
		_place_guide.call_deferred()
	if not craft_given:
		craft_given = true
		_place_once.call_deferred("craft_table", Vector3(room_builder.x_min + 1.0, 0, room_builder.z_min + room_builder.depth * 0.6))
	if not greenhouse_given:
		greenhouse_given = true
		_place_once.call_deferred("hybrid_greenhouse", Vector3(room_builder.x_max() - 1.0, 0, room_builder.z_min + room_builder.depth * 0.45))
	if not apothecary and style:
		apothecary = true
		style.set_floor(FLOOR_OAK)
		var cream: int = style.wall_names.find("Crème Moonroot")
		if cream >= 0:
			style.set_walls(cream)
		if controller:
			controller.layout_changed.emit()
	# The Phase 3 hero plants on the display tables and the beams, once
	# (after the models are in, to tell the plain stand-ins apart).
	if not hero_plants_given:
		hero_plants_given = true
		get_tree().create_timer(2.0).timeout.connect(_hero_plants)
	# Phase 4 storytelling props on this zone's potting and alchemy tables, once.
	if room_save and not story_props_zones.has(room_save.current_zone):
		story_props_zones.append(room_save.current_zone)
		get_tree().create_timer(2.5).timeout.connect(_story_props.bind(room_save.current_zone))
	# The big shop: its five areas once (after every placement above), then
	# its signs, works in progress and butterflies on every load.
	if float(room_builder.width) >= 24.0:
		if not xl_zones_given:
			xl_zones_given = true
			_xl_zones.call_deferred()
		var dressing: Node3D = preload("res://scripts/xl_dressing.gd").new()
		dressing.layout = self
		add_child.call_deferred(dressing)
	_build_vitrine()
	# A clean, airy room every time it loads (after the placements above).
	_tidy_room.call_deferred()
	if str(room_builder.get("blender_room")) != "":
		# The Blender room brings its own lanterns, plants, rugs and shelving.
		return
	_build_sconces()
	_build_lanterns()
	_stock_shelves()
	_hang_herbs()
	_build_jungle()
	_tabletop_greens()
	JungleDecor.fade_near_camera(self)


func _on_placed(object: Node3D) -> void:
	if _is_rare(object):
		MagicSparkles.decorate_plant(object)


func _is_rare(node: Node) -> bool:
	var item := Catalog.by_scene(node.scene_file_path)
	return item.get("category", "") == "plant" and (item.get("rarity", "") == Catalog.EXOTIC or item.get("id", "") == "hybrid")


## Oak floor, plain cream walls, sage armchair and lavender rug.
func _apply_palette() -> void:
	if style:
		style.set_floor(FLOOR_OAK)
		style.set_wallpaper(0)
		var cream: int = style.wall_names.find("Crème Moonroot")
		if cream >= 0:
			style.set_walls(cream)
	for node in get_tree().get_nodes_in_group("draggable"):
		if not node is Node3D or not Tint.can_tint(node):
			continue
		var path: String = node.scene_file_path
		if path.ends_with("armchair.tscn"):
			Tint.apply(node, SAGE)
		elif path.ends_with("rug.tscn"):
			Tint.apply(node, LAVENDER)
	if controller:
		controller.layout_changed.emit()


## The display table goes on the free spot closest to the room's centre.
func _place_display_table() -> void:
	if controller == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node.scene_file_path == DISPLAY_TABLE:
			return
	if economy and economy.stock_of("display_table") > 0:
		return
	var table: Node3D = load(DISPLAY_TABLE).instantiate()
	table.set_meta("turns", 0)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	parent.add_child(table)
	var center := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.55)
	var door: Vector3 = room_builder.door.get("inside", Vector3(INF, 0, INF))
	var best := Vector3.INF
	var best_score := INF
	var x: float = room_builder.x_min + 1.0
	while x <= room_builder.x_max() - 1.0:
		var z: float = room_builder.z_min + 0.6
		while z <= room_builder.z_max() - 0.6:
			var spot: Vector3 = controller._snap_floor_object(table, Vector3(x, 0, z))
			if Vector2(spot.x - door.x, spot.z - door.z).length() > 1.5 and controller._is_free(table, spot, [] as Array[Node3D]):
				var score: float = spot.distance_to(center)
				if score < best_score:
					best_score = score
					best = spot
			z += 0.5
		x += 0.5
	if best == Vector3.INF:
		table.queue_free()
		if economy:
			economy.stock["display_table"] = economy.stock_of("display_table") + 1
			economy.stock_changed.emit()
		return
	table.global_position = best
	controller.layout_changed.emit()
	EventBus.object_placed.emit(table)


## A Potion de Chance, an Élixir de Pousse Rapide and a Potion d'Apaisement
## on the middle board of the shelf (or in the inventory without a shelf).
func _shelve_potions() -> void:
	var shelf: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/shelf.tscn"):
			shelf = node
			break
	var ids := ["potion_luck", "potion_growth", "potion_calm"]
	if shelf == null or controller == null:
		if economy:
			for id in ids:
				economy.stock[id] = economy.stock_of(id) + 1
			economy.stock_changed.emit()
		return
	var parent: Node = controller.plant_parent if controller.plant_parent else controller
	for i in ids.size():
		var potion: Node3D = load(Catalog.get_item(ids[i]).scene).instantiate()
		potion.set_meta("turns", 0)
		parent.add_child(potion)
		potion.global_position = shelf.global_transform * Vector3(-0.35 + i * 0.35, 1.125, 0.02)
	controller.layout_changed.emit()


## Potion d'Énergie, Élixir Fluorescent, Infusion Apaisante and Potion
## d'Étincelle along the front of the shelf's top.
func _shelve_flasks() -> void:
	var shelf: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/shelf.tscn"):
			shelf = node
			break
	var ids := ["potion_energy", "potion_fluo", "potion_infusion", "potion_spark"]
	if shelf == null or controller == null:
		if economy:
			for id in ids:
				economy.stock[id] = economy.stock_of(id) + 1
			economy.stock_changed.emit()
		return
	var parent: Node = controller.plant_parent if controller.plant_parent else controller
	for i in ids.size():
		var flask: Node3D = load(Catalog.get_item(ids[i]).scene).instantiate()
		flask.set_meta("turns", 0)
		parent.add_child(flask)
		flask.global_position = shelf.global_transform * Vector3(-0.6 + i * 0.4, 1.6, 0.17)
	controller.layout_changed.emit()


## The waiting corner goes by the windows (side wall), its sofa's back to
## the wall, on the free spot closest to the windows and away from the door.
func _place_lounge() -> void:
	if controller == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node.scene_file_path.ends_with("lounge.tscn"):
			return
	var lounge: Node3D = load("res://scenes/furniture/lounge.tscn").instantiate()
	lounge.set_meta("turns", 1)
	RoomState.apply_rotation(lounge)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	parent.add_child(lounge)
	var door: Vector3 = room_builder.door.get("inside", Vector3(INF, 0, INF))
	var best := Vector3.INF
	var best_score := INF
	var x: float = room_builder.x_min + 0.7
	while x <= room_builder.x_max() - 0.7:
		var z: float = room_builder.z_min + 0.7
		while z <= room_builder.z_max() - 0.7:
			var spot: Vector3 = controller._snap_floor_object(lounge, Vector3(x, 0, z))
			if Vector2(spot.x - door.x, spot.z - door.z).length() > 1.7 and controller._is_free(lounge, spot, [] as Array[Node3D]):
				var score: float = (spot.x - room_builder.x_min) * 2.0 + absf(spot.z - (room_builder.z_min + room_builder.depth * 0.5)) * 0.3
				if score < best_score:
					best_score = score
					best = spot
			z += 0.5
		x += 0.5
	if best == Vector3.INF:
		lounge.queue_free()
		if economy:
			economy.stock["lounge"] = economy.stock_of("lounge") + 1
			economy.stock_changed.emit()
		return
	lounge.global_position = best
	controller.layout_changed.emit()
	EventBus.object_placed.emit(lounge)


## The Elite Wizard's arcane counter goes on the free spot nearest the
## manager's desk (the main desk), away from the door and the counter.
func _place_station() -> void:
	if controller == null:
		return
	var near := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + 1.0)
	var counter: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node.scene_file_path.ends_with("wizard_station.tscn"):
			return
		if node.scene_file_path.ends_with("manager_desk.tscn") or node.scene_file_path.ends_with("director_office.tscn"):
			near = node.global_position
		if node.scene_file_path.ends_with("/desk.tscn"):
			counter = node
	var station: Node3D = load("res://scenes/furniture/wizard_station.tscn").instantiate()
	station.set_meta("turns", 0)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	parent.add_child(station)
	var door: Vector3 = room_builder.door.get("inside", Vector3(INF, 0, INF))
	var best := Vector3.INF
	var best_turns := 0
	var best_score := INF
	# Every quarter turn is tried; facing the room (turn 0) wins ties.
	for turns in [0, 1, 3, 2]:
		station.set_meta("turns", turns)
		var x: float = room_builder.x_min + 0.6
		while x <= room_builder.x_max() - 0.6:
			var z: float = room_builder.z_min + 0.6
			while z <= room_builder.z_max() - 0.6:
				var spot: Vector3 = controller._snap_floor_object(station, Vector3(x, 0, z))
				var far_counter := counter == null or spot.distance_to(counter.global_position) > 1.2
				if far_counter and Vector2(spot.x - door.x, spot.z - door.z).length() > 1.5 and controller._is_free(station, spot, [] as Array[Node3D]):
					var score: float = spot.distance_to(near) + turns * 0.4
					if score < best_score:
						best_score = score
						best = spot
						best_turns = turns
				z += 0.5
			x += 0.5
	station.set_meta("turns", best_turns)
	RoomState.apply_rotation(station)
	if best == Vector3.INF:
		station.queue_free()
		if economy:
			economy.stock["wizard_station"] = economy.stock_of("wizard_station") + 1
			economy.stock_changed.emit()
		return
	station.global_position = best
	controller.layout_changed.emit()
	EventBus.object_placed.emit(station)


## Two brass lanterns hanging from the rails, their flames flickering
## (looping tweens on one small light each).
func _build_lanterns() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.72, 0.55, 0.28)
	brass.metallic = 0.9
	brass.roughness = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.85, 0.6, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.7, 0.35)
	glass.emission_energy_multiplier = 0.6
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.75, 0.3)
	for spot in [Vector2(0.3, 0.6), Vector2(0.62, 0.35), Vector2(0.55, 0.78), Vector2(0.85, 0.6)]:
		var at := Vector3(room_builder.x_min + room_builder.width * spot.x, 2.25, room_builder.z_min + room_builder.depth * spot.y)
		var lantern := Node3D.new()
		lantern.position = at
		add_child(lantern)
		_mesh(lantern, _cyl(0.004, 0.004, 0.6), brass, Vector3(0, 0.42, 0))
		_mesh(lantern, _cyl(0.05, 0.08, 0.04), brass, Vector3(0, 0.12, 0))
		_mesh(lantern, _cyl(0.065, 0.065, 0.16), glass, Vector3(0, 0.02, 0))
		_mesh(lantern, _cyl(0.08, 0.08, 0.02), brass, Vector3(0, -0.07, 0))
		var fire := _mesh(lantern, _cyl(0.0, 0.018, 0.05), flame, Vector3(0, 0.0, 0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.4)
		light.light_energy = 0.7
		light.omni_range = 2.4
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		lantern.add_child(light)
		var flicker := light.create_tween().set_loops()
		for k in 4:
			var energy := randf_range(0.55, 0.85)
			var time := randf_range(0.08, 0.2)
			flicker.tween_property(light, "light_energy", energy, time)
			flicker.parallel().tween_property(fire, "scale:y", energy * 1.3, time)
		var sway := lantern.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(lantern, "rotation:z", 0.04, 1.8)
		sway.tween_property(lantern, "rotation:z", -0.04, 1.8)


## Colourful ingredient jars on the free boards of the shelves (decoration
## only; built once per shelf).
const JAR_FILLS := [Color(0.72, 0.45, 0.85), Color(0.95, 0.62, 0.22), Color(0.45, 0.68, 0.35), Color(0.85, 0.3, 0.3),
	Color(0.35, 0.6, 0.85), Color(0.9, 0.85, 0.55), Color(0.55, 0.38, 0.25)]


func _stock_shelves() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.96, 1.0, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.4
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.85, 0.78, 0.62)
	cloth.roughness = 0.9
	var label := StandardMaterial3D.new()
	label.albedo_color = Color(0.96, 0.92, 0.8)
	for node in get_tree().get_nodes_in_group("draggable"):
		if not node is Node3D or node.has_node("IngredientJars"):
			continue
		var spots := []
		if node.scene_file_path.ends_with("/shelf.tscn"):
			for x in [-0.6, -0.35, -0.1, 0.15]:
				spots.append(Vector3(x, 0.075, 0.04))
			for x in [-0.15, 0.1, 0.35, 0.58]:
				spots.append(Vector3(x, 0.625, 0.04))
		elif node.scene_file_path.ends_with("wall_shelf.tscn"):
			spots = [Vector3(-0.48, 0.3, 0.3), Vector3(0.48, 0.3, 0.3)]
		if spots.is_empty():
			continue
		var jars := Node3D.new()
		jars.name = "IngredientJars"
		node.add_child(jars)
		for i in spots.size():
			var at: Vector3 = spots[i]
			var fill := StandardMaterial3D.new()
			fill.albedo_color = JAR_FILLS[posmod(i + hash(node.name), JAR_FILLS.size())]
			fill.roughness = 0.7
			var tall := 0.13 + (i % 3) * 0.03
			_mesh(jars, _cyl(0.042, 0.042, tall * 0.7), fill, at + Vector3(0, tall * 0.35, 0))
			_mesh(jars, _cyl(0.05, 0.05, tall), glass, at + Vector3(0, tall * 0.5, 0))
			_mesh(jars, _cyl(0.056, 0.052, 0.025), cloth, at + Vector3(0, tall + 0.01, 0))
			var tag := _mesh(jars, BoxMesh.new(), label, at + Vector3(0, tall * 0.45, 0.05))
			(tag.mesh as BoxMesh).size = Vector3(0.05, 0.035, 0.002)


## Bunches of dried herbs (lavender, sage, rosemary) tied to the rails.
func _hang_herbs() -> void:
	var string := StandardMaterial3D.new()
	string.albedo_color = Color(0.75, 0.66, 0.5)
	var colors := [Color(0.62, 0.5, 0.78), Color(0.55, 0.65, 0.48), Color(0.45, 0.52, 0.32), Color(0.7, 0.55, 0.75)]
	var xs: Array = room_builder.beam_xs
	if xs.is_empty():
		return
	var count := 0
	for x in xs:
		for t in [0.25, 0.7]:
			var top := Vector3(x, 2.85, room_builder.z_min + room_builder.depth * t)
			var bunch := Node3D.new()
			bunch.position = top
			add_child(bunch)
			_mesh(bunch, _cyl(0.003, 0.003, 0.3), string, Vector3(0, -0.15, 0))
			var herb := StandardMaterial3D.new()
			herb.albedo_color = colors[count % colors.size()]
			herb.roughness = 0.85
			_mesh(bunch, _cyl(0.012, 0.07, 0.24), herb, Vector3(0, -0.42, 0))
			_mesh(bunch, _cyl(0.016, 0.016, 0.02), string, Vector3(0, -0.3, 0))
			for k in 5:
				var sprig := _mesh(bunch, _cyl(0.004, 0.012, 0.12), herb, Vector3(cos(k * 1.3) * 0.04, -0.55, sin(k * 1.3) * 0.04))
				sprig.rotation = Vector3(sin(k * 1.3) * 0.3, 0, -cos(k * 1.3) * 0.3)
			var sway := bunch.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			sway.tween_property(bunch, "rotation:x", 0.05, 2.2 + count * 0.3)
			sway.tween_property(bunch, "rotation:x", -0.05, 2.2 + count * 0.3)
			count += 1
			if count >= 6:
				return


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


func _mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## The Urban Jungle: copper planters overflowing with monstera, ferns,
## enchanted vines and giant flytraps hanging from every beam, a living
## wall of leaves with vial shelves and leaf creatures on the back wall, and
## two big oriental rugs. Rebuilt with the room; leaves are MultiMeshes.
func _build_jungle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := ["vine", "fern", "monstera", "vine", "flytrap"]
	var count := 0
	for spot in PlantLayout.ceiling_spots(room_builder):
		if not _ceiling_is_free(spot):
			continue
		var top := Vector3(spot.x, 2.85, spot.z)
		JungleDecor.hanging_planter(self, top, rng.randf_range(0.45, 0.7), kinds[count % kinds.size()], rng)
		count += 1
		if count >= 10:
			break
	# Living wall on the back wall: the widest stretch of brick between the
	# windows, away from the counter and the sign in the back-left corner.
	var edges := [room_builder.x_min + 4.8]
	var bays := []
	for window in room_builder.windows:
		if int(window.wall) == 0:
			bays.append(float(window.along))
	bays.sort()
	for along in bays:
		edges.append(along - 1.25)
		edges.append(along + 1.25)
	edges.append(room_builder.x_max() - 0.2)
	var best_start := 0.0
	var best_width := 0.0
	for i in range(0, edges.size() - 1, 2):
		var start: float = maxf(edges[i], room_builder.x_min + 4.8)
		var span: float = edges[i + 1] - start
		if span > best_width:
			best_width = span
			best_start = start
	var x: float = best_start + best_width * 0.5
	if best_width > 0.9:
		JungleDecor.living_wall(self, Vector3(x, 0.05, room_builder.z_min + 0.01), minf(2.4, best_width - 0.2), 3.0)
	# Big tropical planters in the corners and along the closing walls.
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	var x1: float = room_builder.x_max()
	var z1: float = room_builder.z_max()
	var planters := 0
	for spot in PlantLayout.frame_spots(room_builder) + [Vector3(x1 - 0.55, 0, z1 - 0.55), Vector3(x0 + 0.55, 0, z0 + 0.55)]:
		if planters < 6 and _floor_is_free(spot) and PlantLayout._clear_of_fixtures(room_builder, spot):
			JungleDecor.floor_planter(self, spot, rng)
			planters += 1
	# Big cozy rugs: one in the middle of the new space, one under the lounge.
	JungleDecor.rug(self, Vector3(room_builder.x_min + room_builder.width * 0.6, 0, room_builder.z_min + room_builder.depth * 0.55), Vector2(4.2, 3.0), 0.0)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("lounge.tscn"):
			JungleDecor.rug(self, node.global_position, Vector2(3.4, 2.4), node.rotation.y)
	# Coloured glows from the potion shelves.
	var colors := [Color(0.45, 1.0, 0.55), Color(0.85, 0.5, 1.0)]
	for i in 2:
		var light := OmniLight3D.new()
		light.light_color = colors[i]
		light.light_energy = 0.35
		light.omni_range = 1.8
		light.shadow_enabled = false
		light.position = Vector3(x + (i - 0.5) * 1.2, 1.6 + i * 0.5, room_builder.z_min + 0.5)
		add_child(light)


# ------------------------------------------------- Blender props ----

const POTION_SET := ["potion_emerald_healing", "potion_starlight_crescent", "potion_moonflower_nectar",
	"potion_dragon_fire", "potion_shadow_mist", "potion_golden_phoenix"]

const PROP_SCENES := {
	"potion": "res://scenes/decor/wizard_potion_emerald.tscn",
	"crystal": "res://scenes/decor/arcane_crystal_cluster.tscn",
	"lectern": "res://scenes/decor/enchanted_lectern.tscn",
	"lantern": "res://scenes/decor/brass_hanging_lantern.tscn",
}


func _new_prop(kind: String) -> Node3D:
	var item := Catalog.get_item(kind)
	var path: String = PROP_SCENES.get(kind, str(item.get("scene", "res://scenes/decor/%s.tscn" % kind)))
	var prop := (load(path) as PackedScene).instantiate() as Node3D
	prop.set_meta("turns", 0)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	if str(item.get("category", "")) == "plant" and controller.get("plant_parent"):
		parent = controller.plant_parent
	parent.add_child(prop)
	# Its Blender model (ModelSwapper) once it stands in place.
	EventBus.object_placed.emit.call_deferred(prop)
	return prop


## A small prop on top of a piece of furniture (local offset), or false.
func _on_top_of(kind: String, furniture_suffix: String, offset: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with(furniture_suffix):
			var at: Vector3 = node.global_transform * offset
			var top := PlantLayout.surface_height(get_world_3d(), at, node)
			if top > 0.3 and top < 1.75:
				var prop := _new_prop(kind)
				prop.global_position = Vector3(at.x, top, at.z)
				prop.rotation.y = node.rotation.y
				return true
	return false


## The free floor spot closest to `near`, by the walls, away from the doors.
func _floor_prop(kind: String, near: Vector3, turns := 0) -> void:
	var prop := _new_prop(kind)
	prop.set_meta("turns", turns)
	RoomState.apply_rotation(prop)
	var none: Array[Node3D] = []
	var best := Vector3.INF
	var best_score := INF
	var x: float = room_builder.x_min + 0.5
	while x <= room_builder.x_max() - 0.5:
		var z: float = room_builder.z_min + 0.5
		while z <= room_builder.z_max() - 0.5:
			var spot: Vector3 = controller._snap_floor_object(prop, Vector3(x, 0, z))
			var by_wall := minf(minf(spot.x - room_builder.x_min, room_builder.x_max() - spot.x), minf(spot.z - room_builder.z_min, room_builder.z_max() - spot.z)) < 1.3
			if by_wall and controller._is_free(prop, spot, none) and PlantLayout._clear_of_fixtures(room_builder, spot):
				var score := spot.distance_to(near)
				if score < best_score:
					best_score = score
					best = spot
			z += 0.5
		x += 0.5
	if best == Vector3.INF:
		prop.queue_free()
		if economy:
			var item_id := str(Catalog.by_scene(PROP_SCENES.get(kind, "res://scenes/decor/%s.tscn" % kind)).get("id", ""))
			economy.stock[item_id] = economy.stock_of(item_id) + 1
			economy.stock_changed.emit()
		return
	prop.global_position = best


## A lantern under the free beam spot closest to `near`.
func _hang_prop(near: Vector3) -> void:
	var prop := _new_prop("lantern")
	var none: Array[Node3D] = []
	var best := Vector3.INF
	for spot in PlantLayout.ceiling_spots(room_builder) + [near]:
		var at: Vector3 = controller._snap_ceiling(spot)
		if controller._is_free(prop, at, none) and (best == Vector3.INF or Vector2(at.x - near.x, at.z - near.z).length() < Vector2(best.x - near.x, best.z - near.z).length()):
			best = at
	if best == Vector3.INF:
		prop.queue_free()
		return
	prop.global_position = best


## Front office: the emerald potion and the crystals on the display table,
## the lectern by the windows, a lantern over the entrance.
func _set_out_props_office() -> void:
	if controller == null or room_builder == null:
		return
	if not _on_top_of("potion", "display_table.tscn", Vector3(-0.45, 0, -0.25)):
		_floor_prop("potion", Vector3(room_builder.x_min + 1.0, 0, room_builder.z_min + 1.0))
	if not _on_top_of("crystal", "display_table.tscn", Vector3(0.45, 0, -0.22)):
		_floor_prop("crystal", Vector3(room_builder.x_max() - 1.0, 0, room_builder.z_min + 1.0))
	_floor_prop("lectern", Vector3(room_builder.x_max() - 0.8, 0, room_builder.z_min + room_builder.depth * 0.45), 3)
	var door: Vector3 = room_builder.door.get("inside", Vector3(room_builder.x_min + 1.0, 0, room_builder.z_max() - 1.0))
	_hang_prop(door + Vector3(1.5, 0, -1.0))
	controller.layout_changed.emit()


func _display_table() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("display_table.tscn"):
			return node
	return null


## The bonsai studio along a wall, on the side away from the door (unless
## one already stands in the shop); with no free wall spot, it waits in the
## inventory (_floor_prop).
func _place_bonsai_studio() -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/bonsai_studio.tscn"):
			return
	var door: Vector3 = room_builder.door.get("inside", Vector3(room_builder.x_min, 0, room_builder.z_max()))
	var far := Vector3(room_builder.x_max() - 1.0 if door.x < room_builder.x_min + room_builder.width * 0.5 else room_builder.x_min + 1.0,
		0, room_builder.z_min + room_builder.depth * 0.6)
	_floor_prop("bonsai_studio", far)
	controller.layout_changed.emit()


## A feature's furniture, set up once along a wall near `near` (unless one
## already stands in the shop); with no free spot it waits in the inventory.
func _near_lounge() -> Vector3:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/lounge.tscn"):
			return node.global_position + node.global_basis.x * 1.6
	return Vector3(room_builder.x_min + 1.0, 0, room_builder.z_max() - 1.5)


## A wall piece hung once on the back or left wall, as close to `near` as a
## free spot allows (at eye level); with no free spot it waits in stock.
func _hang_once(kind: String, near: Vector3) -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/%s.tscn" % kind):
			return
	var prop := _new_prop(kind)
	var none: Array[Node3D] = []
	var best := Vector3.INF
	var best_wall := 0
	for wall in [0, 1]:
		var steps := 24
		for k in steps + 1:
			var t := float(k) / steps
			var point: Vector3
			if wall == 0:
				point = Vector3(lerpf(room_builder.x_min + 0.5, room_builder.x_max() - 0.5, t), 1.5, room_builder.z_min)
			else:
				point = Vector3(room_builder.x_min, 1.5, lerpf(room_builder.z_min + 0.5, room_builder.z_max() - 0.5, t))
			var spot: Vector3 = controller._snap_wall_object(prop, point, wall)
			if controller._is_free(prop, spot, none, wall) and (best == Vector3.INF or spot.distance_to(near) < best.distance_to(near)):
				best = spot
				best_wall = wall
	if best == Vector3.INF:
		prop.queue_free()
		if economy:
			economy.stock[kind] = economy.stock_of(kind) + 1
			economy.stock_changed.emit()
		return
	controller._face_wall(prop, best_wall)
	prop.global_position = best
	controller.layout_changed.emit()


func _place_once(kind: String, near: Vector3) -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/%s.tscn" % kind):
			return
	_floor_prop(kind, near)
	controller.layout_changed.emit()


## The Propagation Bar along a wall, on the side of the sunny windows.
func _place_propagation_bar() -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/propagation_bar.tscn"):
			return
	_floor_prop("propagation_bar", Vector3(room_builder.x_min + 1.0, 0, room_builder.z_min + room_builder.depth * 0.35))
	controller.layout_changed.emit()


## Urban Jungle centre: potions and crystals off the display table (to the
## inventory), Monstera and Ficus round it on a woven rug, an oak shelf.
func _jungle_centre() -> void:
	if controller == null or room_builder == null:
		return
	var table := _display_table()
	var centre: Vector3 = table.global_position if table else Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	# The wizarding trinkets on (or right round) the table go back to the stock.
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or node == table:
			continue
		var path: String = node.scene_file_path
		if not WIZARD_DECOR.any(func(k): return path.contains(k)):
			continue
		if Vector2(node.global_position.x - centre.x, node.global_position.z - centre.z).length() > 1.3:
			continue
		var id := str(Catalog.by_scene(path).get("id", ""))
		if economy and id != "":
			economy.stock[id] = economy.stock_of(id) + 1
		node.queue_free()
	# A woven rug under the table, unless one is already there.
	var has_rug := false
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/rug.tscn") and node.global_position.distance_to(centre) < 1.8:
			has_rug = true
	if not has_rug:
		var rug := _new_prop("rug")
		rug.global_position = Vector3(centre.x, 0.0, centre.z)
	# Real Urban Jungle plants round the table (free floor spots).
	var none: Array[Node3D] = []
	var offsets := [Vector3(-1.5, 0, -0.9), Vector3(1.5, 0, -0.9), Vector3(-1.5, 0, 1.0), Vector3(1.5, 0, 1.0)]
	for i in CENTRE_PLANTS.size():
		var item := Catalog.get_item(CENTRE_PLANTS[i])
		if item.is_empty():
			continue
		var plant := (load(str(item.scene)) as PackedScene).instantiate() as Node3D
		var parent: Node = controller.plant_parent if controller.plant_parent else controller
		parent.add_child(plant)
		var placed := false
		for step in [0.0, 0.4, 0.8]:
			var spot: Vector3 = controller._snap_floor_object(plant, centre + offsets[i] * (1.0 + step))
			if controller._is_free(plant, spot, none) and PlantLayout._clear_of_fixtures(room_builder, spot):
				plant.global_position = spot
				placed = true
				break
		if not placed:
			plant.queue_free()
			continue
		RoomState.mark_new(plant)
		# Grown specimens, not seedlings: the centre piece of the shop.
		var state := RoomState.plant(plant)
		state.stage = 2
		state.health = 1.0
		EventBus.object_placed.emit.call_deferred(plant)
	# A light oak and metal shelf against the nearest free wall.
	_floor_prop("urban_shelf", centre + Vector3(0, 0, -3.0))
	controller.layout_changed.emit()


## The six potion bottles: three in a row along the back of the potion
## shelf's top, three on the cauldron's prep counter (the Elite Wizard's
## counter, else the workbench, else the display table). Whatever finds no
## place waits in the inventory.
func _set_out_potion_set() -> void:
	if controller == null or room_builder == null:
		return
	var placed := []
	for i in 3:
		if _on_top_of(POTION_SET[i], "/shelf.tscn", Vector3(-0.45 + i * 0.45, 0, -0.1)):
			placed.append(POTION_SET[i])
	for i in range(3, 6):
		var x := -0.35 + (i - 3) * 0.35
		for counter in ["wizard_station.tscn", "botanist_table.tscn", "display_table.tscn"]:
			var offset := Vector3(x, 0, 0.32) if counter != "display_table.tscn" else Vector3(x, 0, 0.3)
			if _on_top_of(POTION_SET[i], counter, offset):
				placed.append(POTION_SET[i])
				break
	if economy:
		for id in POTION_SET:
			if not placed.has(id):
				economy.stock[id] = economy.stock_of(id) + 1
		economy.stock_changed.emit()
	controller.layout_changed.emit()


## The alchemy corner: the hero cauldron by the Elite Wizard's counter (or
## the back wall), the herb station beside it, the alembic along the wall,
## and the sleeping witch-cat curled up on a rug.
func _set_out_hero_props() -> void:
	if controller == null or room_builder == null:
		return
	var near := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + 1.0)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("wizard_station.tscn"):
			near = node.global_position + Vector3(-1.2, 0, 1.4)
	_floor_prop("hero_copper_cauldron", near)
	_floor_prop("herb_mortar_station", near + Vector3(-1.0, 0, 0.2))
	_floor_prop("alchemical_alembic", Vector3(room_builder.x_max() - 0.6, 0, near.z + 2.5), 3)
	var rug: Node3D = null
	for node in get_tree().get_nodes_in_group("rug"):
		if node is Node3D and node.is_in_group("draggable"):
			rug = node
			break
	var cat := _new_prop("familiar_witch_cat")
	if rug:
		cat.global_position = rug.global_position + Vector3(0.55, 0.06, -0.35)
	else:
		cat.global_position = Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	cat.rotation.y = 0.6
	controller.layout_changed.emit()


## Nursery: a lantern over the centre island, the potion at the island's
## end, the crystals and the lectern by the front glass.
func _set_out_props_nursery() -> void:
	if controller == null or room_builder == null:
		return
	var benches := PlantLayout.nursery_benches(room_builder)
	var island: Dictionary = benches[benches.size() - 1]
	var centre: Vector3 = island.center
	_hang_prop(centre)
	var potion := _new_prop("potion")
	potion.global_position = centre + Vector3(float(island.length) * 0.5 - 0.15, PlantLayout.BACK_TIER, 0)
	_floor_prop("crystal", Vector3(room_builder.x_max() - 1.4, 0, room_builder.z_max() - 0.7))
	_floor_prop("lectern", Vector3(room_builder.x_min + 1.2, 0, room_builder.z_max() - 0.8), 2)
	controller.layout_changed.emit()


## Tidies the room each time it loads, so nothing sits inside something else:
##   - small things left on the floor inside a piece of furniture (potions
##     fallen into a shelf) go up onto its top, or back to the inventory;
##   - two pieces standing in each other (a duplicate dropped on another)
##     keep the first, the other goes back to the inventory;
##   - shelves and bookcases facing the room near a wall are pushed flat
##     against it (with what stands on them), so the walkways stay wide.
## Fixed pieces (the counter, the sofa...) and plants are never moved.
func _tidy_room() -> void:
	if controller == null or room_builder == null or not is_inside_tree():
		return
	var floor_items: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.is_inside_tree() and not node.is_in_group("rug") and not node.is_in_group("wall_mounted") \
				and not node.is_in_group("ceiling_hung") and (node as Node3D).global_position.y < 0.1:
			floor_items.append(node)
	var stored := []
	# Small things inside furniture.
	for item in floor_items:
		if _footprint_area(item) > 0.12 or Catalog.is_plant(item):
			continue
		for holder in floor_items:
			if holder == item or not holder.is_in_group("furniture") or not _rect_of(holder).has_point(Vector2(item.global_position.x, item.global_position.z)):
				continue
			var top := PlantLayout.surface_height(get_world_3d(), item.global_position, holder)
			if top > 0.3 and top < 1.9:
				item.global_position.y = top
			else:
				stored.append(item)
			break
	# Pieces standing in each other.
	for i in floor_items.size():
		var a: Node3D = floor_items[i]
		if stored.has(a) or a.global_position.y > 0.1 or Catalog.is_plant(a):
			continue
		for j in range(i + 1, floor_items.size()):
			var b: Node3D = floor_items[j]
			if stored.has(b) or b.global_position.y > 0.1 or Catalog.is_plant(b) or controller.is_locked(b):
				continue
			var ra := _rect_of(a).grow(-0.05)
			var rb := _rect_of(b).grow(-0.05)
			if ra.intersects(rb) and ra.intersection(rb).get_area() > 0.3 * minf(ra.get_area(), rb.get_area()):
				stored.append(b)
	for node in stored:
		var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
		if economy and id != "":
			economy.stock[id] = economy.stock_of(id) + 1
		node.queue_free()
	if not stored.is_empty() and economy:
		economy.stock_changed.emit()
	# Shelves flat against the nearest wall.
	for node in floor_items:
		if stored.has(node) or not is_instance_valid(node) or controller.is_locked(node):
			continue
		var path: String = node.scene_file_path
		if not (path.ends_with("shelf.tscn") or path.contains("bookcase") or path.contains("bookshelf")):
			continue
		_flat_to_wall(node)
	controller.layout_changed.emit()


func _footprint_area(node: Node3D) -> float:
	var f: Vector2 = node.get_meta("footprint", Vector2(0.5, 0.5))
	return f.x * f.y


func _rect_of(node: Node3D) -> Rect2:
	var f: Vector2 = node.get_meta("footprint", Vector2(0.5, 0.5))
	var size := Vector2(f.y, f.x) if absf(sin(node.global_rotation.y)) > 0.7 else f
	return Rect2(Vector2(node.global_position.x, node.global_position.z) - size * 0.5, size)


## Back against the closest wall (within 1.2 m), front to the room.
func _flat_to_wall(node: Node3D) -> void:
	var f: Vector2 = node.get_meta("footprint", Vector2(0.5, 0.5))
	var p := node.global_position
	var walls := [
		[p.z - room_builder.z_min, Vector3(p.x, 0, room_builder.z_min + f.y * 0.5 + 0.02), 0.0],
		[room_builder.z_max() - p.z, Vector3(p.x, 0, room_builder.z_max() - f.y * 0.5 - 0.02), PI],
		[p.x - room_builder.x_min, Vector3(room_builder.x_min + f.y * 0.5 + 0.02, 0, p.z), PI * 0.5],
		[room_builder.x_max() - p.x, Vector3(room_builder.x_max() - f.y * 0.5 - 0.02, 0, p.z), -PI * 0.5],
	]
	walls.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var best: Array = walls[0]
	if float(best[0]) > 1.2:
		return
	# Only a shelf already facing the room is slid back (what stands on it
	# goes with it); a turned one is left for the player to rearrange.
	if absf(angle_difference(node.rotation.y, float(best[2]))) > 0.2:
		return
	var goal: Vector3 = best[1]
	if goal.distance_to(node.global_position) < 0.03:
		return
	var ignore: Array[Node3D] = [node]
	if not controller._is_free(node, goal, ignore):
		return
	# Carried like a drag: what stands on it rides along, then is put back.
	var on_top: Array[Node3D] = controller._pick_up_on_top(node)
	node.global_position = goal
	for item in on_top:
		if is_instance_valid(item):
			item.reparent(controller.plant_parent if controller.plant_parent else controller)


## The big shop (24 x 18 m) laid out in five clear areas once, with wide
## paved aisles between them (along z = 6 and x = 9):
##   the Mother Tree's square in the middle, the plant alley along the back
##   windows, the alchemy corner (back left), the craft workshops (right,
##   under the gallery) and the welcome area by the front door (counter,
##   sofa, the director's glass office). Each piece goes to the free spot
##   closest to its place, carrying what stands on it.
const XL_ZONES := [
	# The Mother Tree's square.
	["mother_tree", Vector3(9.0, 0, 6.0)],
	# Alchemy & magic, back left.
	["enchant_altar", Vector3(3.0, 0, 2.0)], ["copper_alembic", Vector3(5.5, 0, -1.6)], ["astrolabe", Vector3(0.5, 0, -1.4)],
	["giant_terrarium", Vector3(-1.2, 0, 3.0)],
	# Plant alley along the back windows.
	["display_table", Vector3(13.0, 0, 0.6)],
	# Craft workshops, right side (the gallery above).
	["terrarium_station", Vector3(15.0, 0, 1.6)], ["propagation_bar", Vector3(15.0, 0, 3.9)], ["artisan_potting_bench", Vector3(15.0, 0, 8.6)],
	["craft_table", Vector3(15.0, 0, 11.0)], ["bonsai_studio", Vector3(19.3, 0, 1.8)], ["hybrid_greenhouse", Vector3(19.3, 0, 4.2)],
	["care_station", Vector3(19.3, 0, 7.6)],
	# Welcome area by the front door.
	["desk", Vector3(3.0, 0, 10.4)], ["lounge", Vector3(0.6, 0, 12.6)], ["director_office", Vector3(6.8, 0, 12.8)],
	["tea_cart", Vector3(-1.6, 0, 9.6)], ["cat_basket", Vector3(-1.8, 0, 11.0)],
]


func _xl_zones() -> void:
	if controller == null or room_builder == null:
		return
	var moved := 0
	for entry in XL_ZONES:
		if _move_to(str(entry[0]), entry[1]):
			moved += 1
	# The pond in front of the Mother Tree, two benches facing it.
	for entry in [["botanical_pond", Vector3(9.0, 0, 9.0), 0], ["pond_bench", Vector3(9.0, 0, 11.0), 2], ["pond_bench", Vector3(6.4, 0, 9.0), 1]]:
		if _drop_at(str(entry[0]), entry[1], int(entry[2])):
			moved += 1
	# The bamboo and copper cascade and the living trellis on the plant
	# alley's back wall, the moon-water fountain in the alchemy corner.
	for entry in XL_WALLS:
		if _move_on_wall(str(entry[0]), entry[1], int(entry[2])):
			moved += 1
	print("🗺️ Grande boutique : %d meubles rangés en 5 pôles (place de l'Arbre-Mère, allée des plantes, alchimie, ateliers, accueil)" % moved)
	controller.layout_changed.emit()


## Phase 3 hero plants (tools/blender_hero_plants.py), set out once:
## on each display table, a plain stand-in plant (no 3D model: shapes
## built in code) goes back to the stock and a hero plant takes its spot;
## free table spots get the rest, so every table shows them. Over the
## plant alley (or the middle of a smaller shop), golden pothos vines hang
## from the beams, replacing any plain hanging stand-in.
const HERO_TABLE_PLANTS := ["hero_monstera", "hero_calathea", "hero_lunar_fern"]
const HERO_TABLE_SPOTS := [Vector3(-0.6, 0, 0.0), Vector3(0.0, 0, 0.15), Vector3(0.6, 0, 0.0)]


func _hero_plants() -> void:
	if controller == null or room_builder == null or not is_inside_tree():
		return
	var placed := 0
	var k := 0
	for table in get_tree().get_nodes_in_group("draggable"):
		if not (table is Node3D) or not table.scene_file_path.ends_with("display_table.tscn"):
			continue
		var rect := _rect_of(table).grow(0.05)
		# Plain stand-ins on this table: swapped for hero plants.
		var spots: Array[Vector3] = []
		for node in get_tree().get_nodes_in_group("draggable"):
			if not (node is Node3D) or node == table or node.global_position.y < 0.3:
				continue
			if not rect.has_point(Vector2(node.global_position.x, node.global_position.z)):
				continue
			if Catalog.is_plant(node) and not node.has_node("Model"):
				spots.append(node.global_position)
				var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
				if economy and id != "":
					economy.stock[id] = economy.stock_of(id) + 1
				node.queue_free()
		# And the free spots of the table top.
		for offset in HERO_TABLE_SPOTS:
			var at: Vector3 = (table as Node3D).global_transform * offset
			var top := PlantLayout.surface_height(get_world_3d(), at, table)
			if top > 0.3 and top < 1.4 and _top_is_free(Vector3(at.x, top, at.z), table):
				spots.append(Vector3(at.x, top, at.z))
		for spot in spots.slice(0, 3):
			var prop := _new_prop(HERO_TABLE_PLANTS[k % HERO_TABLE_PLANTS.size()])
			prop.global_position = spot
			prop.rotation.y = randf() * TAU
			k += 1
			placed += 1
	# Golden pothos on the beams.
	var hung := 0
	for node in get_tree().get_nodes_in_group("ceiling_hung"):
		if node is Node3D and not node.has_node("Model") and not node.is_in_group("canopy_shelf") and Catalog.by_scene(node.scene_file_path).get("category", "") == "plant":
			var at: Vector3 = node.global_position
			node.queue_free()
			_new_prop("hanging_pothos_vine").global_position = at
			hung += 1
	var centre := Vector3(13.0, 0, 1.5) if float(room_builder.width) >= 24.0 else Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.35)
	for offset in [Vector3(-2.0, 0, 0), Vector3(0, 0, 0), Vector3(2.0, 0, 0), Vector3(-1.0, 0, 1.5), Vector3(1.0, 0, 1.5)]:
		if hung >= 3:
			break
		var spot: Vector3 = controller._snap_ceiling(centre + offset)
		if _ceiling_is_free(spot):
			_new_prop("hanging_pothos_vine").global_position = spot
			hung += 1
	print("🌿 Plantes vedettes : %d sur les tables, %d pothos suspendus aux poutres" % [placed, hung])
	controller.layout_changed.emit()


## Phase 4 storytelling props (tools/blender_greenhouse_arch.py): on every
## potting and alchemy table of the zone, a free spot of its top gets an open
## leather-bound botanical journal, a stack of terracotta pots or a coiled
## hose with its brass nozzle, in turn. A zone with no such table is tried
## again on the next visit.
const STORY_PROPS := ["botanical_journal", "terracotta_pot_stack", "brass_hose_coil"]
const STORY_TABLES := ["potting_table.tscn", "artisan_potting_bench.tscn", "craft_table.tscn", "herb_mortar_station.tscn", "botanist_table.tscn"]
const STORY_SPOTS := [Vector3(-0.42, 0, 0.12), Vector3(0.42, 0, 0.1), Vector3(0.0, 0, 0.14), Vector3(-0.42, 0, -0.1), Vector3(0.42, 0, -0.12)]


func _story_props(zone_id: String) -> void:
	if controller == null or not is_inside_tree() or room_save == null or room_save.current_zone != zone_id:
		story_props_zones.erase(zone_id)
		return
	var placed := 0
	for table in get_tree().get_nodes_in_group("draggable"):
		if not (table is Node3D) or table.is_queued_for_deletion():
			continue
		var is_table := false
		for suffix in STORY_TABLES:
			is_table = is_table or table.scene_file_path.ends_with(suffix)
		if not is_table:
			continue
		for offset in STORY_SPOTS:
			var at: Vector3 = (table as Node3D).global_transform * offset
			var top := PlantLayout.surface_height(get_world_3d(), at, table)
			if top > 0.3 and top < 1.4 and _top_is_free(Vector3(at.x, top, at.z), table):
				var prop := _new_prop(STORY_PROPS[placed % STORY_PROPS.size()])
				prop.global_position = Vector3(at.x, top, at.z)
				prop.rotation.y = (table as Node3D).rotation.y + randf_range(-0.4, 0.4)
				placed += 1
				break
	if placed == 0:
		story_props_zones.erase(zone_id)
		return
	print("📓 Accessoires d'histoire : %d sur les tables de rempotage et d'alchimie" % placed)
	controller.layout_changed.emit()


## No other piece already standing at this spot on a table top.
func _top_is_free(spot: Vector3, table: Node3D) -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node != table and absf(node.global_position.y - spot.y) < 0.3 				and Vector2(node.global_position.x - spot.x, node.global_position.z - spot.z).length() < 0.32:
			return false
	return true


## Wall pieces of the big shop: [id, near, wall (0 back, 1 left)].
const XL_WALLS := [
	["water_cascade", Vector3(11.2, 1.5, -3.0), 0], ["vine_trellis", Vector3(14.6, 1.0, -3.0), 0],
	["moon_fountain", Vector3(-3.0, 1.0, 1.2), 1],
]


## A new piece set on the floor at the free spot closest to `target`.
func _drop_at(kind: String, target: Vector3, turns := 0) -> bool:
	if not ResourceLoader.exists(str(Catalog.get_item(kind).get("scene", ""))):
		return false
	var prop := _new_prop(kind)
	prop.set_meta("turns", turns)
	RoomState.apply_rotation(prop)
	prop.global_position = Vector3(room_builder.x_min - 5.0, 0, room_builder.z_min - 5.0)
	if _spiral_to(prop, target, [prop] as Array[Node3D], [] as Array[Node3D]):
		return true
	prop.queue_free()
	if economy:
		economy.stock[kind] = economy.stock_of(kind) + 1
		economy.stock_changed.emit()
	return false


## The first wall piece `kind` moved along its wall to the free spot
## closest to `near`.
func _move_on_wall(kind: String, near: Vector3, wall: int) -> bool:
	var prop: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/%s.tscn" % kind):
			prop = node
			break
	if prop == null:
		return false
	var ignore: Array[Node3D] = [prop]
	var best := Vector3.INF
	for k in 21:
		var along := (k - 10) * 0.4
		var point := near + (Vector3(along, 0, 0) if wall == 0 else Vector3(0, 0, along))
		var spot: Vector3 = controller._snap_wall_object(prop, point, wall)
		if controller._is_free(prop, spot, ignore, wall) and (best == Vector3.INF or spot.distance_to(near) < best.distance_to(near)):
			best = spot
	if best == Vector3.INF:
		return false
	controller._face_wall(prop, wall)
	prop.global_position = best
	_off_the_door(kind)
	return true


## Moves the first `kind` found to the free spot closest to `target`, with
## whatever stands on top of it.
func _move_to(kind: String, target: Vector3) -> bool:
	var node: Node3D = null
	for candidate in get_tree().get_nodes_in_group("draggable"):
		if candidate is Node3D and (str(Catalog.by_scene(candidate.scene_file_path).get("id", "")) == kind or candidate.scene_file_path.ends_with("/%s.tscn" % kind)):
			node = candidate
			break
	if node == null:
		return false
	var rect := _rect_of(node).grow(0.05)
	var riders: Array[Node3D] = []
	for other in get_tree().get_nodes_in_group("draggable"):
		if other is Node3D and other != node and (other as Node3D).global_position.y > 0.2 				and rect.has_point(Vector2(other.global_position.x, other.global_position.z)) and not other.is_in_group("ceiling_hung") and not other.is_in_group("wall_mounted"):
			riders.append(other)
	var ignore: Array[Node3D] = [node]
	ignore.append_array(riders)
	return _spiral_to(node, target, ignore, riders)


## `node` (and its riders) to the free spot closest to `target`, searched
## in rings of half a metre, clear of the room's own fixtures.
func _spiral_to(node: Node3D, target: Vector3, ignore: Array[Node3D], riders: Array[Node3D]) -> bool:
	for r in range(0, 10):
		for k in range(maxi(1, r * 8)):
			var a := TAU * k / maxf(1.0, r * 8.0)
			var at: Vector3 = controller._snap_floor_object(node, target + Vector3(cos(a), 0, sin(a)) * r * 0.5)
			if controller._is_free(node, at, ignore) and PlantLayout._clear_of_fixtures(room_builder, at):
				var shift := at - node.global_position
				node.global_position = at
				for rider in riders:
					rider.global_position += Vector3(shift.x, 0, shift.z)
				return true
	return false


## Four brass lanterns hung from the beams over the middle of the shop,
## glowing warm gold.
func _hang_brass_lanterns() -> void:
	if controller == null or room_builder == null:
		return
	var centre := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	var hung := 0
	for offset in [Vector3(-2.5, 0, -2.5), Vector3(2.5, 0, -2.5), Vector3(-2.5, 0, 2.5), Vector3(2.5, 0, 2.5), Vector3(0, 0, -4.0), Vector3(0, 0, 4.0)]:
		if hung >= 4:
			break
		var spot: Vector3 = controller._snap_ceiling(centre + offset)
		if not _ceiling_is_free(spot):
			continue
		_new_prop("brass_hanging_lantern").global_position = spot
		hung += 1
	print("🏮 %d lanternes en laiton suspendues" % hung)
	controller.layout_changed.emit()


## The Mother Tree in the heart of the shop: the free spot closest to the
## middle of the room (it is fixed, like the counter).
func _place_mother_tree() -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/mother_tree.tscn"):
			return
	var tree := _new_prop("mother_tree")
	var centre := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	var ignore: Array[Node3D] = [tree]
	var best := Vector3.INF
	for r in range(0, 12):
		for k in range(maxi(1, r * 6)):
			var a := TAU * k / maxf(1.0, r * 6.0)
			var at: Vector3 = controller._snap_floor_object(tree, centre + Vector3(cos(a), 0, sin(a)) * r * 0.5)
			if controller._is_free(tree, at, ignore):
				best = at
				break
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		tree.queue_free()
		return
	tree.global_position = best
	print("🌳 Arbre-Mère placé en ", best)
	controller.layout_changed.emit()


## The Enchantment Altar takes the old grimoire lectern's place (the lectern
## goes back to the inventory), or stands in the middle of the shop's back
## half, where it is seen on entering.
func _place_altar() -> void:
	if controller == null or room_builder == null:
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/enchant_altar.tscn"):
			return
	var lectern: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/spell_lectern.tscn"):
			lectern = node
	if lectern:
		lectern.queue_free()
		if economy:
			economy.stock["spell_lectern"] = economy.stock_of("spell_lectern") + 1
			economy.stock_changed.emit()
	# In the open, in the middle of the shop's back half, facing the door
	# side: the first thing seen on entering.
	var altar := _new_prop("enchant_altar")
	var centre := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.3)
	var ignore: Array[Node3D] = [altar]
	var best := Vector3.INF
	for r in range(0, 9):
		for k in range(maxi(1, r * 6)):
			var a := TAU * k / maxf(1.0, r * 6.0)
			var at: Vector3 = controller._snap_floor_object(altar, centre + Vector3(cos(a), 0, sin(a)) * r * 0.5)
			if controller._is_free(altar, at, ignore) and CustomerWaypoints.of(get_tree()) != null:
				best = at
				break
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		altar.queue_free()
		_place_once("enchant_altar", centre)
	else:
		altar.global_position = best
	controller.layout_changed.emit()


## The stations and star plants built earlier that were only in the
## catalogue: set out once so they are seen (the alembic, the astrolabe and
## the moon dial, the giant terrarium, the bamboo water cascade, the vine
## trellis, the moon-water fountain, the three singing plants and the star
## plants). With no free spot left, a piece waits in the inventory.
func _place_showcase() -> void:
	if controller == null or room_builder == null:
		return
	var w: float = room_builder.width
	var dp: float = room_builder.depth
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	for entry in [["copper_alembic", Vector3(x0 + w * 0.7, 0, z0 + 0.8)], ["astrolabe", Vector3(x0 + w * 0.85, 0, z0 + dp * 0.25)],
			["giant_terrarium", Vector3(x0 + w * 0.5, 0, z0 + dp * 0.7)]]:
		_place_once(entry[0], entry[1])
	for entry in [["moon_fountain", Vector3(x0, 1.0, z0 + dp * 0.45)], ["moon_dial", Vector3(x0 + w * 0.75, 1.6, z0)],
			["vine_trellis", Vector3(x0 + w * 0.55, 1.0, z0)], ["water_cascade", Vector3(x0 + w * 0.35, 1.5, z0)]]:
		_hang_once(entry[0], entry[1])
		_off_the_door(entry[0])
	for entry in [["crystal_bellflower", Vector3(x0 + w * 0.3, 0, z0 + dp * 0.4)], ["flute_bamboo", Vector3(x0 + w * 0.6, 0, z0 + dp * 0.4)],
			["harp_flower", Vector3(x0 + w * 0.45, 0, z0 + dp * 0.55)], ["star_fern", Vector3(x0 + w * 0.8, 0, z0 + dp * 0.6)],
			["crystal_tree", Vector3(x0 + w * 0.2, 0, z0 + dp * 0.65)]]:
		_place_once(entry[0], entry[1])
	controller.layout_changed.emit()


## A wall piece hung over the back-room door slides along the wall, clear
## of the door frame (tried both ways, then back to stock).
func _off_the_door(kind: String) -> void:
	var doors := get_tree().current_scene.find_children("RoomDoor*", "", true, false) + get_tree().current_scene.find_children("Interact_Door*", "", true, false)
	if doors.is_empty():
		return
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not node.scene_file_path.ends_with("/%s.tscn" % kind):
			continue
		var prop := node as Node3D
		var near_door := false
		for door in doors:
			if not (door is Node3D):
				continue
			# A door area may sit at the origin with its shape moved to the wall.
			var at: Vector3 = door.global_position
			if door is MeshInstance3D:
				at = (door as MeshInstance3D).global_transform * (door as MeshInstance3D).get_aabb().get_center()
			if Vector2(prop.global_position.x - at.x, prop.global_position.z - at.z).length() <= 1.3:
				near_door = true
		if not near_door:
			return
		var none: Array[Node3D] = [prop]
		for shift in [1.6, -1.6, 2.4, -2.4]:
			var at: Vector3 = prop.global_position + (Vector3(shift, 0, 0) if absf(prop.global_position.z - room_builder.z_min) < 0.2 else Vector3(0, 0, shift))
			if controller._is_free(prop, at, none, 0 if absf(prop.global_position.z - room_builder.z_min) < 0.2 else 1):
				prop.global_position = at
				return
		prop.queue_free()
		if economy:
			economy.stock[kind] = economy.stock_of(kind) + 1
			economy.stock_changed.emit()


## Magic: the Grimoire of Enchantments near the centre of the shop, and the
## three resonance geodes among the plants by the walls.
func _place_magic() -> void:
	if controller == null or room_builder == null:
		return
	var centre := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	# The Enchantment Altar (_place_altar) now holds the grimoire's charms.
	var spots := [Vector3(room_builder.x_min + 0.8, 0, room_builder.z_min + room_builder.depth * 0.3),
		Vector3(room_builder.x_max() - 0.8, 0, room_builder.z_min + room_builder.depth * 0.3),
		Vector3(centre.x, 0, room_builder.z_min + 0.8)]
	# The geodes are table pieces: on the display table among the plants, the
	# third on a shelf; on the floor by a wall only when there is no room.
	var kinds := ["resonance_geode_amethyst", "resonance_geode_citrine", "resonance_geode_emerald"]
	var tops := [["display_table.tscn", Vector3(-0.6, 0, -0.2)], ["display_table.tscn", Vector3(0.6, 0, -0.2)], ["/shelf.tscn", Vector3(-0.35, 0, -0.05)]]
	for i in kinds.size():
		if not _on_top_of(kinds[i], str(tops[i][0]), tops[i][1]):
			_place_once(kinds[i], spots[i])
	controller.layout_changed.emit()


## Prestige: the terrarium trophy by the counter, the honour plaques on
## the wall behind it.
func _place_prestige() -> void:
	if controller == null or room_builder == null:
		return
	var desk := Vector3(room_builder.x_min + 2.5, 0, room_builder.z_min + 1.5)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node.global_position
	if not _on_top_of("prestige_terrarium", "/desk.tscn", Vector3(-0.55, 0, -0.15)):
		_place_once("prestige_terrarium", desk + Vector3(-1.2, 0, 0))
	# Behind the counter, but clear of the office door in the back wall.
	var along := desk.x - 2.4
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/room_door.tscn") and absf(node.global_position.x - along) < 1.4:
			along = node.global_position.x - 1.6
	_hang_once("honor_plaques", Vector3(along, 1.5, room_builder.z_min))
	# Hung high, above the shelves and cabinets along that wall.
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/honor_plaques.tscn"):
			node.global_position.y = 2.05
	controller.layout_changed.emit()


## Cozy lighting: two rattan pendants over the counter area, an amber
## lantern on the display table (or by the lounge) and fairy lights on a shelf.
func _place_cozy_lights() -> void:
	if controller == null or room_builder == null:
		return
	var desk := Vector3(room_builder.x_min + 2.5, 0, room_builder.z_min + 1.5)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			desk = node.global_position
	var hung := 0
	for offset in [Vector3(0, 0, 1.0), Vector3(1.5, 0, 1.0), Vector3(-1.5, 0, 1.0), Vector3(0, 0, 2.2), Vector3(1.5, 0, 2.2)]:
		var spot: Vector3 = controller._snap_ceiling(desk + offset)
		if hung < 2 and _ceiling_is_free(spot):
			_new_prop("rattan_pendant").global_position = spot
			hung += 1
	if not _on_top_of("amber_lantern", "display_table.tscn", Vector3(0.0, 0, 0.3)):
		_floor_prop("amber_lantern", _near_lounge() + Vector3(0.6, 0, -0.8))
	if not _on_top_of("shelf_fairy_lights", "/shelf.tscn", Vector3(0.3, 0, -0.05)):
		_on_top_of("shelf_fairy_lights", "urban_shelf.tscn", Vector3(0.0, 0, 0.0))
	controller.layout_changed.emit()


## The field guide's lectern beside the reception counter.
func _place_guide() -> void:
	if controller == null or room_builder == null:
		return
	var near := Vector3(room_builder.x_min + 2.5, 0, room_builder.z_min + 1.5)
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			near = node.global_position + node.global_basis.x * 1.3
	_place_once("field_guide_lectern", near)


## The Vertical Jungle canopy: the hanging shelf and the three trailing
## plants under the beams nearest the lounge, over the customers' heads.
func _hang_canopy() -> void:
	if controller == null or room_builder == null:
		return
	var near := _near_lounge()
	var kinds := ["canopy_shelf", "hanging_hearts", "hanging_boston_fern", "hanging_ivy"]
	var offsets := [Vector3(0, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2), Vector3(0, 0, 2.4), Vector3(0, 0, -2.4), Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0),
		Vector3(1.5, 0, 1.2), Vector3(-1.5, 0, 1.2), Vector3(1.5, 0, -1.2)]
	for kind in kinds:
		var exists := false
		for node in get_tree().get_nodes_in_group("canopy"):
			if node is Node3D and node.scene_file_path.ends_with("/%s.tscn" % kind):
				exists = true
		if exists:
			continue
		for offset in offsets:
			var spot: Vector3 = controller._snap_ceiling(near + offset)
			if not _ceiling_is_free(spot):
				continue
			var prop := _new_prop(kind)
			prop.global_position = spot
			break
	controller.layout_changed.emit()


## No hanging plant already under the beam there.
func _ceiling_is_free(spot: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("ceiling_hung"):
		if node is Node3D and Vector2(node.global_position.x - spot.x, node.global_position.z - spot.z).length() < 0.9:
			return false
	return true


## Succulents and glowing miniature herbs neatly lined up on the reception
## counter and the display table.
func _tabletop_greens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var points := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if not node is Node3D:
			continue
		var path: String = node.scene_file_path
		var offsets := []
		if path.ends_with("/desk.tscn"):
			offsets = [Vector3(0.35, 0, 0.22), Vector3(0.5, 0, 0.22), Vector3(0.65, 0, 0.22)]
		elif path.ends_with("display_table.tscn"):
			offsets = [Vector3(-0.78, 0, 0.3), Vector3(-0.78, 0, 0.15), Vector3(0.78, 0, 0.3), Vector3(0.78, 0, 0.15)]
		for offset in offsets:
			var at: Vector3 = node.global_transform * offset
			var top := PlantLayout.surface_height(get_world_3d(), at, node)
			if top > 0.4 and top < 1.3:
				points.append(Vector3(at.x, top, at.z))
	var greens := Node3D.new()
	greens.name = "TabletopGreens"
	add_child(greens)
	PlantLayout.mini_garden(greens, points, rng)


## The potion vitrine where freshly bottled potions are shown.
func _build_vitrine() -> void:
	var vitrine := preload("res://scripts/objects/potion_vitrine.gd").new()
	vitrine.name = "PotionVitrine"
	vitrine.room_builder = room_builder
	add_child(vitrine)


## No furniture or plant within a metre of this spot.
func _floor_is_free(spot: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Vector2(node.global_position.x - spot.x, node.global_position.z - spot.z).length() < 1.0:
			return false
	return true


## Two brass sconces on the back wall, each with a small warm light.
func _build_sconces() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.68, 0.36)
	brass.metallic = 0.9
	brass.roughness = 0.3
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(1.0, 0.93, 0.8)
	shade.emission_enabled = true
	shade.emission = GOLD
	shade.emission_energy_multiplier = 1.6
	for t in [1.0 - 2.0 / room_builder.width, 1.0 - 0.9 / room_builder.width]:
		var at := Vector3(room_builder.x_min + room_builder.width * t, 2.05, room_builder.z_min + 0.08)
		var plate := MeshInstance3D.new()
		var plate_mesh := CylinderMesh.new()
		plate_mesh.top_radius = 0.06
		plate_mesh.bottom_radius = 0.06
		plate_mesh.height = 0.02
		plate.mesh = plate_mesh
		plate.material_override = brass
		plate.rotation.x = PI * 0.5
		plate.position = at
		add_child(plate)
		var arm := MeshInstance3D.new()
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(0.02, 0.02, 0.16)
		arm.mesh = arm_mesh
		arm.material_override = brass
		arm.position = at + Vector3(0, 0, 0.08)
		add_child(arm)
		var cup := MeshInstance3D.new()
		var cup_mesh := CylinderMesh.new()
		cup_mesh.top_radius = 0.09
		cup_mesh.bottom_radius = 0.05
		cup_mesh.height = 0.14
		cup.mesh = cup_mesh
		cup.material_override = shade
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cup.position = at + Vector3(0, 0.07, 0.17)
		add_child(cup)
		var light := OmniLight3D.new()
		light.light_color = GOLD
		light.light_energy = 0.8
		light.omni_range = 2.6
		light.omni_attenuation = 1.3
		light.shadow_enabled = false
		light.position = at + Vector3(0, 0.1, 0.3)
		add_child(light)

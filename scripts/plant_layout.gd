class_name PlantLayout
## Where the plants of the two closed rooms belong.
##   front office  big plants (monstera, fern, palm, bamboo...) flank the
##                 entrance door and the windows, hanging plants go under the
##                 ceiling beams beside the windows, small ones (cacti,
##                 orchids, bonsai) on the reception counter and the display
##                 table; the magical plants move to the nursery. The middle
##                 of the room stays free for the customers, Bernard and Inès.
##   nursery       tiered wooden potting benches along the back and right
##                 walls and a centre island, one species each (Neon
##                 Flytraps, Moonflowers, Crystal Mushrooms, Floating Herbs)
##                 with its sign; each species stands in neat rows on its
##                 bench (a few seedlings are offered so no bench is empty).
## ShopLayout tidies each room once per save (arrange_office,
## arrange_nursery); RoomDressing draws the benches (build_benches). Every
## plant stays a normal plant: click to care for it, drag to move it.

const SPECIES := ["neon_flytrap", "moon_flower", "crystal_mushroom", "volatile_herb"]
const SMALL := ["cactus", "mini_cactus", "orchid", "bonsai"]
## Each species bench gets at least this many plants.
const SEEDLINGS := 3
const FRONT_TIER := 0.6
const BACK_TIER := 0.92
const SIGN_COLORS := {"neon_flytrap": Color(0.55, 1.0, 0.45), "moon_flower": Color(0.85, 0.88, 1.0),
	"crystal_mushroom": Color(0.5, 0.9, 1.0), "volatile_herb": Color(1.0, 0.85, 0.45)}


static func _id(node: Node) -> String:
	return str(Catalog.by_scene(node.scene_file_path).get("id", ""))


# ---------------------------------------------------------------- office ----

## Floor spots that frame the entrance door and the windows, best first.
static func frame_spots(builder: Node3D) -> Array:
	var spots := []
	var x0: float = builder.x_min
	var z0: float = builder.z_min
	var x1: float = builder.x_max()
	var z1: float = builder.z_max()
	var door_along := INF
	if not builder.door.is_empty():
		door_along = float(builder.door.along)
		for side in [-1.0, 1.0]:
			var z: float = door_along + side * 1.2
			if z > z0 + 0.5 and z < z1 - 0.5:
				spots.append(Vector3(x0 + 0.5, 0, z))
			else:
				# No room on that side: the corner of the next wall.
				spots.append(Vector3(x0 + 1.6, 0, z1 - 0.5 if side > 0.0 else z0 + 0.5))
	for window in builder.windows:
		var wall := int(window.wall)
		for side in [-1.0, 1.0]:
			var along: float = float(window.along) + side * (float(window.size.x) * 0.5 + 0.45)
			var lo: float = (x0 if wall % 2 == 0 else z0) + 0.5
			var hi: float = (x1 if wall % 2 == 0 else z1) - 0.5
			if along < lo or along > hi or _in_window(builder, wall, along):
				continue
			if wall == 1 and absf(along - door_along) < 1.2:
				continue
			spots.append(RoomDressing._on_wall(builder, wall, along, 0.0, 0.5))
	return spots


static func _in_window(builder: Node3D, wall: int, along: float) -> bool:
	for window in builder.windows:
		if int(window.wall) == wall and absf(float(window.along) - along) < float(window.size.x) * 0.5 + 0.25:
			return true
	return false


## Beam spots for hanging plants: in front of the side windows first, then
## along the back and front walls. Never over the middle of the room.
static func ceiling_spots(builder: Node3D) -> Array:
	var spots := []
	var xs: Array = builder.beam_xs.duplicate()
	if xs.is_empty():
		return spots
	xs.sort()
	var z0: float = builder.z_min
	var z1: float = builder.z_max()
	for window in builder.windows:
		if int(window.wall) == 1:
			spots.append(Vector3(xs[0], 0, float(window.along)))
		elif int(window.wall) == 3:
			spots.append(Vector3(xs[xs.size() - 1], 0, float(window.along)))
	for x in xs:
		spots.append(Vector3(x, 0, z0 + 0.8))
		spots.append(Vector3(x, 0, z1 - 0.8))
	return spots


## Is this floor spot clear of the doors and the owl's perch?
static func _clear_of_fixtures(builder: Node3D, at: Vector3) -> bool:
	if not builder.door.is_empty():
		var inside: Vector3 = builder.door.inside
		if Vector2(at.x - inside.x, at.z - inside.z).length() < 0.8:
			return false
	for fixture_name in ["RoomDoor", "OwlPerch"]:
		var fixture := builder.find_child(fixture_name, true, false) as Node3D
		if fixture and Vector2(at.x - fixture.global_position.x, at.z - fixture.global_position.z).length() < 1.0:
			return false
	return true


## Tops of the reception counter and the display table where a small pot
## fits: [Vector3...]. Found with a ray on the furniture's collision.
static func table_spots(tree: SceneTree, world: World3D) -> Array:
	var spots := []
	for node in tree.get_nodes_in_group("draggable"):
		if not node is Node3D:
			continue
		var path: String = node.scene_file_path
		var offsets := []
		if path.ends_with("/desk.tscn"):
			offsets = [Vector3(-0.55, 0, 0.18), Vector3(-0.3, 0, 0.18), Vector3(0.55, 0, 0.18)]
		elif path.ends_with("display_table.tscn"):
			offsets = [Vector3(-0.7, 0, 0.25), Vector3(0.7, 0, 0.25), Vector3(-0.7, 0, -0.25), Vector3(0.7, 0, -0.25)]
		for offset in offsets:
			var at: Vector3 = node.global_transform * offset
			var top := surface_height(world, at, node)
			if top > 0.4 and top < 1.3:
				spots.append(Vector3(at.x, top, at.z))
	return spots


## Height of `node`'s collision top at this spot (or -1).
static func surface_height(world: World3D, at: Vector3, node: Node) -> float:
	if world == null:
		return -1.0
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, 3.0, at.z), Vector3(at.x, 0.05, at.z), 0xFFFFFFFF)
	var space := world.direct_space_state
	for attempt in 4:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return -1.0
		if hit.collider == node:
			return float(hit.position.y)
		var skip: Array[RID] = query.exclude
		skip.append(hit.rid)
		query.exclude = skip
	return -1.0


## Tidies the front office (once per save): see the class description.
static func arrange_office(layout: Node) -> void:
	var builder: Node3D = layout.room_builder
	var controller: Node3D = layout.controller
	if builder == null or controller == null:
		return
	var tree := layout.get_tree()
	var big := []
	var hanging := []
	var small := []
	var magic := []
	for node in tree.get_nodes_in_group("draggable"):
		if not node is Node3D or not Catalog.is_plant(node):
			continue
		var id := _id(node)
		if SPECIES.has(id):
			magic.append(node)
		elif node.is_in_group("ceiling_hung"):
			hanging.append(node)
		elif SMALL.has(id):
			small.append(node)
		else:
			big.append(node)
	for plant in magic:
		send_to_nursery(layout.room_save, plant)
	var none: Array[Node3D] = []
	var spots := frame_spots(builder)
	for plant in big:
		for spot in spots.duplicate():
			var at: Vector3 = controller._snap_floor_object(plant, spot)
			if controller._is_free(plant, at, none) and _clear_of_fixtures(builder, at):
				plant.global_position = at
				spots.erase(spot)
				break
	var hooks := ceiling_spots(builder)
	for plant in hanging:
		for hook in hooks.duplicate():
			var at: Vector3 = controller._snap_ceiling(hook)
			if controller._is_free(plant, at, none):
				plant.global_position = at
				hooks.erase(hook)
				break
	var tops := table_spots(tree, layout.get_world_3d())
	for i in mini(small.size(), tops.size()):
		small[i].global_position = tops[i]
	controller.layout_changed.emit()


## Moves a plant from the room shown now into the nursery's saved contents
## (the nursery is not loaded); it finds its bench there.
static func send_to_nursery(room_save: Node, plant: Node3D) -> void:
	if room_save == null:
		return
	var nursery := ""
	for zone_id in room_save.zone_order:
		if str(room_save.zone_info(zone_id).get("role", "")) == "nursery":
			nursery = zone_id
			break
	if nursery == "" or nursery == room_save.current_zone:
		return
	var zone: Dictionary = room_save.zones.get(nursery, room_save._default_zone(nursery))
	room_save.zones[nursery] = zone
	if not zone.get("objects") is Array:
		zone["objects"] = []
	var entry := RoomState.capture(plant)
	# Along the front glass until the nursery's benches take it.
	var room: Dictionary = zone.get("room", {}) if zone.get("room") is Dictionary else {}
	var depth := float(room.get("depth", 8.0))
	entry["position"] = [-2.2 + (zone.objects.size() % 8) * 0.9, 0.0, -3.0 + depth - 0.6]
	zone.objects.append(entry)
	plant.get_parent().remove_child(plant)
	plant.queue_free()


# --------------------------------------------------------------- nursery ----

## The four species benches: [{"species", "center", "yaw", "length",
## "island", "slots": [Vector3...]}], in the room's coordinates.
static func nursery_benches(builder: Node3D) -> Array:
	var x0: float = builder.x_min
	var z0: float = builder.z_min
	var x1: float = builder.x_max()
	var z1: float = builder.z_max()
	var benches := []
	# Back wall: two benches side by side.
	var from := x0 + 1.0
	var to := x1 - 0.4
	var length := minf(4.0, (to - from - 0.8) * 0.5)
	benches.append(_bench(SPECIES[0], Vector3(from + length * 0.5, 0, z0 + 0.4), 0.0, length, false))
	benches.append(_bench(SPECIES[1], Vector3(to - length * 0.5, 0, z0 + 0.4), 0.0, length, false))
	# Right wall.
	var right_from := z0 + 1.3
	var right_to := z1 - 1.4
	var right_length := minf(4.0, right_to - right_from)
	benches.append(_bench(SPECIES[2], Vector3(x1 - 0.4, 0, (right_from + right_to) * 0.5), -PI * 0.5, right_length, false))
	# Centre island.
	var island_length := minf(3.4, builder.width * 0.34)
	benches.append(_bench(SPECIES[3], Vector3(x0 + builder.width * 0.42, 0, z0 + builder.depth * 0.56), 0.0, island_length, true))
	return benches


static func _bench(species: String, center: Vector3, yaw: float, length: float, island: bool) -> Dictionary:
	var basis := Basis(Vector3.UP, yaw)
	var count := maxi(2, int(length / 1.05))
	var rows := [Vector2(FRONT_TIER, 0.17), Vector2(BACK_TIER, -0.17)]
	if island:
		rows = [Vector2(FRONT_TIER, 0.36), Vector2(BACK_TIER, 0.0), Vector2(FRONT_TIER, -0.36)]
	var slots := []
	for row in rows:
		for i in count:
			var x := -length * 0.5 + length * (i + 0.5) / count
			slots.append(center + basis * Vector3(x, row.x, row.y))
	return {"species": species, "center": center, "yaw": yaw, "length": length, "island": island, "slots": slots}


## Draws the benches (decoration: no collision, so plants on them stay
## clickable). Called by RoomDressing for the nursery.
static func build_benches(builder: Node3D, root: Node3D, rng: RandomNumberGenerator) -> void:
	var wood := RoomDressing._mat(Color(0.56, 0.38, 0.22), 0.8)
	var dark := RoomDressing._mat(Color(0.36, 0.23, 0.13), 0.8)
	var plank := RoomDressing._mat(Color(0.82, 0.68, 0.48), 0.85)
	var pot := CylinderMesh.new()
	pot.top_radius = 0.06
	pot.bottom_radius = 0.045
	pot.height = 0.11
	pot.radial_segments = 8
	for bench in nursery_benches(builder):
		var length: float = bench.length
		var node := Node3D.new()
		node.name = "Bench_" + str(bench.species)
		node.position = bench.center
		node.rotation.y = bench.yaw
		root.add_child(node)
		var legs_x := [-length * 0.5 + 0.05, length * 0.5 - 0.05]
		if length > 2.6:
			legs_x.append(0.0)
		var tiers := []
		if bench.island:
			tiers = [[FRONT_TIER, 0.36, 0.3], [BACK_TIER, 0.0, 0.38], [FRONT_TIER, -0.36, 0.3]]
		else:
			tiers = [[FRONT_TIER, 0.17, 0.36], [BACK_TIER, -0.17, 0.34]]
		for tier in tiers:
			var h: float = tier[0]
			var z: float = tier[1]
			RoomDressing._box(node, Vector3(length, 0.05, tier[2]), Vector3(0, h - 0.025, z), wood)
			RoomDressing._box(node, Vector3(length, 0.08, 0.025), Vector3(0, h - 0.08, z + float(tier[2]) * 0.5), dark)
			for x in legs_x:
				RoomDressing._box(node, Vector3(0.05, h - 0.05, 0.05), Vector3(x, (h - 0.05) * 0.5, z), dark)
		# A low shelf with a row of little seedling pots (one MultiMesh).
		var depth: float = 0.9 if bench.island else 0.6
		RoomDressing._box(node, Vector3(length - 0.1, 0.03, depth), Vector3(0, 0.16, 0.0 if bench.island else -0.02), plank)
		var pots := []
		var x := -length * 0.5 + 0.2
		while x < length * 0.5 - 0.15:
			pots.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.85, 1.1)), Vector3(x, 0.23, rng.randf_range(-0.12, 0.12))))
			x += rng.randf_range(0.18, 0.26)
		RoomDressing._many(node, pot, pots, [Color(0.78, 0.43, 0.28), Color(0.72, 0.38, 0.25), Color(0.82, 0.5, 0.33)], 0.85)
		# The species' sign on two posts.
		var sign_y: float = (BACK_TIER + 0.62) if not bench.island else 1.6
		var sign_z: float = -0.32 if not bench.island else 0.0
		for side in [-0.42, 0.42]:
			RoomDressing._box(node, Vector3(0.035, sign_y - (BACK_TIER if not bench.island else BACK_TIER), 0.035),
				Vector3(side, (sign_y + BACK_TIER) * 0.5, sign_z), dark)
		RoomDressing._box(node, Vector3(1.0, 0.24, 0.035), Vector3(0, sign_y, sign_z), plank)
		var faces := [0.0, PI] if bench.island else [0.0]
		for face in faces:
			var label := Label3D.new()
			label.text = TranslationServer.translate(str(Catalog.get_item(bench.species).get("name", bench.species)))
			label.font_size = 36
			label.pixel_size = 0.0032
			label.width = 290.0
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.modulate = SIGN_COLORS.get(bench.species, Color.WHITE)
			label.outline_size = 10
			label.outline_modulate = Color(0.22, 0.13, 0.06)
			label.rotation.y = face
			label.position = Vector3(0, sign_y, sign_z) + Basis(Vector3.UP, face) * Vector3(0, 0, 0.022)
			node.add_child(label)


## Tidies the nursery (once per save): each species on its bench, other
## plants along the front glass, furniture standing where a bench goes back
## to the inventory.
static func arrange_nursery(layout: Node) -> void:
	var builder: Node3D = layout.room_builder
	var controller: Node3D = layout.controller
	if builder == null or controller == null:
		return
	var tree := layout.get_tree()
	var benches := nursery_benches(builder)
	var by_species := {}
	for id in SPECIES:
		by_species[id] = []
	var others := []
	for node in tree.get_nodes_in_group("draggable"):
		if not node is Node3D:
			continue
		if Catalog.is_plant(node):
			var id := _id(node)
			if by_species.has(id):
				by_species[id].append(node)
			elif not node.is_in_group("ceiling_hung"):
				others.append(node)
		elif not node.is_in_group("rug") and _blocks_benches(controller, node, benches):
			_to_stock(layout.economy, node)
	var parent: Node = controller.plant_parent if controller.plant_parent else controller
	for bench in benches:
		var plants: Array = by_species[bench.species]
		while plants.size() < SEEDLINGS:
			var item := Catalog.get_item(bench.species)
			if item.is_empty() or not ResourceLoader.exists(str(item.get("scene", ""))):
				break
			var plant := (load(item.scene) as PackedScene).instantiate() as Node3D
			RoomState.mark_new(plant)
			RoomState.plant(plant).stage = 1
			parent.add_child(plant)
			plants.append(plant)
		var slots: Array = bench.slots
		for i in plants.size():
			var plant: Node3D = plants[i]
			if i >= slots.size():
				others.append(plant)
				continue
			plant.global_position = slots[i]
			plant.set_meta("turns", 0)
			plant.set_meta("yaw", rad_to_deg(float(bench.yaw)))
			RoomState.apply_rotation(plant)
	# Everything else in a row along the front glass, left to right.
	var none: Array[Node3D] = []
	var x: float = builder.x_min + 0.8
	for plant in others:
		while x < builder.x_max() - 0.6:
			var at: Vector3 = controller._snap_floor_object(plant, Vector3(x, 0, builder.z_max() - 0.6))
			x += 1.0
			if controller._is_free(plant, at, none):
				plant.global_position = at
				break
	controller.layout_changed.emit()


## Does this piece of furniture stand where a bench goes?
static func _blocks_benches(controller: Node3D, node: Node3D, benches: Array) -> bool:
	var size: Vector2 = controller._footprint(node)
	var rect := Rect2(Vector2(node.global_position.x, node.global_position.z) - size * 0.5, size)
	for bench in benches:
		var depth: float = 1.1 if bench.island else 0.8
		var extent := Vector2(float(bench.length) + 0.2, depth)
		if absf(float(bench.yaw)) > 0.1:
			extent = Vector2(extent.y, extent.x)
		var center: Vector3 = bench.center
		if rect.intersects(Rect2(Vector2(center.x, center.z) - extent * 0.5, extent)):
			return true
	return false


static func _to_stock(economy: Node, node: Node3D) -> void:
	var id := _id(node)
	if economy and id != "":
		economy.stock[id] = int(economy.stock_of(id)) + 1
		economy.stock_changed.emit()
	node.get_parent().remove_child(node)
	node.queue_free()


# ------------------------------------------------------------ decoration ----

## Little pots along a line of points: succulent rosettes and glowing
## miniature herbs, alternating. Three draw calls for all of them.
static func mini_garden(parent: Node3D, points: Array, rng: RandomNumberGenerator) -> void:
	if points.is_empty():
		return
	var pot := CylinderMesh.new()
	pot.top_radius = 0.045
	pot.bottom_radius = 0.034
	pot.height = 0.07
	pot.radial_segments = 8
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 6
	leaf.rings = 3
	var pots := []
	var leaves := []
	var glows := []
	for i in points.size():
		var at: Vector3 = points[i]
		pots.append(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.035, 0)))
		if i % 2 == 0:
			# Succulent: a rosette of plump leaves.
			for k in 6:
				var angle := k * TAU / 6.0 + rng.randf() * 0.4
				leaves.append(Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -0.5).scaled(Vector3(0.018, 0.012, 0.04)),
					at + Vector3(cos(angle) * 0.022, 0.085, -sin(angle) * 0.022)))
			leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.018, 0.022, 0.018)), at + Vector3(0, 0.1, 0)))
		else:
			# Glowing herb: thin stems with a bright bud on top.
			for k in 3:
				var angle := k * TAU / 3.0 + rng.randf()
				var tip := at + Vector3(cos(angle) * 0.025, 0.13 + k * 0.02, sin(angle) * 0.025)
				leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.006, 0.05, 0.006)), (at + Vector3(0, 0.07, 0)).lerp(tip, 0.5)))
				glows.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.016), tip))
	RoomDressing._many(parent, pot, pots, [Color(0.78, 0.43, 0.28), Color(0.85, 0.88, 0.9), Color(0.35, 0.5, 0.62)], 0.85)
	RoomDressing._many(parent, leaf, leaves, [Color(0.42, 0.62, 0.42), Color(0.55, 0.7, 0.5), Color(0.36, 0.55, 0.4)], 0.6)
	if not glows.is_empty():
		var glow := RoomDressing._many(parent, leaf, glows, [Color(0.55, 1.0, 0.75), Color(0.75, 0.6, 1.0), Color(1.0, 0.85, 0.45)], 0.4)
		glow.material_override = RoomDressing._glow(Color(0.8, 1.0, 0.85), 2.0)

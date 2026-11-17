class_name RoomState
## The saved state of every placed item, in one place: what it is (species /
## catalogue id), where it is (position, quarter turns and fine 15° rotation),
## how it looks (colour, pot finish) and, for plants, how it is doing (water,
## humidity, dust, pests, dead leaves, health, growth stage). Used by the save system
## and by the shop when an item is placed.

const QUARTER_TURN := PI / 2.0
const STAGE_NAMES := ["Bébé", "Croissance", "Adulte", "Floraison"]

## Default plant stats. New plants from the shop start as babies; plants found
## in older saves (which had no stage) are treated as adults.
const NEW_PLANT := {"water": 1.0, "humidity": 0.5, "dust": 0.0, "pests": 0.0, "dead_leaves": 0, "health": 0.85, "stage": 0, "growth": 0.0}
const EXISTING_PLANT := {"water": 1.0, "humidity": 0.5, "dust": 0.0, "pests": 0.0, "dead_leaves": 0, "health": 0.85, "stage": 2, "growth": 0.0}


## The plant stats dictionary stored on the node (created on first use).
static func plant(node: Node) -> Dictionary:
	if not node.has_meta("plant_state"):
		var state := EXISTING_PLANT.duplicate()
		if node.has_meta("water"):
			state.water = float(node.get_meta("water"))
		node.set_meta("plant_state", state)
	return node.get_meta("plant_state")


## Marks a plant fresh from the shop: a baby with full water.
static func mark_new(node: Node) -> void:
	node.set_meta("plant_state", NEW_PLANT.duplicate())
	node.set_meta("water", 1.0)


static func yaw_degrees(node: Node) -> float:
	return float(node.get_meta("yaw", 0.0))


## Rotation around Y from quarter turns plus the fine angle.
static func apply_rotation(node: Node3D) -> void:
	node.rotation.y = int(node.get_meta("turns", 0)) * QUARTER_TURN + deg_to_rad(yaw_degrees(node))


static func capture(node: Node3D) -> Dictionary:
	var p := node.global_position
	var item := Catalog.by_scene(node.scene_file_path)
	var turns := posmod(int(node.get_meta("turns", 0)), 4)
	var entry := {
		"id": item.get("id", ""),
		"scene": node.scene_file_path,
		"position": [p.x, p.y, p.z],
		"turns": turns,
		"yaw": yaw_degrees(node),
		"rotation_degrees": fposmod(turns * 90.0 + yaw_degrees(node), 360.0),
	}
	if node.has_method("get_state"):
		entry["state"] = node.get_state()
	if node.has_meta("tint"):
		entry["tint"] = int(node.get_meta("tint"))
	if node.has_meta("pot_finish"):
		entry["pot_finish"] = str(node.get_meta("pot_finish"))
	if Catalog.is_plant(node):
		var stats := plant(node).duplicate()
		for key in stats:
			if stats[key] is float:
				stats[key] = snappedf(stats[key], 0.001)
		entry["plant"] = stats
		entry["water"] = stats.water
	return entry


## Applies a saved entry to a node that's already in the scene.
static func restore(node: Node3D, entry: Dictionary) -> void:
	var p: Array = entry.get("position", [0, 0, 0])
	node.global_position = Vector3(p[0], p[1], p[2])
	node.set_meta("turns", int(entry.get("turns", 0)))
	node.set_meta("yaw", float(entry.get("yaw", 0.0)))
	apply_rotation(node)
	if node.has_method("set_state") and entry.get("state") is Dictionary:
		node.set_state(entry.state)
	if entry.has("tint"):
		Tint.apply(node, int(entry.tint))
	if entry.has("pot_finish"):
		Tint.set_finish(node, str(entry.pot_finish))
	if entry.get("plant") is Dictionary:
		var stats := EXISTING_PLANT.duplicate()
		for key in entry.plant:
			stats[key] = entry.plant[key]
		stats.stage = int(stats.stage)
		stats.dead_leaves = int(stats.dead_leaves)
		node.set_meta("plant_state", stats)
		node.set_meta("water", float(stats.water))
	elif entry.has("water"):
		node.set_meta("water", float(entry.water))

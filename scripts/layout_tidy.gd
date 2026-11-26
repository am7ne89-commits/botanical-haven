extends Node
## Tidy room (release fix): nothing stands inside something else. A few
## seconds after a room is built (every layout script has placed its
## pieces by then), the pieces standing on the floor are checked two by
## two; when their footprints overlap, the lighter one (the smaller
## footprint; fixed pieces such as the counter never move) is pushed out the
## short way, step by step, and kept inside the room. Rugs (meant to be
## under things), wall and ceiling pieces and what stands on a table are
## left alone. Runs once per room build; the new places are saved.
## Added by RoomBuilder with every room.

const DELAY := 3.0
const PASSES := 24
## Gap kept between two pieces (m).
const GAP := 0.06
const WALL_MARGIN := 0.35
const LOCKED := ["/desk.tscn", "/manager_desk.tscn", "/lounge.tscn", "/botanist_table.tscn", "/care_station.tscn",
	"/wizard_station.tscn", "/potting_table.tscn", "/cauldron.tscn", "/hero_copper_cauldron.tscn", "/herb_mortar_station.tscn",
	"/director_office.tscn", "/mother_tree.tscn", "/botanical_pond.tscn"]

var room_builder: Node3D


func _ready() -> void:
	get_tree().create_timer(DELAY).timeout.connect(tidy)


func tidy() -> void:
	if not is_inside_tree() or room_builder == null:
		return
	var pieces := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or node.is_queued_for_deletion() or not node.is_inside_tree():
			continue
		if node.is_in_group("rug") or node.is_in_group("wall_mounted") or node.is_in_group("ceiling_hung"):
			continue
		if node.global_position.y > 0.15:
			continue
		var size := _footprint(node)
		if size.x <= 0.05 or size.y <= 0.05:
			continue
		pieces.append({"node": node, "size": size, "fixed": _fixed(node)})
	var moved := {}
	for pass_index in PASSES:
		var any := false
		for i in pieces.size():
			for j in range(i + 1, pieces.size()):
				if _separate(pieces[i], pieces[j], moved):
					any = true
		if not any:
			break
	if moved.is_empty():
		return
	print("🧹 Pièce rangée : %d objet(s) écarté(s) pour qu'aucun ne rentre dans un autre" % moved.size())
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller and controller.has_signal("layout_changed"):
		controller.layout_changed.emit()


## Pushes the movable one of two overlapping pieces out; true if it moved.
func _separate(a: Dictionary, b: Dictionary, moved: Dictionary) -> bool:
	var na: Node3D = a.node
	var nb: Node3D = b.node
	if not is_instance_valid(na) or not is_instance_valid(nb):
		return false
	var pa := Vector2(na.global_position.x, na.global_position.z)
	var pb := Vector2(nb.global_position.x, nb.global_position.z)
	var size_a: Vector2 = a.size
	var size_b: Vector2 = b.size
	var half: Vector2 = (size_a + size_b) * 0.5 + Vector2(GAP, GAP)
	var d := pb - pa
	var over := Vector2(half.x - absf(d.x), half.y - absf(d.y))
	if over.x <= 0.0 or over.y <= 0.0:
		return false
	if a.fixed and b.fixed:
		return false
	# The one to move: never a fixed piece, else the smaller footprint.
	var move_b: bool = bool(a.fixed) or (not bool(b.fixed) and size_b.x * size_b.y <= size_a.x * size_a.y)
	var mover: Dictionary = b if move_b else a
	var sign_dir := 1.0 if move_b else -1.0
	var push := Vector2.ZERO
	if over.x < over.y:
		push.x = (over.x + 0.01) * (signf(d.x) if d.x != 0.0 else 1.0) * sign_dir
	else:
		push.y = (over.y + 0.01) * (signf(d.y) if d.y != 0.0 else 1.0) * sign_dir
	var node: Node3D = mover.node
	var target := Vector2(node.global_position.x, node.global_position.z) + push
	var size: Vector2 = mover.size
	var x0: float = room_builder.x_min + WALL_MARGIN + size.x * 0.5
	var x1: float = room_builder.x_max() - WALL_MARGIN - size.x * 0.5
	var z0: float = room_builder.z_min + WALL_MARGIN + size.y * 0.5
	var z1: float = room_builder.z_max() - WALL_MARGIN - size.y * 0.5
	target = Vector2(clampf(target.x, x0, maxf(x0, x1)), clampf(target.y, z0, maxf(z0, z1)))
	if target.distance_to(Vector2(node.global_position.x, node.global_position.z)) < 0.005:
		return false
	node.global_position = Vector3(target.x, node.global_position.y, target.y)
	moved[node] = true
	return true


func _fixed(node: Node3D) -> bool:
	for suffix in LOCKED:
		if node.scene_file_path.ends_with(suffix):
			return true
	return false


## Footprint on the floor (x, z), turned with the piece's quarter turns.
func _footprint(node: Node3D) -> Vector2:
	var shape := node.get_node_or_null("Collision") as CollisionShape3D
	var size := Vector2.ZERO
	if shape and shape.shape is BoxShape3D:
		var box: Vector3 = (shape.shape as BoxShape3D).size
		size = Vector2(box.x, box.z)
	else:
		var meta = node.get_meta("footprint", null)
		if meta is Vector2:
			size = meta
	if absf(sin(node.global_rotation.y)) > 0.7:
		size = Vector2(size.y, size.x)
	return size

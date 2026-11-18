extends Node
## Gives every catalogue object in the room its real 3D model when one is
## in res://assets/models/ (see ModelLibrary): furniture, the Elite Wizard's
## counter, the lounge, potions, plants and magical flora. Runs when the
## room is built and whenever something is put down; nothing per frame.

@export var room_save: Node


func _ready() -> void:
	EventBus.object_placed.connect(func(object): _swap.call_deferred(object))
	if room_save:
		room_save.zone_changed.connect(func(_z): _swap_all.call_deferred())
	_swap_all.call_deferred()


func _swap_all() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D:
			_swap(node)


func _swap(node: Node) -> void:
	if not is_instance_valid(node) or not node is Node3D:
		return
	var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
	if id == "":
		return
	var footprint: Vector2 = node.get_meta("footprint", Vector2.ZERO)
	ModelLibrary.apply(node, id, footprint)
	# A rare variant grown from a cutting (PlantVariants).
	PlantVariants.apply(node)
	# Its pot and charm from the pot workshop.
	PotWorkshop.apply(node)

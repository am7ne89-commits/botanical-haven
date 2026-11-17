extends StaticBody3D
## The care station (Atelier de rempotage): put a plant on its top and
## click the station to repot it or prune it (CareStationUI). Each care
## raises the plant's value: it earns more coins from then on.

## Half the work top, in the station's own space.
const TOP_HALF := Vector2(0.78, 0.43)
const TOP_HEIGHT := 0.8


func interact() -> void:
	EventBus.interaction.emit(self, "care_station")


## The plant standing on the work top, or null.
func plant_on_top() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not Catalog.is_plant(node):
			continue
		var local: Vector3 = global_transform.affine_inverse() * node.global_position
		if absf(local.x) <= TOP_HALF.x and absf(local.z) <= TOP_HALF.y and absf(local.y - TOP_HEIGHT) < 0.25:
			return node
	return null

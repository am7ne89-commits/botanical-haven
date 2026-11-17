extends StaticBody3D
## A wooden door in a room's wall that leads to another room of the shop
## (front office <-> nursery). A click opens it a little and travels there,
## with the usual fade (ZoneManager.go_role). Built by RoomDressing.

## Role of the room it leads to: "office" or "nursery".
var role := ""
var leaf: Node3D


func interact() -> void:
	if leaf:
		var swing := leaf.create_tween().set_trans(Tween.TRANS_SINE)
		swing.tween_property(leaf, "rotation:y", -1.1, 0.35)
		swing.tween_interval(0.6)
		swing.tween_property(leaf, "rotation:y", 0.0, 0.5)
	Sfx.play("bell", -10.0, 1.3)
	var zones := get_tree().current_scene.find_child("ZoneManager", true, false) if get_tree().current_scene else null
	if zones and zones.has_method("go_role"):
		zones.go_role(role)

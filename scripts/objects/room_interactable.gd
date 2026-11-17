extends StaticBody3D
## A clickable part of a Blender room scene (a mesh named Interact_* or
## Plant_Slot_* in the .glb). RoomBuilder gives it a collision shape made
## from the mesh; a click (DragSnapController calls interact()) does what
## the name says:
##   Interact_Cauldron      opens the brewing bench
##   Interact_Counter       opens the counter (the customer waiting)
##   Interact_Grimoire      opens the Enchanted Grimoire
##   Interact_Door_Nursery  goes to the nursery
##   Interact_Door_Office   goes back to the front office
##   Interact_MapBoard      opens the magic map
##   Plant_Slot_N           a planting spot on the potting tables

var action := ""


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0


func interact() -> void:
	var tree := get_tree()
	var ui := tree.current_scene.find_child("EconomyUI", true, false) if tree.current_scene else null
	match action:
		"Cauldron":
			var customers := tree.get_first_node_in_group("counter_customers")
			if customers and customers.has_method("open_bench"):
				Sfx.play("glug", -4.0)
				customers.open_bench()
		"Counter":
			var customers := tree.get_first_node_in_group("counter_customers")
			if customers and not customers.current.is_empty():
				customers.open()
			elif ui:
				ui.show_message(tr("Personne au comptoir pour l'instant."))
		"Grimoire":
			var grimoire := tree.current_scene.find_child("Grimoire", true, false)
			if grimoire and grimoire.has_method("toggle"):
				grimoire.toggle()
		"Door_Nursery", "Door_Office":
			var zones := tree.current_scene.find_child("ZoneManager", true, false)
			if zones and zones.has_method("go_role"):
				Sfx.play("bell", -6.0)
				zones.go_role("nursery" if action == "Door_Nursery" else "office")
		"MapBoard":
			var city_map := tree.get_first_node_in_group("city_map")
			if city_map:
				city_map.open()
		_:
			if action.begins_with("Plant_Slot") and ui:
				ui.show_message(tr("Un emplacement de culture : pose une plante magique ici depuis l'inventaire."))

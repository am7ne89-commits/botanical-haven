extends "res://scripts/objects/wall_prop.gd"
## Framed honour plaques behind the counter (assets/models/furniture/
## honor_plaques.glb, Blender): one walnut frame with a pressed golden leaf
## and an engraved brass plate for each critic's review (Prestige), up to
## four. Click them to read the prestige panel of the terrarium.


func _ready() -> void:
	super()
	add_to_group("prestige_display")
	EventBus.object_placed.connect(_on_placed)
	refresh_prestige.call_deferred()


func _on_placed(object: Node3D) -> void:
	if object == self:
		refresh_prestige.call_deferred()


func refresh_prestige() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	var shown := clampi(Prestige.reviews().size(), 1, 4)
	for i in 4:
		var plaque := model.find_child("Plaque_%d" % (i + 1), true, false) as Node3D
		if plaque:
			plaque.visible = i < shown


func interact() -> void:
	var trophy := get_tree().get_first_node_in_group("prestige_display")
	for node in get_tree().get_nodes_in_group("prestige_display"):
		if node != self and node.has_method("interact"):
			trophy = node
	if trophy and trophy != self:
		trophy.interact()

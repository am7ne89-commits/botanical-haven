extends "res://scripts/objects/model_prop.gd"
## The Interactive Field Guide (assets/models/furniture/field_guide_lectern.glb,
## Blender): a carved walnut lectern near the counter holding a big
## herbarium bound in green leather with brass corners.
## Click it to open the Codex du Botaniste (Encyclopedia): every species
## grown in the shop with its ideal light and humidity, the hybrid recipes
## discovered, and the collector's rewards by tier.

var _glow: OmniLight3D


func _ready() -> void:
	super._ready()
	add_to_group("field_guide")
	# A soft reading light over the open pages.
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.86, 0.6)
	_glow.light_energy = 0.35
	_glow.omni_range = 0.8
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 1.3, 0.1)
	add_child(_glow)


func interact() -> void:
	var codex := get_tree().get_first_node_in_group("encyclopedia")
	if codex and codex.has_method("open"):
		# A page turns as the book opens.
		var pages := get_node_or_null("Model")
		var node := pages.find_child("Pages", true, false) as Node3D if pages else null
		if node:
			var lift := node.create_tween().set_trans(Tween.TRANS_SINE)
			lift.tween_property(node, "position:y", node.position.y + 0.02, 0.15)
			lift.tween_property(node, "position:y", node.position.y, 0.25)
		codex.open()

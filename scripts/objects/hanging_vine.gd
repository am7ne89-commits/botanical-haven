extends "res://scripts/objects/canopy_hanger.gd"
## The hanging golden pothos (Phase 3, Blender:
## assets/models/plants/hanging_pothos_vine.glb): a macrame-wrapped brass
## basket on a ceiling beam, five trailing vines swaying from their tips
## (vertex-colour weights, shaders/stylized_foliage.gdshader), no shadow.
## Swings like the other canopy plants (CanopyHanger).

const STYLIZED := preload("res://scripts/stylized_materials.gd")

var _dressed := false


func _process(delta: float) -> void:
	super._process(delta)
	if not _dressed:
		_dressed = STYLIZED.dress_hero(get_node_or_null("Model"), 1.6)

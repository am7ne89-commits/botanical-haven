extends "res://scripts/objects/model_prop.gd"
## A hero plant of the display tables (Phase 3, Blender:
## assets/models/plants/hero_monstera.glb, hero_calathea.glb,
## hero_lunar_fern.glb, tools/blender_hero_plants.py): an artisan pot and
## its plant, the leaves swaying by the weights painted in their vertex
## colours (shaders/stylized_foliage.gdshader) and casting no shadow.
## The lunar fern's vein tips glow moonlight blue, a little more at night.

const STYLIZED := preload("res://scripts/stylized_materials.gd")

@export var sway := 1.2

var _dressed := false


func _ready() -> void:
	super._ready()
	add_to_group("hero_plant")
	set_process(true)


func _process(_delta: float) -> void:
	if not _dressed:
		_dressed = STYLIZED.dress_hero(get_node_or_null("Model"), sway)
		if _dressed and get_node("Model").find_child("Glow", true, false):
			var light := OmniLight3D.new()
			light.light_color = Color(0.6, 0.85, 1.0)
			light.light_energy = 0.35
			light.omni_range = 0.9
			light.shadow_enabled = false
			light.position.y = 0.4
			add_child(light)
		if _dressed:
			set_process(false)

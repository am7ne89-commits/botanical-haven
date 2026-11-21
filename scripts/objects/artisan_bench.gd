extends "res://scripts/objects/model_prop.gd"
## The Artisan Potting Bench (assets/models/furniture/artisan_potting_bench.glb,
## Blender): a weathered oak bench with open sacks of potting soil, a copper
## trowel on the pegboard and a shelf of four artisan pots (engraved
## terracotta, sage glazed ceramic, macrame and brass, the luminous moon pot).
## Set any plant on the work top and click the bench: the potting workshop
## (CareStationUI) opens with the artisan pots on top of the usual ones, and
## the three special substrates (drainant, mineral, fairy humus). Each
## artisan pot raises the plant's resale value and its magic aura
## (PotWorkshop.aura, counted by Harmony).

## The potting panel shows the artisan pots for this bench.
var artisan := true

## Half the work top, in the bench's own space (the left two thirds: the
## sieve sits on the right).
const TOP_HALF := Vector2(0.5, 0.26)
const TOP_CENTRE := Vector3(-0.12, 0.82, -0.04)

var _moon_light: OmniLight3D


func _ready() -> void:
	super._ready()
	# The moon pot on the shelf glows softly.
	_moon_light = OmniLight3D.new()
	_moon_light.light_color = Color(0.72, 0.85, 1.0)
	_moon_light.light_energy = 0.5
	_moon_light.omni_range = 0.9
	_moon_light.shadow_enabled = false
	_moon_light.position = Vector3(-0.04, 1.36, 0.2)
	add_child(_moon_light)


func interact() -> void:
	EventBus.interaction.emit(self, "care_station")


## The plant standing on the work top, or null.
func plant_on_top() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not Catalog.is_plant(node):
			continue
		var local: Vector3 = global_transform.affine_inverse() * (node as Node3D).global_position - TOP_CENTRE
		if absf(local.x) <= TOP_HALF.x and absf(local.z) <= TOP_HALF.y and absf(local.y) < 0.25:
			return node
	return null

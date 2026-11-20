extends "res://scripts/objects/model_prop.gd"
## The town delivery crate (assets/models/furniture/delivery_crate.glb,
## Blender): an engraved pine crate full of soft straw. Click it to open the
## town's special orders (TownBoard); a prepared order shows packed in the
## straw (kraft parcel, twine, a sprig) for a moment before the courier
## takes it.

var _packed_for := 0.0


func _ready() -> void:
	super()
	add_to_group("delivery_crate")
	set_process(true)


func _process(delta: float) -> void:
	super(delta)
	_packed_for = maxf(0.0, _packed_for - delta)
	var model := get_node_or_null("Model")
	var packed := model.find_child("Packed", true, false) as Node3D if model else null
	if packed:
		packed.visible = _packed_for > 0.0


## An order was prepared: the parcel sits in the straw for a while.
func pack() -> void:
	_packed_for = 8.0
	Sfx.play("parchment", -6.0)
	add_child(MagicSparkles.make(Vector3(0.3, 0.2, 0.25), Vector3(0, 0.45, 0), 10))


func interact() -> void:
	var board := get_tree().get_first_node_in_group("town_board")
	if board and board.has_method("open_panel"):
		board.open_panel()
		return
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Accroche le panneau des commandes de la ville près de l'entrée."))

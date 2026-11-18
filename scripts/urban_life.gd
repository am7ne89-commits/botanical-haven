extends Node
## UrbanLife (autoload): the living Urban Jungle shop.
##   - Pousse, the leaf spirit mascot (LeafSpirit), lives in every room of
##     the shop, beside the cat.
## Checks the room once a second; nothing per frame.

const SPIRIT_SCRIPT := preload("res://scripts/objects/leaf_spirit.gd")

var _builder: Node
var _spirit: Node3D
var _tick := 0.0


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	var scene := get_tree().current_scene
	if scene == null:
		return
	var builder := scene.find_child("RoomBuilder", true, false)
	if builder != _builder:
		_builder = builder
		if _builder and _builder.has_signal("room_changed"):
			_builder.room_changed.connect(_on_room)
		_on_room()


func _on_room() -> void:
	if _builder == null or not is_instance_valid(_builder):
		return
	if not is_instance_valid(_spirit):
		_spirit = StaticBody3D.new()
		_spirit.set_script(SPIRIT_SCRIPT)
		_spirit.name = "LeafSpirit"
		get_tree().current_scene.add_child(_spirit)
	_spirit.respawn(_builder)

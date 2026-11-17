class_name Interactable
extends Node
## Makes any object in the room clickable for an action, without touching
## its own script: add this node as a child of the object (in its scene, or
## from code) and give it an action name. A quick click on the object then
## calls interact() here, which announces EventBus.interaction(object,
## action) and this node's own `used` signal.
##
## That's how a detailed 3D model swapped in later keeps its behaviour: the
## model is only visuals, the Interactable child carries the interaction.
##
##   var hook := Interactable.new()
##   hook.action = "consult"
##   hook.prompt = "Recevoir le client"
##   desk.add_child(hook)

signal used(object: Node3D)

## What the click does, e.g. "consult", "feed", "open". Listeners match on it.
@export var action := ""
## Short text shown when hovering (tooltip) or in help screens.
@export var prompt := ""


func get_object() -> Node3D:
	return get_parent() as Node3D


func interact() -> void:
	var object := get_object()
	used.emit(object)
	EventBus.interaction.emit(object, action)


## The Interactable child of an object, if it has one.
static func of(object: Node) -> Interactable:
	if object == null:
		return null
	for child in object.get_children():
		if child is Interactable:
			return child
	return null

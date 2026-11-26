extends Node
## Gives every panel under the given UI root a frosted-glass look: the
## blurred scene shows through a translucent, rounded panel with a soft white
## edge. Panels created later (Market, map, dialogue...) get it too.

const GLASS_SHADER := preload("res://shaders/glass_panel.gdshader")

@export var ui_root: Node

var _material: ShaderMaterial


func _ready() -> void:
	# Phase 7: the opaque parchment pages of the botanical theme
	# (BotanicalUI) replace the frosted glass.
	if ResourceLoader.exists("res://ui/botanical_theme.tres"):
		return
	_material = ShaderMaterial.new()
	_material.shader = GLASS_SHADER
	if ui_root:
		for node in ui_root.find_children("*", "PanelContainer", true, false):
			_glaze(node)
		ui_root.child_entered_tree.connect(_on_child_entered)
	get_tree().node_added.connect(_on_node_added)


func _on_child_entered(node: Node) -> void:
	_on_node_added(node)


func _on_node_added(node: Node) -> void:
	if node is PanelContainer and ui_root and ui_root.is_ancestor_of(node):
		_glaze.call_deferred(node)


func _glaze(panel) -> void:
	if not is_instance_valid(panel) or not panel is PanelContainer or panel.material != null or panel.has_meta("no_glass"):
		return
	panel.material = _material

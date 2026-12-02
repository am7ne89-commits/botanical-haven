class_name PlacementGhost
## Placement feedback for the drag controller:
##   show_at()  a translucent ghost of the carried object's footprint and
##              height where the cursor points: green where it can go, red
##              where it is blocked (the object itself stays at the last
##              good spot)
##   hover()    a soft glowing outline over the object under the mouse
## Kept on the controller as metas; nothing per frame beyond its own calls.

const HOVER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.92, 0.7, 1.0);
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = tint.rgb * (0.12 + rim * 0.55);
}
"""

static var _hover_material: ShaderMaterial


const GHOST_MODEL := "res://assets/models/props/placement_ghost.glb"

static var _ghost_material: StandardMaterial3D


static func _ghost(controller: Node3D) -> Node3D:
	if controller.has_meta("_ghost") and is_instance_valid(controller.get_meta("_ghost")):
		return controller.get_meta("_ghost")
	var ghost := Node3D.new()
	ghost.name = "PlacementGhost"
	if ResourceLoader.exists(GHOST_MODEL):
		ghost.add_child((load(GHOST_MODEL) as PackedScene).instantiate())
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for mesh in ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _ghost_material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	controller.add_child(ghost)
	controller.set_meta("_ghost", ghost)
	return ghost


static func show_at(controller: Node3D, object: Node3D, at: Vector3, valid: bool, footprint: Vector2) -> void:
	var ghost := _ghost(controller)
	var height := 0.4
	var shape := object.get_node_or_null("Collision") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		height = clampf((shape.shape as BoxShape3D).size.y, 0.1, 2.0)
	ghost.scale = Vector3(maxf(footprint.x, 0.2), height, maxf(footprint.y, 0.2))
	ghost.global_position = at
	ghost.rotation = Vector3(0, object.rotation.y, 0)
	if _ghost_material:
		_ghost_material.albedo_color = Color(0.4, 1.0, 0.55, 0.3) if valid else Color(1.0, 0.28, 0.28, 0.5)
	ghost.visible = true


static func hide_ghost(controller: Node3D) -> void:
	if controller.has_meta("_ghost") and is_instance_valid(controller.get_meta("_ghost")):
		(controller.get_meta("_ghost") as Node3D).visible = false


## A soft glow over the object under the mouse (cleared on the previous one).
static func hover(controller: Node3D, object: Node3D) -> void:
	var previous = controller.get_meta("_hovered") if controller.has_meta("_hovered") else null
	if previous == object:
		return
	# The previous object may have been freed meanwhile (sold, rebuilt):
	# checked first, since 'is' on a freed instance is an error.
	if is_instance_valid(previous) and previous is Node3D:
		_outline(previous, false)
	if object:
		_outline(object, true)
		controller.set_meta("_hovered", object)
	elif controller.has_meta("_hovered"):
		controller.remove_meta("_hovered")
	if not controller.get("_held"):
		hide_ghost(controller)


static func _outline(object: Node3D, on: bool) -> void:
	if _hover_material == null:
		var shader := Shader.new()
		shader.code = HOVER_SHADER
		_hover_material = ShaderMaterial.new()
		_hover_material.shader = shader
	# Off: back to the always-on accessibility glow if it is enabled.
	var rest: Material = null
	if not on and bool(object.get_meta("_a11y_outline", false)):
		rest = load("res://scripts/accessibility.gd").outline_material
	for node in object.find_children("*", "GeometryInstance3D", true, false):
		if node is MeshInstance3D and node.visible:
			(node as MeshInstance3D).material_overlay = _hover_material if on else rest
	# A gentle 4 % lift under the mouse, back to its own scale after.
	if object.is_inside_tree():
		if on and not object.has_meta("_hover_rest"):
			object.set_meta("_hover_rest", object.scale)
		var rest_scale: Vector3 = object.get_meta("_hover_rest", object.scale)
		if not on:
			object.remove_meta("_hover_rest")
		var tween := object.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(object, "scale", rest_scale * (1.04 if on else 1.0), 0.16)

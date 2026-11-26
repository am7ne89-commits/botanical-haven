extends Node
## Phase 5 shadow budget for Intel UHD: only the sun (the main scene's
## "SunLight" DirectionalLight3D) casts shadows. Every other light has its
## shadow turned off, and these stop casting into the sun's shadow map:
## particles, labels and sprites, glass and other see-through surfaces,
## leaves, glows and sparkles, and every small prop part (longest side under
## SMALL metres). Large furniture and the room itself keep their shadows.
## Checks the whole scene once, then each node as it appears.
## Added by GraphicsQuality.

const SUN := "SunLight"
const SMALL := 0.45
const SOFT_WORDS := ["Leaf", "Leaves", "Foliage", "Frond", "Vine", "Glass", "Pane", "Glow", "Petal", "Spark", "Flame", "Water", "Steam", "Shadow"]

var lights_off := 0
var meshes_off := 0


func _ready() -> void:
	get_tree().node_added.connect(func(node): _check.call_deferred(node))
	_audit_all.call_deferred()


func _audit_all() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	for node in root.find_children("*", "", true, false):
		_check(node)
	print("🌒 Ombres : seul le soleil projette (%d lumières et %d maillages sans ombre)" % [lights_off, meshes_off])


func _check(node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node is Light3D:
		if node.shadow_enabled and not (node is DirectionalLight3D and node.name == SUN):
			node.shadow_enabled = false
			lights_off += 1
		return
	if not (node is GeometryInstance3D) or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	if _soft(node):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		meshes_off += 1


func _soft(node: GeometryInstance3D) -> bool:
	if node is GPUParticles3D or node is CPUParticles3D or node is Label3D or node is SpriteBase3D:
		return true
	var label := String(node.name)
	for word in SOFT_WORDS:
		if label.contains(word):
			return true
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
	if mesh == null:
		return false
	for i in mesh.get_surface_count():
		var material: Material = node.get_surface_override_material(i) if node is MeshInstance3D else null
		if material == null:
			material = mesh.surface_get_material(i)
		if material is BaseMaterial3D and (material as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
		if material and (material.resource_name.contains("Glass") or material.resource_name.contains("Leaf")):
			return true
	if node is MeshInstance3D:
		var size: Vector3 = mesh.get_aabb().size * node.global_basis.get_scale()
		if maxf(size.x, maxf(size.y, size.z)) < SMALL:
			return true
	return false

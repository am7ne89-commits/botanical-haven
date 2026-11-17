extends Node3D
## Decoration mode 2.0: while an object is carried, a glowing holographic
## copy shows exactly where (and how turned) it will land, on the floor or
## snapped onto the desk, table or shelf under the cursor, with a soft ring
## at its base. Putting it down plays a short wooden "tock" whose pitch
## follows the object's size. Event-driven: updated only when the target
## moves or the object turns (signals from the drag controller).

const MAX_MESHES := 80

@export var controller: Node3D
@export var impact_sound: AudioStream

var _object: Node3D
var _ghost: Node3D
var _material: StandardMaterial3D
var _ring_material: StandardMaterial3D
var _pulse: Tween
var _player: AudioStreamPlayer


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(0.55, 0.95, 0.9, 0.3)
	_material.no_depth_test = false
	_ring_material = _material.duplicate()
	_ring_material.albedo_color = Color(0.6, 1.0, 0.85, 0.55)
	_player = AudioStreamPlayer.new()
	_player.stream = impact_sound
	add_child(_player)
	if controller == null:
		return
	controller.object_picked.connect(_on_picked)
	controller.target_moved.connect(func(_o): _follow())
	controller.object_rotated.connect(func(o): if o == _object: _follow.call_deferred())
	controller.object_dropped.connect(_on_dropped)
	controller.object_removed.connect(func(_o): _clear())


func _on_picked(object: Node3D) -> void:
	_clear()
	_object = object
	_ghost = Node3D.new()
	_ghost.name = "Hologram"
	add_child(_ghost)
	var count := 0
	for mesh in object.find_children("*", "GeometryInstance3D", true, false):
		if count >= MAX_MESHES:
			break
		if not (mesh is MeshInstance3D or mesh is MultiMeshInstance3D) or not mesh.is_visible_in_tree():
			continue
		var copy: GeometryInstance3D
		if mesh is MeshInstance3D:
			if mesh.mesh == null:
				continue
			copy = MeshInstance3D.new()
			copy.mesh = mesh.mesh
		else:
			if mesh.multimesh == null:
				continue
			copy = MultiMeshInstance3D.new()
			copy.multimesh = mesh.multimesh
		copy.material_override = _material
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.transform = object.global_transform.affine_inverse() * mesh.global_transform
		_ghost.add_child(copy)
		count += 1
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	var footprint: Vector2 = object.get_meta("footprint", Vector2(0.4, 0.4))
	var radius := clampf(maxf(footprint.x, footprint.y) * 0.55, 0.18, 1.4)
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.025
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.012
	ring.name = "Ring"
	_ghost.add_child(ring)
	_ghost.visible = false
	_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_pulse.tween_property(_material, "albedo_color:a", 0.18, 0.7)
	_pulse.tween_property(_material, "albedo_color:a", 0.34, 0.7)
	_follow.call_deferred()


## Puts the hologram on the landing spot, turned like the object will be.
func _follow() -> void:
	if not is_instance_valid(_ghost) or not is_instance_valid(_object):
		return
	if not bool(controller.get("_target_valid")):
		return
	var turns := int(_object.get_meta("turns", 0))
	var yaw := deg_to_rad(float(_object.get_meta("yaw", 0.0)))
	var scale_factor := float(_object.get_meta("growth_scale", 1.0))
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, turns * PI * 0.5 + yaw).scaled(Vector3.ONE * scale_factor), controller.get("_target"))
	# Wall pieces face the room the same way as the object.
	if _object.is_in_group("wall_mounted") or _object.is_in_group("ceiling_hung"):
		_ghost.global_basis = _object.global_basis
	_ghost.visible = true


func _on_dropped(object: Node3D) -> void:
	_clear()
	if impact_sound == null:
		return
	var footprint: Vector2 = object.get_meta("footprint", Vector2(0.4, 0.4))
	var size := clampf(footprint.x * footprint.y, 0.05, 2.0)
	_player.pitch_scale = clampf(1.35 - size * 0.4, 0.7, 1.35) * randf_range(0.96, 1.04)
	_player.volume_db = -10.0 + GameSettings.effects_db()
	_player.play()


func _clear() -> void:
	if _pulse:
		_pulse.kill()
		_pulse = null
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_object = null

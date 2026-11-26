extends Node
## Phase 4 zero-cost contact shadows: a soft radial dark brown-emerald
## blob (an unshaded multiply disc, assets/models/architecture/
## contact_shadow.glb, 24 triangles) just under every pot, table, bench and
## station, so each one sits firmly on the floor or table top without any
## extra light shadow. One shared mesh and material; the blob is a child of
## its object, so it follows it when dragged and goes with it when removed.
## Skips what hangs from the beams or walls, rugs and very large pieces.
## Added by RoomBuilder with every room.

const DISC := "res://assets/models/architecture/contact_shadow.glb"
const BLOB := "ContactShadow"
## Blob size against the object's footprint, and its height over the base.
const SPREAD := 1.3
const LIFT := 0.006
const MAX_FOOTPRINT := 3.5
## Light rescan for pieces that appear without an object_placed signal.
const RESCAN := 3.0

static var _mesh: Mesh
static var _material: StandardMaterial3D

var _timer := 1.0


func _ready() -> void:
	EventBus.object_placed.connect(func(object): _add(object))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = RESCAN
	for node in get_tree().get_nodes_in_group("draggable"):
		_add(node)


func _add(object) -> void:
	if not (object is Node3D) or not is_instance_valid(object) or object.has_node(BLOB) or object.is_queued_for_deletion():
		return
	if object.is_in_group("ceiling_hung") or object.is_in_group("wall_mounted") or object.scene_file_path.contains("rug"):
		return
	var size := _footprint(object)
	if size.x <= 0.0 or maxf(size.x, size.y) > MAX_FOOTPRINT:
		return
	var disc := _disc()
	if disc == null:
		return
	var blob := MeshInstance3D.new()
	blob.name = BLOB
	blob.mesh = disc
	blob.material_override = _shadow_material()
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = LIFT
	blob.scale = Vector3(size.x * SPREAD, 1.0, size.y * SPREAD)
	object.add_child(blob)


## The object's footprint: its collision box, else its "footprint" meta.
func _footprint(object: Node3D) -> Vector2:
	var shape := object.get_node_or_null("Collision") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		var box: Vector3 = (shape.shape as BoxShape3D).size
		return Vector2(box.x, box.z)
	var meta = object.get_meta("footprint", null)
	if meta is Vector2:
		return meta
	return Vector2.ZERO


static func _disc() -> Mesh:
	if _mesh == null and ResourceLoader.exists(DISC):
		var scene := (load(DISC) as PackedScene).instantiate()
		var found := scene.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			_mesh = (found[0] as MeshInstance3D).mesh
		scene.free()
	return _mesh


## Multiply blend: white leaves the floor as it is, the warm dark centre
## (brown with a hint of emerald) darkens it, fading out radially.
static func _shadow_material() -> StandardMaterial3D:
	if _material == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.5, 0.47, 0.4))
		gradient.set_color(1, Color(1, 1, 1))
		gradient.add_point(0.55, Color(0.8, 0.79, 0.74))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		_material.albedo_texture = texture
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_material.disable_receive_shadows = true
		_material.render_priority = -1
	return _material

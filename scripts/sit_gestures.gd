class_name SitGestures
extends SkeletonModifier3D
## Little things a seated customer does while waiting, layered on top of the
## model's Sit pose: reading a book, sipping tea, glancing at a watch, looking
## around and, once the wait gets long, tapping a foot.
##
## Works on the humans from tools/blender_humans.py (bones Head, Spine,
## UpperArm/LowerArm/Shin/Foot .L/.R, every bone's local X bends it forward).
## The props (book, teacup) hang from the forearms and show only while used.

## Seconds seated after which the customer gets impatient.
const IMPATIENT_AFTER := 25.0
## Where the hand is on a forearm bone (bones point up, the hand hangs below).
const HAND := Vector3(0.0, -0.3, 0.03)

const CALM := ["read", "tea", "watch", "look", "rest"]
const RESTLESS := ["tap", "watch", "tap", "look"]

## Per gesture: bone -> Euler offset (radians, bone-local), at full weight.
const POSES := {
	"read": {"UpperArm.L": Vector3(-0.55, 0, -0.3), "UpperArm.R": Vector3(-0.55, 0, 0.3),
		"LowerArm.L": Vector3(-0.45, 0, -0.35), "LowerArm.R": Vector3(-0.45, 0, 0.35),
		"Head": Vector3(0.45, 0, 0), "Spine": Vector3(0.08, 0, 0)},
	"tea": {"UpperArm.R": Vector3(-0.45, 0, 0.35), "LowerArm.R": Vector3(-0.9, 0, 0.3)},
	"sip": {"UpperArm.R": Vector3(-0.55, 0, 0.45), "LowerArm.R": Vector3(-1.75, 0, 0.35), "Head": Vector3(-0.15, 0, 0)},
	"watch": {"UpperArm.L": Vector3(-0.35, 0, -0.4), "LowerArm.L": Vector3(-0.7, 0, -0.5), "Head": Vector3(0.6, 0.3, 0)},
	"look": {},
	"rest": {"Spine": Vector3(-0.06, 0, 0), "Head": Vector3(-0.1, 0, 0)},
	"tap": {"Spine": Vector3(0.05, 0, 0)},
}

## The hands resting on the lap between gestures (the Sit pose alone keeps
## them a little out to the sides).
const LAP := {"UpperArm.L": Vector3(-0.12, 0, -0.2), "UpperArm.R": Vector3(-0.12, 0, 0.2),
	"LowerArm.L": Vector3(0.1, 0, -0.3), "LowerArm.R": Vector3(0.1, 0, 0.3)}

var seated_for := 0.0
var _gesture := "rest"
var _left := 2.0
var _weight := 0.0
var _clock := 0.0
var _last_ms := 0
var _bones := {}
var _book: Node3D
var _cup: Node3D
var _owner_npc: Node3D


## Adds the gestures to a seated model (once); null when its skeleton lacks
## the bones they need.
static func attach(npc: Node3D) -> SitGestures:
	var model := npc.get_node_or_null("Model")
	if model == null:
		return null
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var skeleton: Skeleton3D = found[0]
	for child in skeleton.get_children():
		if child is SitGestures:
			return child
	if skeleton.find_bone("LowerArm.R") < 0 or skeleton.find_bone("Head") < 0:
		return null
	var gestures := SitGestures.new()
	gestures.name = "SitGestures"
	gestures._owner_npc = npc
	skeleton.add_child(gestures)
	return gestures


func _ready() -> void:
	var skeleton := get_skeleton()
	for pose in POSES.values() + [LAP]:
		for bone in pose:
			_bones[bone] = skeleton.find_bone(bone)
	for bone in ["Foot.R", "Shin.R", "Head"]:
		_bones[bone] = skeleton.find_bone(bone)
	_book = _prop("LowerArm.L", _make_book(), Vector3(-0.11, 0.0, 0.06))
	_cup = _prop("LowerArm.R", _make_cup(), Vector3(0.0, -0.02, 0.06))
	_left = randf_range(1.0, 4.0)
	_last_ms = Time.get_ticks_msec()


## Seated again (or still): the clock of impatience starts over.
func restart() -> void:
	seated_for = 0.0
	_gesture = "rest"
	_weight = 0.0
	_left = randf_range(1.0, 3.0)
	active = true


func stop() -> void:
	active = false
	_book.visible = false
	_cup.visible = false


func _process_modification() -> void:
	var now := Time.get_ticks_msec()
	var delta := clampf((now - _last_ms) / 1000.0, 0.0, 0.1)
	_last_ms = now
	_clock += delta
	seated_for += delta
	_left -= delta
	if _left <= 0.0 and _weight <= 0.01:
		_next()
	# Ease in, hold, ease out over the last second.
	var target := 1.0 if _left > 0.6 else 0.0
	_weight = move_toward(_weight, target, delta * 2.2)
	var w := smoothstep(0.0, 1.0, _weight)
	_book.visible = _gesture == "read" and _weight > 0.35
	_cup.visible = _gesture == "tea" and _weight > 0.2
	var pose: Dictionary = POSES.get(_gesture, {})
	if _gesture == "tea":
		# Lifts the cup to the lips every few seconds.
		var sip := smoothstep(0.55, 0.95, sin(_clock * 1.1) * 0.5 + 0.5)
		pose = _mix(POSES.tea, POSES.sip, sip)
	for bone in LAP:
		if not pose.has(bone):
			_turn(bone, LAP[bone])
	for bone in pose:
		var rest: Vector3 = LAP.get(bone, Vector3.ZERO)
		_turn(bone, pose[bone] * w + rest * (1.0 - w))
	match _gesture:
		"look":
			_turn("Head", Vector3(0.05, sin(_clock * 0.7) * 0.6, 0) * w)
		"read":
			_turn("Head", Vector3(0, sin(_clock * 0.9) * 0.08, 0) * w)
		"tap":
			var beat := absf(sin(_clock * 9.0))
			_turn("Foot.R", Vector3(-0.35 * beat, 0, 0) * w)
			_turn("Head", Vector3(0, sin(_clock * 0.5) * 0.35, 0) * w)


func _next() -> void:
	var restless := seated_for > IMPATIENT_AFTER
	var pool: Array = RESTLESS if restless else CALM
	var choice: String = pool[randi() % pool.size()]
	if choice == _gesture:
		choice = pool[(pool.find(choice) + 1) % pool.size()]
	_gesture = choice
	match choice:
		"read":
			_left = randf_range(7.0, 11.0)
		"tea":
			_left = randf_range(6.0, 9.0)
		"watch":
			_left = 2.4
		"tap":
			_left = randf_range(3.0, 5.0)
		_:
			_left = randf_range(2.5, 4.5)
	if restless and is_instance_valid(_owner_npc) and _owner_npc.has_method("say") and randf() < 0.45:
		_owner_npc.say("…" if choice != "watch" else "Ça va être long…", 2.0)
		if _owner_npc.has_method("set_expression"):
			_owner_npc.set_expression("thinking")


func _turn(bone: String, euler: Vector3) -> void:
	var index: int = _bones.get(bone, -1)
	if index < 0 or euler == Vector3.ZERO:
		return
	var skeleton := get_skeleton()
	skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * Quaternion.from_euler(euler))


static func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for bone in a.keys() + b.keys():
		out[bone] = (a.get(bone, Vector3.ZERO) as Vector3).lerp(b.get(bone, Vector3.ZERO), t)
	return out


func _prop(bone: String, mesh: Node3D, offset: Vector3) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	get_skeleton().add_child(attachment)
	mesh.position = HAND + offset
	mesh.visible = false
	attachment.add_child(mesh)
	return mesh


static func _material(color: Color, roughness := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


## An open book: two tilted pages on a leather cover.
static func _make_book() -> Node3D:
	var book := Node3D.new()
	var colors := [Color(0.45, 0.2, 0.15), Color(0.2, 0.32, 0.45), Color(0.25, 0.4, 0.25)]
	var cover := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.012, 0.16)
	cover.mesh = box
	cover.material_override = _material(colors[randi() % colors.size()])
	book.add_child(cover)
	for side in [-1, 1]:
		var page := MeshInstance3D.new()
		var sheet := BoxMesh.new()
		sheet.size = Vector3(0.11, 0.018, 0.15)
		page.mesh = sheet
		page.material_override = _material(Color(0.95, 0.92, 0.82), 0.9)
		page.position = Vector3(side * 0.057, 0.012, 0)
		page.rotation.z = -side * 0.12
		book.add_child(page)
	# Facing the reader: tilted up towards the face.
	book.rotation = Vector3(1.9, 0, 0)
	return book


## A small teacup with its saucer-less handle and a hint of tea.
static func _make_cup() -> Node3D:
	var cup := Node3D.new()
	var body := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.042
	mesh.bottom_radius = 0.03
	mesh.height = 0.07
	mesh.radial_segments = 12
	body.mesh = mesh
	body.material_override = _material(Color(0.55, 0.72, 0.85), 0.3)
	cup.add_child(body)
	var tea := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.031
	disc.bottom_radius = 0.031
	disc.height = 0.004
	disc.radial_segments = 12
	tea.mesh = disc
	tea.material_override = _material(Color(0.55, 0.32, 0.12), 0.2)
	tea.position.y = 0.026
	cup.add_child(tea)
	var handle := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.01
	ring.outer_radius = 0.018
	ring.rings = 8
	ring.ring_segments = 6
	handle.mesh = ring
	handle.material_override = body.material_override
	handle.position = Vector3(0.04, 0.0, 0)
	handle.rotation.x = PI / 2
	cup.add_child(handle)
	return cup

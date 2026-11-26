extends Node3D
## Phase 4 architecture of the big shop (tools/blender_greenhouse_arch.py):
##   - an oak and wrought-iron king-post truss under every tie beam of the
##     cathedral glass roof (assets/models/architecture/roof_truss.glb,
##     1,368 triangles), its brass medallion at the skylight's middle;
##   - brass divider strips along both edges of the two paved aisles that
##     split the shop into its areas (brass_floor_trim.glb, 136 triangles).
## Both are MultiMeshes (one draw call per material), cast no shadow and
## have no collision: pure dressing, rebuilt with the room.
## Added by RoomBuilder for the 24 x 18 m shop only (tools/build_room_xl.py:
## walls 4 m, ridge 6.5 m along X, aisles at z = 6 and x = 9, 1.8 m wide).

const TRUSS := "res://assets/models/architecture/roof_truss.glb"
const TRIM := "res://assets/models/architecture/brass_floor_trim.glb"
## The truss origin: just under the wall top (the roof glass starts at 4 m).
const TRUSS_Y := 3.94
const TRIM_Y := 0.011
const TRIM_LENGTH := 2.0
## The paved aisles: [centre, axis (0 = along X, 1 = along Z)].
const AISLES := [[6.0, 0], [9.0, 1]]
const AISLE_HALF_WIDTH := 0.9
## The aisles stop 0.5 m from the walls.
const AISLE_MARGIN := 0.5

var room_builder: Node3D


func _ready() -> void:
	if room_builder == null:
		return
	var z_centre: float = room_builder.z_min + room_builder.depth * 0.5
	var trusses: Array[Transform3D] = []
	for x in room_builder.beam_xs:
		trusses.append(Transform3D(Basis(), Vector3(x, TRUSS_Y, z_centre)))
	_multimesh(TRUSS, trusses)
	_multimesh(TRIM, _trim_transforms())
	print("🏛️ Verrière : %d fermes chêne et fer forgé, baguettes de laiton le long des allées" % trusses.size())


## Strips along each aisle edge, cut where the other aisle crosses, each run
## split into equal segments (stretched a little to fill it exactly).
func _trim_transforms() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var lo := [room_builder.x_min + AISLE_MARGIN, room_builder.z_min + AISLE_MARGIN]
	var hi := [room_builder.x_max() - AISLE_MARGIN, room_builder.z_max() - AISLE_MARGIN]
	for aisle in AISLES:
		var centre: float = aisle[0]
		var axis: int = aisle[1]
		var other: Array = AISLES[1 - AISLES.find(aisle)]
		var gap0: float = float(other[0]) - AISLE_HALF_WIDTH
		var gap1: float = float(other[0]) + AISLE_HALF_WIDTH
		for run in [[lo[axis], gap0], [gap1, hi[axis]]]:
			var length: float = run[1] - run[0]
			if length < 0.5:
				continue
			var count := ceili(length / TRIM_LENGTH)
			var step := length / count
			for side in [-1.0, 1.0]:
				var across: float = centre + float(side) * AISLE_HALF_WIDTH
				for k in count:
					var along: float = run[0] + step * (k + 0.5)
					var stretch := Basis.from_scale(Vector3(step / TRIM_LENGTH, 1, 1))
					if axis == 0:
						out.append(Transform3D(stretch, Vector3(along, TRIM_Y, across)))
					else:
						out.append(Transform3D(Basis(Vector3.UP, PI / 2.0) * stretch, Vector3(across, TRIM_Y, along)))
	return out


func _multimesh(path: String, transforms: Array[Transform3D]) -> void:
	var mesh := _mesh_of(path)
	if mesh == null or transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## The first mesh of a Blender .glb (each Phase 4 asset is one joined mesh).
static func _mesh_of(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		push_warning("GreenhouseArchitecture: %s manquant" % path)
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	scene.free()
	return mesh

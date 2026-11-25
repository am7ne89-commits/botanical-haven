extends Node3D
class_name SkylightSunbeams
## Five fake sunbeams falling through the big shop's glass roof
## (shaders/fake_sunbeam.gdshader): open tapered tubes, one shared
## material, additive and depth-free, no lights, no fog. Their axis follows
## the real SunLight (its height is set by GraphicsQuality, the weather
## turns it through the day), checked twice a second; their tint and
## strength follow the weather's own light-shaft colour, so they turn
## golden at the golden hours and almost vanish at night or in the rain.
## Built by RoomBuilder for the Blender shop with the cathedral roof.

const SHADER := preload("res://shaders/fake_sunbeam.gdshader")
## Where each beam lands on the floor (x, z), round the Mother Tree's square
## and along the plant alley; and its radius at the floor.
const LANDINGS := [
	[Vector2(6.0, 2.5), 0.9], [Vector2(10.5, 1.2), 1.1], [Vector2(13.5, 4.5), 0.8],
	[Vector2(8.0, 8.5), 1.0], [Vector2(12.0, 9.5), 0.85],
]
## The beams start just under the glass, at this height.
const TOP := 4.6
## The weather's daytime shaft intensity (Weather PRESETS, day).
const DAY_SHAFT := 0.184
const MAX_INTENSITY := 0.14

## The RoomBuilder (untyped: its room bounds are script members).
var room_builder
var _material: ShaderMaterial
var _beams: Array[MeshInstance3D] = []
var _tick := 0.0


func _ready() -> void:
	name = "SkylightSunbeams"
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("intensity", MAX_INTENSITY)
	for entry in LANDINGS:
		var tube := CylinderMesh.new()
		# Narrower under the glass, wider where it lands; open ends.
		tube.top_radius = float(entry[1]) * 0.55
		tube.bottom_radius = float(entry[1])
		tube.height = 1.0
		tube.radial_segments = 12
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		tube.material = _material
		var beam := MeshInstance3D.new()
		beam.mesh = tube
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		beam.set_meta("landing", entry[0])
		add_child(beam)
		_beams.append(beam)
	_update()
	print("☀️ %d rayons de soleil sous la verrière (faux rayons additifs, sans brouillard volumétrique)" % _beams.size())


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	_update()


func _update() -> void:
	var scene := get_tree().current_scene
	var sun := scene.find_child("SunLight", true, false) as DirectionalLight3D if scene else null
	# The light travels along the sun's -Z; the beams point back up at it.
	var down := (-sun.global_basis.z).normalized() if sun else Vector3(0.6, -0.62, 0.1).normalized()
	if down.y > -0.2:
		down = Vector3(down.x, -0.2, down.z).normalized()
	var up := -down
	for beam in _beams:
		var landing: Vector2 = beam.get_meta("landing")
		var foot := Vector3(landing.x, 0.0, landing.y)
		var length := TOP / up.y
		# Keep the top inside the room (shorter beam rather than one poking
		# through a wall).
		if room_builder:
			var x0: float = room_builder.x_min + 0.4
			var x1: float = room_builder.x_max() - 0.4
			var z0: float = room_builder.z_min + 0.4
			var z1: float = room_builder.z_max() - 0.4
			for step in 8:
				var top := foot + up * length
				if top.x >= x0 and top.x <= x1 and top.z >= z0 and top.z <= z1:
					break
				length *= 0.85
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		# The tube's own Y axis along the beam, stretched to its length.
		var basis := Basis(side, up * length, side.cross(up).normalized())
		beam.global_transform = Transform3D(basis, foot + up * length * 0.5)
	# Tint and strength from the weather's own sunbeam colour.
	var builder_shaft: ShaderMaterial = room_builder.get("shaft_material") as ShaderMaterial if room_builder else null
	if builder_shaft:
		var colour = builder_shaft.get_shader_parameter("shaft_color")
		var strength = builder_shaft.get_shader_parameter("intensity")
		if colour is Color:
			_material.set_shader_parameter("tint", colour)
		if strength != null:
			_material.set_shader_parameter("intensity", MAX_INTENSITY * clampf(float(strength) / DAY_SHAFT, 0.0, 1.2))

extends StaticBody3D
## An odd object a strange customer puts on the counter. Click it for a
## close-up (the camera's inspection view). Built from simple meshes; its
## little motions are looping tweens.
##   gizmo  the travelling alchemist's clockwork device: brass box, turning
##          gears, a glass bulb and bursts of orange sparks
##   jar    the herbalist's live carnivorous plant in a glass jar, snapping
##   case   the collector's specimen case with glowing pinned samples and
##          a brass magnifying glass

const DESCRIPTIONS := {
	"gizmo": "Un automate d'alchimiste : ses engrenages crachent des étincelles.",
	"jar": "Une dionée vivante dans son bocal… elle claque des mâchoires !",
	"case": "Une vitrine de spécimens fluorescents, collection très rare.",
	"chest": "Un coffre mystérieux : sa serrure luit et le couvercle se soulève tout seul…",
	"enchanted": "Une plante enchantée : ses feuilles perdent leur lueur. Urgent !",
	"tools": "La trousse du restaurateur de serres : un sécateur grippé et des clés en laiton qui crachent des étincelles.",
	"wand": "Une baguette bloquée : sa pointe grésille sans jamais lancer de sort.",
}

@export var kind := "gizmo"

var _height := 0.25


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	match kind:
		"jar":
			_build_jar()
		"case":
			_build_case()
		"chest":
			_build_chest()
		"enchanted":
			_build_enchanted()
		"tools":
			_build_tools()
		"wand":
			_build_wand()
		_:
			_build_gizmo()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.26, _height, 0.22)
	shape.shape = box
	shape.position.y = _height * 0.5
	add_child(shape)


func interact() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("inspect"):
		camera.inspect(self)
	var ui: Node = get_tree().current_scene.get_node_or_null("UI/EconomyUI") if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr(DESCRIPTIONS.get(kind, "")))


## Where the inspection camera aims.
func inspect_height() -> float:
	return _height


func _build_gizmo() -> void:
	_height = 0.26
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var copper := _mat(Color(0.72, 0.42, 0.26), 0.35, 0.85)
	var dark := _mat(Color(0.15, 0.13, 0.12), 0.5, 0.6)
	_box(Vector3(0.2, 0.1, 0.14), Vector3(0, 0.05, 0), brass)
	_box(Vector3(0.21, 0.015, 0.15), Vector3(0, 0.1, 0), copper)
	for i in 3:
		var gear := Node3D.new()
		gear.position = Vector3(-0.06 + i * 0.06, 0.06 + (i % 2) * 0.02, 0.075)
		add_child(gear)
		var wheel := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.028 - i * 0.004
		disc.bottom_radius = disc.top_radius
		disc.height = 0.012
		disc.radial_segments = 10
		wheel.mesh = disc
		wheel.material_override = copper if i % 2 == 0 else brass
		wheel.rotation.x = PI * 0.5
		gear.add_child(wheel)
		for t in 6:
			var tooth := MeshInstance3D.new()
			var cube := BoxMesh.new()
			cube.size = Vector3(0.01, 0.01, 0.012)
			tooth.mesh = cube
			tooth.material_override = wheel.material_override
			var angle := t * TAU / 6.0
			tooth.position = Vector3(cos(angle), sin(angle), 0) * (disc.top_radius + 0.004)
			gear.add_child(tooth)
		var spin := gear.create_tween().set_loops()
		spin.tween_property(gear, "rotation:z", TAU * (1 if i % 2 == 0 else -1), 2.0 + i).as_relative()
	_cylinder(0.008, 0.008, 0.08, Vector3(0.05, 0.14, 0), dark)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1.0, 0.75, 0.4, 0.6)
	bulb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.6, 0.25)
	bulb.emission_energy_multiplier = 1.5
	_sphere(0.035, Vector3(0.05, 0.2, 0), bulb)
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(bulb, "emission_energy_multiplier", 3.0, 0.6)
	pulse.tween_property(bulb, "emission_energy_multiplier", 1.0, 0.6)
	add_child(_sparks(Vector3(0.05, 0.21, 0)))


func _build_jar() -> void:
	_height = 0.28
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 0.9, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var soil := _mat(Color(0.25, 0.17, 0.11), 0.9, 0.0)
	var green := _mat(Color(0.38, 0.62, 0.3), 0.4, 0.0)
	var red := _mat(Color(0.8, 0.2, 0.22), 0.4, 0.0)
	var cork := _mat(Color(0.62, 0.45, 0.3), 0.8, 0.0)
	_cylinder(0.075, 0.075, 0.03, Vector3(0, 0.015, 0), soil)
	_cylinder(0.01, 0.012, 0.08, Vector3(0, 0.07, 0), green)
	# The trap: two jaws that snap shut now and then.
	var trap := Node3D.new()
	trap.position = Vector3(0, 0.12, 0)
	add_child(trap)
	for side in [-1, 1]:
		var jaw := Node3D.new()
		jaw.rotation.z = side * 0.6
		trap.add_child(jaw)
		var lobe := MeshInstance3D.new()
		var half := SphereMesh.new()
		half.radius = 0.04
		half.height = 0.08
		half.is_hemisphere = true
		half.radial_segments = 12
		half.rings = 4
		lobe.mesh = half
		lobe.material_override = red if side < 0 else green
		lobe.scale = Vector3(1.0, 0.45, 0.7)
		lobe.position = Vector3(side * 0.02, 0.03, 0)
		lobe.rotation.z = side * PI * 0.5
		jaw.add_child(lobe)
		var snap := jaw.create_tween().set_loops()
		snap.tween_interval(1.6)
		snap.tween_property(jaw, "rotation:z", side * 0.05, 0.08)
		snap.tween_interval(0.5)
		snap.tween_property(jaw, "rotation:z", side * 0.6, 0.5).set_trans(Tween.TRANS_SINE)
	var shell := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.08
	tube.bottom_radius = 0.085
	tube.height = 0.24
	tube.radial_segments = 16
	shell.mesh = tube
	shell.material_override = glass
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position.y = 0.12
	add_child(shell)
	_cylinder(0.07, 0.07, 0.035, Vector3(0, 0.255, 0), cork)


func _build_case() -> void:
	_height = 0.14
	var wood := _mat(Color(0.42, 0.27, 0.16), 0.4, 0.0)
	var velvet := _mat(Color(0.25, 0.18, 0.32), 0.9, 0.0)
	var brass := _mat(Color(0.85, 0.66, 0.32), 0.3, 0.9)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.97, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	_box(Vector3(0.26, 0.05, 0.18), Vector3(0, 0.025, 0), wood)
	_box(Vector3(0.23, 0.005, 0.15), Vector3(0, 0.052, 0), velvet)
	var colors := [Color(0.55, 1.0, 0.7), Color(0.6, 0.85, 1.0), Color(1.0, 0.6, 0.95)]
	for i in colors.size():
		var specimen := StandardMaterial3D.new()
		specimen.albedo_color = colors[i]
		specimen.emission_enabled = true
		specimen.emission = colors[i]
		specimen.emission_energy_multiplier = 1.4
		var leaf := _sphere(0.022, Vector3(-0.07 + i * 0.07, 0.06, 0), specimen)
		leaf.scale = Vector3(1.0, 0.3, 1.8)
		leaf.rotation.y = 0.4 * (i - 1)
		_cylinder(0.003, 0.003, 0.02, Vector3(-0.07 + i * 0.07, 0.065, -0.03), brass)
	var lid := _box(Vector3(0.26, 0.005, 0.18), Vector3(0, 0.08, 0), glass)
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Magnifying glass beside the case.
	var loupe := Node3D.new()
	loupe.position = Vector3(0.17, 0.012, 0.06)
	loupe.rotation = Vector3(0, 0.6, 0)
	add_child(loupe)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.03
	torus.outer_radius = 0.037
	ring.mesh = torus
	ring.material_override = brass
	loupe.add_child(ring)
	var handle := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.007
	rod.bottom_radius = 0.009
	rod.height = 0.08
	handle.mesh = rod
	handle.material_override = wood
	handle.rotation.x = PI * 0.5
	handle.position = Vector3(0, 0, 0.075)
	loupe.add_child(handle)
	add_child(MagicSparkles.make(Vector3(0.24, 0.1, 0.16), Vector3(0, 0.1, 0), 6))


func _build_chest() -> void:
	_height = 0.18
	var wood := _mat(Color(0.32, 0.2, 0.12), 0.45, 0.0)
	var iron := _mat(Color(0.25, 0.24, 0.24), 0.4, 0.8)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.6, 0.4, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.6, 0.4, 1.0)
	glow.emission_energy_multiplier = 2.0
	_box(Vector3(0.24, 0.11, 0.15), Vector3(0, 0.055, 0), wood)
	for x in [-0.09, 0.09]:
		_box(Vector3(0.015, 0.115, 0.155), Vector3(x, 0.056, 0), iron)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.11, -0.075)
	add_child(lid)
	var top := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.24, 0.05, 0.15)
	top.mesh = lid_mesh
	top.material_override = wood
	top.position = Vector3(0, 0.025, 0.075)
	lid.add_child(top)
	_box(Vector3(0.03, 0.03, 0.01), Vector3(0, 0.09, 0.077), glow)
	var light_inside := _box(Vector3(0.2, 0.004, 0.12), Vector3(0, 0.108, 0), glow)
	light_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var peek := lid.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	peek.tween_interval(2.0)
	peek.tween_property(lid, "rotation:x", -0.35, 0.4)
	peek.tween_interval(0.6)
	peek.tween_property(lid, "rotation:x", 0.0, 0.25)
	add_child(MagicSparkles.make(Vector3(0.2, 0.15, 0.12), Vector3(0, 0.18, 0), 6))


func _build_enchanted() -> void:
	_height = 0.3
	var pot := _mat(Color(0.55, 0.42, 0.62), 0.5, 0.0)
	_cylinder(0.07, 0.055, 0.1, Vector3(0, 0.05, 0), pot)
	var leaf_material := StandardMaterial3D.new()
	leaf_material.albedo_color = Color(0.4, 0.75, 0.6)
	leaf_material.emission_enabled = true
	leaf_material.emission = Color(0.4, 0.95, 0.75)
	leaf_material.emission_energy_multiplier = 1.0
	for i in 6:
		var stem := Node3D.new()
		stem.position = Vector3(0, 0.1, 0)
		stem.rotation = Vector3(0.6, i * TAU / 6.0, 0)
		add_child(stem)
		var leaf := MeshInstance3D.new()
		var blade := SphereMesh.new()
		blade.radius = 0.04
		blade.height = 0.08
		blade.radial_segments = 8
		blade.rings = 4
		leaf.mesh = blade
		leaf.material_override = leaf_material
		leaf.scale = Vector3(0.6, 0.15, 1.6)
		leaf.position = Vector3(0, 0.03, 0.07)
		stem.add_child(leaf)
		var droop := stem.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		droop.tween_property(stem, "rotation:x", 1.0, 1.6 + i * 0.1)
		droop.tween_property(stem, "rotation:x", 0.6, 1.6 + i * 0.1)
	var fade := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	fade.tween_property(leaf_material, "emission_energy_multiplier", 0.15, 1.4)
	fade.tween_property(leaf_material, "emission_energy_multiplier", 1.0, 1.4)


func _build_tools() -> void:
	_height = 0.12
	var iron := _mat(Color(0.35, 0.35, 0.38), 0.4, 0.85)
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.6, 0.0)
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.4, 0.8, 1.0)
	rune.emission_enabled = true
	rune.emission = Color(0.4, 0.8, 1.0)
	rune.emission_energy_multiplier = 1.2
	# Hammer: head with a glowing rune and a crack, handle.
	var hammer := Node3D.new()
	hammer.rotation.y = 0.4
	add_child(hammer)
	var head := _box(Vector3(0.12, 0.05, 0.05), Vector3(-0.04, 0.03, 0), iron)
	head.reparent(hammer, false)
	var mark := _box(Vector3(0.03, 0.052, 0.01), Vector3(-0.04, 0.03, 0.026), rune)
	mark.reparent(hammer, false)
	var handle := _cylinder(0.01, 0.012, 0.22, Vector3(0.08, 0.015, 0), wood)
	handle.rotation.z = PI * 0.5
	handle.reparent(hammer, false)
	# Tongs, slightly open.
	for side in [-1, 1]:
		var arm := _box(Vector3(0.2, 0.012, 0.012), Vector3(0.02, 0.008, 0.08 + side * 0.012), iron)
		arm.rotation.y = side * 0.08
	var flicker := create_tween().set_loops()
	flicker.tween_property(rune, "emission_energy_multiplier", 0.1, 0.12)
	flicker.tween_property(rune, "emission_energy_multiplier", 1.6, 0.08)
	flicker.tween_interval(0.9)
	add_child(_sparks(Vector3(-0.04, 0.06, 0)))


func _build_wand() -> void:
	_height = 0.12
	var wood := _mat(Color(0.3, 0.18, 0.1), 0.45, 0.0)
	var tip := StandardMaterial3D.new()
	tip.albedo_color = Color(0.8, 0.6, 1.0)
	tip.emission_enabled = true
	tip.emission = Color(0.8, 0.6, 1.0)
	tip.emission_energy_multiplier = 1.0
	_box(Vector3(0.2, 0.02, 0.1), Vector3(0, 0.01, 0), _mat(Color(0.25, 0.18, 0.3), 0.8, 0.0))
	var wand := _cylinder(0.006, 0.011, 0.26, Vector3(0, 0.035, 0), wood)
	wand.rotation = Vector3(0, 0.3, PI * 0.5)
	var spark := _sphere(0.014, Vector3(0.125, 0.035, -0.04), tip)
	var sputter := create_tween().set_loops()
	sputter.tween_property(tip, "emission_energy_multiplier", 3.0, 0.1)
	sputter.tween_property(tip, "emission_energy_multiplier", 0.2, 0.15)
	sputter.tween_interval(0.6)
	sputter.parallel().tween_property(spark, "scale", Vector3.ONE * 1.6, 0.1)
	sputter.tween_property(spark, "scale", Vector3.ONE, 0.2)
	add_child(MagicSparkles.make(Vector3(0.08, 0.08, 0.08), Vector3(0.125, 0.06, -0.04), 4))


func _sparks(at: Vector3) -> GPUParticles3D:
	var sparks := GPUParticles3D.new()
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 0.25
	process.initial_velocity_max = 0.55
	process.gravity = Vector3(0, -1.2, 0)
	process.scale_min = 0.5
	process.scale_max = 1.0
	sparks.process_material = process
	var dot := SphereMesh.new()
	dot.radius = 0.006
	dot.height = 0.012
	dot.radial_segments = 4
	dot.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.65, 0.25)
	dot.material = glow
	sparks.draw_pass_1 = dot
	sparks.amount = 10
	sparks.lifetime = 0.7
	sparks.explosiveness = 0.6
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.position = at
	return sparks


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, material)


func _cylinder(top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _add(mesh, at, material)


func _sphere(radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return _add(mesh, at, material)


func _add(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance

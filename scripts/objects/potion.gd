extends StaticBody3D
## A potion for sale and display (shelves, tables, the counter): a corked
## glass flask with a softly pulsing glowing liquid and a few tiny bubbles
## rising inside. One looping tween and one 4-particle emitter per flask.
##   luck    Potion de Chance (golden yellow, round flask)
##   growth  Élixir de Pousse Rapide (neon green, tall flask)
##   calm    Potion d'Apaisement (midnight blue, square bottle)

const KINDS := {
	"luck": {"color": Color(1.0, 0.8, 0.25), "text": "Potion de Chance : un parfum de miel et de trèfle doré."},
	"growth": {"color": Color(0.45, 1.0, 0.35), "text": "Élixir de Pousse Rapide : il pétille comme une pousse au printemps."},
	"calm": {"color": Color(0.22, 0.32, 0.85), "text": "Potion d'Apaisement : un bleu nuit qui calme les esprits."},
	"energy": {"color": Color(0.35, 1.0, 0.3), "text": "Potion d'Énergie : un vert néon qui réveille plantes et clients."},
	"fluo": {"color": Color(0.3, 1.0, 0.95), "text": "Élixir Fluorescent : il brille dans le noir, cyan et rose."},
	"infusion": {"color": Color(0.35, 0.6, 1.0), "text": "Infusion Apaisante : un bleu doux à l'odeur de camomille."},
	"spark": {"color": Color(1.0, 0.78, 0.25), "text": "Potion d'Étincelle : de l'or liquide qui crépite d'étincelles."},
}

@export var kind := "luck"

static var _bubble_process: ParticleProcessMaterial
static var _bubble_mesh: SphereMesh


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	var color: Color = KINDS.get(kind, KINDS.luck).color
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.92, 0.97, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.4
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = color
	liquid.emission_enabled = true
	liquid.emission = color
	liquid.emission_energy_multiplier = 0.8
	liquid.roughness = 0.1
	var cork := StandardMaterial3D.new()
	cork.albedo_color = Color(0.62, 0.45, 0.3)
	cork.roughness = 0.85
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.68, 0.34)
	brass.metallic = 0.9
	brass.roughness = 0.28
	var neck_y := 0.0
	match kind:
		"energy":
			# Tall thin flask with a bulb at the bottom.
			_add(_sphere(0.04), liquid, Vector3(0, 0.04, 0))
			_add(_cylinder(0.014, 0.016, 0.1), liquid, Vector3(0, 0.1, 0))
			_add(_sphere(0.05), glass, Vector3(0, 0.045, 0), true)
			_add(_cylinder(0.02, 0.022, 0.13), glass, Vector3(0, 0.12, 0), true)
			neck_y = 0.18
		"fluo":
			# Double bulb: cyan below, pink glow above.
			var pink: StandardMaterial3D = liquid.duplicate()
			pink.albedo_color = Color(1.0, 0.45, 0.85)
			pink.emission = Color(1.0, 0.45, 0.85)
			_add(_sphere(0.045), liquid, Vector3(0, 0.05, 0))
			_add(_sphere(0.03), pink, Vector3(0, 0.125, 0))
			_add(_sphere(0.055), glass, Vector3(0, 0.055, 0), true)
			_add(_sphere(0.038), glass, Vector3(0, 0.128, 0), true)
			neck_y = 0.15
		"infusion":
			# Teardrop flask.
			_add(_sphere(0.05), liquid, Vector3(0, 0.05, 0))
			_add(_cylinder(0.012, 0.045, 0.06), liquid, Vector3(0, 0.1, 0))
			_add(_sphere(0.06), glass, Vector3(0, 0.055, 0), true)
			_add(_cylinder(0.016, 0.055, 0.08), glass, Vector3(0, 0.11, 0), true)
			neck_y = 0.14
		"spark":
			# Faceted diamond bottle with sparks rising from it.
			var gem := BoxMesh.new()
			gem.size = Vector3(0.07, 0.07, 0.07)
			var core := _add(gem, liquid, Vector3(0, 0.06, 0))
			core.rotation = Vector3(PI * 0.25, 0, PI * 0.25)
			var shell := BoxMesh.new()
			shell.size = Vector3(0.085, 0.085, 0.085)
			var facets := _add(shell, glass, Vector3(0, 0.065, 0), true)
			facets.rotation = Vector3(PI * 0.25, 0, PI * 0.25)
			add_child(MagicSparkles.make(Vector3(0.12, 0.12, 0.12), Vector3(0, 0.2, 0), 5))
			neck_y = 0.12
		"growth":
			_add(_cylinder(0.032, 0.04, 0.13), liquid, Vector3(0, 0.07, 0))
			_add(_cylinder(0.04, 0.05, 0.18), glass, Vector3(0, 0.09, 0), true)
			neck_y = 0.18
		"calm":
			var box := BoxMesh.new()
			box.size = Vector3(0.08, 0.1, 0.08)
			_add(box, liquid, Vector3(0, 0.055, 0))
			var shell := BoxMesh.new()
			shell.size = Vector3(0.095, 0.13, 0.095)
			_add(shell, glass, Vector3(0, 0.065, 0), true)
			neck_y = 0.13
		_:
			_add(_sphere(0.052), liquid, Vector3(0, 0.055, 0))
			_add(_sphere(0.065), glass, Vector3(0, 0.065, 0), true)
			neck_y = 0.12
	_add(_cylinder(0.016, 0.018, 0.05), glass, Vector3(0, neck_y + 0.02, 0), true)
	_add(_cylinder(0.019, 0.019, 0.01), brass, Vector3(0, neck_y + 0.045, 0))
	_add(_cylinder(0.016, 0.014, 0.025), cork, Vector3(0, neck_y + 0.06, 0))
	# Soft pulsing glow.
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(liquid, "emission_energy_multiplier", 1.6, 1.2 + randf() * 0.4)
	pulse.tween_property(liquid, "emission_energy_multiplier", 0.7, 1.2 + randf() * 0.4)
	add_child(_bubbles(color, neck_y))
	var shape := CollisionShape3D.new()
	var capsule := BoxShape3D.new()
	capsule.size = Vector3(0.14, neck_y + 0.08, 0.14)
	shape.shape = capsule
	shape.position.y = (neck_y + 0.08) * 0.5
	add_child(shape)


## Clicking the flask tells what it is and opens the vial inventory.
func interact() -> void:
	var vials := get_tree().get_first_node_in_group("counter_customers")
	if vials and vials.has_method("open_vials"):
		vials.open_vials()
	var ui: Node = get_tree().current_scene.get_node_or_null("UI/EconomyUI") if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr(KINDS.get(kind, KINDS.luck).text))


func _bubbles(color: Color, height: float) -> GPUParticles3D:
	if _bubble_process == null:
		_bubble_process = ParticleProcessMaterial.new()
		_bubble_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_bubble_process.emission_sphere_radius = 0.02
		_bubble_process.direction = Vector3.UP
		_bubble_process.spread = 10.0
		_bubble_process.initial_velocity_min = 0.03
		_bubble_process.initial_velocity_max = 0.05
		_bubble_process.gravity = Vector3.ZERO
		_bubble_mesh = SphereMesh.new()
		_bubble_mesh.radius = 0.004
		_bubble_mesh.height = 0.008
		_bubble_mesh.radial_segments = 4
		_bubble_mesh.rings = 2
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.albedo_color = Color(1, 1, 1, 0.8)
		shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble_mesh.material = shine
	var bubbles := GPUParticles3D.new()
	bubbles.process_material = _bubble_process
	bubbles.draw_pass_1 = _bubble_mesh
	bubbles.amount = 4
	bubbles.lifetime = maxf(0.8, height * 12.0)
	bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubbles.position = Vector3(0, 0.025, 0)
	bubbles.visibility_aabb = AABB(Vector3(-0.1, -0.05, -0.1), Vector3(0.2, 0.3, 0.2))
	return bubbles


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	return mesh


func _add(mesh: Mesh, material: Material, at: Vector3, no_shadow := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	if no_shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

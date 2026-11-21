extends Node3D
## Watering can: while watering mode is on, a little can follows the mouse.
## Watering a plant brings the runic watering can (Blender:
## assets/models/props/runic_watering_can.glb, hammered copper with glowing
## gold runes) over it: it tilts and pours a sparkling stream of water and
## golden glints from its spout, darkens the soil in the pot for a while,
## leaves a little halo of golden moisture on the earth, and the plant gives
## a happy little bounce.

@export var controller: Node3D
## Where the cursor icon is shown.
@export var ui_layer: CanvasLayer
@export var can_icon: Texture2D
@export var prune_icon: Texture2D
@export var mist_icon: Texture2D
@export var wipe_icon: Texture2D
@export var spray_icon: Texture2D
@export var paint_icon: Texture2D
@export var fertilizer_icon: Texture2D
@export var water_sound: AudioStream
@export_range(-40.0, 6.0) var volume_db := -8.0
## How long the soil stays dark before drying.
@export var wet_time := 25.0

var _cursor: TextureRect
var _player: AudioStreamPlayer
var _drop_process: ParticleProcessMaterial
var _drop_mesh: QuadMesh
var _wet_material: StandardMaterial3D
const CAN_MODEL := "res://assets/models/props/runic_watering_can.glb"
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float fade = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.12, 0.0, abs(r - 0.78)) * 0.8 + smoothstep(0.9, 0.2, r) * 0.25;
	float glint = step(0.92, fract(sin(dot(floor(p * 9.0), vec2(12.9898, 78.233))) * 43758.5453)) * step(r, 0.85) * (0.5 + 0.5 * sin(TIME * 4.0 + p.x * 9.0));
	ALBEDO = vec3(1.0, 0.8, 0.35);
	ALPHA = clamp((ring + glint * 0.8) * fade, 0.0, 1.0);
}
"""
var _can_scene: PackedScene


func _ready() -> void:
	_cursor = TextureRect.new()
	_cursor.texture = can_icon
	_cursor.custom_minimum_size = Vector2(48, 48)
	_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cursor.size = Vector2(48, 48)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.visible = false
	if ui_layer:
		ui_layer.add_child.call_deferred(_cursor)
	_player = AudioStreamPlayer.new()
	_player.stream = water_sound
	_player.volume_db = volume_db + GameSettings.effects_db()
	add_child(_player)
	_build_resources()
	if controller:
		controller.plant_watered.connect(water)
		controller.tool_changed.connect(_on_tool_changed)


## The cursor shows the tool in hand.
func _on_tool_changed(tool: String) -> void:
	_cursor.visible = tool != ""
	_cursor.texture = {"water": can_icon, "prune": prune_icon, "mist": mist_icon, "wipe": wipe_icon, "spray": spray_icon, "paint": paint_icon, "fertilize": fertilizer_icon}.get(tool, can_icon)


func _process(_delta: float) -> void:
	if _cursor.visible:
		_cursor.position = get_viewport().get_mouse_position() + Vector2(6, -44)


func water(plant: Node3D) -> void:
	var pot := plant.get_node_or_null("Pot") as MeshInstance3D
	if pot == null:
		return
	var aabb := pot.get_aabb()
	var top := pot.position + Vector3(0, aabb.end.y, 0)
	var radius := minf(aabb.size.x, aabb.size.z) * 0.42

	# Drops falling onto the pot from a little above.
	var drops := GPUParticles3D.new()
	drops.process_material = _drop_process
	drops.draw_pass_1 = _drop_mesh
	drops.amount = 40
	drops.lifetime = 0.7
	drops.one_shot = true
	drops.explosiveness = 0.0
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(drops)
	drops.position = top + Vector3(0, 0.45, 0)
	drops.emitting = true
	get_tree().create_timer(2.0).timeout.connect(drops.queue_free)

	_wet_soil(plant, top, radius)
	_bubbles(plant, top, radius)
	_pour_can(plant, top)
	_golden_halo(plant, top, radius)

	var base := float(plant.get_meta("growth_scale", 1.0))
	var tween := plant.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.35)
	tween.tween_property(plant, "scale", Vector3(1.06, 0.94, 1.06) * base, 0.12)
	tween.tween_property(plant, "scale", Vector3(0.97, 1.05, 0.97) * base, 0.14)
	tween.tween_property(plant, "scale", Vector3.ONE * base, 0.2)
	if water_sound:
		_player.pitch_scale = randf_range(0.95, 1.05)
		_player.play()


## The runic can comes over the pot, tilts and pours a sparkling stream,
## then lifts away.
func _pour_can(plant: Node3D, top: Vector3) -> void:
	if _can_scene == null and ResourceLoader.exists(CAN_MODEL):
		_can_scene = load(CAN_MODEL)
	if _can_scene == null:
		return
	var old := plant.get_node_or_null("RunicCan")
	if old:
		old.queue_free()
	var can := _can_scene.instantiate() as Node3D
	can.name = "RunicCan"
	plant.add_child(can)
	# Undo the plant's own growth scale so the can keeps its real size.
	var base := maxf(float(plant.get_meta("growth_scale", 1.0)), 0.05)
	can.scale = Vector3.ONE * (1.0 / base)
	var rest := top + Vector3(-0.32, 0.42, 0) / base
	can.position = rest + Vector3(-0.1, 0.12, 0) / base
	can.rotation.z = 0.0
	var tween := can.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(can, "position", rest, 0.25)
	tween.tween_property(can, "rotation:z", -0.75, 0.25)
	tween.tween_callback(_stream.bind(can, plant, top))
	tween.tween_interval(0.9)
	tween.tween_property(can, "rotation:z", 0.0, 0.25)
	tween.parallel().tween_property(can, "position", rest + Vector3(-0.1, 0.18, 0) / base, 0.3)
	tween.tween_property(can, "scale", Vector3.ONE * 0.01, 0.2)
	tween.tween_callback(can.queue_free)


## Water and golden glints from the spout down to the soil.
func _stream(can: Node3D, plant: Node3D, top: Vector3) -> void:
	if not is_instance_valid(can) or not is_instance_valid(plant):
		return
	var tip := can.find_child("SpoutTip", true, false) as Node3D
	var from: Vector3 = tip.global_position if tip else can.global_position
	var to: Vector3 = plant.to_global(top)
	for k in 2:
		var p := CPUParticles3D.new()
		p.local_coords = false
		p.amount = 40 if k == 0 else 26
		p.lifetime = 0.55
		p.emitting = true
		p.direction = (to - from).normalized()
		p.spread = 4.0 if k == 0 else 14.0
		p.initial_velocity_min = from.distance_to(to) * 1.2
		p.initial_velocity_max = from.distance_to(to) * 1.5
		p.gravity = Vector3(0, -3.0, 0)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.018, 0.03) if k == 0 else Vector2(0.022, 0.022)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.65, 0.88, 1.0, 0.9) if k == 0 else Color(1.0, 0.86, 0.4, 1.0)
		m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
		quad.material = m
		p.mesh = quad
		get_tree().current_scene.add_child(p)
		p.global_position = from
		get_tree().create_timer(0.85).timeout.connect(_stop.bind(p))
		get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _stop(p: CPUParticles3D) -> void:
	if is_instance_valid(p):
		p.emitting = false


## A little halo of golden moisture on the earth, fading with the wet soil.
func _golden_halo(plant: Node3D, top: Vector3, radius: float) -> void:
	var halo := plant.get_node_or_null("GoldenHalo") as MeshInstance3D
	if halo == null:
		halo = MeshInstance3D.new()
		halo.name = "GoldenHalo"
		var quad := QuadMesh.new()
		quad.size = Vector2(radius * 2.4, radius * 2.4)
		quad.orientation = PlaneMesh.FACE_Y
		halo.mesh = quad
		var shader := Shader.new()
		shader.code = HALO_SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		halo.material_override = material
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plant.add_child(halo)
		halo.position = top + Vector3(0, 0.008, 0)
	var mat := halo.material_override as ShaderMaterial
	var tween := halo.create_tween()
	tween.tween_interval(0.6)
	tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 0.0, 1.0, 0.5)
	tween.tween_interval(wet_time * 0.6)
	tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 1.0, 0.0, 3.0)


## A dark, slightly glossy disc on top of the soil that fades as it dries.
func _wet_soil(plant: Node3D, top: Vector3, radius: float) -> void:
	var wet := plant.get_node_or_null("WetSoil") as MeshInstance3D
	if wet == null:
		var disc := CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius
		disc.height = 0.004
		wet = MeshInstance3D.new()
		wet.name = "WetSoil"
		wet.mesh = disc
		wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wet.material_override = _wet_material.duplicate()
		plant.add_child(wet)
		wet.position = top + Vector3(0, 0.004, 0)
	var material := wet.material_override as StandardMaterial3D
	var tween := wet.create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(material, "albedo_color:a", 0.85, 0.6)
	tween.tween_interval(wet_time)
	tween.tween_property(material, "albedo_color:a", 0.0, 4.0)


func _build_resources() -> void:
	_drop_process = ParticleProcessMaterial.new()
	_drop_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_drop_process.emission_sphere_radius = 0.06
	_drop_process.direction = Vector3(0, -1, 0)
	_drop_process.spread = 12.0
	_drop_process.initial_velocity_min = 0.3
	_drop_process.initial_velocity_max = 0.6
	_drop_process.gravity = Vector3(0, -4.0, 0)
	_drop_process.scale_min = 0.7
	_drop_process.scale_max = 1.2
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.6, 0.82, 1.0, 0.85)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_drop_mesh = QuadMesh.new()
	_drop_mesh.size = Vector2(0.025, 0.045)
	_drop_mesh.material = material
	_wet_material = StandardMaterial3D.new()
	_wet_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet_material.albedo_color = Color(0.17, 0.11, 0.07, 0.0)
	_wet_material.roughness = 0.25


## Little bubbles fizzing up from the soil and a ripple spreading across it.
func _bubbles(plant: Node3D, top: Vector3, radius: float) -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = radius * 0.7
	process.direction = Vector3(0, 1, 0)
	process.spread = 20.0
	process.initial_velocity_min = 0.08
	process.initial_velocity_max = 0.2
	process.gravity = Vector3(0, 0.25, 0)
	process.scale_min = 0.5
	process.scale_max = 1.3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(0.85, 0.95, 1.0, 0.75)
	var bubble := SphereMesh.new()
	bubble.radius = 0.014
	bubble.height = 0.028
	bubble.radial_segments = 8
	bubble.rings = 4
	bubble.material = material
	var fizz := GPUParticles3D.new()
	fizz.process_material = process
	fizz.draw_pass_1 = bubble
	fizz.amount = 24
	fizz.lifetime = 0.9
	fizz.one_shot = true
	fizz.explosiveness = 0.3
	fizz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(fizz)
	fizz.position = top + Vector3(0, 0.02, 0)
	get_tree().create_timer(0.45).timeout.connect(func(): fizz.emitting = true)
	get_tree().create_timer(2.0).timeout.connect(fizz.queue_free)

	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.albedo_color = Color(0.75, 0.9, 1.0, 0.8)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	torus.material = ring_material
	var ripple := MeshInstance3D.new()
	ripple.mesh = torus
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(ripple)
	ripple.position = top + Vector3(0, 0.012, 0)
	ripple.scale = Vector3(0.05, 0.2, 0.05)
	ripple.visible = false
	var tween := ripple.create_tween()
	tween.tween_interval(0.4)
	tween.tween_callback(func(): ripple.visible = true)
	tween.set_parallel()
	tween.tween_property(ripple, "scale", Vector3(radius, 0.2, radius), 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_material, "albedo_color:a", 0.0, 0.6)
	tween.chain().tween_callback(ripple.queue_free)

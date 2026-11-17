extends Node3D
## Watering can: while watering mode is on, a little can follows the mouse.
## Watering a plant pours drops over it, darkens the soil in its pot for a
## while and gives the plant a happy little bounce.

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

	var base := float(plant.get_meta("growth_scale", 1.0))
	var tween := plant.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.35)
	tween.tween_property(plant, "scale", Vector3(1.06, 0.94, 1.06) * base, 0.12)
	tween.tween_property(plant, "scale", Vector3(0.97, 1.05, 0.97) * base, 0.14)
	tween.tween_property(plant, "scale", Vector3.ONE * base, 0.2)
	if water_sound:
		_player.pitch_scale = randf_range(0.95, 1.05)
		_player.play()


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

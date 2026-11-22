extends Node
## Seasons (autoload): dynamic seasons and living weather through the glass.
## The calendar's season (EventManager: spring, summer, autumn, winter)
## hangs a light seasonal decoration across the top of every window of the
## room (assets/models/props/seasonal_decor.glb, Blender: an autumn leaf
## garland, spring paper lanterns, winter crystal snowflakes; summer leaves
## the windows bare to the sun). The weather (Weather) shows behind the
## stained glass: in the rain, drops run down the panes (and the air gets
## more humid for the plants, PlantManager), in the morning mist a soft veil
## lingers, and the plants' needs follow: sun dries the pots faster and
## lights the leaves, rain and mist slow the watering and dim the light.
## In front of every window a soft FogVolume box gives the sun's golden rays
## something to light up (the volumetric fog of GraphicsQuality has no
## density elsewhere), thicker in the morning mist, with grains of golden
## dust drifting slowly in the light (they fade with the sunbeam, Weather's
## "dust_motes").

const DECOR := "res://assets/models/props/seasonal_decor.glb"
const SETS := ["Spring", "", "Autumn", "Winter"]
enum Mode { DAY, RAIN, NIGHT, MIST, SNOW }

var _tick := 0.0
var _room: Node3D
var _decor: Array = []
var _drops: Array = []
var _fog: Array = []
var _room_motes: GPUParticles3D
var _shown_season := -2
var _shown_mode := -1


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 2.0
	var scene := get_tree().current_scene
	var room := scene.find_child("RoomBuilder", true, false) as Node3D if scene else null
	if room != _room:
		_room = room
		_shown_season = -2
		_shown_mode = -1
	if _room == null:
		return
	var s := season()
	if s != _shown_season or not _all_valid(_decor):
		_shown_season = s
		_hang_decor(s)
	var mode := _mode()
	if mode != _shown_mode or not _all_valid(_drops):
		_shown_mode = mode
		_window_weather(mode)
		refresh_fog()
	elif _fog.is_empty() or not _all_valid(_fog):
		refresh_fog()


func _ready() -> void:
	add_to_group("window_fog")


## Golden fireflies drifting slowly through the whole shop, always.
func _ensure_room_motes() -> void:
	if is_instance_valid(_room_motes) or _room == null:
		return
	var w := float(_room.get("width")) if _room.get("width") != null else 10.0
	var d := float(_room.get("depth")) if _room.get("depth") != null else 10.0
	var x0 := float(_room.get("x_min")) if _room.get("x_min") != null else -3.0
	var z0 := float(_room.get("z_min")) if _room.get("z_min") != null else -3.0
	_room_motes = MagicSparkles.make(Vector3(w - 1.0, 2.0, d - 1.0), Vector3.ZERO, 70)
	_room_motes.name = "RoomFireflies"
	_room_motes.lifetime = 6.0
	_room_motes.preprocess = 4.0
	var motion := _room_motes.process_material as ParticleProcessMaterial
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = 0.02
	motion.initial_velocity_max = 0.08
	motion.gravity = Vector3.ZERO
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.6
	motion.scale_min = 1.0
	motion.scale_max = 1.8
	_room.add_child(_room_motes)
	_room_motes.global_position = Vector3(x0 + w * 0.5, 1.3, z0 + d * 0.5)
	print("✨ Lucioles dorées dans toute la boutique")


## Rebuilds the golden fog boxes in front of the windows.
func refresh_fog() -> void:
	for node in _fog:
		if is_instance_valid(node):
			node.queue_free()
	_fog.clear()
	if _room == null or not is_instance_valid(_room):
		return
	_ensure_room_motes()
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var misty := _mode() == Mode.MIST
	for window in _windows():
		var size: Vector2 = window.get("size", Vector2(1.2, 1.0))
		var basis: Basis = window.basis
		var volume := FogVolume.new()
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		volume.size = Vector3(size.x * 1.1, size.y * 1.4 + 0.6, 2.4)
		var material := FogMaterial.new()
		material.density = 0.09 if misty else 0.05
		material.albedo = Color(1.0, 0.93, 0.8)
		material.edge_fade = 0.7
		material.height_falloff = 0.0
		volume.material = material
		_room.add_child(volume)
		volume.global_transform = Transform3D(basis, window.center + basis.z * 1.2 - Vector3(0, 0.2, 0))
		_fog.append(volume)
		# Golden dust floating in the rays (a light GPU emitter per window).
		var dust := MagicSparkles.make(Vector3(size.x, size.y * 1.3, 2.0), Vector3.ZERO, 22)
		dust.name = "SunDust"
		dust.lifetime = 7.0
		dust.preprocess = 5.0
		var motion := dust.process_material as ParticleProcessMaterial
		motion.direction = Vector3(0.3, -0.2, 0.0)
		motion.spread = 180.0
		motion.initial_velocity_min = 0.01
		motion.initial_velocity_max = 0.04
		motion.gravity = Vector3(0, -0.006, 0)
		motion.turbulence_enabled = true
		motion.turbulence_noise_strength = 0.3
		motion.turbulence_noise_speed_random = 0.2
		dust.add_to_group("dust_motes")
		_room.add_child(dust)
		dust.global_transform = Transform3D(basis, window.center + basis.z * 1.2)
		_fog.append(dust)


func _all_valid(nodes: Array) -> bool:
	for node in nodes:
		if not is_instance_valid(node):
			return false
	return true


func season() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.season()) if calendar and calendar.has_method("season") else 0


func _weather() -> Node:
	return get_tree().get_first_node_in_group("weather")


func _mode() -> int:
	var weather := _weather()
	return int(weather.mode) if weather else Mode.DAY


## How fast the pots dry out: sun faster, rain and mist slower (PlantManager).
func water_factor() -> float:
	match _mode():
		Mode.DAY:
			return 1.2 if season() == 1 else 1.0
		Mode.RAIN, Mode.MIST:
			return 0.7
		Mode.SNOW:
			return 0.85
	return 0.9


## How much light reaches the leaves: a golden summer sun brightens, rain
## and mist dim it (PlantManager.light_score).
func light_factor() -> float:
	match _mode():
		Mode.DAY:
			return 1.1 if season() == 1 else 1.0
		Mode.RAIN:
			return 0.8
		Mode.MIST, Mode.SNOW:
			return 0.85
	return 1.0


func _windows() -> Array:
	var windows = _room.get("windows")
	return windows if windows is Array else []


## The season's garland across the top of every window.
func _hang_decor(s: int) -> void:
	for node in _decor:
		if is_instance_valid(node):
			node.queue_free()
	_decor.clear()
	var set_name: String = SETS[clampi(s, 0, 3)]
	if set_name == "" or not ResourceLoader.exists(DECOR):
		return
	for window in _windows():
		var kit := (load(DECOR) as PackedScene).instantiate() as Node3D
		for child in kit.get_children():
			child.visible = String(child.name) == set_name
		_room.add_child(kit)
		var size: Vector2 = window.get("size", Vector2(1.2, 1.0))
		var top: Vector3 = window.center + Vector3(0, size.y * 0.5 - 0.02, 0)
		var basis: Basis = window.basis
		# The model faces -Y in Blender (Godot +Z): into the room.
		kit.global_transform = Transform3D(basis, top + basis.z * 0.04)
		kit.scale = Vector3.ONE * clampf(size.x / 1.3, 0.6, 1.6)
		_decor.append(kit)


## Rain running down the panes, or a soft veil of morning mist, inside
## every window (cheap particles, no shadows).
func _window_weather(mode: int) -> void:
	for node in _drops:
		if is_instance_valid(node):
			node.queue_free()
	_drops.clear()
	if mode != Mode.RAIN and mode != Mode.MIST:
		return
	for window in _windows():
		var size: Vector2 = window.get("size", Vector2(1.2, 1.0))
		var p := CPUParticles3D.new()
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(size.x * 0.48, size.y * 0.45, 0.01)
		var quad := QuadMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if mode == Mode.RAIN:
			# Drops sliding down the glass.
			p.amount = 40
			p.lifetime = 1.6
			p.direction = Vector3.DOWN
			p.spread = 4.0
			p.initial_velocity_min = 0.25
			p.initial_velocity_max = 0.6
			p.gravity = Vector3(0, -0.4, 0)
			quad.size = Vector2(0.008, 0.05)
			m.albedo_color = Color(0.85, 0.93, 1.0, 0.55)
		else:
			# A slow, pale veil of mist behind the panes.
			p.amount = 14
			p.lifetime = 7.0
			p.direction = Vector3.RIGHT
			p.spread = 30.0
			p.initial_velocity_min = 0.02
			p.initial_velocity_max = 0.05
			p.gravity = Vector3.ZERO
			quad.size = Vector2(0.45, 0.3)
			m.albedo_color = Color(0.95, 0.97, 1.0, 0.12)
		quad.material = m
		p.mesh = quad
		_room.add_child(p)
		var basis: Basis = window.basis
		p.global_transform = Transform3D(basis, window.center + basis.z * 0.05)
		p.emitting = true
		_drops.append(p)

extends Node3D
## Room ambience: sunny day, cozy rain, starry night, morning mist or snow. Each mode sets the
## lights, the sky seen through the window, rain on the glass, the dust in
## the sunbeam, a warm string of lights inside and the rain sound.

signal changed

enum Mode { DAY, RAIN, NIGHT, MIST, SNOW }

const MODE_NAMES := ["Jour ensoleillé", "Pluie cozy", "Nuit étoilée", "Brume matinale", "Neige douce"]
const GARLAND_NAMES := ["Chaude", "Rose", "Bleu glacier", "Multicolore"]
## Bulb colours for each garland choice; the lamps use the first colour.
const GARLAND_COLORS := [
	[Color(1, 0.75, 0.42)],
	[Color(1, 0.55, 0.7)],
	[Color(0.55, 0.78, 1.0)],
	[Color(1, 0.45, 0.4), Color(1, 0.8, 0.35), Color(0.5, 0.85, 0.5), Color(0.5, 0.7, 1.0), Color(0.85, 0.55, 1.0)],
]
const SKY_SHADER := preload("res://shaders/window_sky.gdshader")

## Everything that changes between modes. Colours and numbers are blended
## during a transition.
const PRESETS := {
	Mode.DAY: {
		"sun_color": Color(1, 0.82, 0.6), "sun_energy": 1.65,
		"fill_color": Color(0.94, 0.9, 0.98), "fill_energy": 0.4,
		"ambient_color": Color(1, 0.86, 0.72), "ambient_energy": 0.6,
		"background": Color(0.82, 0.86, 0.88),
		"shaft_color": Color(1, 0.76, 0.42), "shaft_intensity": 0.184,
		"sky_top": Color(0.62, 0.8, 0.95), "sky_bottom": Color(0.98, 0.9, 0.78), "stars": 0.0,
		"rain": 0.0, "lights": 0.0, "rain_volume": 0.0, "dust": 1.0, "wind": 0.4,
		"birds": 1.0, "crickets": 0.0, "wind_volume": 0.15, "fog_begin": 26.0, "fog_end": 70.0, "snow": 0.0,
	},
	Mode.RAIN: {
		"sun_color": Color(0.78, 0.82, 0.9), "sun_energy": 0.35,
		"fill_color": Color(0.92, 0.92, 0.95), "fill_energy": 0.32,
		"ambient_color": Color(0.86, 0.86, 0.9), "ambient_energy": 0.55,
		"background": Color(0.64, 0.67, 0.71),
		"shaft_color": Color(0.8, 0.85, 0.95), "shaft_intensity": 0.012,
		"sky_top": Color(0.52, 0.56, 0.62), "sky_bottom": Color(0.72, 0.74, 0.77), "stars": 0.0,
		"rain": 1.0, "lights": 0.55, "rain_volume": 1.0, "dust": 0.0, "wind": 1.0,
		"birds": 0.1, "crickets": 0.0, "wind_volume": 0.5, "fog_begin": 24.0, "fog_end": 60.0, "snow": 0.0,
	},
	Mode.NIGHT: {
		"sun_color": Color(0.55, 0.65, 1.0), "sun_energy": 0.45,
		"fill_color": Color(0.5, 0.58, 0.9), "fill_energy": 0.12,
		"ambient_color": Color(0.38, 0.44, 0.72), "ambient_energy": 0.35,
		"background": Color(0.13, 0.15, 0.26),
		"shaft_color": Color(0.6, 0.7, 1.0), "shaft_intensity": 0.028,
		"sky_top": Color(0.04, 0.06, 0.16), "sky_bottom": Color(0.14, 0.18, 0.36), "stars": 1.0,
		"rain": 0.0, "lights": 1.0, "rain_volume": 0.0, "dust": 0.15, "wind": 0.2,
		"birds": 0.0, "crickets": 1.0, "wind_volume": 0.1, "fog_begin": 26.0, "fog_end": 70.0, "snow": 0.0,
	},
	# Soft white haze: the far city fades out, the light goes milky.
	Mode.MIST: {
		"sun_color": Color(0.95, 0.92, 0.86), "sun_energy": 0.7,
		"fill_color": Color(0.9, 0.92, 0.95), "fill_energy": 0.4,
		"ambient_color": Color(0.92, 0.92, 0.92), "ambient_energy": 0.6,
		"background": Color(0.86, 0.87, 0.88),
		"shaft_color": Color(1, 0.95, 0.85), "shaft_intensity": 0.048,
		"sky_top": Color(0.78, 0.8, 0.82), "sky_bottom": Color(0.9, 0.9, 0.9), "stars": 0.0,
		"rain": 0.0, "lights": 0.3, "rain_volume": 0.0, "dust": 0.4, "wind": 0.15,
		"birds": 0.4, "crickets": 0.0, "wind_volume": 0.3, "fog_begin": 9.0, "fog_end": 36.0, "snow": 0.0,
	},
	# Snow: cold bright light, flakes drifting down outside.
	Mode.SNOW: {
		"sun_color": Color(0.88, 0.92, 1.0), "sun_energy": 0.8,
		"fill_color": Color(0.85, 0.9, 1.0), "fill_energy": 0.45,
		"ambient_color": Color(0.88, 0.92, 1.0), "ambient_energy": 0.6,
		"background": Color(0.88, 0.9, 0.94),
		"shaft_color": Color(0.9, 0.95, 1.0), "shaft_intensity": 0.032,
		"sky_top": Color(0.75, 0.8, 0.88), "sky_bottom": Color(0.92, 0.93, 0.95), "stars": 0.0,
		"rain": 0.0, "lights": 0.7, "rain_volume": 0.0, "dust": 0.1, "wind": 0.6,
		"birds": 0.0, "crickets": 0.0, "wind_volume": 0.6, "fog_begin": 20.0, "fog_end": 55.0, "snow": 1.0,
	},
}

@export var sun: DirectionalLight3D
@export var fill: DirectionalLight3D
@export var environment: WorldEnvironment
@export var shaft_material: ShaderMaterial
## Provides the windows and the room size; sky, rain and lights follow it.
@export var room_builder: Node3D
@export var glass_material: ShaderMaterial
@export var rain_sound: AudioStream
@export_range(-40.0, 6.0) var rain_volume_db := -10.0
## Birdsong by day, crickets at night.
@export var birds_sound: AudioStream
@export var crickets_sound: AudioStream
## A soft wind loop (louder in rain and snow).
@export var wind_sound: AudioStream
@export_range(-40.0, 6.0) var nature_volume_db := -16.0
## Seconds of play for a full 24 h day when the day/night cycle is on.
@export var day_length := 720.0
@export var transition_time := 1.5

var mode := Mode.DAY
## The string lights: on/off (click them) and colour choice.
var garland_on := false
var garland_color := 0
## Dynamic weather: the ambience changes by itself every few minutes.
var auto_weather := false
## How hard the breeze blows (0..1); the foliage sway follows it.
var wind := 0.4

var _current := {}
var _tween: Tween
var _sky_material: ShaderMaterial
var _rain: Array[GPUParticles3D] = []
var _rain_process: ParticleProcessMaterial
var _rain_mesh: QuadMesh
## Everything built from the room's shape, rebuilt when the room grows.
var _room_parts: Node3D
var _bulbs: Array[MeshInstance3D] = []
var _garland_level := 0.0
var _garland_tween: Tween
var _lamps: Array[OmniLight3D] = []
var _rain_player: AudioStreamPlayer
var _auto_timer := 120.0
## Day/night cycle: the clock runs, the sun moves and turns golden at dawn
## and dusk, and night falls on its own.
var day_cycle := false
var clock := 9.0
var _sun_yaw := 0.0
var _birds_player: AudioStreamPlayer
var _crickets_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _snow: Array[GPUParticles3D] = []


func _ready() -> void:
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = SKY_SHADER
	_build_rain_resources()
	_rebuild_room_parts()
	if room_builder:
		room_builder.room_changed.connect(_rebuild_room_parts)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.stream = rain_sound
	_rain_player.volume_db = -80.0
	_rain_player.finished.connect(_rain_player.play)
	add_child(_rain_player)
	add_to_group("audio_volume")
	add_to_group("weather")
	_birds_player = _nature_player(birds_sound)
	_crickets_player = _nature_player(crickets_sound)
	_wind_player = _nature_player(wind_sound)
	if sun:
		_sun_yaw = sun.rotation.y
	_current = PRESETS[Mode.DAY].duplicate()
	_apply(_current)
	# Evening glow and the staff's idle life (AmbienceDirector).
	var director := preload("res://scripts/ambience_director.gd").new()
	director.name = "AmbienceDirector"
	director.weather = self
	add_child(director)


func toggle_garland() -> void:
	set_garland(not garland_on)


func set_garland(on: bool, animate := true) -> void:
	garland_on = on
	if _garland_tween:
		_garland_tween.kill()
	if animate:
		_garland_tween = create_tween()
		_garland_tween.tween_method(_set_garland_level, _garland_level, 1.0 if on else 0.0, 0.4)
	else:
		_set_garland_level(1.0 if on else 0.0)
	changed.emit()


func _set_garland_level(level: float) -> void:
	_garland_level = level
	_apply(_current)


func cycle_garland_color() -> void:
	set_garland_color((garland_color + 1) % GARLAND_NAMES.size())


func set_garland_color(index: int) -> void:
	garland_color = posmod(index, GARLAND_NAMES.size())
	var palette: Array = GARLAND_COLORS[garland_color]
	for i in _bulbs.size():
		var material := _bulbs[i].material_override as StandardMaterial3D
		var c: Color = palette[i % palette.size()]
		material.emission = c
		material.albedo_color = c.lightened(0.3)
	for lamp in _lamps:
		lamp.light_color = palette[0] if palette.size() == 1 else Color(1, 0.75, 0.55)
	changed.emit()


func garland_color_name() -> String:
	return GARLAND_NAMES[garland_color]


func set_auto(on: bool) -> void:
	auto_weather = on
	_auto_timer = randf_range(90.0, 180.0)
	changed.emit()


func _process(delta: float) -> void:
	if day_cycle:
		_advance_clock(delta)
	if not auto_weather:
		return
	_auto_timer -= delta
	if _auto_timer <= 0.0:
		_auto_timer = randf_range(120.0, 240.0)
		if day_cycle:
			# The clock decides day and night; the weather only brings showers.
			if not is_night_time():
				# Early mornings are often misty; later on, soft showers.
				if clock < 9.0 and mode == Mode.DAY and randf() < 0.5:
					set_mode(Mode.MIST)
				else:
					set_mode(Mode.RAIN if mode == Mode.DAY and randf() < 0.45 else Mode.DAY)
			return
		# Sun is the most common, then rain showers, then night.
		var roll := randf()
		var next: int = Mode.DAY if roll < 0.45 else (Mode.RAIN if roll < 0.75 else Mode.NIGHT)
		if next == mode:
			next = (mode + 1) % MODE_NAMES.size()
		set_mode(next)


func set_day_cycle(on: bool) -> void:
	day_cycle = on
	if on:
		_follow_clock()
	elif sun:
		sun.rotation.y = _sun_yaw
		_apply(_current)
	changed.emit()


func set_clock(hour: float) -> void:
	clock = fposmod(hour, 24.0)
	if day_cycle:
		_follow_clock()
	changed.emit()


func is_night_time() -> bool:
	return clock < 6.5 or clock >= 20.0


func clock_text() -> String:
	return "%02d:%02d" % [int(clock), int(fmod(clock, 1.0) * 60.0)]


func _advance_clock(delta: float) -> void:
	var hour := int(clock)
	clock = fposmod(clock + delta * 24.0 / maxf(day_length, 1.0), 24.0)
	if int(clock) != hour:
		_follow_clock()
		changed.emit()
	_light_for_clock()


## Night falls at 20:00 and the sun rises at 6:30; a shower carries on
## until morning turns it back into a sunny day.
func _follow_clock() -> void:
	if is_night_time() and mode != Mode.NIGHT:
		set_mode(Mode.NIGHT)
	elif not is_night_time() and mode == Mode.NIGHT:
		set_mode(Mode.DAY)


## The sun swings across the sky and turns golden near dawn and dusk.
func _light_for_clock() -> void:
	if sun == null or _current.is_empty():
		return
	var daylight := clampf((clock - 6.5) / 13.5, 0.0, 1.0)
	sun.rotation.y = _sun_yaw + lerpf(-0.7, 0.7, daylight)
	var golden := maxf(exp(-pow((clock - 7.5) / 1.1, 2.0)), exp(-pow((clock - 18.8) / 1.1, 2.0)))
	if mode == Mode.DAY:
		sun.light_color = (_current.sun_color as Color).lerp(Color(1.0, 0.6, 0.38), golden * 0.65)
		sun.light_energy = float(_current.sun_energy) * (1.0 - 0.3 * golden)
		if shaft_material:
			shaft_material.set_shader_parameter("shaft_color", (_current.shaft_color as Color).lerp(Color(1.0, 0.55, 0.32), golden * 0.7))


func _nature_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	player.finished.connect(player.play)
	add_child(player)
	return player


## The rain, wind, birds and crickets can be switched off (⚙ → Audio).
static func ambient_sounds() -> bool:
	return bool(GameSettings.get_value("ambient_sounds", true))


func set_ambient_sounds(on: bool) -> void:
	GameSettings.set_value("ambient_sounds", on)
	if not on and _rain_player:
		_rain_player.stop()
	_apply(_current)
	if on and mode == Mode.RAIN and rain_sound and not _rain_player.playing:
		_rain_player.play()
	changed.emit()


## Snowflakes in four strips around the room (the room itself is roofed in
## the player's mind, so no snow falls inside it); everywhere outdoors.
func _build_snow() -> void:
	for flakes in _snow:
		if is_instance_valid(flakes):
			flakes.queue_free()
	_snow.clear()
	if mode != Mode.SNOW or room_builder == null:
		return
	var x0: float = room_builder.x_min
	var z0: float = room_builder.z_min
	var w: float = room_builder.width
	var d: float = room_builder.depth
	var outdoors: bool = room_builder.zone_type in ["rooftop", "patio"]
	var strips := []
	if outdoors:
		strips.append([Vector3(x0 + w * 0.5, 4.0, z0 + d * 0.5), Vector3(w * 0.5 + 6.0, 0.5, d * 0.5 + 6.0)])
	else:
		strips.append([Vector3(x0 + w * 0.5, 4.0, z0 - 3.0), Vector3(w * 0.5 + 6.0, 0.5, 2.6)])
		strips.append([Vector3(x0 - 3.0, 4.0, z0 + d * 0.5), Vector3(2.6, 0.5, d * 0.5 + 3.0)])
		strips.append([Vector3(x0 + w * 0.5, 4.0, z0 + d + 3.0), Vector3(w * 0.5 + 6.0, 0.5, 2.6)])
		strips.append([Vector3(x0 + w + 3.0, 4.0, z0 + d * 0.5), Vector3(2.6, 0.5, d * 0.5 + 3.0)])
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.direction = Vector3(0, -1, 0)
	process.spread = 15.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 0.9
	process.gravity = Vector3(0.15, -0.2, 0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.4
	var flake := QuadMesh.new()
	flake.size = Vector2(0.09, 0.09)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.albedo_color = Color(1, 1, 1, 0.9)
	white.albedo_texture = _round_flake()
	flake.material = white
	for strip in strips:
		var particles := GPUParticles3D.new()
		var box: Vector3 = strip[1]
		var own := process.duplicate() as ParticleProcessMaterial
		own.emission_box_extents = box
		particles.process_material = own
		particles.draw_pass_1 = flake
		particles.amount = int(clampf(box.x * box.z * 6.0, 80, 400))
		particles.lifetime = 6.0
		particles.preprocess = 6.0
		particles.visibility_aabb = AABB(Vector3(-box.x - 2, -6, -box.z - 2), Vector3(box.x * 2 + 4, 8, box.z * 2 + 4))
		particles.position = strip[0]
		add_child(particles)
		_snow.append(particles)


static func _round_flake() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 16
	texture.height = 16
	return texture


func _set_nature_volume(player: AudioStreamPlayer, level: float) -> void:
	if player == null or player.stream == null:
		return
	if not ambient_sounds():
		level = 0.0
	player.volume_db = linear_to_db(maxf(level, 0.0001)) + nature_volume_db + GameSettings.effects_db()
	if level > 0.01 and not player.playing:
		player.play()
	elif level <= 0.01 and player.playing:
		player.stop()


func cycle() -> void:
	set_mode((mode + 1) % MODE_NAMES.size())


func mode_name() -> String:
	return MODE_NAMES[mode]


func set_mode(new_mode: int, animate := true) -> void:
	mode = posmod(new_mode, MODE_NAMES.size()) as Mode
	EventBus.weather_changed.emit(mode)
	var target: Dictionary = PRESETS[mode]
	if _tween:
		_tween.kill()
	var start := _current.duplicate()
	if animate:
		_tween = create_tween()
		_tween.tween_method(func(t: float): _apply(_blend(start, target, t)), 0.0, 1.0, transition_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_apply(target.duplicate())
	for rain in _rain:
		rain.emitting = mode == Mode.RAIN
	_build_snow()
	for flakes in _snow:
		flakes.emitting = mode == Mode.SNOW
	if rain_sound and mode == Mode.RAIN and not _rain_player.playing:
		_rain_player.play()
	# String lights come on for rain and night; a click can still change that.
	set_garland(mode != Mode.DAY, animate)


func _blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key in b:
		out[key] = lerp(a[key], b[key], t)
	return out


func _apply(values: Dictionary) -> void:
	_current = values
	wind = values.get("wind", 0.4)
	if sun:
		sun.light_color = values.sun_color
		sun.light_energy = values.sun_energy
	if fill:
		fill.light_color = values.fill_color
		fill.light_energy = values.fill_energy
	if environment and environment.environment:
		var env := environment.environment
		env.ambient_light_color = values.ambient_color
		env.ambient_light_energy = values.ambient_energy
		env.background_color = values.background
		# The haze on the horizon: the sky seen by the camera, and the fog
		# the far ground and buildings melt into.
		env.fog_light_color = values.background
		env.fog_depth_begin = float(values.get("fog_begin", 26.0))
		env.fog_depth_end = float(values.get("fog_end", 70.0))
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sky := env.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = values.sky_top
			sky.sky_horizon_color = values.background
			sky.ground_horizon_color = values.background
			sky.ground_bottom_color = values.background
	if shaft_material:
		shaft_material.set_shader_parameter("shaft_color", values.shaft_color)
		shaft_material.set_shader_parameter("intensity", values.shaft_intensity)
	if glass_material:
		glass_material.set_shader_parameter("rain", values.rain)
	# Fewer motes as the sunbeam fades; a few catch the moonlight.
	for dust in get_tree().get_nodes_in_group("dust_motes"):
		dust.amount_ratio = values.dust
	get_tree().call_group("surroundings", "set_night", values.stars)
	get_tree().call_group("surroundings", "set_rain", values.rain)
	get_tree().call_group("surroundings", "set_snow", float(values.get("snow", 0.0)))
	_sky_material.set_shader_parameter("sky_top", values.sky_top)
	_sky_material.set_shader_parameter("sky_bottom", values.sky_bottom)
	_sky_material.set_shader_parameter("stars", values.stars)
	if room_builder and room_builder.skyline_material:
		room_builder.skyline_material.set_shader_parameter("night", values.stars)
	var glow := _garland_level * maxf(values.lights, 0.6)
	for bulb in _bulbs:
		(bulb.material_override as StandardMaterial3D).emission_energy_multiplier = 0.15 + glow * 3.0
	for lamp in _lamps:
		lamp.light_energy = glow * 1.1
		lamp.visible = glow > 0.01
	if _rain_player:
		var rain_level: float = values.rain_volume if ambient_sounds() else 0.0
		_rain_player.volume_db = linear_to_db(maxf(rain_level, 0.0001)) + rain_volume_db + GameSettings.effects_db()
		if values.rain_volume <= 0.001 and mode != Mode.RAIN and _rain_player.playing:
			_rain_player.stop()
	_set_nature_volume(_birds_player, float(values.get("birds", 0.0)))
	_set_nature_volume(_crickets_player, float(values.get("crickets", 0.0)))
	_set_nature_volume(_wind_player, float(values.get("wind_volume", 0.0)))
	if day_cycle:
		_light_for_clock()


## Rebuilds the sky behind each window, the rain, and the string lights along
## the walls for the room's current size.
func _rebuild_room_parts() -> void:
	_build_snow.call_deferred()
	if _room_parts:
		remove_child(_room_parts)
		_room_parts.queue_free()
	_room_parts = Node3D.new()
	_room_parts.name = "RoomParts"
	add_child(_room_parts)
	_rain.clear()
	_bulbs.clear()
	_lamps.clear()
	var windows: Array = room_builder.windows if room_builder else []
	for window in windows:
		_build_window_view(window)
	if room_builder and room_builder.zone_type in ["rooftop", "patio"]:
		_build_open_air_rain()
	_build_string_lights()
	if not _current.is_empty():
		_apply(_current)


## The window's outside parts disappear with its wall when the room builder
## cuts that wall away in front of the camera.
func _follow_wall(node: Node3D, window: Dictionary) -> void:
	if room_builder and room_builder.has_method("follow_wall"):
		room_builder.follow_wall(node, int(window.get("wall", 0)))


## A backdrop just behind each window so the view outside changes with the
## mode, and rain falling between it and the glass. Being so close to the
## wall, they are only ever seen through the window.
func _build_window_view(window: Dictionary) -> void:
	var basis: Basis = window.basis
	var center: Vector3 = window.center
	var size: Vector2 = window.size
	# Whole glass walls (greenhouse) get a backdrop that doesn't stick out above them.
	var panel: bool = window.get("panel", false)
	var quad := QuadMesh.new()
	quad.size = size + (Vector2(0.4, 0.0) if panel else Vector2(0.6, 0.6))
	var sky := MeshInstance3D.new()
	sky.mesh = quad
	sky.material_override = _sky_material
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room_parts.add_child(sky)
	sky.transform = Transform3D(basis, center - basis.z * 0.27)
	_follow_wall(sky, window)

	var rain := GPUParticles3D.new()
	rain.amount = maxi(120, int(size.x * 70.0))
	rain.lifetime = 0.3 * size.y / 2.1
	if size.x > 2.0:
		var process := _rain_process.duplicate() as ParticleProcessMaterial
		process.emission_box_extents.x = size.x * 0.5
		rain.process_material = process
	else:
		rain.process_material = _rain_process
	rain.draw_pass_1 = _rain_mesh
	rain.emitting = mode == Mode.RAIN
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.visibility_aabb = AABB(Vector3(-size.x * 0.5 - 0.5, -size.y - 0.6, -0.5), Vector3(size.x + 1.0, size.y + 1.0, 1))
	_room_parts.add_child(rain)
	rain.transform = Transform3D(basis, center - basis.z * 0.25 + Vector3.UP * (size.y * 0.5 + 0.05))
	_follow_wall(rain, window)
	_rain.append(rain)

	# Little splashes popping on the glass itself.
	var splash_process := ParticleProcessMaterial.new()
	splash_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	splash_process.emission_box_extents = Vector3(size.x * 0.5, size.y * 0.5, 0.0)
	splash_process.gravity = Vector3(0, -0.4, 0)
	splash_process.scale_min = 0.5
	splash_process.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.2))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1, 0.0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = curve
	splash_process.scale_curve = scale_curve
	var splash := GPUParticles3D.new()
	splash.amount = maxi(30, int(size.x * size.y * 12.0))
	splash.lifetime = 0.45
	splash.process_material = splash_process
	splash.draw_pass_1 = _splash_mesh()
	splash.emitting = mode == Mode.RAIN
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.visibility_aabb = AABB(Vector3(-size.x * 0.5 - 0.2, -size.y * 0.5 - 0.3, -0.3), Vector3(size.x + 0.4, size.y + 0.6, 0.6))
	_room_parts.add_child(splash)
	_follow_wall(splash, window)
	splash.transform = Transform3D(basis, center - basis.z * 0.13)
	_rain.append(splash)


## Out on the rooftop the rain falls over the whole deck.
func _build_open_air_rain() -> void:
	var w: float = room_builder.width + 2.0
	var d: float = room_builder.depth + 2.0
	var process := _rain_process.duplicate() as ParticleProcessMaterial
	process.emission_box_extents = Vector3(w * 0.5, 0.1, d * 0.5)
	var rain := GPUParticles3D.new()
	rain.amount = int(w * d * 14.0)
	rain.lifetime = 0.75
	rain.process_material = process
	rain.draw_pass_1 = _rain_mesh
	rain.emitting = mode == Mode.RAIN
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.visibility_aabb = AABB(Vector3(-w * 0.5, -6, -d * 0.5), Vector3(w, 7, d))
	_room_parts.add_child(rain)
	rain.position = Vector3(room_builder.x_min + room_builder.width * 0.5, 5.0, room_builder.z_min + room_builder.depth * 0.5)
	_rain.append(rain)


## Rain streaks: shared by every window.
func _build_rain_resources() -> void:
	_rain_process = ParticleProcessMaterial.new()
	_rain_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_process.emission_box_extents = Vector3(0.85, 0.05, 0.01)
	_rain_process.direction = Vector3(0, -1, 0)
	_rain_process.spread = 0.0
	_rain_process.initial_velocity_min = 6.0
	_rain_process.initial_velocity_max = 7.5
	_rain_process.gravity = Vector3.ZERO
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.85, 0.9, 1.0, 0.45)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_rain_mesh = QuadMesh.new()
	_rain_mesh.size = Vector2(0.012, 0.22)
	_rain_mesh.material = material


## A warm string of little bulbs along the top of both walls, the room's
## night light, with soft lamps every few metres for the actual glow.
## Clicking the string (an invisible strip along each wall) switches it.
func _build_string_lights() -> void:
	var x0: float = room_builder.x_min if room_builder else -3.0
	var z0: float = room_builder.z_min if room_builder else -3.0
	var x1: float = room_builder.x_max() if room_builder else 3.0
	var z1: float = room_builder.z_max() if room_builder else 3.0
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	bulb.radial_segments = 8
	bulb.rings = 4
	for wall in 2:
		var start := (x0 if wall == 0 else z0) + 0.15
		var end := (x1 if wall == 0 else z1) - 0.15
		var count := maxi(2, int((end - start) / 0.4) + 1)
		for i in count:
			var t := float(i) / (count - 1)
			var along := lerpf(start, end, t)
			# Little dips between hooks every 1.6 m.
			var sag := sin(fmod((along - start) / 1.6, 1.0) * PI) * 0.12
			var pos := Vector3(along, 2.82 - sag, z0 + 0.07) if wall == 0 else Vector3(x0 + 0.07, 2.82 - sag, along)
			var instance := MeshInstance3D.new()
			instance.mesh = bulb
			var material := StandardMaterial3D.new()
			material.emission_enabled = true
			instance.material_override = material
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_room_parts.add_child(instance)
			instance.position = pos
			_bulbs.append(instance)
		var along := start + 1.5
		while along < end:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1, 0.72, 0.42)
			lamp.omni_range = 5.0
			lamp.omni_attenuation = 1.4
			lamp.shadow_enabled = false
			_room_parts.add_child(lamp)
			lamp.position = Vector3(along, 2.4, z0 + 0.6) if wall == 0 else Vector3(x0 + 0.6, 2.4, along)
			_lamps.append(lamp)
			along += 3.5
	set_garland_color(garland_color)

	var hitbox := StaticBody3D.new()
	hitbox.name = "GarlandSwitch"
	hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	hitbox.set_script(preload("res://scripts/objects/garland_switch.gd"))
	hitbox.weather = self
	for strip in [[Vector3(x1 - x0, 0.3, 0.12), Vector3((x0 + x1) * 0.5, 2.75, z0 + 0.07)],
			[Vector3(0.12, 0.3, z1 - z0), Vector3(x0 + 0.07, 2.75, (z0 + z1) * 0.5)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = strip[0]
		shape.shape = box
		shape.position = strip[1]
		hitbox.add_child(shape)
	_room_parts.add_child(hitbox)


var _splash_cache: QuadMesh


func _splash_mesh() -> QuadMesh:
	if _splash_cache:
		return _splash_cache
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.9, 0.96, 1.0, 0.55)
	var dot := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = gradient
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	material.albedo_texture = dot
	_splash_cache = QuadMesh.new()
	_splash_cache.size = Vector2(0.05, 0.05)
	_splash_cache.material = material
	return _splash_cache


## The effects slider moved: rain and nature sounds follow.
func refresh_volumes() -> void:
	_apply(_current)

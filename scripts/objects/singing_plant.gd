extends "res://scripts/objects/enchanted_plant.gd"
## Singing Flora & Symbiosis: the acoustic plants (Campanule de Cristal,
## Bambou Flûtiste, Fleur-Harpe; Blender models with a "Voice" part: the
## bells, the hollow culms, the golden strings).
## When the mouse passes over one, when a breeze goes through the shop, or
## when it is watered, the plant sings one note: its own timbre (crystal
## bell, bamboo flute, harp pluck) on a soft pentatonic scale that all the
## singing plants share, stepping along one melody, never more than one note
## at a time, so a room full of them plays a tune, never a din. Its Voice
## shivers, and a golden resonance ring spreads over the floor: the plants
## it reaches grow a little (each at most every few seconds).

## Sfx id of the plant's timbre.
@export var voice := "crystal_bell"

## C major pentatonic, two octaves (pitch scales on the C5 samples).
const SCALE := [0.5, 0.5612, 0.63, 0.7492, 0.8409, 1.0, 1.1225, 1.2599, 1.4983, 1.6818]
const REACH := 2.2
const NUDGE := 0.03
const NUDGE_REST_MS := 8000
const HOVER_RADIUS := 0.35

## Shared by all singing plants: the melody's position and the last note.
static var _step := 4
static var _last_note_ms := 0

var _song_tick := 0.0
var _song_rest := 0.0
var _last_water := -1.0
var _breeze := randf_range(25.0, 60.0)
var _voice_node: Node3D


func _process(delta: float) -> void:
	super(delta)
	_song_rest = maxf(0.0, _song_rest - delta)
	_breeze -= delta
	if _breeze <= 0.0:
		_breeze = randf_range(30.0, 70.0)
		sing(-6.0)
	_song_tick -= delta
	if _song_tick > 0.0:
		return
	_song_tick = 0.1
	if _hovered():
		sing()
	var water := float(RoomState.plant(self).get("water", 0.0))
	if _last_water >= 0.0 and water - _last_water > 0.25:
		sing(0.0, true)
	_last_water = water


## The mouse is over the plant (a ray from the camera through the cursor
## passes near its middle).
func _hovered() -> bool:
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d() if viewport else null
	if camera == null:
		return false
	var mouse := viewport.get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var centre := global_position + Vector3(0, 0.4, 0)
	var along := (centre - origin).dot(direction)
	if along < 0.0:
		return false
	return (origin + direction * along).distance_to(centre) < HOVER_RADIUS


## Sings one note of the shared melody. `louder` in dB; `watered` sings a
## little phrase of two notes.
func sing(louder := 0.0, watered := false) -> void:
	var now := Time.get_ticks_msec()
	if _song_rest > 0.0 or now - _last_note_ms < 220:
		return
	_song_rest = 1.2
	_last_note_ms = now
	_step = clampi(_step + [-2, -1, 1, 1, 2][randi() % 5], 0, SCALE.size() - 1)
	Sfx.play(voice, -8.0 + louder, SCALE[_step])
	if watered:
		var next: int = clampi(_step + 2, 0, SCALE.size() - 1)
		get_tree().create_timer(0.3).timeout.connect(func(): Sfx.play(voice, -9.0, SCALE[next]))
	_shiver()
	_resonance()


func _shiver() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	if _voice_node == null or not is_instance_valid(_voice_node):
		_voice_node = model.find_child("Voice", true, false) as Node3D
	if _voice_node == null:
		return
	var tween := _voice_node.create_tween()
	for i in 6:
		var amount := 0.06 * (1.0 - i / 6.0)
		tween.tween_property(_voice_node, "rotation", Vector3(amount * (1 if i % 2 == 0 else -1), 0, amount * 0.6 * (1 if i % 2 else -1)), 0.06)
	tween.tween_property(_voice_node, "rotation", Vector3.ZERO, 0.08)
	var pulse := _voice_node.create_tween()
	pulse.tween_property(_voice_node, "scale", Vector3.ONE * 1.04, 0.08)
	pulse.tween_property(_voice_node, "scale", Vector3.ONE, 0.3)


## A golden ring spreading over the floor; the plants it reaches grow.
func _resonance() -> void:
	var ring := Sprite3D.new()
	ring.texture = _ring_texture()
	ring.axis = Vector3.AXIS_Y
	ring.shaded = false
	ring.transparent = true
	ring.double_sided = true
	ring.pixel_size = 0.004
	ring.modulate = Color(1.0, 0.85, 0.45, 0.85)
	ring.position = Vector3(0, 0.04, 0)
	ring.scale = Vector3.ONE * 0.2
	add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3.ONE * REACH * 1.6, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(ring, "modulate:a", 0.0, 1.4)
	tween.chain().tween_callback(ring.queue_free)
	var now := Time.get_ticks_msec()
	for plant in get_tree().get_nodes_in_group("draggable"):
		if plant == self or not (plant is Node3D) or not Catalog.is_plant(plant) or not plant.is_inside_tree():
			continue
		if plant.global_position.distance_to(global_position) > REACH:
			continue
		if now < int(plant.get_meta("_resonance_until", 0)):
			continue
		plant.set_meta("_resonance_until", now + NUDGE_REST_MS)
		var state := RoomState.plant(plant)
		state.growth = minf(0.99, float(state.get("growth", 0.0)) + NUDGE)


static var _ring: Texture2D


static func _ring_texture() -> Texture2D:
	if _ring:
		return _ring
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.72, 0.86, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 256
	texture.height = 256
	_ring = texture
	return _ring

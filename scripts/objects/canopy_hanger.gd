extends "res://scripts/objects/model_prop.gd"
## The Vertical Jungle Canopy (Blender: assets/models/furniture/canopy_shelf.glb,
## hanging_hearts.glb, hanging_boston_fern.glb, hanging_ivy.glb): an oak
## shelf hung from a beam by braided ropes and brass rings, and single
## trailing plants (Chain of Hearts, Boston fern, variegated ivy) to hang
## high above the customers.
## They sway gently in the shop's air currents like a pendulum from the
## beam: more in a windy weather (Weather.wind), and a little push when
## someone walks under them or the front door lets the draught in. Each one
## adds to the canopy charm (Harmony: up to +8).

## Seconds for one swing, slightly different on each so they never march.
var _period := 3.2
var _phase := 0.0
var _push := 0.0
var _push_dir := Vector2.ZERO
var _scan := 0.0
var _base_y := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("canopy")
	_period = randf_range(2.8, 3.8)
	_phase = randf() * TAU
	_base_y = rotation.y
	# Always awake: it never stops swinging.
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.4
		_feel_draught()
	_push = maxf(0.0, _push - delta * 0.035)
	var weather := get_tree().get_first_node_in_group("weather")
	var wind: float = float(weather.get("wind")) if weather else 0.4
	var amp := 0.012 + wind * 0.02 + _push
	var w := TAU / _period
	var swing_x := sin(_time * w + _phase) * amp * (0.6 + _push_dir.y * 0.4)
	var swing_z := sin(_time * w * 0.83 + _phase * 1.7) * amp * (0.5 + absf(_push_dir.x) * 0.5)
	# Keep the turn the player gave it, swing about the beam.
	if not is_equal_approx(rotation.y, _base_y) and absf(rotation.x) < 0.0001:
		_base_y = rotation.y
	rotation = Vector3(swing_x, _base_y, swing_z)


## Someone walking right under it pushes the air: a little extra swing.
func _feel_draught() -> void:
	for person in get_tree().get_nodes_in_group("people"):
		if not (person is Node3D) or not (person as Node3D).is_visible_in_tree():
			continue
		var offset := Vector2(person.global_position.x - global_position.x, person.global_position.z - global_position.z)
		if offset.length() < 0.9:
			_push = minf(0.06, _push + 0.02)
			_push_dir = offset.normalized() if offset.length() > 0.01 else Vector2(0, 1)
			return

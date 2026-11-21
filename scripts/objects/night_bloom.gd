extends Node3D
## Night bloom (GoldenHour): on a night-blooming plant (Fleur de Lune,
## Fougère Étoilée). Its flowers ("Blooms" in the model) close by day and
## open at dusk, and a soft light without shadows breathes with them.
## Checked four times a second.

var _blooms: Node3D
var _light: OmniLight3D
var _open := -1.0
var _tick := 0.0
var _time := randf() * 10.0
var _color := Color(0.6, 0.85, 1.0)


func _ready() -> void:
	var id := str(Catalog.by_scene(get_parent().scene_file_path).get("id", ""))
	if id == "moon_flower":
		_color = Color(1.0, 0.86, 0.5)
	_light = OmniLight3D.new()
	_light.light_color = _color
	_light.omni_range = 1.6
	_light.shadow_enabled = false
	_light.light_energy = 0.0
	_light.position.y = 0.55
	_light.set_meta("own_evening", true)
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		var model := get_parent().get_node_or_null("Model")
		if (_blooms == null or not is_instance_valid(_blooms)) and model:
			_blooms = model.find_child("Blooms", true, false) as Node3D
		# An amber lantern lit nearby opens them in the evening too (CozyLight).
		var target := maxf(GoldenHour.bloom(get_tree()), GoldenHour.lantern_glow(get_tree(), global_position))
		_open = target if _open < 0.0 else move_toward(_open, target, 0.05)
		if _blooms and is_instance_valid(_blooms):
			_blooms.scale = Vector3.ONE * lerpf(0.25, 1.0, _open)
	_light.light_energy = _open * (0.7 + 0.25 * sin(_time * 1.3))

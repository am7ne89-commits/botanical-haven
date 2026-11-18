extends Node
class_name AmbienceDirector
## Brings the shop to life, a few times a second (no per-frame work):
##   - the time of day as a name: Matin doré, Après-midi ensoleillé,
##     Soirée magique, Nuit étoilée (from the weather's clock);
##   - as evening falls, the lights warm up: every lamp and lantern
##     (OmniLight3D) brightens, and the glowing things (candles, vials,
##     the stained glass, the conservatory glass) glow stronger;
##   - the staff's idle life: the Elite Wizard stirs his cauldron, leafs
##     through a grimoire or checks a vial now and then (his own animations),
##     Inès and Bernard turn in their seats to look around the shop.
## Created by the weather node (weather.gd), which it reads.

const TICK := 0.25
## How much brighter the lights and the glow get at night.
const LIGHT_BOOST := 0.6
const GLOW_BOOST := 0.7

var weather: Node
var evening := 0.0
var _target := 0.0
var _timer := 0.0
var _scan := 0.0
var _life := 6.0
var _lights: Array = []


func _process(delta: float) -> void:
	_timer -= delta
	_scan -= delta
	_life -= delta
	if _scan <= 0.0:
		_scan = 3.0
		_scan_lights()
	if _life <= 0.0:
		_life = randf_range(6.0, 11.0)
		_staff_life()
	if _timer > 0.0:
		return
	_timer = TICK
	_target = evening_target()
	var before := evening
	evening = move_toward(evening, _target, TICK * 0.25)
	if absf(evening - before) > 0.0001 or _lights.size() != _applied_lights:
		_apply()


## 0 in the day, 1 at night; it rises from 17:00 to 20:00, the shop's
## closing time (as the sun goes down), and falls from 6:30 to 8:00. Without the day cycle, the weather's night mode decides.
func evening_target() -> float:
	if weather == null:
		return 0.0
	if not weather.day_cycle:
		return 1.0 if weather.mode == weather.Mode.NIGHT else 0.0
	var hour: float = weather.clock
	if hour >= 17.0 and hour < 20.0:
		return (hour - 17.0) / 3.0
	if hour >= 6.5 and hour < 8.0:
		return 1.0 - (hour - 6.5) / 1.5
	return 0.0 if hour >= 8.0 and hour < 17.0 else 1.0


## How far into the evening the shop is (0 day, 1 night), for anything
## that lights up by itself.
static func evening_in(tree: SceneTree) -> float:
	var weather_node := tree.get_first_node_in_group("weather")
	var director = weather_node.get_node_or_null("AmbienceDirector") if weather_node else null
	return float(director.evening) if director else 0.0


## The name of the moment, for the day label.
static func phase_name(weather_node: Node) -> String:
	if weather_node == null:
		return ""
	if not weather_node.day_cycle:
		return "Nuit étoilée" if weather_node.mode == weather_node.Mode.NIGHT else "Après-midi ensoleillé"
	var hour: float = weather_node.clock
	if hour >= 6.5 and hour < 11.0:
		return "Matin doré"
	if hour >= 11.0 and hour < 17.5:
		return "Après-midi ensoleillé"
	if hour >= 17.5 and hour < 21.5:
		return "Soirée magique"
	return "Nuit étoilée"


# ---------------------------------------------------------------- lights --

var _applied_lights := -1


## The scene's lamps and lanterns (not the weather's own lights, which it
## drives itself), each remembering its daytime energy.
func _scan_lights() -> void:
	_lights.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	for light in scene.find_children("*", "OmniLight3D", true, false):
		if weather and weather.is_ancestor_of(light):
			continue
		# Lights that follow the evening themselves (magic plants, garlands).
		if light.has_meta("own_evening"):
			continue
		if not light.has_meta("_day_energy"):
			light.set_meta("_day_energy", light.light_energy)
		_lights.append(light)


func _apply() -> void:
	_applied_lights = _lights.size()
	for light in _lights:
		if is_instance_valid(light):
			light.light_energy = float(light.get_meta("_day_energy")) * (1.0 + LIGHT_BOOST * evening)
	# Candles, jars, vials and lanterns of the room dressing.
	for key in RoomDressing._materials:
		var material: StandardMaterial3D = RoomDressing._materials[key]
		if material.emission_enabled:
			if not material.has_meta("_day_glow"):
				material.set_meta("_day_glow", material.emission_energy_multiplier)
			material.emission_energy_multiplier = float(material.get_meta("_day_glow")) * (1.0 + GLOW_BOOST * evening)
	# The stained glass and the conservatory glass.
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) if get_tree().current_scene else null
	if builder and builder.has_method("set_evening"):
		builder.set_evening(evening)


# ------------------------------------------------------------ staff life --

## One of the staff does something: the Elite Wizard plays one of his own
## animations (stirring, leafing through a grimoire, checking a vial),
## Inès or Bernard turn in their seat to look around, then back.
func _staff_life() -> void:
	var wizard_node := get_tree().get_first_node_in_group("elite_wizard")
	var staff := get_tree().get_first_node_in_group("staff")
	var choices := []
	if wizard_node and is_instance_valid(wizard_node.get("_wizard")):
		choices.append(wizard_node._wizard)
	if staff:
		for key in ["_seller", "_manager"]:
			var person = staff.get(key)
			if person is Node3D and is_instance_valid(person):
				choices.append(person)
	if choices.is_empty():
		return
	var who: Node3D = choices[randi() % choices.size()]
	var model := who.get_node_or_null("Model") as Node3D
	if model == null:
		return
	if wizard_node and who == wizard_node.get("_wizard"):
		var acts := [["Spellcasting", 2.6], ["Interact", 1.6], ["Use_Item", 1.8], ["Spellcast_Raise", 1.8]]
		var act: Array = acts[randi() % acts.size()]
		ModelLibrary.play_once(who, str(act[0]), float(act[1]))
	else:
		var base := model.rotation.y
		var look := model.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		look.tween_property(model, "rotation:y", base + randf_range(-0.45, 0.45), 0.9)
		look.tween_interval(randf_range(1.2, 2.4))
		look.tween_property(model, "rotation:y", base, 0.9)

class_name GoldenHour
## Golden Hour & Night Bloom: at the end of the day (18:00 to 21:30 with the
## day/night cycle, or whenever the night ambience is on without it) the
## rare night bloomers open and glow (NightBloom), and night collectors come
## in, paying a high price for luminous specimens (CounterCustomers).

## Plants that open at dusk.
const NIGHT_BLOOMERS := ["moon_flower", "star_fern"]
## What the night collectors ask for.
const LUMINOUS := ["moon_flower", "star_fern", "glow_calathea", "spark_bud"]
const PRICE_FACTOR := 2.5

const COLLECTOR := {"who": "Collectionneur nocturne", "skin": Color(0.86, 0.78, 0.72), "shirt": Color(0.2, 0.22, 0.35), "hair_style": "short",
	"model": "customer_person", "model_tint": Color(0.45, 0.5, 0.85)}


static func active(tree: SceneTree) -> bool:
	var weather := tree.get_first_node_in_group("weather")
	if weather == null:
		return false
	# A Full Moon night always brings the mysterious night customers.
	var lunar := tree.root.get_node_or_null("/root/LunarCycle")
	if lunar and lunar.has_method("full_moon_night") and lunar.full_moon_night():
		return true
	if weather.day_cycle:
		var hour := float(weather.clock)
		# Lit amber lanterns (CozyLight) keep the night customers coming
		# from late afternoon until well into the night.
		if not lit_lanterns(tree).is_empty():
			return hour >= 17.0 and hour < 23.5
		return hour >= 18.0 and hour < 21.5
	return int(weather.mode) == 2


static func lit_lanterns(tree: SceneTree) -> Array:
	return preload("res://scripts/objects/cozy_light.gd").lit_lanterns(tree)


## How likely a walk-in at the golden hour is a night collector: more with
## every lit amber lantern.
static func collector_chance(tree: SceneTree) -> float:
	var lunar := tree.root.get_node_or_null("/root/LunarCycle")
	var moon := 0.2 if lunar and lunar.has_method("full_moon_night") and lunar.full_moon_night() else 0.0
	return minf(0.95, 0.6 + 0.1 * lit_lanterns(tree).size() + moon)


## A lit amber lantern close to this spot in the evening: the night
## bloomers there open (NightBloom).
static func lantern_glow(tree: SceneTree, at: Vector3) -> float:
	if AmbienceDirector.evening_in(tree) < 0.3:
		return 0.0
	for lantern in lit_lanterns(tree):
		if (lantern as Node3D).global_position.distance_to(at) < 2.5:
			return 1.0
	return 0.0


## How open the night bloomers are (0 by day, 1 at the golden hour and at night).
static func bloom(tree: SceneTree) -> float:
	var weather := tree.get_first_node_in_group("weather")
	if weather == null:
		return 0.0
	if weather.day_cycle:
		var hour := float(weather.clock)
		if hour >= 17.5 and hour < 18.5:
			return hour - 17.5
		return 1.0 if hour >= 18.5 or hour < 6.0 else (1.0 - (hour - 6.0) if hour < 7.0 else 0.0)
	return 1.0 if int(weather.mode) == 2 else 0.0

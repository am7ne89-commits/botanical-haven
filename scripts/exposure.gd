class_name Exposure
## Light zones of the Sunlight Grid: plein soleil near the windows, mi-ombre
## in the middle, ombre in the dim corners. A plant standing in the exposure
## its species likes ("needs.light" in data/items.json) grows faster and is
## of better quality (more income): see PlantManager.

const IDEAL_GROWTH := 1.3
const IDEAL_INCOME := 1.15
const NAMES := {"sun": "Plein soleil", "half": "Mi-ombre", "shade": "Ombre douce"}


## "sun", "half" or "shade" for a raw window light (0.4 .. 1.0).
static func zone(light: float) -> String:
	if light >= 0.8:
		return "sun"
	return "half" if light >= 0.55 else "shade"


static func light_at(tree: SceneTree, at: Vector3) -> float:
	var scene := tree.current_scene
	var builder := scene.find_child("RoomBuilder", true, false) if scene else null
	return builder.window_light_at(at) if builder else 1.0


## Whether a plant (of this catalogue item) would stand in its ideal light at `at`.
static func ideal(tree: SceneTree, item: Dictionary, at: Vector3) -> bool:
	var wanted := str(item.get("needs", {}).get("light", "half"))
	return zone(light_at(tree, at)) == wanted


static func label(zone_id: String) -> String:
	return TranslationServer.translate(str(NAMES.get(zone_id, "")))

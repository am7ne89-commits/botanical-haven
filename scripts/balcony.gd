class_name Balcony
## The sunny balcony (zone role "balcony", next to the office): a small
## open-air terrace for sun lovers (dwarf olive, enchanted citrus, star
## cactus, moon lavender...).
##   - by day, with the awning folded, its plants bathe in natural light:
##     sun-loving plants grow 30 % faster
##   - on cool evenings, at night and in the rain, the plants left out
##     suffer, unless the striped awning is unrolled (click it) or they are
##     brought back inside
## The awning's state is kept by UrbanLife ("awning_open").

const SUN_GROWTH := 1.3


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func here() -> bool:
	var save := _tree().get_first_node_in_group("room_save")
	return save != null and str(save.zone_info(save.current_zone).get("role", "")) == "balcony"


static func _life() -> Node:
	return _tree().root.get_node_or_null("/root/UrbanLife")


static func awning_open() -> bool:
	var life := _life()
	return life != null and bool(life.get("awning_open"))


## Cool evening, night, rain or snow outside.
static func harsh() -> bool:
	var weather := _tree().get_first_node_in_group("weather")
	if weather == null:
		return false
	var mode := int(weather.mode)
	return mode == 1 or mode == 2 or mode == 4 or AmbienceDirector.evening_in(_tree()) > 0.6


static func growth_factor(plant: Node) -> float:
	if not here() or harsh() or awning_open():
		return 1.0
	var item := Catalog.by_scene(plant.scene_file_path)
	return SUN_GROWTH if str(item.get("needs", {}).get("light", "")) == "sun" else 1.1


## Health lost per second by a plant left out in the cold or the rain.
static func exposure_damage() -> float:
	if not here() or not harsh() or awning_open():
		return 0.0
	return 1.0 / 300.0

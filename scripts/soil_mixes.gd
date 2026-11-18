class_name SoilMixes
## Custom Soil Mixes at the potting workshop: three substrates to repot a
## plant in. The right one for its species earns the "Soin Expert" badge
## (+30 % value, saved in the plant's stats: "substrate", "expert").
##   tropical  Terreau Tropical Drainant   humid-air lovers (Monstera, Calathea, ferns)
##   mineral   Sable Minéral               dry-loving plants (cacti, succulents, snake plant)
##   fairy     Humus Féerique              magic flora: it also blooms 30 % faster and
##                                         is twice as likely to open a rare flower

const MIXES := {
	"tropical": {"name": "Terreau Tropical Drainant", "price": 15},
	"mineral": {"name": "Sable Minéral", "price": 10},
	"fairy": {"name": "Humus Féerique", "price": 30},
}
const EXPERT_VALUE := 0.3


## The mix a species does best in.
static func ideal(item: Dictionary) -> String:
	if Synergy.is_magic(item):
		return "fairy"
	if bool(item.get("needs", {}).get("humid", false)):
		return "tropical"
	return "mineral"


static func label(id: String) -> String:
	return TranslationServer.translate(str(MIXES.get(id, {}).get("name", "")))


## Repots in a mix: fresh soil, and the badge when it is the right one.
static func repot(plant: Node3D, mix: String) -> bool:
	var state := RoomState.plant(plant)
	state.substrate = mix
	state.soil = 1.0
	var right := mix == ideal(Catalog.by_scene(plant.scene_file_path))
	state.expert = right
	return right


static func value(state: Dictionary) -> float:
	return EXPERT_VALUE if bool(state.get("expert", false)) else 0.0


## Magic flora in fairy humus blooms faster.
static func growth_factor(plant: Node, state: Dictionary) -> float:
	if str(state.get("substrate", "")) == "fairy" and Synergy.is_magic(Catalog.by_scene(plant.scene_file_path)):
		return 1.3
	return 1.0

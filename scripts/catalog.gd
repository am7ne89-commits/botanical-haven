class_name Catalog
## Everything that can be bought: scene, icon, name, price, rarity, category,
## and for plants their income and needs. The list lives in data/items.json
## (see GameData). Used by the inventory bar, the Market, the economy and
## plant care.

const COMMON := "Commune"
const RARE := "Rare"
const EXOTIC := "Exotique"
const FURNITURE := "Mobilier"
const STRUCTURE := "Structure"

const RARITY_COLORS := {
	COMMON: Color(0.45, 0.62, 0.42),
	RARE: Color(0.36, 0.52, 0.78),
	EXOTIC: Color(0.78, 0.45, 0.7),
	FURNITURE: Color(0.62, 0.45, 0.3),
	STRUCTURE: Color(0.5, 0.5, 0.52),
}


## category: "plant", "decor" or "structure".
## income: dollars a healthy plant earns every production cycle.
## needs (plants): {"light": "sun" | "half" | "shade", "humid": bool}.
static func items() -> Array:
	return GameData.items()


static func get_item(id: String) -> Dictionary:
	for item in items():
		if item.id == id:
			return item
	return {}


static func by_scene(scene_path: String) -> Dictionary:
	for item in items():
		if item.scene == scene_path:
			return item
	return {}


static func is_plant(node: Node) -> bool:
	return by_scene(node.scene_file_path).get("category", "") == "plant"

extends Node3D
## The Magical Menagerie: botanical-magic creatures adopted from the
## catalogue (FamiliarUI) live in the shop, roam it (walking or flying) and
## each does its own job, every few seconds, with visible magic:
##   dragon    Dragon de braise: hunts pests and Shadow-Spores and burns
##             them away with a gout of ember fire.
##   owl       Chouette effraie: perches by a mystery client's plant (the
##             answer to their riddle) and hoots; otherwise soothes the
##             waiting customer (patience).
##   mandrake  Mandragore vivante: plants itself beside the weakest plant and
##             heals it (health, fresh soil, dead leaves gone).
##   moth      Papillon lunaire: pollinates a growing plant (growth, sap).
##   golem     Golem de mousse: waters the thirstiest plants and gathers the
##             coins they dropped.
## Several can live together; the shop cat (cat.gd) is always there. The
## residents are saved with the familiar (cat.gd get_state "residents").
## Their patience / tip bonuses add up (bonus(), used by cat.gd).
## Added by RoomBuilder with every room.

const CREATURE := preload("res://scripts/creature.gd")
const CREATURES := {
	"dragon": {"name": "Dragon de braise", "model": "res://assets/models/creatures/familiar_dragon.glb", "price": 1500,
		"height": 0.85, "flies": false, "speed": 1.2, "every": 22.0, "patience": 1.0, "tips": 1.15, "color": Color("#D0532B"),
		"text": "Un dragon d'obsidienne aux fissures de braise. Il traque parasites et spores d'ombre et les réduit en cendres.",
		"job": "Brûle les parasites et les spores d'ombre"},
	"owl": {"name": "Chouette effraie stellaire", "model": "res://assets/models/creatures/familiar_owl.glb", "price": 700,
		"height": 0.38, "flies": true, "speed": 1.6, "every": 18.0, "patience": 1.15, "tips": 1.0, "color": Color("#4F6FB0"),
		"text": "Une chouette au plumage semé d'étoiles. Elle connaît chaque plante et souffle la réponse des énigmes.",
		"job": "Montre la plante des clients mystères, apaise l'attente"},
	"mandrake": {"name": "Mandragore vivante", "model": "res://assets/models/creatures/familiar_mandrake.glb", "price": 400,
		"height": 0.34, "flies": false, "speed": 0.8, "every": 20.0, "patience": 1.0, "tips": 1.0, "color": Color("#6B8F3A"),
		"text": "Une racine grognonne qui marche sur ses radicelles. Elle se plante près des plantes malades pour les soigner.",
		"job": "Soigne la plante la plus faible"},
	"moth": {"name": "Papillon lunaire", "model": "res://assets/models/creatures/familiar_moth.glb", "price": 350,
		"height": 0.16, "flies": true, "speed": 1.4, "every": 15.0, "patience": 1.0, "tips": 1.05, "color": Color("#7F86D8"),
		"text": "Un grand papillon aux croissants lumineux. Il pollinise les jeunes plantes et réveille la sève de l'Arbre-Mère.",
		"job": "Pollinise une plante qui pousse (+ sève)"},
	"golem": {"name": "Golem de mousse", "model": "res://assets/models/creatures/familiar_golem.glb", "price": 900,
		"height": 0.95, "flies": false, "speed": 0.6, "every": 24.0, "patience": 1.05, "tips": 1.0, "color": Color("#6C7A5A"),
		"text": "Un doux géant de pierre couvert de mousse et de fougères. Il arrose les plantes assoiffées et ramasse les pièces.",
		"job": "Arrose les plantes assoiffées, ramasse les pièces"},
}

static var residents: Array = []

var _spawned := {}


func _ready() -> void:
	name = "Menagerie"
	add_to_group("menagerie")
	# After the familiar has read the save (its residents).
	get_tree().create_timer(0.6).timeout.connect(_spawn_all)


static func owns(id: String) -> bool:
	return residents.has(id)


## Product of the residents' "patience" or "tips" bonuses.
static func bonus(key: String) -> float:
	var factor := 1.0
	for id in residents:
		if CREATURES.has(id):
			factor *= float(CREATURES[id].get(key, 1.0))
	return factor


static func set_residents(list: Array) -> void:
	residents = []
	for id in list:
		if CREATURES.has(str(id)) and not residents.has(str(id)):
			residents.append(str(id))


func _spawn_all() -> void:
	if not is_inside_tree() or get_tree().get_first_node_in_group("plant_manager") == null:
		return
	for id in residents:
		spawn(str(id), Vector3.INF)


## Adopts a creature: pays for it, then it arrives right in view.
func adopt(id: String) -> Node3D:
	if not CREATURES.has(id) or owns(id):
		return null
	var economy := get_tree().get_first_node_in_group("economy")
	var price := int(CREATURES[id].price)
	if economy and not economy.spend(price, tr("Il faut %d $ pour adopter : %s") % [price, tr(str(CREATURES[id].name))]):
		return null
	residents.append(id)
	var room_save := get_tree().get_first_node_in_group("room_save")
	if room_save:
		room_save.save_layout()
	return spawn(id, Vector3.INF)


func spawn(id: String, at: Vector3) -> Node3D:
	if _spawned.has(id) and is_instance_valid(_spawned[id]):
		return _spawned[id]
	var creature: Node3D = CREATURE.new()
	creature.set("kind", id)
	creature.set("info", CREATURES[id])
	add_child(creature)
	if at != Vector3.INF:
		creature.global_position = at
	_spawned[id] = creature
	return creature

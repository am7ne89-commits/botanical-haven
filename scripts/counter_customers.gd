extends Control
## Customers at Inès's counter, generated at random:
##   classic  wants a standard houseplant (from your inventory) or a pot,
##            sold on the spot.
##   strange  arrives with a magical problem (a weeping plant, no energy,
##            a curse...). "Examiner / Interroger" shows the symptoms and
##            the remedy needed; the remedy is brewed at the workbench (the
##            botanist's table) from plant extracts (glowing mushroom, neon
##            petal, apothecary herb, moon dew). Hand it over: the customer
##            cheers, pays in gold and the shop gains reputation.
## Event-driven: one Timer for arrivals, one for the customer's patience.

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const FIRST_DELAY := 12.0
const DELAY := Vector2(45.0, 90.0)
## Share of magical customers (and never two ordinary ones in a row).
const MAGIC_SHARE := 0.85
## Phase 7: walk-in shoppers, who pick a ready item from the stock and pay
## at the counter at once (no ticket, no consultation).
const WALKIN_SHARE := 0.65
## Their tip on a fast checkout.
const WALKIN_TIP := 0.1
const DRAGON_SCRIPT := preload("res://scripts/dragon_creature.gd")
const PATIENCE := 240.0
const EXTRACT_PRICE := 15
const SPOT := Vector3(1.2, 0, 1.1)

const EXTRACTS := {
	"mushroom": {"name": "Champignon lumineux", "color": Color(0.55, 0.85, 0.95)},
	"neon": {"name": "Pétale néon", "color": Color(0.95, 0.45, 0.85)},
	"herb": {"name": "Herbe d'apothicaire", "color": Color(0.61, 0.69, 0.57)},
	"dew": {"name": "Rosée de lune", "color": Color(0.72, 0.64, 0.81)},
}
## Rare ingredients, only found in the wider world (foraging nodes of the
## regions): they can't be bought, and they hide the secret recipes.
const RARE_EXTRACTS := {
	"crystal": {"name": "Poussière de cristal", "color": Color(0.6, 0.85, 1.0)},
	"bogmoss": {"name": "Mousse luminescente des marais", "color": Color(0.5, 0.95, 0.6)},
	"stardew": {"name": "Rosée d'étoile", "color": Color(0.85, 0.8, 1.0)},
	"ember": {"name": "Écaille de braise", "color": Color(1.0, 0.5, 0.25)},
}
## Remedies: the extracts they need (order does not matter). "secret" ones
## are found by experimenting at the cauldron with rare ingredients; the
## creatures of the regions need them.
const REMEDIES := {
	"energy": {"name": "Élixir d'énergie", "mix": ["herb", "mushroom"]},
	"light": {"name": "Baume de lumière", "mix": ["dew", "neon"]},
	"sap": {"name": "Tonique de sève", "mix": ["dew", "herb"]},
	"solid": {"name": "Philtre de consistance", "mix": ["dew", "mushroom", "neon"]},
	"calm": {"name": "Infusion apaisante", "mix": ["herb", "neon"]},
	"fluo": {"name": "Élixir fluorescent", "mix": ["herb", "mushroom", "neon"]},
	"roots": {"name": "Essence de racines magiques", "mix": ["dew", "herb", "mushroom"]},
	"coat": {"name": "Baume de pelage brillant", "mix": ["dew", "herb", "neon"]},
	"invis": {"name": "Potion d'invisibilité", "mix": ["dew", "mushroom"]},
	"oil": {"name": "Huile végétale de forge", "mix": ["mushroom", "neon"]},
	# Four extracts: only the master mortar (3 stars) can grind it, for the
	# legendary creatures.
	"legendary": {"name": "Élixir légendaire", "mix": ["dew", "herb", "mushroom", "neon"]},
	"crystal_tonic": {"name": "Tonique cristallin", "mix": ["crystal", "mushroom"], "secret": true},
	"swamp_brew": {"name": "Brouet des brumes", "mix": ["bogmoss", "herb"], "secret": true},
	"star_elixir": {"name": "Élixir d'étoile filante", "mix": ["dew", "stardew"], "secret": true},
	"dragon_draught": {"name": "Fortifiant du dragon", "mix": ["ember", "neon"], "secret": true},
	"phoenix_salve": {"name": "Baume de renaissance", "mix": ["ember", "herb", "stardew"], "secret": true},
	# Mythic potions: three rare ingredients from three different regions.
	# Hidden grimoire pages; they sell for five times the gold.
	"levitation": {"name": "Élixir de lévitation", "mix": ["bogmoss", "crystal", "stardew"], "secret": true, "mythic": true},
	"phoenix_tears": {"name": "Larmes de phénix", "mix": ["crystal", "ember", "stardew"], "secret": true, "mythic": true},
	"dragon_heart": {"name": "Cœur de dragon ardent", "mix": ["bogmoss", "crystal", "ember"], "secret": true, "mythic": true},
	"eternal_dawn": {"name": "Élixir de l'aube éternelle", "mix": ["bogmoss", "ember", "stardew"], "secret": true, "mythic": true},
}
## Mythic potions sell for this many times a vial's price.
const MYTHIC_FACTOR := 5
## Reputation stars needed for the master mortar (four extracts at once).
const MASTER_MORTAR_STARS := 3
## Strange customers: look, what they say, the symptoms and the remedy.
const STRANGE := [
	{"who": "Une sorcière enrhumée", "skin": Color(0.78, 0.88, 0.7), "shirt": Color(0.25, 0.18, 0.35), "hat": "witch",
		"say": "Atchoum ! Mon chaudron refuse de bouillir…", "symptoms": "Éternuements d'étincelles, voix éraillée, magie à plat.", "remedy": "energy"},
	{"who": "Un golem fatigué", "skin": Color(0.62, 0.6, 0.58), "shirt": Color(0.45, 0.42, 0.38), "scale": 1.15,
		"say": "Mes pierres… s'effritent… je n'ai plus de force.", "symptoms": "Fissures qui s'élargissent, gestes très lents.", "remedy": "energy"},
	{"who": "Une fée fanée", "skin": Color(0.96, 0.86, 0.9), "shirt": Color(0.72, 0.64, 0.81), "scale": 0.8, "wings": true,
		"say": "Mes ailes ne brillent plus du tout…", "symptoms": "Ailes ternes, poussière de fée éteinte.", "remedy": "light"},
	{"who": "Un fantôme trop transparent", "skin": Color(0.85, 0.92, 1.0), "shirt": Color(0.8, 0.86, 0.95),
		"say": "On ne me voit presque plus, c'est gênant !", "symptoms": "Corps qui s'efface, on voit le mur au travers.", "remedy": "solid"},
	{"who": "Un gnome jardinier", "skin": Color(0.95, 0.78, 0.66), "shirt": Color(0.3, 0.5, 0.35), "scale": 0.7, "hat": "gnome",
		"say": "Ma mandragore pleure sans arrêt, aidez-moi !", "symptoms": "Plante rare aux feuilles molles, racines qui gémissent.", "remedy": "sap"},
	{"who": "Un voyageur au teint vert", "skin": Color(0.6, 0.8, 0.55), "shirt": Color(0.55, 0.4, 0.28),
		"say": "J'ai goûté une baie inconnue… et me voilà tout vert.", "symptoms": "Peau verte, feuilles qui poussent dans les cheveux.", "remedy": "sap"},
	{"who": "Un mage insomniaque", "skin": Color(0.9, 0.78, 0.68), "shirt": Color(0.2, 0.25, 0.5), "hat": "witch",
		"say": "Mes rêves s'échappent la nuit, je ne dors plus.", "symptoms": "Cernes étoilés, sorts lancés en dormant.", "remedy": "calm"},
	{"who": "Un alchimiste voyageur", "skin": Color(0.88, 0.74, 0.62), "shirt": Color(0.5, 0.32, 0.18), "hat": "witch", "artifact": "gizmo",
		"say": "Mon automate s'emballe et crache des étincelles !", "symptoms": "Engrenages surchauffés, étincelles orange, cœur de vapeur à plat.", "remedy": "energy"},
	{"who": "Une herboriste excentrique", "skin": Color(0.94, 0.8, 0.7), "shirt": Color(0.42, 0.55, 0.32), "artifact": "jar",
		"say": "Ma dionée a faim et mord tout le monde. Calmez-la !", "symptoms": "Plante carnivore agitée, mâchoires qui claquent sans arrêt.", "remedy": "calm"},
	{"who": "Un collectionneur d'espèces rares", "skin": Color(0.9, 0.78, 0.68), "shirt": Color(0.22, 0.22, 0.3), "artifact": "case",
		"say": "Il manque un élixir fluorescent à ma collection.", "symptoms": "Spécimens qui pâlissent, vitrine qui perd son éclat.", "remedy": "fluo"},
	{"who": "Un alchimiste à longue cape", "skin": Color(0.86, 0.72, 0.6), "shirt": Color(0.3, 0.2, 0.35), "hat": "witch",
		"hat_color": Color(0.22, 0.12, 0.3), "cape": Color(0.32, 0.12, 0.18), "magic": true,
		"say": "Je cherche des racines magiques pour mon grand œuvre.", "symptoms": "Grimoire incomplet : il lui manque l'essence des racines de lune.", "remedy": "roots"},
	{"who": "Un collectionneur d'artefacts étranges", "skin": Color(0.92, 0.8, 0.7), "shirt": Color(0.35, 0.28, 0.2), "artifact": "chest", "magic": true,
		"say": "Mon coffre murmure la nuit… quelque chose veut en sortir.", "symptoms": "Coffre qui tremble, serrure qui luit, présence instable à l'intérieur.", "remedy": "solid"},
	{"who": "Un sorcier botaniste", "skin": Color(0.9, 0.78, 0.66), "shirt": Color(0.2, 0.35, 0.3), "hat": "witch",
		"hat_color": Color(0.18, 0.32, 0.26), "cape": Color(0.16, 0.28, 0.24), "artifact": "enchanted", "magic": true, "urgent": true,
		"say": "Vite ! Ma plante enchantée se fane, il me faut un diagnostic !", "symptoms": "Feuilles enchantées qui perdent leur lueur et retombent.", "remedy": "sap"},
	{"who": "Moustache, le chat enchanté", "skin": Color(0.94, 0.6, 0.3), "shirt": Color(0.94, 0.6, 0.3), "scale": 0.62,
		"ears": "cat", "tail": true, "whiskers": true, "hair_style": "bob", "portrait": "cat", "magic": true,
		"say": "Miaou ! Mon pelage a perdu tout son éclat magique…", "symptoms": "Poils ternes, ronronnements sans étincelles. Il lui faut de l'herbe d'apothicaire.", "remedy": "coat"},
	{"who": "Gribouille, le gobelin farceur", "skin": Color(0.47, 0.66, 0.36), "shirt": Color(0.45, 0.32, 0.2), "scale": 0.7,
		"ears": "goblin", "portrait": "goblin", "magic": true, "remedies": ["invis", "fluo"],
		"say": "Hé hé ! Il me faut de quoi faire une bonne farce…", "symptoms": "Farceur trop facile à repérer : il veut disparaître ou briller dans le noir.", "remedy": "invis"},
	{"who": "Basile, restaurateur de serres anciennes", "skin": Color(0.92, 0.75, 0.62), "shirt": Color(0.42, 0.5, 0.36),
		"beard": Color(0.6, 0.35, 0.15), "artifact": "tools", "portrait": "dwarf", "magic": true,
		"say": "Mon sécateur et mes clés en laiton grincent ! Une huile végétale spéciale, vite !", "symptoms": "Sécateur grippé, clés de serre rouillées, runes de laiton qui clignotent.", "remedy": "oil"},
	{"who": "Une sorcière à la baguette bloquée", "skin": Color(0.9, 0.8, 0.72), "shirt": Color(0.35, 0.22, 0.45), "hat": "witch",
		"hat_color": Color(0.3, 0.18, 0.4), "artifact": "wand", "portrait": "wizard", "magic": true,
		"say": "Ma baguette grésille mais plus aucun sort ne sort !", "symptoms": "Pointe qui crépite, magie coincée dans le bois.", "remedy": "energy"},
	{"who": "Un champignon ambulant", "skin": Color(0.95, 0.88, 0.75), "shirt": Color(0.92, 0.85, 0.7), "scale": 0.8, "hat": "mushroom",
		"portrait": "mushroom", "magic": true,
		"say": "Mes spores ne repoussent plus… ça me ronge le chapeau.", "symptoms": "Chapeau qui se fendille, racines desséchées.", "remedy": "roots"},
	{"who": "Braise, le petit dragon malade", "skin": Color(0.3, 0.62, 0.42), "shirt": Color(0.3, 0.62, 0.42), "creature": "dragon",
		"portrait": "dragon", "magic": true, "no_lounge": true,
		"say": "*kof kof* … Je n'arrive plus à cracher le moindre feu !", "symptoms": "Toux d'étincelles faibles et de fumée grise. Il lui faut une Potion d'Étincelle.", "remedy": "light"},
	{"who": "Pépin, le gobelin miniature", "skin": Color(0.5, 0.72, 0.35), "shirt": Color(0.6, 0.35, 0.2), "scale": 0.42,
		"ears": "goblin", "portrait": "goblin", "magic": true, "bouncy": true, "wants_item": "volatile_herb",
		"say": "Je suis trop petit ! Il me faut une Plante de Croissance Magique !", "symptoms": "Gobelin minuscule et très agité : il veut grandir grâce aux Herbes Volatiles.", "remedy": "roots"},
	{"who": "Pyra, le bébé phénix", "skin": Color(1.0, 0.6, 0.25), "shirt": Color(1.0, 0.6, 0.25), "model": "creature_baby_phoenix",
		"portrait": "dragon", "magic": true, "vip": true, "no_lounge": true, "remedy": "light",
		"say": "Piou… mes plumes ne brûlent plus, et j'ai si froid…", "symptoms": "Plumes de braise ternes, chaleur qui s'échappe, étincelles éteintes.",
		"aura": {"temperature": "Tiède, presque froide pour un phénix", "glow": "Orange pâle qui vacille", "sparkle": "Des étincelles qui s'éteignent avant de toucher le sol"},
		"decoys": ["calm", "sap"]},
	{"who": "Une dryade dans le noir", "skin": Color(0.75, 0.62, 0.45), "shirt": Color(0.36, 0.5, 0.3), "wings": false,
		"say": "Mon arbre ne capte plus la lumière de la lune.", "symptoms": "Écorce grise, feuilles sans éclat.", "remedy": "light"},
]
const CLASSIC_PEOPLE := [
	{"who": "Camille", "skin": Color(0.95, 0.82, 0.72), "shirt": Color(0.85, 0.55, 0.45), "hair_style": "bob"},
	{"who": "Youssef", "skin": Color(0.78, 0.6, 0.45), "shirt": Color(0.4, 0.55, 0.7), "hair_style": "short"},
	{"who": "Léa", "skin": Color(0.9, 0.75, 0.62), "shirt": Color(0.95, 0.85, 0.5), "hair_style": "long"},
	{"who": "Marc", "skin": Color(0.96, 0.85, 0.78), "shirt": Color(0.5, 0.6, 0.45), "hair_style": "short"},
]
const CLASSIC_PLANTS := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy", "bamboo"]
## Asked for on rainy days (sold from stock like a plant).
const COMFORT_ELIXIRS := ["potion_calm", "potion_infusion"]
const POT_PRICE := 25
## Remedies that also exist as a 3D flask to put on display.
const DISPLAY := {"energy": "potion_energy", "fluo": "potion_fluo", "calm": "potion_infusion", "light": "potion_spark"}
## Liquid colour of each remedy (mortar paste, inventory icons).
const REMEDY_COLORS := {"coat": Color(1.0, 0.65, 0.3), "invis": Color(0.85, 0.9, 1.0), "oil": Color(0.75, 0.6, 0.2),
	"energy": Color(0.35, 1.0, 0.3), "fluo": Color(0.3, 1.0, 0.95), "calm": Color(0.35, 0.6, 1.0),
	"light": Color(1.0, 0.78, 0.25), "sap": Color(0.45, 0.7, 0.35), "solid": Color(0.7, 0.55, 0.95), "roots": Color(0.6, 0.42, 0.25),
	"legendary": Color(1.0, 0.9, 0.55), "crystal_tonic": Color(0.55, 0.85, 1.0), "swamp_brew": Color(0.4, 0.8, 0.45),
	"star_elixir": Color(0.85, 0.75, 1.0), "dragon_draught": Color(1.0, 0.45, 0.2), "phoenix_salve": Color(1.0, 0.7, 0.3),
	"levitation": Color(0.75, 0.9, 1.0), "phoenix_tears": Color(1.0, 0.55, 0.2), "dragon_heart": Color(0.95, 0.2, 0.25), "eternal_dawn": Color(1.0, 0.85, 0.55)}

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node
@export var room_builder: Node3D
@export var coin_sound: AudioStream

## The customer at the counter: {"kind": "classic"|"strange", "index", "item"|"remedy", "examined", "left"} or {}.
var current := {}
## STRANGE followed by the bestiary's variants (see _strange()).
var _all_strange: Array = []
var extracts := {"mushroom": 3, "neon": 3, "herb": 3, "dew": 3, "crystal": 0, "bogmoss": 0, "stardew": 0, "ember": 0}
## Brewed remedies waiting to be handed over: {id: count}.
var prepared := {}
## Remedies diagnosed at least once (their formula shows in the recipe book).
var known := {}
## Creatures healed, by species (bestiary family, or the customer's name):
## the Grimoire's pages.
var healed := {}
## Potions bottled at the cauldron, shown in the office's vitrine until
## they are handed over: [{"remedy", "shape", "wax"}], oldest first.
var bottles: Array = []
signal bottles_changed
const BOTTLE_MAX := 12
const BOTTLE_SHAPES := {"round": "Flacon rond", "crescent": "Fiole croissant de lune", "decanter": "Carafe étoilée"}
const WAX_NAMES := {"ruby": "Cire rubis", "sapphire": "Cire saphir", "emerald": "Cire émeraude", "gold": "Cire dorée"}
const WAX_COLORS := {"ruby": Color(0.72, 0.1, 0.14), "sapphire": Color(0.15, 0.25, 0.75),
	"emerald": Color(0.1, 0.55, 0.28), "gold": Color(0.95, 0.72, 0.2)}
var _bottle_shape := "round"
var _bottle_wax := "ruby"
var _bottling: CanvasLayer
## Potion quality: the vials ready of each remedy, best first: {id: [tier...]}
## with 1 Standard, 2 Refined, 3 Masterwork. A brew starts Standard; fresh
## herbs prepped at the mortar station and rare forage ingredients each
## raise it one tier. Better vials pay more gold and Guild reputation.
var quality := {}
## Fresh herb preparations waiting (mortar station): each lifts one brew.
var prepped := 0
const TIER_NAMES := ["", "Standard ★", "Raffiné ★★", "Chef-d'œuvre ★★★"]
const TIER_REWARD := [1.0, 1.0, 1.35, 1.8]
const PREP_CHARGES := 2
## The next magical visitor, foreseen in the crystal ball (-1: none).
var _foreseen_index := -1
var served := 0

var _npc: Node3D
var _last_kind := "classic"
var _last_index := -1
## Customers sitting in the lounge, waiting their turn: [{..., "seat"}].
var waiting: Array = []
var _waiting_npcs := {}
## Until when (msec) a customer soothed by the leaf spirit loses patience at half speed.
var comfort_until := 0
## The regulars' stories (Regulars): {id: {chapter, last_day, quality, gift}}.
var regulars := {}
var _comfort_skip := false
var _harmony_tick := 0
var _queue: Timer
## The customer on their way out (the next one waits until they are gone).
var _leaving: Node3D
var _curio: Node3D
## A creature patient on the counter (objects/creature_patient.gd).
var _patient: Node3D
## The VIP storylines: chapter reached per VIP, and "_day" of the last visit.
var vip_progress := {}
const PATIENT_SCRIPT := preload("res://scripts/objects/creature_patient.gd")
var _arrivals: Timer
var _patience: Timer
var _player: AudioStreamPlayer
var _panel: PanelContainer
var _title: Label
var _text: Label
var _buttons: HBoxContainer
var _bench: PanelContainer
var _bench_text: Label
var _bench_pick: HBoxContainer
var _bench_buy: HBoxContainer
var _mix: Array = []
var _slots: HBoxContainer
var _vials: PanelContainer
var _loupe: CanvasLayer
var _loupe_text: Label
var _picture: TextureRect
var _portrait: TextureRect
var _seal: Label
var _vial_list: VBoxContainer


func _ready() -> void:
	add_to_group("counter_customers")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_player = AudioStreamPlayer.new()
	_player.stream = coin_sound
	add_child(_player)
	_arrivals = Timer.new()
	_arrivals.one_shot = true
	_arrivals.timeout.connect(_try_arrival)
	add_child(_arrivals)
	_patience = Timer.new()
	_patience.wait_time = 1.0
	_patience.timeout.connect(_tick)
	add_child(_patience)
	_queue = Timer.new()
	_queue.wait_time = 2.0
	_queue.timeout.connect(_check_queue)
	add_child(_queue)
	_queue.start()
	_build_panel()
	_build_bench()
	EventBus.interaction.connect(_on_interaction)
	if economy:
		economy.stars_increased.connect(_on_stars_increased)
	EventBus.day_started.connect(func(_d, _e): _restock())
	if room_save:
		room_save.zone_changed.connect(func(_z): _on_zone.call_deferred())
	_on_zone.call_deferred()
	_arrivals.start(FIRST_DELAY)


func get_state() -> Dictionary:
	return {"current": current.duplicate(true), "extracts": extracts.duplicate(), "prepared": prepared.duplicate(),
		"known": known.keys(), "served": served, "waiting": waiting.duplicate(true), "healed": healed.duplicate(),
		"bottles": bottles.duplicate(true), "quality": quality.duplicate(true), "prepped": prepped, "vip_progress": vip_progress.duplicate(),
		"regulars": regulars.duplicate(true)}


func set_state(state: Dictionary) -> void:
	vip_progress = state.get("vip_progress", {}) if state.get("vip_progress") is Dictionary else {}
	regulars = state.get("regulars", {}) if state.get("regulars") is Dictionary else {}
	current = state.get("current", {}) if state.get("current") is Dictionary else {}
	waiting = state.get("waiting", []) if state.get("waiting") is Array else []
	if state.get("extracts") is Dictionary:
		for id in EXTRACTS.keys() + RARE_EXTRACTS.keys():
			extracts[id] = int(state.extracts.get(id, extracts.get(id, 0)))
	prepared.clear()
	if state.get("prepared") is Dictionary:
		for id in state.prepared:
			prepared[str(id)] = int(state.prepared[id])
	known.clear()
	for id in state.get("known", []):
		known[str(id)] = true
	served = int(state.get("served", 0))
	bottles = state.get("bottles", []).duplicate(true) if state.get("bottles") is Array else []
	quality = state.get("quality", {}).duplicate(true) if state.get("quality") is Dictionary else {}
	prepped = int(state.get("prepped", 0))
	bottles_changed.emit()
	healed.clear()
	if state.get("healed") is Dictionary:
		for key in state.healed:
			healed[str(key)] = int(state.healed[key])


func _in_shop() -> bool:
	return room_save != null and str(room_save.zone_info(room_save.current_zone).get("role", "")) == "office"


func _find(suffix: String) -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with(suffix):
			return node
	return null


func _on_zone() -> void:
	_respawn_waiting()
	if current.is_empty():
		return
	_patience.start()
	if _in_shop():
		_spawn(true)
	elif is_instance_valid(_npc):
		_npc.queue_free()
		_npc = null
		if is_instance_valid(_curio):
			_curio.queue_free()
			_curio = null
		_drop_patient()


const COMMON_EXTRACTS := ["mushroom", "neon", "herb", "dew"]


## Each morning the workbench gets one of each common extract back (up to
## 5), and the guild's supplier brings rare ones (crystal dust, bog moss,
## starlight dew, ember scales): one at random, plus one per guild perk.
func _restock() -> void:
	for id in COMMON_EXTRACTS:
		extracts[id] = mini(5, int(extracts.get(id, 0)) + 1)
	var rare := extracts.keys().filter(func(id): return not COMMON_EXTRACTS.has(id))
	var count := 1
	var guild := get_tree().get_first_node_in_group("guild_rank")
	if guild and guild.has_method("current"):
		var ranks: Array = guild.RANKS
		count += int(ranks[clampi(int(guild.current()), 0, ranks.size() - 1)].rare) / 2
	for i in count:
		if rare.is_empty():
			break
		var id: String = rare[randi() % rare.size()]
		extracts[id] = mini(5, int(extracts[id]) + 1)


# -------------------------------------------------------------- arrivals ----

func _try_arrival() -> void:
	# Master Alchemist Challenge: customers come twice as often; the Wizard
	# Tournament sends them back-to-back.
	var pace := (0.5 if GameState.is_challenge() else 1.0) * (0.35 if bool(_event().get("rush", false)) else 1.0)
	# Rain drives people indoors: they come in a little more often.
	_arrivals.start(randf_range(DELAY.x, DELAY.y) * pace * (0.75 if _rainy() else 1.0))
	var staff := get_tree().get_first_node_in_group("staff")
	if not _in_shop() or _find("/desk.tscn") == null or room_builder.door.is_empty() \
			or (staff and not staff.seller_on_duty):
		return
	# Only one customer in the loft at a time: the next one comes in once the
	# previous one has left, and never while a VIP is at the counter.
	if not current.is_empty() or not waiting.is_empty() or is_instance_valid(_leaving) or _vip_present():
		return
	var seat := _free_seat()
	var is_busy := false
	var previous := current
	# Phase 7: about two visitors in three are walk-in shoppers, buying
	# something ready from the stock; the others come for a consultation.
	var walkin := _walkin_pick() if randf() < WALKIN_SHARE else ""
	if walkin != "":
		current = {"kind": "classic", "walkin": true, "index": randi() % CLASSIC_PEOPLE.size(), "item": walkin, "left": int(PATIENCE)}
		if _infusable(walkin) and randf() < INFUSED_SHARE:
			current["infused"] = true
		# A mystery client: a riddle instead of the plant's name (FieldCompendium).
		elif COMPENDIUM.has_riddle(walkin) and randf() < RIDDLE_SHARE:
			current["riddle"] = true
	# At least one magical customer in two: never two ordinary ones in a row.
	elif _last_kind == "strange" and randf() > MAGIC_SHARE:
		var wants_pot := randf() < 0.3
		current = {"kind": "classic", "index": randi() % CLASSIC_PEOPLE.size(),
			"item": "pot" if wants_pot else CLASSIC_PLANTS[randi() % CLASSIC_PLANTS.size()], "left": int(PATIENCE)}
		# A regular comes back (once a day each, until their story ends).
		var regular := Regulars.due(self, _today()) if randf() < 0.55 else ""
		# The golden hour: night collectors want luminous specimens.
		if GoldenHour.active(get_tree()) and randf() < GoldenHour.collector_chance(get_tree()):
			current.item = GoldenHour.LUMINOUS[randi() % GoldenHour.LUMINOUS.size()]
			current["night"] = true
		elif regular != "":
			current.item = Regulars.request(regular, int(Regulars.state_of(self, regular).chapter))
			current["regular"] = regular
		# Grey, rainy days: half the walk-ins want a comforting elixir.
		elif _rainy() and randf() < 0.5:
			current.item = COMFORT_ELIXIRS[randi() % COMFORT_ELIXIRS.size()]
			current["rainy"] = true
		# The plant of the day on the chalkboard draws customers (Signage).
		elif randf() < 0.3 and Signage.plant_of_day != "":
			current.item = Signage.plant_of_day
		# Now and then, a custom terrarium on a theme (Terrarium).
		elif randf() < 0.25:
			current.item = "terrarium"
			current["theme"] = Terrarium.random_theme()
	else:
		# The magical characters and those with an odd object come more often.
		# Two in five come from the hand-written cast, the others from the
		# bestiary's dozens of variants (Bestiary).
		var odd := []
		for i in STRANGE.size():
			if STRANGE[i].has("artifact") or STRANGE[i].get("magic", false):
				odd.append(i)
		# Who may come: legendary creatures only once the shop has their stars.
		var allowed := []
		for i in _strange().size():
			if int(_strange()[i].get("min_stars", 1)) <= _best_stars() and i != _last_index and not _is_dragon(i) \
					and not _strange()[i].has("vip_story"):
				allowed.append(i)
		var index: int = allowed[randi() % allowed.size()]
		if randf() < 0.4:
			index = odd[randi() % odd.size()] if randf() < 0.6 and not odd.is_empty() else randi() % STRANGE.size()
			if _is_dragon(index):
				index = allowed[randi() % allowed.size()]
		# The day's event favours some families: nocturnal ones under the
		# Blood Moon, wizards and familiars during the Tournament.
		var favoured: Array = []
		if bool(_event().get("night_creatures", false)):
			favoured = ["owl", "gargoyle", "fox"]
		elif bool(_event().get("rush", false)):
			favoured = ["alchemist", "alchemist_blob", "owl", "fox", "frog"]
		if not favoured.is_empty() and randf() < 0.7:
			var picks := allowed.filter(func(i): return favoured.has(str(_strange()[i].get("family", ""))))
			if not picks.is_empty():
				index = picks[randi() % picks.size()]
		# A legendary visitor now and then, once unlocked.
		var legends := allowed.filter(func(i): return _strange()[i].has("min_stars"))
		if not legends.is_empty() and randf() < 0.12:
			index = legends[randi() % legends.size()]
		# Now and then a customer brings a sick creature to the counter.
		var patients := allowed.filter(func(i): return _strange()[i].get("patient", false))
		if not patients.is_empty() and randf() < 0.3:
			index = patients[randi() % patients.size()]
		# A VIP of the storylines, once a day, when the clinic's rank allows.
		var vip := _next_vip_visit()
		if vip >= 0 and randf() < 0.4:
			index = vip
		# Never the same creature twice in a row.
		if index == _last_index:
			index = allowed[randi() % allowed.size()]
		# Foreseen in the crystal ball: that one comes next.
		var foreseen := _foreseen_index
		if foreseen >= 0 and foreseen < _strange().size():
			index = foreseen
		_foreseen_index = -1
		_last_index = index
		var patience := PATIENCE * (0.7 if _strange()[index].get("urgent", false) else 1.0) * (0.6 if GameState.is_challenge() else 1.0) * _familiar_bonus("patience")
		var choices: Array = _strange()[index].get("remedies", [_strange()[index].remedy])
		var remedy: String = choices[randi() % choices.size()]
		# Challenge: the most complex remedy the creature could ask for.
		if GameState.is_challenge():
			for option in choices:
				if REMEDIES[option].mix.size() > REMEDIES[remedy].mix.size():
					remedy = option
		if foreseen == index:
			remedy = str(_strange()[index].remedy)
		current = {"kind": "strange", "index": index, "remedy": remedy, "examined": false, "left": int(patience)}
		if _strange()[index].has("min_stars"):
			_discovery(tr("Visite légendaire : %s") % tr(str(_strange()[index].who)))
	_last_kind = current.kind
	# A classic customer wanting a plant states a precise need on an
	# illustrated ticket (OrderTicket): express (the plant) or custom (+ pot,
	# elixir, charm).
	if current.kind == "classic" and str(Catalog.get_item(str(current.get("item", ""))).get("category", "")) == "plant" \
			and not current.has("regular") and not current.has("night") and not current.has("walkin"):
		current["order"] = OrderTicket.make(str(current.item))
	# Magical customers first settle in the lounge (and anyone does when the
	# counter is busy); they come to the counter when Inès is free.
	var lounge_ok: bool = current.kind != "strange" or not _strange()[int(current.index)].get("no_lounge", false)
	if seat >= 0 and lounge_ok and (is_busy or current.kind == "strange"):
		var guest: Dictionary = current
		current = previous
		guest["seat"] = seat
		guest["since"] = Time.get_ticks_msec()
		waiting.append(guest)
		_seat_guest(guest, false)
		if economy_ui:
			economy_ui.show_message(tr("%s s'installe dans le coin salon en attendant son tour.") % tr(_who_of(guest)))
		_save()
		return
	if is_busy:
		current = previous
		return
	_spawn(false)
	_patience.start()
	if economy_ui:
		economy_ui.show_message(tr("Un client attend au comptoir : %s") % tr(_who()))
	_save()


func _wizard_station() -> Node3D:
	return _find("wizard_station.tscn")


## Magical customers go to the Elite Wizard (when his counter is there);
## ordinary ones to Inès.
func _service_node() -> Node3D:
	if current.get("kind", "") == "strange":
		var station := _wizard_station()
		if station:
			return station
	return _find("/desk.tscn")


func _service_spot() -> Vector3:
	var node := _service_node()
	if node == null:
		return Vector3.ZERO
	if node.has_method("customer_spot"):
		return node.customer_spot()
	# The counter's own marker, in front of the seller (StaffManager).
	var marker := node.get_node_or_null("CustomerSpot") as Node3D
	if marker:
		var at := marker.global_position
		at.y = 0
		return at
	var spot: Vector3 = node.global_transform * SPOT
	spot.y = 0
	return spot


## Where the customer is and what they need next (for the zone inspector).
func status() -> Dictionary:
	if current.is_empty() and waiting.is_empty():
		return {}
	var customer: Dictionary = current if not current.is_empty() else waiting[0]
	var where := "lounge" if current.is_empty() else ("wizard" if _service_node() == _wizard_station() and _wizard_station() != null else "counter")
	var step := ""
	if customer.kind == "classic":
		step = tr("Vendre : %s") % (tr("Pot en céramique") if customer.item == "pot" else tr(str(Catalog.get_item(customer.item).get("name", ""))))
	elif not customer.get("examined", false):
		step = tr("À examiner")
	elif not customer.get("signed", false):
		step = tr("Accord à signer")
	elif _strange()[int(customer.index)].has("wants_item"):
		step = tr("Donner : %s") % tr(str(Catalog.get_item(_strange()[int(customer.index)].wants_item).get("name", "")))
	elif int(prepared.get(customer.remedy, 0)) > 0:
		step = tr("Fiole prête : à donner !")
	else:
		step = tr("Préparer : %s") % _formula(customer.remedy)
	return {"who": _who_of(customer), "where": where, "step": step,
		"node": _npc if not current.is_empty() else _waiting_npcs.get(int(customer.get("seat", 0)))}


func _vip_present() -> bool:
	var vip := get_tree().get_first_node_in_group("vip_orders")
	return vip != null and is_instance_valid(vip.get("_vip"))


## Someone is in the loft (at the counter, in the lounge or walking out).
func busy() -> bool:
	return not current.is_empty() or not waiting.is_empty() or is_instance_valid(_leaving)


func _who_of(customer: Dictionary) -> String:
	return _classic_profile(customer).who if customer.kind == "classic" else _strange()[int(customer.index)].who


func _lounge() -> Node3D:
	return _find("lounge.tscn")


func _free_seat() -> int:
	var lounge := _lounge()
	if lounge == null:
		return -1
	var taken := []
	for guest in waiting:
		taken.append(int(guest.seat))
	for i in lounge.seat_count():
		if not taken.has(i):
			return i
	return -1


## A customer for the lounge: walks in and sits down (or is already seated
## when the shop is reloaded).
func _seat_guest(guest: Dictionary, seated_now: bool) -> void:
	var lounge := _lounge()
	if lounge == null or room_builder.door.is_empty():
		return
	var npc := _create_npc(guest)
	if guest.get("kind", "") == "strange":
		Emotes.question(npc)
	_waiting_npcs[int(guest.seat)] = npc
	npc.set_marker("")
	_set_badge(npc, guest)
	if guest.kind == "strange":
		_magic_bubble(npc)
	var seat: Transform3D = lounge.seat_transform(int(guest.seat))
	if seated_now:
		_sit_npc(npc, seat)
		return
	var front: Vector3 = seat.origin + seat.basis.z * 0.55
	front.y = 0
	# ENTERING through the door, then WAITING_SEATED: to the front of the
	# seat (around the furniture), then a glide onto its marker.
	var door: Dictionary = room_builder.door
	npc.global_position = door.outside
	var fsm := CustomerFSM.attach(npc)
	var net := CustomerWaypoints.of(get_tree())
	fsm.walk(CustomerFSM.State.ENTERING, net.marker("DoorInside") if net else door.inside, func():
		if not is_instance_valid(npc):
			return
		fsm.walk(CustomerFSM.State.WAITING_SEATED, front, func():
			if is_instance_valid(npc):
				fsm.face(front + seat.basis.z)
				_sit_npc(npc, seat, true)))


## Sits a customer on a lounge seat: their collision is switched off (so
## they can sink into the sofa without pushing anything), and they glide
## onto the seat's marker facing forward (`animate`), or are put there at
## once (a reloaded shop).
func _sit_npc(npc: Node3D, seat: Transform3D, animate := false) -> void:
	npc.set_meta("seat", "sofa")
	npc.state = npc.State.SIT
	npc.set("_stay", true)
	npc.set("_timer", INF)
	set_npc_collision(npc, false)
	var start: Transform3D = npc.global_transform
	# The lounge's cushions are 0.46 m high (Lounge.SEAT_HEIGHT).
	if npc.has_method("place_on_seat"):
		npc.place_on_seat(Transform3D(seat.basis, seat.origin + Vector3(0, 0.46, 0)), Transform3D(seat.basis, seat.origin + Vector3(0, -0.22, 0)))
	else:
		npc.global_transform = Transform3D(seat.basis, seat.origin + Vector3(0, -0.22, 0))
	npc.set_expression("smile")
	if not animate:
		npc.seat_pose(true)
		return
	var goal: Transform3D = npc.global_transform
	npc.global_transform = start
	var tween := npc.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(npc, "global_transform", goal, 0.6)
	npc.seat_pose(true, tween)


## Switches a customer's collision off while seated, and back on.
func set_npc_collision(npc: Node, on: bool) -> void:
	if not (npc is CollisionObject3D):
		return
	if not on:
		if not npc.has_meta("_layer"):
			npc.set_meta("_layer", npc.collision_layer)
		npc.collision_layer = 0
	elif npc.has_meta("_layer"):
		npc.collision_layer = int(npc.get_meta("_layer"))
		npc.remove_meta("_layer")


func _respawn_waiting() -> void:
	for npc in _waiting_npcs.values():
		if is_instance_valid(npc):
			npc.queue_free()
	_waiting_npcs.clear()
	if not _in_shop() or _lounge() == null:
		return
	for guest in waiting:
		guest["since"] = 0
		_seat_guest(guest, true)


## When the counter is free, the first customer in the lounge gets up and
## walks over (after resting a few seconds).
func _check_queue() -> void:
	if not current.is_empty() or waiting.is_empty() or not _in_shop():
		return
	var guest: Dictionary = waiting[0]
	if Time.get_ticks_msec() - int(guest.get("since", 0)) < 10000 and guest.get("since", 0) != 0:
		return
	_promote()


## The customer in the lounge gets up and becomes the one being served.
func _promote() -> void:
	if waiting.is_empty():
		return
	var guest: Dictionary = waiting[0]
	var counter := _find("/desk.tscn")
	if counter == null:
		return
	waiting.pop_front()
	var npc: Node3D = _waiting_npcs.get(int(guest.seat))
	_waiting_npcs.erase(int(guest.seat))
	guest.erase("seat")
	guest.erase("since")
	current = guest
	_patience.start()
	if not is_instance_valid(npc):
		_spawn(false)
		_save()
		return
	_npc = npc
	# Up from the seat (collision back on), then QUEUING_AT_COUNTER to the
	# service spot, around the furniture, and RECEIVING_ORDER there.
	set_npc_collision(npc, true)
	npc.seat_pose(false)
	npc.remove_meta("seat_anchor")
	npc.state = npc.State.WAIT
	npc.global_position = Vector3(npc.global_position.x, 0, npc.global_position.z) + npc.global_basis.z * 0.5
	npc.say(tr("C'est mon tour !"), 2.0)
	_walk_to_counter(npc, counter)
	if economy_ui:
		economy_ui.show_message(tr("Un client attend au comptoir : %s") % tr(_who()))
	_save()


func _who() -> String:
	if current.is_empty():
		return ""
	return _classic_profile(current).who if current.kind == "classic" else _strange()[int(current.index)].who


func _spawn(at_counter: bool) -> void:
	var counter := _find("/desk.tscn")
	if counter == null or room_builder.door.is_empty():
		return
	if not is_instance_valid(_npc):
		_npc = _create_npc(current)
	var spot := _service_spot()
	_npc.set_marker("")
	_set_badge(_npc)
	if current.kind == "strange":
		_magic_bubble(_npc)
	if at_counter:
		_npc.global_position = spot
		_face(_service_node())
		_place_curio(counter)
		_place_patient(counter)
		_idle_life(_npc)
		return
	var door: Dictionary = room_builder.door
	_npc.global_position = door.outside
	var npc := _npc
	var fsm := CustomerFSM.attach(npc)
	var net := CustomerWaypoints.of(get_tree())
	fsm.walk(CustomerFSM.State.ENTERING, net.marker("DoorInside") if net else door.inside, func():
		if not is_instance_valid(npc) or npc != _npc:
			return
		# Some customers stroll past the plants first (a few classic ones
		# fall for one and ask for it).
		var browse: Array = net.browse_points() if net else []
		var chance := 1.0 if current.get("walkin", false) else (0.65 if current.get("kind", "") == "classic" else 0.25)
		if not browse.is_empty() and randf() < chance:
			var spot_marker: Marker3D = browse[randi() % browse.size()]
			# A singing plant draws the shoppers to its aisle (LivingPlants).
			var song = LIVING.song_spot()
			if song is Vector3 and randf() < 0.7:
				spot_marker = LIVING.nearest(browse, song)
			# Step 4: a walk-in shopper heads for the shelf with their item.
			if current.get("walkin", false) and not current.get("riddle", false):
				for marker in browse:
					var shown = marker.get_meta("plant") if marker.has_meta("plant") else null
					if is_instance_valid(shown) and str(Catalog.by_scene(shown.scene_file_path).get("id", "")) == str(current.get("item", "")):
						spot_marker = marker
						break
			_browse(npc, fsm, spot_marker, counter)
		else:
			_walk_to_counter(npc, counter))


## BROWSING_PLANTS: to a plant on display, a long admiring look; a classic
## customer may fall for it (a coup de cœur) and ask for that very plant.
func _browse(npc: Node3D, fsm: CustomerFSM, spot_marker: Marker3D, counter: Node3D) -> void:
	var plant = spot_marker.get_meta("plant") if spot_marker.has_meta("plant") else null
	fsm.walk(CustomerFSM.State.BROWSING_PLANTS, spot_marker.global_position, func():
		if not is_instance_valid(npc) or npc != _npc:
			return
		if is_instance_valid(plant):
			fsm.face(plant.global_position)
		npc.set_expression("smile")
		var crush: bool = current.get("kind", "") == "classic" and not current.get("walkin", false) and is_instance_valid(plant) and randf() < 0.45
		if current.get("riddle", false):
			npc.say(tr("Hmm… laquelle pourrait-ce être ?"), 2.4)
		elif current.get("walkin", false):
			npc.say(tr("Parfait, je prends ça !"), 2.4)
			_carry(npc, str(current.get("item", "")))
		if crush:
			var id := str(Catalog.by_scene(plant.scene_file_path).get("id", ""))
			if id != "" and Catalog.get_item(id).get("category", "") == "plant":
				current["item"] = id
				current["crush"] = true
				current["order"] = OrderTicket.make(id, true)
				Emotes.heart(npc)
				npc.say(tr("Oh, celle-ci ! C'est un coup de cœur."), 2.8)
				_set_badge(npc)
		get_tree().create_timer(3.2 if crush else 2.4).timeout.connect(func():
			if is_instance_valid(npc) and npc == _npc:
				_walk_to_counter(npc, counter)))


## QUEUING_AT_COUNTER: behind the line's first spot, then the service spot,
## and RECEIVING_ORDER once there.
func _walk_to_counter(npc: Node3D, counter: Node3D) -> void:
	var fsm := CustomerFSM.attach(npc)
	var net := CustomerWaypoints.of(get_tree())
	var queue := net.marker("Queue_0") if net else Vector3.INF
	var via: Array = [queue] if queue != Vector3.INF else []
	var at_counter := func():
		if not is_instance_valid(npc) or npc != _npc:
			return
		fsm.set_state(CustomerFSM.State.RECEIVING_ORDER)
		_on_arrived(counter)
	fsm.walk(CustomerFSM.State.QUEUING_AT_COUNTER, _service_spot(), at_counter, via)


func _create_npc(customer: Dictionary) -> Node3D:
	var profile: Dictionary = _classic_profile(customer) if customer.kind == "classic" else _strange()[int(customer.index)]
	var model := str(profile.get("model", ("customer_person" if randi() % 2 == 0 else "customer_person_b") if customer.kind == "classic" else "creature_%s" % profile.get("portrait", "person")))
	# A patient's owner is a drawn person; the creature comes on the counter.
	var patient := bool(profile.get("patient", false))
	if patient:
		# The owner (a VIP has their own look; others are travelling mages).
		model = str(profile.get("owner_model", "char_customer_mage"))
	var look := {"name": profile.who, "skin": profile.skin, "shirt": profile.shirt, "static": true,
		"hair_style": profile.get("hair_style", "short"), "hair": Color(0.25, 0.2, 0.18), "model": model}
	for key in ["model_tint", "model_glow", "model_scale", "model_hue"]:
		if profile.has(key):
			look[key] = profile[key]
	if patient:
		look["model_tint"] = profile.shirt
		look["model_hue"] = true
	var npc := StaticBody3D.new()
	npc.set_script(DRAGON_SCRIPT if profile.get("creature", "") == "dragon" else VISITOR_SCRIPT)
	npc.room_builder = room_builder
	npc.setup(look, Vector3.ZERO)
	npc.name = "CounterCustomer"
	npc.clicked.connect(_on_customer_clicked)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	parent.add_child(npc)
	# A clickable badge over their head (inside their click box): click it,
	# or them, to open their order sheet.
	var badge = npc.get("_marker")
	if badge is Label3D and str(badge.text) == "":
		npc.set_marker("?")
	# A real model brings its own look; the code-built extras are for the
	# drawn body only.
	if not patient and not ModelLibrary.has_model(model):
		_dress(npc, profile)
	Bestiary.add_life(npc, profile)
	return npc


## Every magical customer from the profiles of the whole cast (the
## hand-written STRANGE first, so saved indices keep pointing at them,
## then the bestiary's variants).
## Dragons don't belong in a cozy clinic for small pets: they no longer come.
func _is_dragon(index: int) -> bool:
	var profile: Dictionary = _strange()[index]
	return profile.get("creature", "") == "dragon" or str(profile.get("model", "")) == "creature_dragon"


func _strange() -> Array:
	if _all_strange.is_empty():
		_all_strange = STRANGE + Bestiary.variants()
	return _all_strange



## Waiting animations: breathing for everyone, glowing eyes for the
## enchanted cat, hopping for the tiny goblin (looping tweens, no per-frame
## code; they die with the customer).
func _idle_life(npc: Node3D) -> void:
	if not is_instance_valid(npc) or npc.has_meta("_alive") or current.get("kind", "") != "strange":
		return
	npc.set_meta("_alive", true)
	var profile: Dictionary = _strange()[int(current.index)]
	var body: Node3D = npc.get("_body")
	var breathe := body.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breathe.tween_property(body, "scale", Vector3(1.03, 1.02, 1.03), 1.1)
	breathe.tween_property(body, "scale", Vector3.ONE, 1.1)
	if profile.get("whiskers", false):
		for eye in npc.get("_eyes"):
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.5, 1.0, 0.4)
			glow.emission_enabled = true
			glow.emission = Color(0.5, 1.0, 0.4)
			glow.emission_energy_multiplier = 1.5
			if eye.get_child_count() > 1:
				eye.get_child(1).material_override = glow
	if profile.get("bouncy", false):
		var hop := npc.create_tween().set_loops()
		hop.tween_property(npc, "position:y", 0.18, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		hop.tween_property(npc, "position:y", 0.0, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		hop.tween_property(npc, "rotation:y", npc.rotation.y + 0.5, 0.15)
		hop.tween_property(npc, "rotation:y", npc.rotation.y - 0.5, 0.3)
		hop.tween_property(npc, "rotation:y", npc.rotation.y, 0.15)
		hop.tween_interval(0.4)


func _on_customer_clicked(npc: Node3D) -> void:
	if npc == _npc:
		open()
	else:
		# Clicked in the lounge: they come over and the diagnosis sheet opens.
		_promote()
		open()


func _on_arrived(counter: Node3D) -> void:
	if not is_instance_valid(_npc) or current.is_empty():
		return
	Sfx.play("bell", -6.0)
	var staff := get_tree().get_first_node_in_group("staff")
	if staff and staff.has_method("greet"):
		staff.greet(_who())
	if current.kind == "strange":
		Emotes.question(_npc)
	_npc.state = _npc.State.WAIT
	_npc.set("_timer", INF)
	_face(_service_node())
	# The seller and the customer turn to each other for the conversation.
	_face_each_other.call_deferred()
	_place_curio(counter)
	_place_patient(counter)
	_idle_life(_npc)
	if current.kind == "strange":
		# Visiting with symptoms: a sick face, and a concerned look from the shop.
		_npc.set_expression("sick")
		CharacterLook.react(get_tree(), "sad", 2.5)
		_npc.say(tr(_strange()[int(current.index)].say), 4.0)
	elif current.get("walkin", false):
		# Walk-in shopper: a quick word, then a fast checkout.
		_npc.set_expression("smile")
		if current.get("riddle", false):
			_npc.set_expression("surprised")
			_npc.say(tr("J'ai une énigme pour vous…"), 2.5)
			get_tree().create_timer(1.2).timeout.connect(reopen_riddle)
		elif current.get("infused", false):
			_npc.say(tr("Un(e) %s, s'il vous plaît : infusé(e) de magie !") % _infused_name(str(current.item)), 3.0)
			if economy_ui:
				economy_ui.show_message(tr("✦ Commande infusée : %s demande un(e) %s (%d de sève pour l'infuser au comptoir).") % [tr(_who()), _infused_name(str(current.item)), int(INFUSE_SAP)])
			get_tree().create_timer(2.6).timeout.connect(_walkin_checkout)
		else:
			_npc.say(tr("Juste ceci, s'il vous plaît !"), 2.0)
			get_tree().create_timer(1.4).timeout.connect(_walkin_checkout)
	else:
		_npc.set_expression("smile")
		_npc.say(_classic_line(), 3.5)


## A ready item a walk-in shopper can take: a plant or an elixir in stock.
## Spell-infused orders: some walk-in shoppers want their specimen infused
## with magic at the counter (INFUSE_SAP of the sap gauge, NatureMagic).
## Fulfilled: double coins, an alchemy essence (Brewing) and a harmony
## bonus (AURAS.add_harmony); without the sap, a plain sale.
const INFUSED_SHARE := 0.3
const INFUSE_SAP := 15.0
const INFUSED := {
	"monstera": ["Monstera Baisée-de-Soleil", "golden_petal"],
	"hero_monstera": ["Monstera Baisée-de-Soleil", "golden_petal"],
	"bonsai": ["Bonsaï Ambre-Soleil", "golden_petal"],
	"glow_fern": ["Fougère Infusée de Lune", "moon_mint"],
	"crystal_rose": ["Rose Infusée d'Étoiles", "moon_mint"],
	"elixir_stars": ["Élixir Infusé de Lune", "moon_mint"],
}


const COMPENDIUM := preload("res://scripts/field_compendium.gd")
const AURAS := preload("res://scripts/plant_auras.gd")
const RESONATOR := preload("res://scripts/crystal_resonator.gd")
const LIVING := preload("res://scripts/living_plants.gd")
const RIDDLE_SHARE := 0.3
const RIDDLE_BONUS := 2.5


## A mystery client is waiting at the counter for their riddle's answer.
func riddle_waiting() -> bool:
	return not current.is_empty() and current.get("riddle", false) and is_instance_valid(_npc)


## Opens the Field Compendium on the waiting client's riddle.
func reopen_riddle() -> void:
	if not riddle_waiting():
		return
	var book := get_tree().get_first_node_in_group("field_compendium")
	if book:
		book.open_riddle(self, COMPENDIUM.riddle_of(str(current.item)), _riddle_answer)
	if is_instance_valid(_npc):
		_npc.say(tr(COMPENDIUM.riddle_of(str(current.item))), 6.0)


## The specimen handed over: the right one pays RIDDLE_BONUS times, plus
## reputation and sap; the wrong one sends the client away.
func _riddle_answer(id: String) -> void:
	if not riddle_waiting():
		return
	var item := str(current.item)
	if id != item:
		_npc.set_expression("sad")
		_npc.say(tr("Non… ce n'est pas la plante de mon énigme."), 3.0)
		_leave(false, tr("%s repart déçu(e). La réponse était : %s.") % [tr(_who()), tr(str(Catalog.get_item(item).get("name", item)))])
		return
	if economy == null or economy.stock_of(item) <= 0:
		_leave(false, tr("%s repart : plus de %s en stock.") % [tr(_who()), tr(str(Catalog.get_item(item).get("name", item)))])
		return
	economy.stock[item] = economy.stock_of(item) - 1
	economy.stock_changed.emit()
	var price := roundi(_classic_price() * RIDDLE_BONUS)
	_pay(price, 3)
	_gold_burst(_npc, price)
	_carry(_npc, item)
	Emotes.heart(_npc)
	_npc.say(tr("C'est exactement elle ! Vous êtes un(e) vrai(e) botaniste !"), 3.0)
	COMPENDIUM.note_solved()
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic:
		magic.add_energy(10.0)
		magic._ring(_npc.global_position, Color(0.85, 0.75, 0.4), 1.8)
	Sfx.play("chord", -6.0)
	_leave(true, tr("✦ Énigme résolue pour %s : %s · +%d $ (×%.1f), +3 réputation, +10 sève") % [tr(_who()), tr(str(Catalog.get_item(item).get("name", item))), price, RIDDLE_BONUS])


func _infused_name(item: String) -> String:
	if INFUSED.has(item):
		return tr(str(INFUSED[item][0]))
	return tr("%s infusé(e) de lune") % tr(str(Catalog.get_item(item).get("name", item)))


func _infusable(item: String) -> bool:
	return INFUSED.has(item) or str(Catalog.get_item(item).get("category", "")) == "potion"


func _walkin_pick() -> String:
	if economy == null:
		return ""
	var ready := []
	for id in economy.stock:
		if int(economy.stock[id]) <= 0 or str(id) == "terrarium":
			continue
		var category := str(Catalog.get_item(str(id)).get("category", ""))
		if category == "plant" or category == "potion":
			ready.append(str(id))
	# The Starlight Night Market: nocturnal collectors seek luminous plants.
	if bool(_event().get("collectors", false)):
		var luminous := ready.filter(func(i): return i in ["glow_fern", "glow_calathea", "star_fern", "moon_flower", "crystal_rose", "floating_fern", "moon_lavender"])
		if not luminous.is_empty() and randf() < 0.7:
			return luminous[randi() % luminous.size()]
	return ready[randi() % ready.size()] if not ready.is_empty() else ""


## Step 4: the shopper takes the item off the shelf and carries it in
## front of them (its 3D model, about 30 cm, else its picture) to the
## counter and out of the shop.
func _carry(npc: Node3D, item_id: String) -> void:
	if not is_instance_valid(npc) or npc.has_node("Carried") or item_id == "":
		return
	var holder := Node3D.new()
	holder.name = "Carried"
	npc.add_child(holder)
	holder.position = Vector3(0, 0.95, 0.3)
	var path := ModelLibrary.path_for(item_id)
	var model: Node3D = null
	if path != "":
		var scene := load(path) as PackedScene
		model = scene.instantiate() as Node3D if scene else null
	if model:
		holder.add_child(model)
		var box := ModelLibrary._bounds(model)
		var tallest := maxf(box.size.y, maxf(box.size.x, box.size.z))
		model.scale = Vector3.ONE * clampf(0.3 / maxf(tallest, 0.01), 0.05, 1.0)
		for mesh in model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var icon_path := str(Catalog.get_item(item_id).get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var sprite := Sprite3D.new()
			sprite.texture = load(icon_path)
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprite.pixel_size = 0.25 / maxf(float(sprite.texture.get_width()), 1.0)
			holder.add_child(sprite)
	holder.scale = Vector3.ONE * 0.2
	holder.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(holder, "scale", Vector3.ONE, 0.35)


## Fast checkout: the walk-in shopper pays for their item, plus a tip.
func _walkin_checkout() -> void:
	if current.is_empty() or not current.get("walkin", false) or not is_instance_valid(_npc):
		return
	var item := str(current.item)
	if economy == null or economy.stock_of(item) <= 0:
		var carried := _npc.get_node_or_null("Carried")
		if carried:
			carried.queue_free()
		_leave(false, tr("%s repart : plus de %s en stock.") % [tr(_who()), tr(str(Catalog.get_item(item).get("name", item)))])
		return
	var price := _classic_price()
	var tip := roundi(price * WALKIN_TIP)
	# Feature 2: the market board's trend and the shelf markup, and how the
	# shopper takes it (a heart, a doubt, or leaving at collector prices).
	var signage := get_node_or_null("/root/Signage")
	var rare := str(Catalog.get_item(item).get("rarity", "")) in ["Rare", "Exotique"]
	if signage:
		price = roundi(price * float(signage.price_factor(item)))
		tip = roundi(tip * float(signage.tip_factor(item)))
		var level := int(signage.markup)
		if level == 2 and not rare and randf() < 0.35:
			_npc.set_expression("sad")
			_npc.say(tr("Trop cher pour moi…"), 2.5)
			var carried_back := _npc.get_node_or_null("Carried")
			if carried_back:
				carried_back.queue_free()
			_leave(false, tr("%s trouve les prix « collection » trop élevés et repart sans rien.") % tr(_who()))
			return
		if level == 0:
			Emotes.heart(_npc)
		elif level == 1:
			Emotes.question(_npc)
	# A gift set: a plant with a matching elixir from the stock, at a margin.
	var gift := ""
	if str(Catalog.get_item(item).get("category", "")) == "plant":
		for id in economy.stock:
			if int(economy.stock[id]) > 0 and str(Catalog.get_item(str(id)).get("category", "")) == "potion":
				gift = str(id)
				break
	if gift != "" and randf() < 0.4:
		economy.stock[gift] = economy.stock_of(gift) - 1
		var elixir := float(Catalog.get_item(gift).get("price", 60))
		price = roundi((price + elixir) * (float(signage.gift_factor()) if signage else 1.15))
	else:
		gift = ""
	economy.stock[item] = economy.stock_of(item) - 1
	if item == "hybrid":
		economy.take_hybrid()
	economy.stock_changed.emit()
	# A spell-infused order: infused with sap at the counter, double coins.
	var infused := ""
	if current.get("infused", false):
		infused = _infuse(item)
		if infused != "":
			price *= 2
			tip *= 2
	_pay(price + tip, 1 if infused != "" else 0)
	_gold_burst(_npc, price + tip)
	var what := tr(str(Catalog.get_item(item).get("name", item)))
	if infused != "":
		_leave(true, tr("✦ Commande infusée pour %s : %s · +%d $ (pièces ×2), +1 %s, harmonie +4") % [tr(_who()), _infused_name(item), price + tip, infused])
		return
	if gift != "":
		what = tr("coffret cadeau %s + %s") % [what, tr(str(Catalog.get_item(gift).get("name", gift)))]
	_leave(true, tr("Vente rapide à %s : %s · +%d $ (pourboire %d $)") % [tr(_who()), what, price + tip, tip])


## Infuses the walk-in's specimen with sap at the counter: rune rings, the
## harp, an essence for the alchemy stock. Returns the essence's name (""
## without enough sap: the shopper takes it plain, a little disappointed).
func _infuse(item: String) -> String:
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic == null or float(magic.energy) < INFUSE_SAP:
		if is_instance_valid(_npc):
			_npc.set_expression("sad")
			_npc.say(tr("Pas assez de sève pour l'infuser… tant pis, je le prends tel quel."), 3.0)
		return ""
	magic.add_energy(-INFUSE_SAP)
	var essence := str(INFUSED[item][1]) if INFUSED.has(item) else "moon_mint"
	Brewing.add(essence)
	AURAS.add_harmony(4.0)
	if is_instance_valid(_npc):
		var at := _npc.global_position
		var tint := Color(1.0, 0.78, 0.35) if essence == "golden_petal" else Color(0.6, 0.8, 1.0)
		magic._rune_ring(at + Vector3(0, 0.9, 0))
		magic._ring(at, tint, 1.6)
		magic._spray(at + Vector3(0, 1.0, 0.3), tint, 0.3)
		magic._chime("chord")
		Emotes.heart(_npc)
		_npc.say(tr("Magnifique, il scintille !"), 2.4)
	return tr("pétale doré") if essence == "golden_petal" else tr("menthe lunaire")


## The customer's odd object, set down on the counter (clickable for a
## close-up). Kept out of the counter's own nodes so clicking it does not
## pick up the counter.
func _place_curio(counter: Node3D) -> void:
	if current.get("kind", "") != "strange" or is_instance_valid(_curio):
		return
	var kind := str(_strange()[int(current.index)].get("artifact", ""))
	if kind.is_empty():
		return
	_curio = StaticBody3D.new()
	_curio.set_script(preload("res://scripts/objects/curio.gd"))
	_curio.kind = kind
	_curio.name = "Curio"
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	parent.add_child(_curio)
	var station := _wizard_station()
	if station:
		_curio.global_transform = station.curio_transform()
	else:
		_curio.global_transform = counter.global_transform * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.5, 0.75, 0.3))
	_curio.scale = Vector3.ONE * 0.01
	_curio.create_tween().set_trans(Tween.TRANS_BACK).tween_property(_curio, "scale", Vector3.ONE, 0.35)


## A patient's creature, set down on the counter in front of its owner,
## and the camera's cinematic cut to the two of them.
func _place_patient(counter: Node3D) -> void:
	if current.get("kind", "") != "strange" or is_instance_valid(_patient) or not is_instance_valid(_npc):
		return
	var profile: Dictionary = _strange()[int(current.index)]
	if not profile.get("patient", false):
		return
	_patient = StaticBody3D.new()
	_patient.set_script(PATIENT_SCRIPT)
	_patient.setup(profile)
	_patient.name = "CreaturePatient"
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	parent.add_child(_patient)
	# On the counter where the customer is served (the Elite Wizard's
	# station for magical customers, when it is there).
	var station := _wizard_station()
	var spot: Vector3 = station.curio_transform().origin if station and station.has_method("curio_transform") else counter.global_transform * Vector3(0.0, 0.76, 0.25)
	_patient.global_position = spot
	var to := _npc.global_position - spot
	_patient.rotation.y = atan2(to.x, to.z)
	_patient.scale = Vector3.ONE * 0.01
	_patient.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_patient, "scale", Vector3.ONE, 0.45)
	_patient.inspected.connect(open)
	_patient.diagnosed.connect(_on_diagnosed)
	# Bernard comes over to the counter for the consultation.
	var staff_node := get_tree().get_first_node_in_group("staff")
	if staff_node and staff_node.has_method("join_consultation"):
		staff_node.join_consultation(spot, _npc.global_position)
	var camera := get_viewport().get_camera_3d()
	# Not under the title screen (LiveTitle): the shop stays in its 3/4 view.
	if camera and camera.has_method("cinematic") and not bool(Engine.get_meta("title_open", false)):
		var middle := (spot + _npc.global_position + Vector3(0, 1.15, 0)) * 0.5
		camera.cinematic(middle, 2.7)
	if economy_ui:
		economy_ui.show_message(tr("Clique sur la créature pour examiner ses symptômes."))


## The patient goes (with its owner, or vanishes on a room change) and the
## camera pulls back to the room.
## Every symptom found: the right remedy will be a masterwork.
## A VIP's visit healed: the next chapter of their story (the third ends
## with their reward).
func _advance_vip() -> void:
	if current.get("kind", "") != "strange":
		return
	var profile: Dictionary = _strange()[int(current.index)]
	if not profile.has("vip_story"):
		return
	var story: Dictionary = Bestiary.VIP_STORIES[profile.vip_story]
	var chapter := int(profile.chapter) + 1
	vip_progress[profile.vip_story] = chapter
	var calendar := get_tree().get_first_node_in_group("calendar")
	vip_progress["_day"] = int(calendar.day) if calendar else 0
	if economy_ui:
		economy_ui.show_message(tr("%s : chapitre %d sur %d terminé.") % [tr(str(story.owner)), chapter, story.chapters.size()])
	if chapter >= story.chapters.size() and economy:
		var item_id := str(story.reward[0])
		economy.stock[item_id] = economy.stock_of(item_id) + int(story.reward[1])
		economy.stock_changed.emit()
		_discovery(tr("Histoire terminée avec %s ! Récompense : %s") % [tr(str(story.owner)), tr(str(Catalog.get_item(item_id).get("name", item_id)))])


func _on_diagnosed() -> void:
	if current.is_empty():
		return
	current["diagnosed"] = true
	current["examined"] = true
	if economy_ui:
		economy_ui.show_message(tr("Diagnostic complet : le remède sera un chef-d'œuvre s'il est juste. Remède : %s") % tr(REMEDIES[current.remedy].name))
	_save()


## The next visit of a VIP storyline that may come today (-1: none).
func _next_vip_visit() -> int:
	var rank := 0
	var guild := get_tree().get_first_node_in_group("guild_rank")
	if guild and guild.has_method("current"):
		rank = int(guild.current())
	var today := 0
	var calendar := get_tree().get_first_node_in_group("calendar")
	if calendar:
		today = int(calendar.day)
	if int(vip_progress.get("_day", -1)) == today:
		return -1
	for i in _strange().size():
		var profile: Dictionary = _strange()[i]
		if not profile.has("vip_story"):
			continue
		var story: Dictionary = Bestiary.VIP_STORIES[profile.vip_story]
		if rank >= int(story.rank) and int(vip_progress.get(profile.vip_story, 0)) == int(profile.chapter):
			return i
	return -1


func _drop_patient(owner_node: Node3D = null) -> void:
	if is_instance_valid(_patient):
		var patient := _patient
		_patient = null
		if is_instance_valid(owner_node):
			patient.carry_to(owner_node)
		else:
			patient.queue_free()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera and camera.has_method("end_cinematic"):
		camera.end_cinematic()
	var staff_node := get_tree().get_first_node_in_group("staff") if is_inside_tree() else null
	if staff_node and staff_node.has_method("leave_consultation"):
		staff_node.leave_consultation()


func _face(counter: Node3D) -> void:
	var to := counter.global_position - _npc.global_position
	_npc.rotation.y = atan2(to.x, to.z)


## Fantastical touches: size, a pointy or gnome hat, little wings.
func _dress(npc: Node3D, profile: Dictionary) -> void:
	npc.scale = Vector3.ONE * float(profile.get("scale", 1.0))
	var head: Node3D = npc.get("_head")
	var body: Node3D = npc.get("_body")
	match str(profile.get("ears", "")):
		"cat":
			var fur := _flat(profile.skin)
			for side in [-1, 1]:
				var ear := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.06
				cone.height = 0.12
				cone.radial_segments = 4
				ear.mesh = cone
				ear.material_override = fur
				ear.position = Vector3(side * 0.09, 0.15, 0)
				ear.rotation.z = -side * 0.3
				head.add_child(ear)
			var muzzle := MeshInstance3D.new()
			var snout := SphereMesh.new()
			snout.radius = 0.05
			snout.height = 0.07
			muzzle.mesh = snout
			muzzle.material_override = _flat(Color(1.0, 0.92, 0.85))
			muzzle.position = Vector3(0, -0.04, 0.12)
			head.add_child(muzzle)
		"goblin":
			for side in [-1, 1]:
				var ear := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.045
				cone.height = 0.2
				cone.radial_segments = 5
				ear.mesh = cone
				ear.material_override = _flat(profile.skin)
				ear.position = Vector3(side * 0.17, 0.02, 0)
				ear.rotation.z = -side * 1.35
				head.add_child(ear)
	if profile.get("whiskers", false):
		var ink := _flat(Color(0.25, 0.18, 0.12))
		for side in [-1, 1]:
			for k in 2:
				var whisker := MeshInstance3D.new()
				var line := BoxMesh.new()
				line.size = Vector3(0.12, 0.004, 0.004)
				whisker.mesh = line
				whisker.material_override = ink
				whisker.position = Vector3(side * 0.1, -0.04 - k * 0.015, 0.13)
				whisker.rotation.z = side * (0.15 - k * 0.3)
				head.add_child(whisker)
	if profile.get("tail", false):
		var tail := MeshInstance3D.new()
		var tube := CapsuleMesh.new()
		tube.radius = 0.04
		tube.height = 0.6
		tail.mesh = tube
		tail.material_override = _flat(profile.skin)
		tail.position = Vector3(0, 0.75, -0.2)
		tail.rotation.x = -0.9
		body.add_child(tail)
		var swish := tail.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		swish.tween_property(tail, "rotation:z", 0.4, 0.8)
		swish.tween_property(tail, "rotation:z", -0.4, 0.8)
	if profile.has("beard"):
		var beard := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.12
		cone.bottom_radius = 0.03
		cone.height = 0.3
		beard.mesh = cone
		beard.material_override = _flat(profile.beard)
		beard.position = Vector3(0, -0.15, 0.08)
		head.add_child(beard)
	if profile.get("helmet", false):
		var helmet := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 0.18
		dome.height = 0.18
		dome.is_hemisphere = true
		helmet.mesh = dome
		var iron := _flat(Color(0.55, 0.57, 0.6))
		iron.metallic = 0.8
		helmet.material_override = iron
		helmet.position = Vector3(0, 0.1, 0)
		head.add_child(helmet)
		for side in [-1, 1]:
			var horn := MeshInstance3D.new()
			var cone2 := CylinderMesh.new()
			cone2.top_radius = 0.0
			cone2.bottom_radius = 0.03
			cone2.height = 0.12
			horn.mesh = cone2
			horn.material_override = _flat(Color(0.95, 0.9, 0.8))
			horn.position = Vector3(side * 0.15, 0.12, 0)
			horn.rotation.z = -side * 0.7
			head.add_child(horn)
	if profile.has("cape"):
		# A long cape down the back, flaring a little at the hem.
		var cape := MeshInstance3D.new()
		var cloth := BoxMesh.new()
		cloth.size = Vector3(0.44, 1.12, 0.03)
		cape.mesh = cloth
		cape.material_override = _flat(profile.cape)
		cape.position = Vector3(0, 0.74, -0.17)
		cape.rotation.x = 0.08
		body.add_child(cape)
		var hem := MeshInstance3D.new()
		var flare := BoxMesh.new()
		flare.size = Vector3(0.52, 0.06, 0.05)
		hem.mesh = flare
		hem.material_override = cape.material_override
		hem.position = Vector3(0, 0.2, -0.22)
		body.add_child(hem)
	match str(profile.get("hat", "")):
		"witch":
			# Modern herbalist-apothecary look instead of a pointed hat: a
			# linen apron with a pocket (the hair stays visible).
			var apron := MeshInstance3D.new()
			var linen := BoxMesh.new()
			linen.size = Vector3(0.34, 0.5, 0.02)
			apron.mesh = linen
			apron.material_override = _flat(Color(0.9, 0.86, 0.76))
			apron.position = Vector3(0, -0.05, 0.17)
			body.add_child(apron)
			var pocket := MeshInstance3D.new()
			var patch := BoxMesh.new()
			patch.size = Vector3(0.12, 0.08, 0.01)
			pocket.mesh = patch
			pocket.material_override = _flat(Color(0.55, 0.68, 0.5))
			pocket.position = Vector3(0, -0.12, 0.185)
			body.add_child(pocket)
		"witch_hat_old":
			var hat := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.12
			cone.height = 0.32
			hat.mesh = cone
			hat.material_override = _flat(profile.get("hat_color", Color(0.18, 0.14, 0.26)))
			hat.position = Vector3(0, 0.27, 0)
			hat.rotation.z = 0.12
			head.add_child(hat)
			var brim := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.22
			disc.bottom_radius = 0.22
			disc.height = 0.02
			brim.mesh = disc
			brim.material_override = hat.material_override
			brim.position = Vector3(0, 0.12, 0)
			head.add_child(brim)
		"mushroom":
			var cap_mesh := SphereMesh.new()
			cap_mesh.radius = 0.24
			cap_mesh.height = 0.24
			cap_mesh.is_hemisphere = true
			var red_cap := MeshInstance3D.new()
			red_cap.mesh = cap_mesh
			red_cap.material_override = _flat(Color(0.85, 0.25, 0.2))
			red_cap.position = Vector3(0, 0.08, 0)
			head.add_child(red_cap)
			for k in 5:
				var dot := MeshInstance3D.new()
				var spot := SphereMesh.new()
				spot.radius = 0.03
				spot.height = 0.03
				dot.mesh = spot
				dot.material_override = _flat(Color(1, 1, 1))
				var angle := k * TAU / 5.0
				dot.position = Vector3(cos(angle) * 0.14, 0.2, sin(angle) * 0.14)
				head.add_child(dot)
		"gnome":
			var cap := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.15
			cone.height = 0.36
			cap.mesh = cone
			cap.material_override = _flat(Color(0.8, 0.2, 0.18))
			cap.position = Vector3(0, 0.26, -0.02)
			cap.rotation.x = -0.25
			head.add_child(cap)
	if profile.get("wings", false):
		var wing_material := _flat(Color(0.85, 0.95, 1.0, 0.45))
		wing_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wing_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		wing_material.emission_enabled = true
		wing_material.emission = Color(0.7, 0.85, 1.0)
		wing_material.emission_energy_multiplier = 0.6
		for side in [-1, 1]:
			var wing := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.32, 0.45)
			wing.mesh = quad
			wing.material_override = wing_material
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wing.position = Vector3(side * 0.16, 1.15, -0.16)
			wing.rotation = Vector3(0, side * 0.6, side * 0.3)
			body.add_child(wing)
			var flap := wing.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			flap.tween_property(wing, "rotation:y", side * 1.0, 0.35)
			flap.tween_property(wing, "rotation:y", side * 0.5, 0.35)
	if str(profile.who).contains("fantôme"):
		for mesh in npc.find_children("*", "MeshInstance3D", true, false):
			var ghost := _flat(Color(0.85, 0.92, 1.0, 0.55))
			ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh.material_override = ghost


## A glowing violet speech bubble with a star over a magical customer.
func _magic_bubble(npc: Node3D) -> void:
	if npc.has_node("MagicBubble"):
		return
	var bubble := Node3D.new()
	bubble.name = "MagicBubble"
	bubble.position = Vector3(0.28, 2.15, 0)
	npc.add_child(bubble)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.72, 0.6, 0.95)
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.no_depth_test = true
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.24)
	disc.mesh = quad
	disc.material_override = glow
	bubble.add_child(disc)
	var star := Label3D.new()
	star.text = "★"
	star.font_size = 64
	star.pixel_size = 0.003
	star.modulate = Color(1.0, 0.9, 0.45)
	star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star.no_depth_test = true
	star.render_priority = 2
	star.position.z = 0.01
	bubble.add_child(star)
	bubble.add_child(MagicSparkles.make(Vector3(0.3, 0.3, 0.3), Vector3.ZERO, 6))
	var bob := bubble.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(bubble, "scale", Vector3.ONE * 1.12, 0.6)
	bob.tween_property(bubble, "scale", Vector3.ONE, 0.6)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	return mat


## Soft rain or mist outside the windows.
func _rainy() -> bool:
	var weather := get_tree().get_first_node_in_group("weather")
	return weather != null and (int(weather.mode) == 1 or int(weather.mode) == 3)


## An ordinary customer's look, or a regular's (Regulars.CAST).
func _classic_profile(customer: Dictionary) -> Dictionary:
	if Regulars.CAST.has(str(customer.get("regular", ""))):
		return Regulars.CAST[str(customer.regular)]
	if customer.get("night", false):
		return GoldenHour.COLLECTOR
	return CLASSIC_PEOPLE[int(customer.index) % CLASSIC_PEOPLE.size()]


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 0


## A regular's visit ends: their story moves on (and may end with a gift).
func _regular_done(served: bool) -> void:
	var id := str(current.get("regular", ""))
	if id == "":
		return
	var quality := 0
	if served:
		quality = 2 if float(current.left) > PATIENCE * 0.5 or _splendid(str(current.item)) else 1
	var gift := Regulars.finish_visit(self, id, _today(), quality)
	if gift != "" and economy_ui:
		economy_ui.show_message.call_deferred(gift)
		Sfx.play("chime", -4.0)


## A healthy, cared-for plant of this species in the shop.
func _splendid(item: String) -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and str(Catalog.by_scene(node.scene_file_path).get("id", "")) == item:
			var state := RoomState.plant(node)
			if float(state.get("health", 0.0)) >= 0.85 and float(state.get("value_bonus", 0.0)) > 0.0:
				return true
	return false


func _classic_line() -> String:
	if current.item == "terrarium":
		return tr("Bonjour ! J'aimerais un terrarium en verre sur le thème « %s ». Vous pouvez le composer ?") % Terrarium.theme_name(str(current.get("theme", "")))
	if current.has("regular"):
		return Regulars.line(self, str(current.regular), tr(str(Catalog.get_item(current.item).get("name", current.item))))
	if current.get("night", false):
		return tr("Bonsoir… On dit que vos plantes s'éveillent à l'Heure Dorée. Je paie le prix fort pour un(e) %s lumineux(se).") % tr(str(Catalog.get_item(current.item).get("name", current.item)))
	if current.get("rainy", false):
		return tr("Quel temps ! Vous auriez un(e) %s pour me réchauffer ?") % tr(str(Catalog.get_item(current.item).get("name", current.item)))
	if current.item == "pot":
		return tr("Bonjour ! Vous auriez un joli pot en céramique ?")
	return tr("Bonjour ! Je cherche un(e) %s pour mon salon.") % tr(str(Catalog.get_item(current.item).get("name", current.item)))


## The leaf spirit was petted: patience drains at half speed for a while.
func comfort(seconds: float) -> void:
	comfort_until = maxi(comfort_until, Time.get_ticks_msec() + int(seconds * 1000.0))


func _tick() -> void:
	if current.is_empty():
		_patience.stop()
		return
	# The Firefly Lure (NatureMagic): no patience lost while it lasts.
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic and magic.lure_active():
		return
	# A cosy shop (Harmony): now and then a second of patience is spared.
	_harmony_tick += 1
	var skip := Harmony.patience_skip()
	if skip > 0 and _harmony_tick % skip == 0:
		return
	# The gramophone's starry evening soothes the waiting (Soundscape).
	var calm := Soundscape.patience_skip()
	if calm > 0 and _harmony_tick % calm == 0:
		return
	# The shop cat keeping them company: one second in three is free.
	var cat := get_tree().get_first_node_in_group("familiar")
	if cat and cat.has_method("soothes") and is_instance_valid(_npc) and cat.soothes(_npc.global_position) and _harmony_tick % 3 == 0:
		return
	# Near a plant under the Charm of Serenity (Spells): one second in two is free.
	if is_instance_valid(_npc) and _harmony_tick % 2 == 0 and Spells.calms(get_tree(), _npc.global_position):
		return
	# Near a blooming Starlight Rose (PlantAuras): one second in three is free.
	if is_instance_valid(_npc) and _harmony_tick % 3 == 1 and AURAS.calms(_npc.global_position):
		return
	# Soothed by the leaf spirit (LeafSpirit): one second in two is free.
	if Time.get_ticks_msec() < comfort_until:
		_comfort_skip = not _comfort_skip
		if _comfort_skip:
			return
	current.left = int(current.left) - 1
	# A thirsty grumpy plant nearby (LivingPlants): patience runs twice as fast.
	if is_instance_valid(_npc) and LIVING.grumpy_near(_npc.global_position):
		current.left = int(current.left) - 1
		if not current.get("_grumbled", false):
			current["_grumbled"] = true
			_npc.set_expression("sad")
			_npc.say(tr("Cette plante grogne… elle a soif, non ?"), 2.5)
	# Kept waiting too long: the customer frowns (once).
	if int(current.left) < PATIENCE * 0.3 and not current.get("_frowned", false) and is_instance_valid(_npc):
		current["_frowned"] = true
		_npc.set_expression("impatient")
	if int(current.left) <= 0:
		_regular_done(false)
		_leave(false, tr("%s n'a pas pu attendre plus longtemps.") % tr(_who()))
	elif _panel.visible:
		_refresh()


# ------------------------------------------------------------- the counter ----

func open() -> void:
	if current.is_empty():
		return
	if current.has("order") and current.kind == "classic":
		_open_ticket()
		return
	_hide_staff_panels()
	_panel.visible = true
	_bench.visible = false
	_refresh()


func _refresh() -> void:
	for child in _buttons.get_children():
		child.queue_free()
	var left := int(current.left)
	var clock := "%d:%02d" % [int(left / 60.0), left % 60]
	_title.text = tr(_who())
	_picture.visible = false
	_seal.visible = false
	var classic_portrait := "res://assets/icons/creature_person.svg"
	_portrait.texture = load(classic_portrait) if ResourceLoader.exists(classic_portrait) else null
	if current.kind == "classic":
		var item_name := tr("Pot en céramique") if current.item == "pot" else tr(str(Catalog.get_item(current.item).get("name", current.item)))
		if current.item == "terrarium":
			item_name = tr("Terrarium « %s »") % Terrarium.theme_name(str(current.get("theme", "")))
		var price := _classic_price()
		var have: int = 1 if current.item == "pot" else (economy.stock_of(current.item) if economy else 0)
		_text.text = "%s\n\n%s : %s · %d $\n%s : %s\n%s : %s" % [_classic_line(), tr("Demande"), item_name, price,
			tr("En stock"), tr("illimité") if current.item == "pot" else str(have), tr("Patience"), clock]
		if current.item == "terrarium":
			_add_button(tr("Composer le terrarium sur l'établi"), _compose_terrarium, false)
		else:
			_add_button(tr("Vendre · +%d $") % price, _sell_classic, have <= 0)
	else:
		var profile: Dictionary = _strange()[int(current.index)]
		var lines := ["« %s »" % tr(profile.say), ""]
		var portrait := "res://assets/icons/creature_%s.svg" % str(profile.get("portrait", "wizard" if profile.get("hat", "") == "witch" else "person"))
		_portrait.texture = load(portrait) if ResourceLoader.exists(portrait) else null
		_portrait.visible = true
		_picture.visible = current.examined
		var wanted := str(profile.get("wants_item", ""))
		if current.examined and wanted != "":
			var plant := Catalog.get_item(wanted)
			_picture.texture = load(str(plant.icon)) if ResourceLoader.exists(str(plant.get("icon", ""))) else null
			_picture.modulate = Color.WHITE
			lines.append("%s : %s" % [tr("Symptômes"), tr(profile.symptoms)])
			lines.append("%s : %s" % [tr("Il lui faut"), tr(str(plant.name))])
			lines.append("%s : %d" % [tr("En stock"), economy.stock_of(wanted) if economy else 0])
		elif current.examined:
			var item_id: String = DISPLAY.get(current.remedy, "")
			var icon_path := str(Catalog.get_item(item_id).get("icon", "")) if item_id != "" else "res://assets/icons/potion_luck.svg"
			_picture.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
			_picture.modulate = Color.WHITE if item_id != "" else REMEDY_COLORS.get(current.remedy, Color.WHITE).lightened(0.2)
			var remedy: Dictionary = REMEDIES[current.remedy]
			lines.append("%s : %s" % [tr("Symptômes"), tr(profile.symptoms)])
			lines.append("%s : %s" % [tr("Remède"), tr(remedy.name)])
			lines.append("%s : %s" % [tr("Formule"), _formula(current.remedy)])
			lines.append("%s : %d" % [tr("Fioles prêtes"), int(prepared.get(current.remedy, 0))])
		else:
			lines.append(tr("Examine-le pour comprendre son problème."))
		lines.append("")
		lines.append("%s : %s · %s : %d %s" % [tr("Patience"), clock, tr("Récompense"), _strange_reward(), tr("pièces d'or")])
		_seal.visible = bool(current.get("signed", false))
		_text.text = "\n".join(lines)
		if not current.examined:
			_add_button(tr("Examiner / Interroger"), _examine, false)
		elif not current.get("signed", false):
			_add_button(tr("Signer l'accord"), _sign, false)
		elif profile.has("aura") and not current.get("consulted", false):
			# The VIP consultation: read the aura, then choose the cure.
			var aura: Dictionary = profile.aura
			lines.append("")
			lines.append(tr("Consultation VIP : lis son aura avant de choisir le remède (bon remède : +50 % de pourboire)."))
			lines.append("🌡 %s : %s" % [tr("Température"), tr(str(aura.temperature))])
			lines.append("✦ %s : %s" % [tr("Couleur de l'aura"), tr(str(aura.glow))])
			lines.append("✧ %s : %s" % [tr("Étincelles"), tr(str(aura.sparkle))])
			_text.text = "\n".join(lines)
			var choices: Array = [current.remedy] + profile.get("decoys", [])
			choices.shuffle()
			for choice in choices:
				_add_button(tr("Prescrire : %s") % tr(REMEDIES[choice].name), _consult.bind(choice), false)
		elif profile.has("wants_item"):
			_add_button(tr("Donner la plante"), _give_plant, economy == null or economy.stock_of(profile.wants_item) <= 0)
		else:
			_add_button(tr("Préparer à l'établi"), _go_to_bench, false)
			_add_button(tr("Donner la fiole"), _give_remedy, int(prepared.get(current.remedy, 0)) <= 0)
	_add_button(tr("Renvoyer"), func(): _leave(false, ""), false)


## The VIP's cure, chosen from the aura: the right one earns a 50 % tip on
## the reward; a wrong one costs patience and the tip.
func _consult(choice: String) -> void:
	current["consulted"] = true
	if choice == current.remedy:
		current["tip"] = 1.5
		Sfx.play("chime", -2.0)
		if is_instance_valid(_npc):
			_npc.set_expression("smile")
			_npc.say(tr("Oui ! C'est exactement ce qu'il me faut !"), 2.5)
			Emotes.joy(_npc)
		if economy_ui:
			economy_ui.show_message(tr("Diagnostic parfait : pourboire de 50 % à la remise du remède."))
	else:
		current["tip"] = 1.0
		current["left"] = maxi(20, int(current.left) - 30)
		if is_instance_valid(_npc):
			_npc.set_expression("sad")
			_npc.say(tr("Hmm… je ne crois pas que ce soit ça…"), 2.5)
		if economy_ui:
			economy_ui.show_message(tr("Mauvais diagnostic : il lui faut %s.") % tr(REMEDIES[current.remedy].name))
	_save()
	_refresh()


func _add_button(label: String, action: Callable, disabled: bool) -> void:
	var button := Button.new()
	button.text = label
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	_buttons.add_child(button)


func _formula(remedy_id: String) -> String:
	var names := []
	for id in REMEDIES[remedy_id].mix:
		names.append(tr(str(extract_info(id).get("name", id))))
	return " + ".join(names)


## An extract's name and colour, common or rare.
func extract_info(id: String) -> Dictionary:
	return EXTRACTS.get(id, RARE_EXTRACTS.get(id, {"name": id, "color": Color.WHITE}))


## A remedy's name for the recipe books: a secret one stays hidden until found.
func recipe_name(id: String) -> String:
	if bool(REMEDIES[id].get("mythic", false)) and not known.has(id):
		return tr("Page interdite")
	if bool(REMEDIES[id].get("secret", false)) and not known.has(id):
		return tr("Recette secrète")
	return tr(REMEDIES[id].name)


func _classic_price() -> int:
	if current.item == "pot":
		return POT_PRICE
	# Feature 1: a hybrid sells for 2.5 x its parents' average price.
	if current.item == "hybrid" and economy and not economy.hybrid_queue.is_empty():
		var info: Dictionary = economy.hybrid_queue[0]
		var pa := float(Catalog.get_item(str(info.get("a", ""))).get("price", 60))
		var pb := float(Catalog.get_item(str(info.get("b", ""))).get("price", 60))
		return roundi((pa + pb) * 0.5 * 2.5)
	if current.item == "terrarium":
		return Terrarium.BASE_PRICE
	# Night collectors pay a high price for luminous specimens.
	var factor := GoldenHour.PRICE_FACTOR if current.get("night", false) else 1.25
	# The plant of the day sells for 30 % more (Signage).
	if str(current.item) == Signage.plant_of_day:
		factor *= Signage.BONUS
	return roundi(float(Catalog.get_item(current.item).get("price", 20)) * factor)


func _strange_reward() -> int:
	var shadow := 1.0
	if ["invis", "solid"].has(str(current.get("remedy", ""))):
		shadow = float(_event().get("shadow_bonus", 1.0))
	return int(_base_strange_reward() * (1.5 if GameState.is_challenge() else 1.0) * shadow * _familiar_bonus("tips"))


## The adopted familiar's passive bonus ("patience", "tips"): 1.0 without one.
func _familiar_bonus(key: String) -> float:
	var familiar := get_tree().get_first_node_in_group("familiar")
	return float(familiar.familiar_bonus(key)) if familiar and familiar.has_method("familiar_bonus") else 1.0


## Tells the evening Gazette about a rare discovery.
func _discovery(text: String) -> void:
	var manager := get_tree().get_first_node_in_group("event_manager")
	if manager and manager.has_method("note_discovery"):
		manager.note_discovery(text)


## The day's event (EventManager), or {}.
func _event() -> Dictionary:
	var manager := get_tree().get_first_node_in_group("event_manager")
	return manager.event if manager and manager.get("event") is Dictionary else {}


func _base_strange_reward() -> int:
	var bonus := int(_strange()[int(current.index)].get("reward_bonus", 0)) if current.get("kind", "") == "strange" else 0
	return 90 + REMEDIES[current.remedy].mix.size() * 45 + bonus


## The crystal ball's vision: picks the next magical visitor among the
## creatures the shop may receive (rarer ones first) and returns them; they
## are the next magical customer to come in.
func foresee_next() -> Dictionary:
	var allowed := []
	for i in range(STRANGE.size(), _strange().size()):
		if int(_strange()[i].get("min_stars", 1)) <= _best_stars() and not _is_dragon(i):
			allowed.append(i)
	if allowed.is_empty():
		return {}
	var legends := allowed.filter(func(i): return _strange()[i].has("min_stars"))
	_foreseen_index = legends[randi() % legends.size()] if not legends.is_empty() and randf() < 0.5 else allowed[randi() % allowed.size()]
	return _strange()[_foreseen_index]


## The best star rating reached (it never drops): what is unlocked.
func _best_stars() -> int:
	return int(economy.best_stars) if economy else 1


## How many extracts the mortar takes at once: 4 with the master mortar.
func _mortar_size() -> int:
	return 4 if _best_stars() >= MASTER_MORTAR_STARS else 3


## A new star: say what it unlocks (legendary visitors, the master mortar,
## exclusive furniture at the Wizards' Market).
func _on_stars_increased(stars: int) -> void:
	var unlocked := []
	if stars == MASTER_MORTAR_STARS:
		unlocked.append(tr("le Mortier de maître (Élixir légendaire, 4 extraits)"))
	for profile in Bestiary.variants():
		if int(profile.get("min_stars", 0)) == stars:
			unlocked.append(tr(str(profile.who)))
	for item in Catalog.items():
		if int(item.get("min_stars", 1)) == stars:
			unlocked.append(tr(str(item.name)))
	Sfx.play("chime")
	if economy_ui and not unlocked.is_empty():
		economy_ui.show_message(tr("%d étoiles ! Débloqué : %s") % [stars, ", ".join(unlocked)])


func _examine() -> void:
	Sfx.play("sparkle", -4.0)
	current.examined = true
	known[current.remedy] = true
	if is_instance_valid(_npc):
		_npc.set_expression("thinking")
		_npc.say(tr("Vous pensez pouvoir m'aider ?"), 2.5)
	_save()
	# The magnifying glass: the camera flies in on the object (or the
	# customer) and the symptom is written under the lens.
	var target: Node3D = _curio if is_instance_valid(_curio) else _npc
	var camera := get_viewport().get_camera_3d()
	if target and camera and camera.has_method("inspect"):
		_panel.visible = false
		_show_loupe()
		camera.inspect(target)
		if not camera.inspection_ended.is_connected(_on_inspected):
			camera.inspection_ended.connect(_on_inspected, CONNECT_ONE_SHOT)
	else:
		_refresh()


func _on_inspected() -> void:
	if is_instance_valid(_loupe):
		_loupe.visible = false
	if not current.is_empty():
		open()


func _show_loupe() -> void:
	if not is_instance_valid(_loupe):
		_loupe = CanvasLayer.new()
		_loupe.layer = 5
		var parent: Node = get_tree().current_scene if get_tree().current_scene else self
		parent.add_child(_loupe)
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loupe.add_child(root)
		# The brass rim of the lens and its handle.
		var lens := Panel.new()
		lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.border_color = Color(0.78, 0.6, 0.3)
		rim.set_border_width_all(16)
		rim.set_corner_radius_all(220)
		rim.shadow_color = Color(0, 0, 0, 0.35)
		rim.shadow_size = 18
		lens.add_theme_stylebox_override("panel", rim)
		lens.anchor_left = 0.5
		lens.anchor_right = 0.5
		lens.anchor_top = 0.5
		lens.anchor_bottom = 0.5
		lens.offset_left = -220
		lens.offset_right = 220
		lens.offset_top = -240
		lens.offset_bottom = 200
		root.add_child(lens)
		var handle := ColorRect.new()
		handle.color = Color(0.42, 0.27, 0.15)
		handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		handle.size = Vector2(36, 170)
		handle.rotation = -0.75
		handle.anchor_left = 0.5
		handle.anchor_top = 0.5
		handle.anchor_right = 0.5
		handle.anchor_bottom = 0.5
		handle.offset_left = 150
		handle.offset_top = 150
		handle.offset_right = 186
		handle.offset_bottom = 320
		root.add_child(handle)
		_loupe_text = Label.new()
		_loupe_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_loupe_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_loupe_text.add_theme_font_size_override("font_size", 18)
		_loupe_text.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
		_loupe_text.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.08, 0.9))
		_loupe_text.add_theme_constant_override("outline_size", 8)
		_loupe_text.anchor_left = 0.15
		_loupe_text.anchor_right = 0.85
		_loupe_text.anchor_top = 1.0
		_loupe_text.anchor_bottom = 1.0
		_loupe_text.offset_top = -150
		_loupe_text.offset_bottom = -70
		_loupe_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_loupe_text)
	var profile: Dictionary = _strange()[int(current.index)]
	_loupe_text.text = "%s : %s\n%s : %s" % [tr("Symptôme"), tr(profile.symptoms), tr("Il lui faut"), tr(REMEDIES[current.remedy].name)]
	_loupe.visible = true


## Signing the agreement: a red wax seal, and the customer waits for the vial.
func _sign() -> void:
	current.signed = true
	_refresh()
	_seal.scale = Vector2(2.0, 2.0)
	_seal.modulate.a = 0.0
	var stamp := _seal.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stamp.tween_property(_seal, "scale", Vector2.ONE, 0.25)
	stamp.parallel().tween_property(_seal, "modulate:a", 1.0, 0.15)
	if is_instance_valid(_npc):
		_npc.set_expression("smile")
		_npc.say(tr("Marché conclu ! J'attends ma fiole."), 2.5)
	_save()


## Custom terrarium: the workbench panel, then the customer pays the base
## price and a tip for the harmony with their theme.
func _compose_terrarium() -> void:
	_panel.visible = false
	Terrarium.open(str(current.get("theme", "")), _deliver_terrarium)


func _deliver_terrarium(harmony: float) -> void:
	if current.is_empty() or current.item != "terrarium":
		return
	var tip := roundi(harmony * Terrarium.MAX_TIP)
	var stars := roundi(harmony * 5.0)
	_pay(Terrarium.BASE_PRICE + tip, 1 if stars >= 4 else 0)
	if is_instance_valid(_npc):
		_npc.set_expression("smile" if stars >= 3 else "neutral")
		if stars >= 4:
			Emotes.heart(_npc)
	_leave(true, tr("Terrarium livré à %s (%s) : +%d $ dont %d $ de pourboire") % [tr(_who()), "★".repeat(stars) + "☆".repeat(5 - stars), Terrarium.BASE_PRICE + tip, tip])


func _sell_classic() -> void:
	var price := _classic_price()
	if current.item != "pot":
		if economy.stock_of(current.item) <= 0:
			return
		economy.stock[current.item] = economy.stock_of(current.item) - 1
		if current.item == "hybrid":
			economy.take_hybrid()
		economy.stock_changed.emit()
	_pay(price, 1 if str(current.item) == Signage.plant_of_day else 0)
	_regular_done(true)
	_leave(true, tr("Vendu à %s : +%d $") % [tr(_who()), price])


func _give_remedy() -> void:
	var id: String = current.remedy
	if int(prepared.get(id, 0)) <= 0:
		return
	var tier := _take_tier(id)
	# A full diagnosis with the lens lifts the cure to a masterwork.
	if bool(current.get("diagnosed", false)):
		tier = mini(3, tier + 1)
	prepared[id] = int(prepared[id]) - 1
	var bottle := take_bottle(id)
	var vip := bool(_strange()[int(current.index)].get("vip", false)) if current.get("kind", "") == "strange" else false
	var reward := int(_strange_reward() * TIER_REWARD[tier] * float(current.get("tip", 1.0)))
	_pay(reward, 2 + (tier - 1) + (2 if vip else 0))
	served += 1
	if is_instance_valid(_npc):
		_gold_burst(_npc, reward)
		# Healed: a heart, sparkles of joy, gold coins and a happy chime.
		var species: Dictionary = _strange()[int(current.index)]
		var key := str(species.get("family", species.who))
		if key == "legendary" or key == "patient":
			key = str(species.who)
		healed[key] = int(healed.get(key, 0)) + 1
		Sfx.play("coin", -2.0)
		Emotes.heart(_npc)
		Emotes.joy(_npc)
		Sfx.play("chime", -4.0)
		_npc.set_expression("smile")
	# The right cure: the apothecary and the staff beam.
	CharacterLook.react(get_tree(), "smile", 3.0)
	# A creature patient: the healing climax on the counter.
	if is_instance_valid(_patient):
		_patient.heal()
	_advance_vip()
	var given := tr("%s est guéri(e) ! +%d $ et réputation +%d") % [tr(_who()), reward, 2 + (tier - 1)] + "  ·  " + tr(TIER_NAMES[tier])
	if not bottle.is_empty():
		given += "  (%s, %s)" % [tr(BOTTLE_SHAPES.get(bottle.shape, "")), tr(WAX_NAMES.get(bottle.wax, "")).to_lower()]
	_leave(true, given)


## A shower of little gold coins and a floating "+N $ ★" over the customer.
func _gold_burst(npc: Node3D, amount: int) -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.3)
	gold.metallic = 0.9
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.7, 0.2)
	gold.emission_energy_multiplier = 0.6
	for i in 10:
		var coin := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.035
		disc.bottom_radius = 0.035
		disc.height = 0.008
		disc.radial_segments = 10
		coin.mesh = disc
		coin.material_override = gold
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		coin.position = Vector3(0, 1.3, 0)
		coin.rotation = Vector3(randf() * PI, 0, randf() * PI)
		npc.add_child(coin)
		var out := Vector3(randf_range(-0.5, 0.5), randf_range(0.4, 0.9), randf_range(-0.5, 0.5))
		var fly := coin.create_tween()
		fly.tween_property(coin, "position", coin.position + out, 0.35).set_ease(Tween.EASE_OUT)
		fly.parallel().tween_property(coin, "rotation:x", coin.rotation.x + TAU * 2.0, 0.9)
		fly.tween_property(coin, "position:y", 0.02, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fly.tween_property(coin, "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.4)
		fly.tween_callback(coin.queue_free)
	var tag := Label3D.new()
	tag.text = "+%d $  ★★" % amount
	tag.font_size = 64
	tag.pixel_size = 0.004
	tag.outline_size = 10
	tag.modulate = Color(1.0, 0.85, 0.35)
	tag.outline_modulate = Color(0.35, 0.22, 0.05, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.0, 0)
	npc.add_child(tag)
	var rise := tag.create_tween()
	rise.tween_property(tag, "position:y", 2.6, 1.6).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(tag, "modulate:a", 0.0, 1.6).set_delay(0.6)
	rise.tween_callback(tag.queue_free)


func _give_plant() -> void:
	var wanted := str(_strange()[int(current.index)].get("wants_item", ""))
	if wanted == "" or economy == null or economy.stock_of(wanted) <= 0:
		return
	economy.stock[wanted] = economy.stock_of(wanted) - 1
	economy.stock_changed.emit()
	var reward := 260
	_pay(reward, 2)
	served += 1
	if is_instance_valid(_npc):
		_gold_burst(_npc, reward)
		var grow := _npc.create_tween().set_trans(Tween.TRANS_BACK)
		grow.tween_property(_npc, "scale", Vector3.ONE * 0.8, 0.6)
	_leave(true, tr("%s est guéri(e) ! +%d $ et réputation +2") % [tr(_who()), reward])


## The seller (StaffManager) and the customer at the counter turn to face
## each other (a short smooth turn), the seller with a word of welcome.
func _seller() -> Node3D:
	var staff := get_tree().get_first_node_in_group("staff")
	var seller = staff.get("_seller") if staff else null
	return seller if seller is Node3D and is_instance_valid(seller) else null


func _face_each_other() -> void:
	var seller := _seller()
	if seller == null or not is_instance_valid(_npc):
		return
	for pair in [[seller, _npc], [_npc, seller]]:
		var who: Node3D = pair[0]
		var to: Vector3 = (pair[1] as Node3D).global_position - who.global_position
		if Vector2(to.x, to.z).length() < 0.05 or Vector2(to.x, to.z).length() > 4.0:
			continue
		var yaw := atan2(to.x, to.z)
		var turn := who.create_tween().set_trans(Tween.TRANS_SINE)
		turn.tween_property(who, "rotation:y", who.rotation.y + wrapf(yaw - who.rotation.y, -PI, PI), 0.35)
	if seller.has_method("say") and randf() < 0.6:
		seller.say(tr(["Bonjour ! Que puis-je pour vous ?", "Bienvenue à la serre !", "Je vous écoute !"][randi() % 3]), 2.4)


func _pay(amount: int, reputation: int) -> void:
	# A thank-you from the seller with a nod, a happy wave from the customer.
	var seller := _seller()
	if seller and amount > 0:
		if seller.has_method("say"):
			seller.say(tr(["Merci et à bientôt !", "Prenez-en bien soin !", "Bonne journée !"][randi() % 3]), 2.2)
		if seller.has_method("nod"):
			seller.nod()
	if is_instance_valid(_npc) and amount > 0:
		if _npc.has_method("wave"):
			_npc.wave()
		Emotes.heart(_npc)
	# A cosy, charming shop earns bigger tips (Harmony).
	amount = roundi(amount * Harmony.tip_factor() * Soundscape.tip_factor() * float(current.get("tea", 1.0)))
	# Under the Firefly Lure (NatureMagic): tips +25 %.
	var magic := get_tree().get_first_node_in_group("nature_magic")
	if magic:
		amount = roundi(amount * float(magic.tip_factor()))
	# A Starlight Rose's calm (PlantAuras) and the Crystal Resonator's
	# Magic Delight after a Harmonic Pulse: +15 % each.
	if is_instance_valid(_npc):
		amount = roundi(amount * AURAS.tip_factor(_npc.global_position))
	amount = roundi(amount * RESONATOR.delight_factor())
	# A finished craft from the floral workshop goes with the order (CraftTable).
	var craft := get_tree().get_first_node_in_group("craft_table")
	if craft and amount > 0:
		amount += int(craft.sell_one())
	# The evening ledger (DayLedger): walk-in sales apart from consultations.
	var day_ledger := get_node_or_null("/root/DayLedger")
	if day_ledger and amount > 0:
		day_ledger.note("walkin" if current.get("walkin", false) else "consult", amount)
	if economy:
		economy.add_money(amount)
		EventBus.sale_made.emit(amount)
		if reputation > 0:
			# Challenge: higher stakes, twice the reputation.
			economy.add_reputation(reputation * (2 if GameState.is_challenge() else 1))
	# The register: a wooden drawer and warm brass coins.
	Sfx.play("register", -5.0)


func _leave(happy: bool, message: String) -> void:
	if message != "" and economy_ui:
		economy_ui.show_message(message)
	# The day's goal on the chalkboard: happy customers (Signage).
	if happy and not current.is_empty():
		Signage.customer_served()
	current = {}
	_patience.stop()
	_panel.visible = false
	if is_instance_valid(_curio):
		var curio := _curio
		_curio = null
		var fade := curio.create_tween()
		fade.tween_property(curio, "scale", Vector3.ONE * 0.01, 0.3).set_delay(2.0)
		fade.tween_callback(curio.queue_free)
	if is_instance_valid(_patient):
		# The creature celebrates a moment, then hops into its owner's arms.
		var owner_node := _npc
		get_tree().create_timer(1.8 if happy else 0.4).timeout.connect(func(): _drop_patient(owner_node))
	if is_instance_valid(_npc):
		var npc := _npc
		_npc = null
		_leaving = npc
		npc.set_marker("")
		if happy:
			if npc.has_method("cure"):
				npc.cure()
			npc.cheer(4)
			npc.add_child(MagicSparkles.make(Vector3(0.6, 1.2, 0.6), Vector3(0, 1.0, 0), 16))
			npc.say(tr("Merci infiniment !"), 2.5)
		else:
			npc.set_expression("sad")
		get_tree().create_timer(2.6).timeout.connect(func():
			if not is_instance_valid(npc):
				return
			# LEAVING: back to the door, out to the street, gone.
			set_npc_collision(npc, true)
			npc.remove_meta("seat_anchor")
			var fsm := CustomerFSM.attach(npc)
			if room_builder.door.is_empty():
				npc.queue_free()
				return
			var gone := func():
				if is_instance_valid(npc):
					npc.queue_free()
			fsm.walk(CustomerFSM.State.LEAVING, room_builder.door.outside, gone, [room_builder.door.inside]))
	_save()


func _save() -> void:
	sync_bottles()
	if room_save:
		room_save.save_layout()


# ---------------------------------------------------------------- quality ----

## The tiers of a remedy's vials, best first, as many as vials ready.
func tiers(id: String) -> Array:
	var list: Array = quality.get(id, []).duplicate()
	var count := int(prepared.get(id, 0))
	while list.size() < count:
		list.append(1)
	list.sort()
	list.reverse()
	list.resize(count)
	quality[id] = list
	return list


func best_tier(id: String) -> int:
	var list := tiers(id)
	return int(list[0]) if not list.is_empty() else 0


## Fresh herbs make better potions: the nursery's own harvest (the
## infusion corner's mint or petals in stock) counts as fresh.
func _fresh_herbs() -> bool:
	var brewing := get_node_or_null("/root/Brewing")
	return brewing != null and (int(brewing.stock.get("moon_mint", 0)) > 0 or int(brewing.stock.get("golden_petal", 0)) > 0)


## Takes the best vial's tier (call before taking the vial).
func _take_tier(id: String) -> int:
	var list := tiers(id)
	if list.is_empty():
		return 1
	var tier := int(list.pop_front())
	quality[id] = list
	return tier


func _add_vial(id: String, tier: int) -> void:
	var list := tiers(id)
	prepared[id] = int(prepared.get(id, 0)) + 1
	list.append(tier)
	list.sort()
	list.reverse()
	quality[id] = list


static func stars(tier: int) -> String:
	return "★".repeat(clampi(tier, 1, 3))


## The mortar station: one apothecary herb (or any common extract) ground
## fresh gives the next potions a better quality.
func prep_herbs() -> void:
	var used := ""
	for id in ["herb", "mushroom", "neon", "dew"]:
		if int(extracts.get(id, 0)) > 0:
			used = id
			break
	if used == "":
		if economy_ui:
			economy_ui.show_message(tr("Il faut au moins un extrait à broyer au mortier."))
		return
	extracts[used] = int(extracts[used]) - 1
	prepped += PREP_CHARGES
	Sfx.play("sparkle", -4.0, 1.2)
	if economy_ui:
		economy_ui.show_message(tr("Herbes fraîches préparées au mortier : tes %d prochaines potions gagnent une étoile de qualité.") % prepped)
	_refresh_bench()
	_save()


# ---------------------------------------------------------------- bottles ----

## Takes the oldest bottle of this remedy off the vitrine: the bottle, or {}.
func take_bottle(id: String) -> Dictionary:
	for i in bottles.size():
		if str(bottles[i].get("remedy", "")) == id:
			var bottle: Dictionary = bottles[i]
			bottles.remove_at(i)
			bottles_changed.emit()
			return bottle
	return {}


## Never more bottles of a remedy on show than vials ready (a vial put in
## the inventory or delivered by owl takes its bottle with it).
func sync_bottles() -> void:
	for id in quality.keys():
		tiers(str(id))
	var counts := {}
	var kept := []
	for bottle in bottles:
		var id := str(bottle.get("remedy", ""))
		counts[id] = int(counts.get(id, 0)) + 1
		if int(counts[id]) <= int(prepared.get(id, 0)):
			kept.append(bottle)
	if kept.size() != bottles.size():
		bottles = kept
		bottles_changed.emit()


## After a successful brew: choose the bottle's glass and its wax seal.
func _offer_bottling(made: String) -> void:
	if not is_inside_tree():
		return
	_close_bottling()
	_bottling = CanvasLayer.new()
	_bottling.layer = 40
	add_child(_bottling)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.96, 0.91, 0.78)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(20)
	paper.border_color = Color(0.62, 0.42, 0.2)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.35)
	paper.shadow_size = 12
	panel.add_theme_stylebox_override("panel", paper)
	panel.custom_minimum_size = Vector2(560, 0)
	_bottling.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = tr("Mise en bouteille : %s") % tr(REMEDIES[made].name)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.42, 0.22, 0.1))
	box.add_child(title)
	var hint := Label.new()
	hint.text = tr("Choisis le flacon et la cire : la potion rejoint la vitrine du bureau jusqu'à ce que tu la remettes à un client.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(520, 0)
	hint.add_theme_color_override("font_color", Color(0.38, 0.27, 0.18))
	box.add_child(hint)
	var shapes := HBoxContainer.new()
	shapes.add_theme_constant_override("separation", 8)
	box.add_child(shapes)
	var shape_group := ButtonGroup.new()
	for shape in BOTTLE_SHAPES:
		var button := Button.new()
		button.text = tr(BOTTLE_SHAPES[shape])
		button.toggle_mode = true
		button.button_group = shape_group
		button.button_pressed = shape == _bottle_shape
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 40)
		button.pressed.connect(func(): _bottle_shape = shape)
		shapes.add_child(button)
	var waxes := HBoxContainer.new()
	waxes.add_theme_constant_override("separation", 8)
	box.add_child(waxes)
	var wax_group := ButtonGroup.new()
	for wax in WAX_NAMES:
		var button := Button.new()
		button.text = tr(WAX_NAMES[wax])
		button.toggle_mode = true
		button.button_group = wax_group
		button.button_pressed = wax == _bottle_wax
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 36)
		for state_name in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			var color: Color = WAX_COLORS[wax]
			style.bg_color = color.darkened(0.15) if state_name == "pressed" else color
			style.set_corner_radius_all(6)
			style.border_color = Color(1.0, 0.92, 0.6) if state_name == "pressed" else color.darkened(0.3)
			style.set_border_width_all(4 if state_name == "pressed" else 2)
			button.add_theme_stylebox_override(state_name, style)
		button.add_theme_color_override("font_color", Color(1, 1, 1))
		button.add_theme_color_override("font_pressed_color", Color(1, 1, 0.85))
		button.pressed.connect(func(): _bottle_wax = wax)
		waxes.add_child(button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var confirm := Button.new()
	confirm.text = tr("Mettre en bouteille")
	confirm.focus_mode = Control.FOCUS_NONE
	confirm.custom_minimum_size = Vector2(0, 40)
	confirm.pressed.connect(_bottle.bind(made))
	row.add_child(confirm)
	var later := Button.new()
	later.text = tr("Plus tard")
	later.focus_mode = Control.FOCUS_NONE
	later.pressed.connect(_close_bottling)
	row.add_child(later)
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	panel.position = (screen - panel.get_combined_minimum_size()) * 0.5


func _bottle(made: String) -> void:
	_close_bottling()
	bottles.append({"remedy": made, "shape": _bottle_shape, "wax": _bottle_wax})
	while bottles.size() > BOTTLE_MAX:
		bottles.remove_at(0)
	bottles_changed.emit()
	Sfx.play("clink")
	if economy_ui:
		economy_ui.show_message(tr("%s : %s scellé(e) à la %s, sur la vitrine du bureau.") % [tr(REMEDIES[made].name),
			tr(BOTTLE_SHAPES[_bottle_shape]), tr(WAX_NAMES[_bottle_wax]).to_lower()])
	_save()


func _close_bottling() -> void:
	if is_instance_valid(_bottling):
		_bottling.queue_free()
	_bottling = null


# ------------------------------------------------------------ the workbench ----

func _on_interaction(_object: Node3D, action: String) -> void:
	if action == "workbench":
		open_bench()


## From the counter: the camera goes to the workbench, which opens.
func _go_to_bench() -> void:
	var bench := _find("botanist_table.tscn")
	if bench == null:
		if economy_ui:
			economy_ui.show_message(tr("Installe la table de botaniste (onglet Structures) pour préparer les fioles."))
		return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("focus_on"):
		camera.focus_on("bench", bench.global_position + Vector3(0, 0.8, 0), 3.4)
		var staff := get_tree().get_first_node_in_group("staff")
		if staff:
			staff.get("_overview").visible = true
	_panel.visible = false
	open_bench()


func open_bench() -> void:
	_hide_staff_panels()
	_mix.clear()
	_bench.visible = true
	_refresh_bench()


func _refresh_bench() -> void:
	for child in _bench_pick.get_children():
		child.queue_free()
	for child in _bench_buy.get_children():
		child.queue_free()
	for id in EXTRACTS.keys() + RARE_EXTRACTS.keys():
		var rare := RARE_EXTRACTS.has(id)
		if rare and int(extracts.get(id, 0)) <= 0 and not _mix.has(id):
			continue
		var pick := Button.new()
		pick.text = "%s%s (%d)" % ["✓ " if _mix.has(id) else ("✦ " if rare else ""), tr(extract_info(id).name), int(extracts[id])]
		pick.focus_mode = Control.FOCUS_NONE
		pick.custom_minimum_size = Vector2(0, 40)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pick.modulate = extract_info(id).color.lightened(0.35)
		pick.disabled = int(extracts[id]) <= 0 and not _mix.has(id)
		pick.pressed.connect(_add_extract.bind(id))
		_bench_pick.add_child(pick)
		var buy := Button.new()
		buy.text = tr("+1 · %d $") % EXTRACT_PRICE if not rare else tr("Cueillette")
		buy.disabled = rare
		buy.focus_mode = Control.FOCUS_NONE
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not rare:
			buy.pressed.connect(_buy_extract.bind(id))
		_bench_buy.add_child(buy)
	# The mortar's slots: two ingredients, a third one optional.
	for child in _slots.get_children():
		child.queue_free()
	for i in 3:
		var slot := PanelContainer.new()
		slot.set_meta("no_glass", true)
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.set_content_margin_all(8)
		box.border_color = Color(0.55, 0.42, 0.3)
		box.set_border_width_all(2)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size = Vector2(130, 0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if i < _mix.size():
			box.bg_color = extract_info(_mix[i]).color.lightened(0.45)
			label.text = tr(extract_info(_mix[i]).name)
			label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
		else:
			box.bg_color = Color(0.95, 0.91, 0.82, 0.6)
			label.text = tr("Ingrédient %d") % (i + 1) if i < 2 else tr("(optionnel)")
			label.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
		slot.add_theme_stylebox_override("panel", box)
		slot.add_child(label)
		_slots.add_child(slot)
		if i < 2:
			var plus := Label.new()
			plus.text = "+"
			plus.add_theme_font_size_override("font_size", 22)
			plus.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
			_slots.add_child(plus)
	var lines := []
	lines.append(tr("Carnet de recettes"))
	lines.append(tr("Expérimente : les ingrédients rares des régions cachent des recettes secrètes."))
	for id in REMEDIES:
		lines.append("· %s : %s%s" % [recipe_name(id), _formula(id) if known.has(id) else "???",
			"  (%s : %d, %s)" % [tr("prêtes"), int(prepared[id]), stars(best_tier(id))] if int(prepared.get(id, 0)) > 0 else ""])
	if prepped > 0:
		lines.append(tr("Herbes fraîches du mortier : %d (★ de qualité en plus)") % prepped)
	_bench_text.text = "\n".join(lines)


func _add_extract(id: String) -> void:
	if _mix.size() < _mortar_size() and not _mix.has(id) and int(extracts[id]) > 0:
		_mix.append(id)
		# Into the cauldrons it goes: a splash of the extract's colour.
		get_tree().call_group("cauldron", "on_extract_added", extract_info(id).color)
	_refresh_bench()


func _buy_extract(id: String) -> void:
	if economy and not economy.spend(EXTRACT_PRICE, tr("Pas assez d'argent pour cet extrait")):
		return
	extracts[id] = int(extracts[id]) + 1
	_refresh_bench()
	_save()


## Brews the chosen extracts: a known remedy fills a vial, anything else fizzles.
func _brew() -> void:
	if _mix.is_empty():
		return
	for id in _mix:
		extracts[id] = int(extracts[id]) - 1
	var made := ""
	for id in REMEDIES:
		var mix: Array = REMEDIES[id].mix
		if mix.size() == _mix.size() and mix.all(func(e): return _mix.has(e)):
			made = id
			break
	var bench := _find("botanist_table.tscn")
	if bench and bench.has_method("grind"):
		bench.grind(REMEDY_COLORS.get(made, Color(0.5, 0.45, 0.4)))
	get_tree().call_group("cauldron", "on_brewed", REMEDY_COLORS.get(made, Color(0.5, 0.45, 0.4)), made != "")
	if made != "":
		# Bubbling, the vial clinks, then a triumphant chord.
		Sfx.play("glug")
		get_tree().create_timer(0.45).timeout.connect(Sfx.play.bind("clink"))
		var tier := 1
		if prepped > 0:
			prepped -= 1
			tier += 1
		if _mix.any(func(e): return RARE_EXTRACTS.has(e)) or _fresh_herbs():
			tier += 1
		tier = mini(tier, 3)
		var staff := get_tree().get_first_node_in_group("staff")
		if staff and staff.has_method("bonus_brew") and staff.bonus_brew():
			_add_vial(made, tier)
			if economy_ui:
				economy_ui.show_message(tr("Bernard a préparé une fiole en double : %s") % tr(REMEDIES[made].name))
		get_tree().create_timer(0.8).timeout.connect(Sfx.play.bind("chord", -3.0))
		_add_vial(made, tier)
		if bool(REMEDIES[made].get("mythic", false)):
			AlchemyMishaps.mythic_burst(self, REMEDY_COLORS.get(made, Color(1.0, 0.85, 0.5)))
		if not known.has(made):
			if bool(REMEDIES[made].get("mythic", false)):
				_discovery(tr("Potion mythique découverte : %s") % tr(REMEDIES[made].name))
			if bool(REMEDIES[made].get("secret", false)):
				_discovery(tr("Recette secrète découverte : %s") % tr(REMEDIES[made].name))
				Sfx.play("chime")
				if economy_ui:
					economy_ui.show_message(tr("Recette secrète découverte : %s !") % tr(REMEDIES[made].name))
			else:
				_discovery(tr("Nouvelle recette : %s") % tr(REMEDIES[made].name))
		known[made] = true
		_offer_bottling.call_deferred(made)
		if economy_ui:
			economy_ui.show_message(tr("Fiole préparée : %s") % tr(REMEDIES[made].name) + "  ·  " + tr(TIER_NAMES[tier]))
		if bench:
			var burst := MagicSparkles.make(Vector3(0.6, 0.4, 0.4), Vector3(0, 1.0, 0), 20)
			bench.add_child(burst)
			get_tree().create_timer(3.5).timeout.connect(burst.queue_free)
	else:
		# The experiment backfires: something silly (and harmless) happens.
		var effect := AlchemyMishaps.backfire(self, _mix.duplicate())
		if economy_ui:
			economy_ui.show_message(tr("Le mélange a tourné… aucun remède ne correspond.") + " " + effect)
	_mix.clear()
	_refresh_bench()
	_save()


# ------------------------------------------------------------------- UI ----

## Only one panel at a time: Inès's quick-buy and the dashboard step aside.
func _hide_staff_panels() -> void:
	var staff := get_tree().get_first_node_in_group("staff")
	if staff:
		for panel_name in ["_quick", "_board", "_hr"]:
			var panel = staff.get(panel_name)
			if panel is Control:
				panel.visible = false


func _make_panel(title_text: String, width: float) -> Array:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = Vector2(width, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.42, 0.36, 0.55))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	return [panel, column, title]


func _build_panel() -> void:
	var parts := _make_panel("", 460)
	_panel = parts[0]
	_title = parts[2]
	# An apothecary parchment instead of the frosted panel.
	_panel.set_meta("no_glass", true)
	var paper := StyleBoxTexture.new()
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	grain.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.86, 0.76, 0.58))
	ramp.set_color(1, Color(0.97, 0.92, 0.8))
	grain.color_ramp = ramp
	paper.texture = grain
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", paper)
	_title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	var crest := Label.new()
	crest.text = "✦  Botanical Haven · Apothicaire  ✦"
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_font_size_override("font_size", 12)
	crest.add_theme_color_override("font_color", Color(0.46, 0.35, 0.24))
	parts[1].add_child(crest)
	parts[1].move_child(crest, 0)
	var pictures := HBoxContainer.new()
	pictures.alignment = BoxContainer.ALIGNMENT_CENTER
	pictures.add_theme_constant_override("separation", 40)
	parts[1].add_child(pictures)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(84, 84)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pictures.add_child(_portrait)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(64, 64)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.visible = false
	pictures.add_child(_picture)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(410, 0)
	_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	parts[1].add_child(_text)
	_seal = Label.new()
	_seal.text = "◉ " + tr("Accord signé")
	_seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_seal.add_theme_font_size_override("font_size", 18)
	_seal.add_theme_color_override("font_color", Color(0.68, 0.14, 0.12))
	_seal.visible = false
	_seal.resized.connect(func(): _seal.pivot_offset = _seal.size * 0.5)
	parts[1].add_child(_seal)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 6)
	parts[1].add_child(_buttons)


func _build_bench() -> void:
	var parts := _make_panel("Établi · préparation des fioles", 520)
	_bench = parts[0]
	var note := Label.new()
	note.text = "Mets 2 ingrédients dans le mortier (un 3e si la recette le demande), puis Mélanger. Pour croiser deux plantes, pose-les sur la table et clique dessus."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(490, 0)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	parts[1].add_child(note)
	_bench_pick = HBoxContainer.new()
	_bench_pick.add_theme_constant_override("separation", 6)
	parts[1].add_child(_bench_pick)
	_bench_buy = HBoxContainer.new()
	_bench_buy.add_theme_constant_override("separation", 6)
	parts[1].add_child(_bench_buy)
	_slots = HBoxContainer.new()
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots.add_theme_constant_override("separation", 6)
	parts[1].add_child(_slots)
	_bench_text = Label.new()
	_bench_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	parts[1].add_child(_bench_text)
	var row := HBoxContainer.new()
	var clear := Button.new()
	clear.text = "Vider"
	clear.focus_mode = Control.FOCUS_NONE
	clear.custom_minimum_size = Vector2(110, 36)
	clear.pressed.connect(func():
		_mix.clear()
		_refresh_bench())
	row.add_child(clear)
	var brew := Button.new()
	brew.text = "Mélanger"
	brew.focus_mode = Control.FOCUS_NONE
	brew.custom_minimum_size = Vector2(0, 36)
	brew.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brew.pressed.connect(_brew)
	row.add_child(brew)
	var vials := Button.new()
	vials.text = "Mes fioles"
	vials.focus_mode = Control.FOCUS_NONE
	vials.custom_minimum_size = Vector2(110, 36)
	vials.pressed.connect(open_vials)
	row.add_child(vials)
	var back := Button.new()
	back.text = "Retour au client"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(140, 36)
	back.pressed.connect(func():
		_bench.visible = false
		open())
	row.add_child(back)
	parts[1].add_child(row)
	_build_vials()


# ------------------------------------------------------------ vial inventory ----

## Every vial you have brewed, with a button to put one on display.
func open_vials() -> void:
	_hide_staff_panels()
	_bench.visible = false
	_panel.visible = false
	_refresh_vials()
	_vials.visible = true


func _refresh_vials() -> void:
	for child in _vial_list.get_children():
		child.queue_free()
	var any := false
	for id in REMEDIES:
		var count := int(prepared.get(id, 0))
		if count <= 0 and not known.has(id):
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var item_id: String = DISPLAY.get(id, "")
		var icon_path := str(Catalog.get_item(item_id).get("icon", "")) if item_id != "" else "res://assets/icons/potion_luck.svg"
		if ResourceLoader.exists(icon_path):
			icon.texture = load(icon_path)
		if item_id == "":
			icon.modulate = REMEDY_COLORS.get(id, Color.WHITE).lightened(0.2)
		row.add_child(icon)
		var text := Label.new()
		text.text = "%s  ×%d  %s\n%s" % [tr(REMEDIES[id].name), count, stars(best_tier(id)) if count > 0 else "", _formula(id)]
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		row.add_child(text)
		if item_id != "":
			var should_show := Button.new()
			should_show.text = tr("Exposer")
			should_show.focus_mode = Control.FOCUS_NONE
			should_show.disabled = count <= 0
			should_show.pressed.connect(_display_vial.bind(id))
			row.add_child(should_show)
		_vial_list.add_child(row)
	if not any:
		var empty := Label.new()
		empty.text = tr("Aucune fiole pour l'instant : prépare-en à l'établi.")
		empty.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
		_vial_list.add_child(empty)


## One brewed vial becomes a 3D flask in the inventory (Potions tab), ready
## to be put on a shelf.
func _display_vial(id: String) -> void:
	if int(prepared.get(id, 0)) <= 0 or economy == null:
		return
	prepared[id] = int(prepared[id]) - 1
	var item_id: String = DISPLAY[id]
	economy.stock[item_id] = economy.stock_of(item_id) + 1
	economy.stock_changed.emit()
	if economy_ui:
		economy_ui.show_message(tr("%s : dans l'inventaire (onglet Potions), pose-la sur une étagère.") % tr(REMEDIES[id].name))
	_refresh_vials()
	_save()


func _build_vials() -> void:
	var parts := _make_panel("Mes fioles", 460)
	_vials = parts[0]
	var note := Label.new()
	note.text = "Les fioles servent aux clients magiques. Expose les plus belles sur tes étagères."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(430, 0)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	parts[1].add_child(note)
	_vial_list = VBoxContainer.new()
	_vial_list.add_theme_constant_override("separation", 6)
	parts[1].add_child(_vial_list)
	var bench := Button.new()
	bench.text = "Préparer à l'établi"
	bench.focus_mode = Control.FOCUS_NONE
	bench.custom_minimum_size = Vector2(0, 34)
	bench.pressed.connect(func():
		_vials.visible = false
		open_bench())
	parts[1].add_child(bench)


# ------------------------------------------------- orders at the counter ----

const BADGE_ICONS := {"plant": "res://assets/icons/badge_plant.png", "potion": "res://assets/icons/badge_potion.png",
	"vip": "res://assets/icons/badge_vip.png"}
var _ticket: OrderTicket


## A small badge over the customer's head says what they want at a glance:
## a leaf (a plant, express), a flask (a remedy or an elixir in the order),
## a crown (a VIP). No long floating text.
func _set_badge(npc: Node3D, customer: Dictionary = {}) -> void:
	if not is_instance_valid(npc):
		return
	if customer.is_empty():
		customer = current
	var kind := "plant"
	if customer.get("kind", "") == "strange":
		var profile: Dictionary = _strange()[int(customer.index)]
		kind = "vip" if bool(profile.get("vip", false)) else ("plant" if profile.has("wants_item") else "potion")
	elif customer.get("order") is Dictionary and customer.order.extras.has("elixir"):
		kind = "potion"
	elif str(customer.get("item", "")).begins_with("potion"):
		kind = "potion"
	var badge := npc.get_node_or_null("OrderBadge") as Sprite3D
	if badge == null:
		badge = Sprite3D.new()
		badge.name = "OrderBadge"
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.no_depth_test = true
		badge.pixel_size = 0.0028
		badge.position = Vector3(0, 2.2, 0)
		badge.render_priority = 2
		npc.add_child(badge)
		var bob := badge.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(badge, "position:y", 2.27, 0.9)
		bob.tween_property(badge, "position:y", 2.2, 0.9)
	badge.texture = load(BADGE_ICONS[kind])
	badge.pixel_size = 0.0028
	badge.set_meta("kind", kind)
	# Step 4: what they want, readable at a glance: the item's own picture
	# in their thought bubble (a plant, an elixir, a terrarium...).
	# A mystery client keeps their wish a riddle: no picture.
	var wanted := "" if customer.get("riddle", false) else str(customer.get("item", ""))
	var icon_path := str(Catalog.get_item(wanted).get("icon", "")) if wanted != "" and wanted != "pot" else ""
	if icon_path != "" and ResourceLoader.exists(icon_path):
		var icon := load(icon_path) as Texture2D
		if icon:
			badge.texture = icon
			badge.pixel_size = 0.34 / maxf(float(maxi(icon.get_width(), icon.get_height())), 1.0)
	badge.set_meta("hud_keep", true)


func _open_ticket() -> void:
	if _ticket == null:
		_ticket = OrderTicket.new()
		add_child(_ticket)
		_ticket.wrapped.connect(_on_order_wrapped)
	_hide_staff_panels()
	_panel.visible = false
	_ticket.open(current.order, tr(_who()), economy)


## The order is assembled: the plant (and elixir) leave the stock, a kraft
## parcel tied with string and a label appears on the counter, travels to
## the customer, and they pay: the base price plus a tip that follows the
## accuracy and the speed.
func _on_order_wrapped(result: Dictionary) -> void:
	if current.is_empty() or economy == null:
		return
	var plant := str(result.plant_id)
	if economy.stock_of(plant) <= 0:
		return
	economy.stock[plant] = economy.stock_of(plant) - 1
	for extra in result.extras_used:
		var spec: Dictionary = OrderTicket.EXTRAS[extra]
		for id in spec.get("stock", []):
			if economy.stock_of(id) > 0:
				economy.stock[id] = economy.stock_of(id) - 1
				break
	economy.stock_changed.emit()
	var accuracy := float(result.accuracy)
	var speed := float(result.speed)
	var base := roundi(maxf(10.0, float(result.price)) * 1.15)
	var tip := roundi(base * (0.05 + 0.35 * accuracy * accuracy + 0.2 * speed * accuracy))
	var happy := accuracy >= 0.5
	var total := base + tip if happy else roundi(base * 0.85)
	var reputation := (2 if accuracy >= 0.99 and speed > 0.5 else 1) if happy else 0
	var npc := _npc
	_wrap_parcel(func():
		if is_instance_valid(npc):
			if accuracy >= 0.99:
				npc.say(tr("Exactement ce que je voulais, merci !"), 2.5)
			elif not happy:
				npc.say(tr("Ce n'est pas tout à fait ce que je voulais…"), 2.5)
		_pay(total, reputation)
		_regular_done(happy)
		var message := tr("Commande emballée : +%d $ (pourboire %d $)") % [total, tip] if happy else tr("Commande imparfaite : +%d $, sans pourboire") % total
		_leave(happy, message))


## The kraft parcel (seed_packets.glb, node "Parcel": kraft paper, string
## and label) pops up on the counter, then goes to the customer.
func _wrap_parcel(done: Callable) -> void:
	var counter := _find("/desk.tscn")
	var kit_path := "res://assets/models/props/seed_packets.glb"
	if counter == null or not ResourceLoader.exists(kit_path):
		done.call()
		return
	var kit := (load(kit_path) as PackedScene).instantiate() as Node3D
	for child in kit.get_children():
		child.visible = String(child.name) == "Parcel"
	get_tree().current_scene.add_child(kit)
	var service := _service_spot()
	var on_counter := counter.global_position.lerp(service, 0.35)
	var top := PlantLayout.surface_height(counter.get_world_3d(), on_counter, counter)
	kit.global_position = Vector3(on_counter.x, top if top > 0.3 else 0.95, on_counter.z)
	kit.scale = Vector3.ONE * 0.05
	Sfx.play("parchment", -4.0)
	kit.add_child(MagicSparkles.make(Vector3(0.3, 0.3, 0.3), Vector3(0, 0.15, 0), 10))
	var tween := kit.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(kit, "scale", Vector3.ONE * 0.9, 0.45)
	tween.tween_property(kit, "rotation:y", TAU, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.4)
	var hand := (_npc.global_position + Vector3(0, 1.0, 0)) if is_instance_valid(_npc) else kit.global_position
	tween.tween_property(kit, "global_position", hand, 0.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(kit, "scale", Vector3.ONE * 0.5, 0.5)
	tween.tween_callback(func():
		kit.queue_free()
		Sfx.play("coin", -4.0)
		done.call())

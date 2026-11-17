class_name WorldRegions
## The wider wizarding world beyond the shop: four regions to visit, all
## open from the start (Magic map, 3D map). Each has its own scene built by
## WorldRegion (scripts/world_region.gd), a rare ingredient found only
## there, and creatures to treat with the secret potions discovered by
## experimenting at the cauldron.
##   caverns      Crystal Caverns: glowing geodes underground (closed cave),
##                crystal dust to mine, cave-dwelling elementals
##   swamp        Whispering Swamp: misty cypress bog, bioluminescent moss,
##                potion reeds, swamp-spirit clients
##   observatory  Astral Observatory Tower: a closed round tower under a
##                dome, telescopes and star charts; Starlight Dew to harvest
##                at night
##   ridge        Dragon's Ridge Sanctuary: a volcanic cliffside outpost for
##                injured dragons, phoenixes and fire creatures

const REGIONS := {
	"caverns": {
		"name": "Cavernes de Cristal",
		"text": "Des géodes lumineuses sous la terre : on y extrait de la poussière de cristal et on y croise des élémentaires des cavernes.",
		"scene": "res://scenes/regions/crystal_caverns.tscn",
		"rare": "crystal",
		"color": Color(0.45, 0.75, 1.0),
	},
	"swamp": {
		"name": "Marais Murmurant",
		"text": "Une tourbière brumeuse de cyprès, de mousse luminescente et de roseaux à potion, où vivent les esprits des marais.",
		"scene": "res://scenes/regions/whispering_swamp.tscn",
		"rare": "bogmoss",
		"color": Color(0.45, 0.85, 0.5),
	},
	"observatory": {
		"name": "Tour d'Observatoire Astral",
		"text": "Une tour ronde sous sa coupole, pleine de télescopes et de cartes du ciel. La nuit, on y récolte la Rosée d'étoile.",
		"scene": "res://scenes/regions/astral_observatory.tscn",
		"rare": "stardew",
		"color": Color(0.7, 0.6, 1.0),
	},
	"ridge": {
		"name": "Sanctuaire de la Crête du Dragon",
		"text": "Un avant-poste volcanique accroché à la falaise, où l'on soigne dragons, phénix et créatures de feu blessés.",
		"scene": "res://scenes/regions/dragons_ridge.tscn",
		"rare": "ember",
		"color": Color(1.0, 0.5, 0.25),
	},
}

## The creatures waiting in each region: what they need (a remedy id from
## CounterCustomers.REMEDIES) and what they pay. Each can be treated once a
## day.
const PATIENTS := {
	"caverns": [
		{"who": "Golem de quartz", "model": "creature_gargoyle", "tint": Color(0.55, 0.8, 1.0), "glow": 0.6,
			"say": "Mes cristaux se ternissent… il me faut un Tonique cristallin.", "remedy": "crystal_tonic", "reward": 320, "at": Vector3(-2.6, 0, -1.6)},
		{"who": "Feu follet des géodes", "model": "creature_fairy", "tint": Color(0.6, 0.9, 1.0), "glow": 1.0,
			"say": "Ma lueur s'éteint dans le noir des galeries.", "remedy": "light", "reward": 180, "at": Vector3(2.8, 0, -1.2)},
	],
	"swamp": [
		{"who": "Esprit des brumes", "model": "creature_dryad", "tint": Color(0.6, 0.95, 0.75), "glow": 0.7,
			"say": "La brume m'efface… seul un Brouet des brumes me rendra ma forme.", "remedy": "swamp_brew", "reward": 300, "at": Vector3(-2.4, 0, -1.0)},
		{"who": "Crapaud-roi des tourbières", "model": "creature_frog", "tint": Color(0.5, 0.75, 0.35), "glow": 0.2,
			"say": "Croâ… ma couronne de nénuphars se fane, il me faut de la sève.", "remedy": "sap", "reward": 170, "at": Vector3(2.6, 0, -0.4)},
	],
	"observatory": [
		{"who": "Chouette astrale", "model": "creature_owl", "tint": Color(0.75, 0.7, 1.0), "glow": 0.6,
			"say": "Les étoiles ne me répondent plus… un Élixir d'étoile filante, par pitié.", "remedy": "star_elixir", "reward": 340, "at": Vector3(2.2, 0, -1.8)},
		{"who": "Astronome insomniaque", "model": "creature_wizard", "tint": Color(0.7, 0.75, 1.0), "glow": 0.0,
			"say": "Trois nuits sans dormir à compter les comètes. Une infusion, vite.", "remedy": "calm", "reward": 160, "at": Vector3(-2.4, 0, -1.4)},
	],
	"ridge": [
		{"who": "Dragonneau à l'aile blessée", "model": "creature_dragon", "tint": Color(0.95, 0.4, 0.2), "glow": 0.2,
			"say": "*grrr*… mon aile ne me porte plus. Un Fortifiant du dragon !", "remedy": "dragon_draught", "reward": 380, "at": Vector3(-2.4, 0, -1.2)},
		{"who": "Phénix aux cendres froides", "model": "creature_owl", "tint": Color(1.0, 0.45, 0.15), "glow": 1.2,
			"say": "Je n'arrive plus à renaître… il me faut un Baume de renaissance.", "remedy": "phoenix_salve", "reward": 460, "at": Vector3(2.6, 0, -1.6)},
		{"who": "Salamandre fiévreuse", "model": "creature_frog", "tint": Color(1.0, 0.35, 0.2), "glow": 0.5,
			"say": "Mes flammes vacillent, je grelotte sur la lave !", "remedy": "energy", "reward": 150, "at": Vector3(0.4, 0, -3.0)},
	],
}

## Ingredient nodes to gather (respawn every day): [position, extract id].
const FORAGE := {
	"forest": [[Vector3(-4.6, 0, -2.2), "mushroom"], [Vector3(4.4, 0, -2.6), "neon"], [Vector3(-5.2, 0, 2.6), "herb"],
		[Vector3(5.0, 0, 2.2), "dew"], [Vector3(-1.4, 0, -5.0), "mushroom"], [Vector3(2.6, 0, -5.2), "herb"]],
	"caverns": [[Vector3(-4.2, 0, 0.6), "crystal"], [Vector3(4.0, 0, 0.8), "crystal"], [Vector3(-1.2, 0, -3.8), "crystal"],
		[Vector3(1.8, 0, 2.2), "mushroom"], [Vector3(-3.0, 0, 2.6), "dew"]],
	"swamp": [[Vector3(-4.0, 0, 1.2), "bogmoss"], [Vector3(3.8, 0, 1.6), "bogmoss"], [Vector3(0.6, 0, -4.0), "bogmoss"],
		[Vector3(-1.8, 0, 3.0), "herb"], [Vector3(2.2, 0, 3.2), "neon"]],
	"observatory": [[Vector3(-3.4, 0, 1.2), "stardew"], [Vector3(3.4, 0, 1.2), "stardew"], [Vector3(0.0, 0, 2.8), "stardew"]],
	"ridge": [[Vector3(-4.0, 0, 1.4), "ember"], [Vector3(4.2, 0, 1.0), "ember"], [Vector3(1.6, 0, 3.0), "ember"]],
}


static func region(id: String) -> Dictionary:
	return REGIONS.get(id, {})


static func name_of(id: String) -> String:
	return TranslationServer.translate(str(REGIONS.get(id, {}).get("name", id)))

class_name Bestiary
## The wider bestiary of magical customers: families of creatures, each
## mixed into dozens of variants (name, colour, size, request, remedy),
## added after the hand-written customers of counter_customers.gd.
## Generated with a fixed seed, so a variant keeps its index between
## sessions (the save stores customers by index).
##
## Each variant is a customer profile like those of STRANGE, plus:
##   model_tint / model_glow  colours its 3D model (one model, many looks);
##   model_hue  recolours by hue instead of multiplying (see ModelLibrary)
##   anim       "float", "bounce" or "breath": a light looping animation
##   grimoire   a spellbook flying around the head
##   sparkles   magic dust around the creature
##   two_tails  a second, glowing tail (two-tailed foxes)
##   hat_scale  oversized wizard hats
## Names ending in "/f" are feminine; titles are "masculine|feminine".
## Each request line (says, symptoms) has its matching remedy.

const SEED := 20261111
const PER_FAMILY := 8

const FAMILIES := [
	{
		"id": "dryad", "model": "creature_dryad", "portrait": "dryad", "anim": "float", "sparkles": true,
		"names": ["Sylve", "Mousse", "Fougère", "Lierre", "Bruyère", "Saule", "Aubépine", "Liane", "Ronce", "Églantine"],
		"titles": ["l'esprit de la forêt", "l'esprit des saules", "l'esprit des sous-bois", "l'esprit lumineux"],
		"tints": [Color(0.45, 0.95, 0.55), Color(0.35, 0.85, 0.7), Color(0.75, 0.95, 0.4), Color(0.55, 0.9, 0.45)],
		"glow": 0.25, "hue": true, "scale": [0.22, 0.28], "skin": Color(0.5, 0.78, 0.45),
		"says": [
			"Mes racines ont faim de lumière… auriez-vous des nutriments fluorescents ?",
			"La lune ne nourrit plus ma sève, il me faut un élixir qui brille.",
			"Mes feuilles s'éteignent une à une, aidez-moi à refleurir !",
		],
		"symptoms": [
			"Feuillage qui perd sa lueur, sève trop pâle.",
			"Racines ternes qui ne captent plus la lumière.",
			"Bourgeons fermés, éclat végétal presque éteint.",
		],
		"remedies": ["fluo", "sap", "roots"],
	},
	{
		"id": "gargoyle", "model": "creature_gargoyle", "portrait": "gargoyle", "anim": "float", "no_lounge": true,
		"names": ["Grisou", "Basalte", "Silex", "Ardoise", "Granit", "Quartz", "Pavé", "Gravillon", "Obsidienne", "Tuffeau"],
		"titles": ["la gargouille miniature", "la petite gargouille", "la gargouille des toits", "la gargouille grincheuse"],
		"tints": [Color(0.6, 0.6, 0.62), Color(0.55, 0.58, 0.68), Color(0.72, 0.66, 0.56), Color(0.5, 0.56, 0.52)],
		"glow": 0.0, "hue": true, "scale": [0.26, 0.34], "skin": Color(0.62, 0.62, 0.64),
		"says": [
			"Ma pierre est toute terne ! Une huile magique pour la polir, vite !",
			"Les pigeons m'ont abîmée… il me faut de quoi lustrer mon granit.",
			"Je m'effrite à chaque battement d'aile, il me faut un philtre qui me raffermisse.",
		],
		"symptoms": [
			"Pierre poussiéreuse et rayée, ailes qui grincent.",
			"Mousse incrustée, éclat minéral disparu.",
			"Fissures fines qui s'élargissent au moindre vol.",
		],
		"remedies": ["oil", "oil", "solid"],
	},
	{
		"id": "alchemist", "model": "creature_wizard", "portrait": "wizard", "anim": "breath", "grimoire": true,
		"hat_scale": [1.25, 1.55],
		"names": ["Maître Zéphyrin", "Dame Opaline/f", "Archimage Bobin", "Mère Grimaude/f", "Docteur Alambic", "Dame Cornaline/f",
			"Maître Fulgence", "Dame Mélisande/f", "Sire Tiburce", "Maître Anatole"],
		"titles": ["l'alchimiste excentrique", "le sorcier au grand chapeau|la sorcière au grand chapeau", "l'alchimiste distrait|l'alchimiste distraite", "l'enchanteur farfelu|l'enchanteresse farfelue"],
		"tints": [Color(1, 1, 1), Color(0.85, 0.75, 1.0), Color(0.75, 0.95, 0.85), Color(1.0, 0.85, 0.75)],
		"glow": 0.0, "scale": [0.6, 0.66], "skin": Color(0.9, 0.78, 0.68),
		"says": [
			"Mon grimoire volant refuse de tourner les pages, il boude !",
			"J'ai raté une transmutation… mes sourcils clignotent !",
			"Il me faut un réactif précis pour mon grand œuvre, et vite !",
		],
		"symptoms": [
			"Grimoire agité qui claque des pages, magie instable.",
			"Étincelles sous le chapeau, formules qui s'emmêlent.",
			"Chaudron capricieux, fumées de toutes les couleurs.",
		],
		"remedies": ["energy", "calm", "fluo"],
	},
	{
		"id": "alchemist_blob", "model": "creature_wizard_blob", "portrait": "wizard", "anim": "bounce", "grimoire": true,
		"names": ["Pipette/f", "Fiole/f", "Cornue/f", "Mortier", "Grimoiron", "Potiron", "Bocal", "Philtron"],
		"titles": ["l'apprenti alchimiste|l'apprentie alchimiste", "le petit mage pressé|la petite mage pressée", "l'apprenti sorcier|l'apprentie sorcière"],
		"tints": [Color(1, 1, 1), Color(0.8, 0.9, 1.0), Color(1.0, 0.8, 0.9), Color(0.9, 1.0, 0.8)],
		"glow": 0.0, "scale": [0.32, 0.4], "skin": Color(0.6, 0.55, 0.85),
		"says": [
			"Mon maître va me gronder : j'ai renversé tout son élixir !",
			"Ma première potion devait briller dans le noir, elle reste toute terne…",
			"Le grimoire m'a mordu le doigt, il me faut un calmant.",
		],
		"symptoms": [
			"Apprenti débordé, chaudron qui déborde de bulles.",
			"Recette mal recopiée, flacons qui pétillent.",
			"Grimoire grincheux qui mord les pages.",
		],
		"remedies": ["energy", "fluo", "calm"],
	},
	{
		"id": "fairy", "model": "creature_fairy", "portrait": "fairy", "anim": "float", "sparkles": true, "no_lounge": true,
		"names": ["Pimprenelle/f", "Brindille/f", "Luciole/f", "Myrtille/f", "Pétale", "Givre", "Étincelle/f", "Rosée/f", "Ondine/f", "Zéphyr"],
		"titles": ["le lutin du feu|la fée du feu", "le lutin des ruisseaux|la fée des ruisseaux", "le lutin du vent|la fée du vent", "le lutin de la terre|la fée de la terre", "le lutin du givre|la fée du givre"],
		"tints": [Color(1.0, 0.6, 0.4), Color(0.5, 0.75, 1.0), Color(0.85, 1.0, 0.9), Color(0.7, 0.9, 0.45), Color(0.85, 0.95, 1.0)],
		"glow": 0.3, "hue": true, "scale": [0.3, 0.36], "skin": Color(0.96, 0.86, 0.9),
		"says": [
			"Je cherche l'essence d'une plante très rare pour ma poussière de fée.",
			"Mon élément faiblit… une essence florale me redonnerait de l'éclat.",
			"Les fleurs de ma clairière ont fané, il me faut leur essence !",
		],
		"symptoms": [
			"Ailes ternes, poussière de fée qui ne brille plus.",
			"Élément affaibli : flammes tièdes ou gouttes sans éclat.",
			"Aura vacillante, petites étincelles éteintes.",
		],
		"remedies": ["roots", "light", "sap"],
	},
	{
		"id": "owl", "model": "creature_owl", "portrait": "owl", "anim": "breath", "no_lounge": true,
		"names": ["Hulotte/f", "Plume/f", "Ambroise", "Minuit", "Chevêche/f", "Effraie/f", "Duc", "Nocturne"],
		"titles": ["le hibou enchanté|la chouette enchantée", "le hibou savant|la chouette savante", "le hibou messager|la chouette messagère", "le hibou des étoiles|la chouette des étoiles"],
		"tints": [Color(0.72, 0.5, 0.3), Color(0.9, 0.86, 0.8), Color(0.6, 0.58, 0.56), Color(0.5, 0.45, 0.8)],
		"glow": 0.0, "hue": true, "scale": [0.26, 0.32], "skin": Color(0.65, 0.5, 0.35),
		"says": [
			"Hou hou ! Je ne trouve plus le sommeil, même le jour…",
			"Mes yeux ne voient plus dans le noir, c'est un comble !",
			"J'ai trop de lettres à livrer, il me faut un peu de calme.",
		],
		"symptoms": [
			"Plumes ébouriffées, yeux cernés d'insomnie.",
			"Vision nocturne brouillée, hululements éraillés.",
			"Messager épuisé, ailes qui tremblent.",
		],
		"remedies": ["calm", "light", "calm"],
	},
	{
		"id": "frog", "model": "creature_frog_hq", "portrait": "frog", "anim": "bounce",
		"names": ["Bufo", "Rainette/f", "Coâtus", "Nénuphar", "Têtard", "Gluglu", "Crapaudine/f", "Roseau"],
		"titles": ["le crapaud géant|la grenouille géante", "le crapaud magique|la grenouille magique", "le crapaud des marais|la grenouille des marais", "le crapaud couronné|la grenouille couronnée"],
		"tints": [Color(0.55, 0.85, 0.4), Color(0.45, 0.7, 1.0), Color(1.0, 0.85, 0.35), Color(0.85, 0.5, 0.8)],
		"glow": 0.0, "hue": true, "scale": [0.8, 0.95], "skin": Color(0.5, 0.75, 0.4),
		"says": [
			"Croâ ! Ma peau sèche, il me faut une sève bien fraîche.",
			"Un sort m'a rendu trop visible, tous les hérons me voient !",
			"Ma mare a perdu sa magie, mes nénuphars s'enfoncent.",
		],
		"symptoms": [
			"Peau sèche et craquelée, coassements rauques.",
			"Couleurs trop vives : il voudrait passer inaperçu.",
			"Nénuphars qui coulent, mare sans éclat.",
		],
		"remedies": ["sap", "invis", "roots"],
	},
	{
		"id": "fox", "model": "creature_fox", "portrait": "fox", "anim": "breath", "two_tails": true, "no_lounge": true,
		"names": ["Roux", "Flamme/f", "Kitsuné", "Cendre/f", "Ambre", "Givrelune/f", "Feu-Follet", "Noisette/f"],
		"titles": ["le renard à deux queues|la renarde à deux queues", "le renard mystique|la renarde mystique", "le renard des brumes|la renarde des brumes"],
		"tints": [Color(1, 1, 1), Color(0.85, 0.9, 1.0), Color(1.0, 0.75, 0.6), Color(0.75, 0.75, 0.8)],
		"glow": 0.0, "scale": [0.15, 0.19], "skin": Color(0.95, 0.55, 0.25),
		"says": [
			"Ma deuxième queue a perdu son feu, je me sens tout bancal.",
			"Mon pelage ne scintille plus sous la lune…",
			"Je voudrais disparaître dans la brume pour échapper aux chasseurs.",
		],
		"symptoms": [
			"Queue spectrale qui s'éteint, pelage terne.",
			"Fourrure sans reflets, illusions qui ratent.",
			"Renard traqué qui veut se rendre invisible.",
		],
		"remedies": ["light", "coat", "invis"],
	},
]

## Legendary visitors, after all the variants: they only come once the
## shop has their reputation stars ("min_stars") and need the Élixir
## légendaire (four extracts, the master mortar).
const LEGENDARY := [
	{"who": "Ignis, le phénix miniature", "model": "creature_baby_phoenix", "portrait": "dragon", "min_stars": 3,
		"model_tint": Color(1.0, 0.45, 0.15), "model_glow": 0.7, "model_hue": true, "model_scale": 0.3, "anim": "float",
		"sparkles": true, "no_lounge": true, "skin": Color(1.0, 0.5, 0.2), "shirt": Color(0.8, 0.3, 0.1),
		"say": "Mes flammes s'éteignent avant ma renaissance… aidez-moi à rallumer mon feu !",
		"symptoms": "Plumes de braise ternies, cendres froides au lieu d'étincelles."},
	{"who": "Aube, la licorne blessée", "model": "creature_fox", "portrait": "fox", "min_stars": 4,
		"model_tint": Color(0.97, 0.95, 1.0), "model_glow": 0.25, "model_scale": 0.22, "anim": "breath", "horn": true,
		"sparkles": true, "no_lounge": true, "skin": Color(0.97, 0.95, 1.0), "shirt": Color(0.85, 0.8, 0.95),
		"say": "Ma corne s'est fêlée en traversant la forêt… sa lumière s'en va.",
		"symptoms": "Corne fêlée qui clignote, crinière sans reflets nacrés."},
	{"who": "Sylvanor, l'esprit ancien", "model": "creature_fairy", "portrait": "fairy", "min_stars": 5,
		"model_tint": Color(0.55, 0.95, 1.0), "model_glow": 0.9, "model_hue": true, "model_scale": 0.5, "anim": "float",
		"sparkles": true, "no_lounge": true, "skin": Color(0.6, 0.95, 1.0), "shirt": Color(0.4, 0.7, 0.8),
		"say": "Je veille sur la forêt depuis mille ans… mais ma lumière faiblit enfin.",
		"symptoms": "Aura millénaire qui pâlit, murmures des arbres qui se taisent."},
]

## Creature patients, after the legendary visitors: a customer (drawn
## person) brings a sick creature and sets it on the counter
## (objects/creature_patient.gd); "aura" is the colour of its illness.
const PATIENTS := [
	{"who": "Braise, le gecko à queue de flamme", "model": "creature_ember_gecko_hq", "portrait": "frog", "remedy": "energy",
		"aura": Color(0.55, 0.72, 1.0), "skin": Color(0.9, 0.75, 0.62), "shirt": Color(0.78, 0.42, 0.3), "hair_style": "short",
		"say": "Sa flamme vacille depuis ce matin… il ne mange plus rien. Vous pouvez l'aider ?",
		"symptoms": "Flamme de la queue presque éteinte, écailles froides, paupières lourdes.",
		"spots": [["Flamme de la queue presque éteinte", Vector3(0, 0.17, -0.25)], ["Écailles froides et ternes", Vector3(0, 0.15, -0.03)],
			["Paupières lourdes", Vector3(0, 0.17, 0.17)]]},
	{"who": "Mousseline, la tortue-jardin", "model": "creature_moss_tortoise", "portrait": "frog", "remedy": "roots",
		"aura": Color(0.8, 0.7, 0.35), "skin": Color(0.72, 0.56, 0.42), "shirt": Color(0.45, 0.6, 0.42), "hair_style": "long",
		"say": "Les champignons de sa carapace ne brillent plus et ses fougères fanent…",
		"symptoms": "Mousse jaunie, champignons éteints, tête rentrée sous la carapace.",
		"spots": [["Champignons de la carapace éteints", Vector3(0.066, 0.2, 0.044)], ["Mousse jaunie", Vector3(-0.05, 0.18, -0.03)],
			["Tête rentrée sous la carapace", Vector3(0, 0.11, 0.23)]]},
	{"who": "Améthys, le chat-hibou", "model": "creature_owl_cat", "portrait": "owl", "remedy": "light",
		"aura": Color(0.66, 0.45, 0.95), "skin": Color(0.95, 0.82, 0.74), "shirt": Color(0.4, 0.42, 0.62), "hair_style": "bob",
		"say": "Ses cornes de cristal se ternissent et il n'arrive plus à voler…",
		"symptoms": "Cornes d'améthyste ternies, plumes ébouriffées, oreilles tombantes.",
		"spots": [["Cornes d'améthyste fêlées", Vector3(0, 0.4, 0.01)], ["Plumes ébouriffées", Vector3(0.11, 0.165, -0.02)],
			["Regard éteint, oreilles tombantes", Vector3(0, 0.31, 0.1)]]},
	{"who": "Nimbus, l'esprit des nuages", "model": "creature_cloud_spirit", "portrait": "fairy", "remedy": "calm",
		"aura": Color(0.6, 0.66, 0.78), "skin": Color(0.84, 0.66, 0.52), "shirt": Color(0.62, 0.5, 0.7), "hair_style": "bun",
		"say": "Il se dégonfle et il pleut sans arrêt sur lui… il est tout triste.",
		"symptoms": "Nuage dégonflé et grisâtre, petite pluie froide, queue de brume qui pend.",
		"spots": [["Nuage dégonflé et grisâtre", Vector3(0, 0.25, 0)], ["Brume de givre", Vector3(0, 0.24, 0.09)],
			["Queue de brume qui pend", Vector3(0, 0.11, -0.11)]]},
]

## Recurring VIP customers with a three-visit storyline each. They come
## once the clinic has reached their rank (GuildRank: 1 Town Apothecary,
## 2 Master Beast-Healer, 3 Grand Archmage), bring their own pet, and the
## third visit ends with a reward ("reward": [catalog id, count]).
const VIP_STORIES := {
	"wandmaker": {"rank": 1, "owner": "Maître Ollivane, fabricant de baguettes", "owner_model": "char_customer_mage", "shirt": Color(0.55, 0.3, 0.6),
		"pet": "creature_owl_cat", "pet_name": "Plume", "spots": 2, "reward": ["enchanted_lectern", 1],
		"chapters": [
			{"say": "Plume a avalé une étincelle de baguette… ses cornes crépitent !", "remedy": "light"},
			{"say": "Depuis mon essai de baguette en saule, Plume refuse de voler…", "remedy": "energy"},
			{"say": "Ma baguette ultime est finie : Plume doit être en pleine forme pour la bénir !", "remedy": "calm"},
		]},
	"ranger": {"rank": 2, "owner": "Sylvaine, garde forestière", "owner_model": "char_customer_mage", "shirt": Color(0.3, 0.55, 0.32),
		"pet": "creature_moss_tortoise", "pet_name": "Lichen", "spots": 1, "reward": ["moon_flower", 2],
		"chapters": [
			{"say": "Lichen a mangé des champignons de la clairière interdite… sa mousse jaunit !", "remedy": "roots"},
			{"say": "Les fougères de Lichen ont gelé pendant ma ronde de nuit.", "remedy": "sap"},
			{"say": "La forêt fête son printemps : aide Lichen à refleurir pour la cérémonie !", "remedy": "fluo"},
		]},
	"captain": {"rank": 3, "owner": "Capitaine Azur, du navire céleste", "owner_model": "customer_vip", "shirt": Color(0.3, 0.42, 0.7),
		"pet": "creature_cloud_spirit", "pet_name": "Brise", "spots": 3, "reward": ["arcane_crystal_cluster", 1],
		"chapters": [
			{"say": "Brise s'est pris un orage en pleine voile, elle se dégonfle !", "remedy": "calm"},
			{"say": "Là-haut, l'air est trop froid : Brise pleut des grêlons…", "remedy": "energy"},
			{"say": "Dernier grand voyage vers les îles flottantes : Brise doit souffler fort !", "remedy": "light"},
		]},
}

static var _cache: Array = []


## Every generated variant, always in the same order.
static func variants() -> Array:
	if not _cache.is_empty():
		return _cache
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for family in FAMILIES:
		var names: Array = family.names.duplicate()
		for i in PER_FAMILY:
			var name: String = names[i % names.size()]
			var feminine := name.ends_with("/f")
			name = name.trim_suffix("/f")
			var titles: PackedStringArray = str(family.titles[rng.randi() % family.titles.size()]).split("|")
			var title: String = titles[1] if feminine and titles.size() > 1 else titles[0]
			var tint: Color = family.tints[rng.randi() % family.tints.size()]
			var pick: int = rng.randi() % family.says.size()
			var scale_range: Array = family.scale
			var profile := {
				"who": "%s, %s" % [name, title],
				# Its parts, so each language can rebuild the name (I18n).
				"who_name": name,
				"who_title": title,
				"family": family.id,
				"model": family.model,
				"portrait": family.portrait,
				"model_tint": tint,
				"model_glow": float(family.glow),
				"model_scale": rng.randf_range(float(scale_range[0]), float(scale_range[1])),
				"model_hue": bool(family.get("hue", false)),
				"anim": family.anim,
				"skin": family.skin * tint,
				"shirt": family.skin.darkened(0.3),
				"magic": true,
				"say": family.says[pick],
				"symptoms": family.symptoms[pick],
				# The remedy matches what they ask for.
				"remedies": [family.remedies[pick]],
				"remedy": family.remedies[pick],
			}
			for flag in ["sparkles", "grimoire", "two_tails", "no_lounge"]:
				if family.get(flag, false):
					profile[flag] = true
			if family.has("hat_scale"):
				profile["hat_scale"] = rng.randf_range(float(family.hat_scale[0]), float(family.hat_scale[1]))
			_cache.append(profile)
	for legend in LEGENDARY:
		var profile: Dictionary = legend.duplicate(true)
		profile["magic"] = true
		profile["family"] = "legendary"
		profile["remedy"] = "legendary"
		profile["remedies"] = ["legendary"]
		profile["reward_bonus"] = 250 + 100 * int(legend.min_stars)
		_cache.append(profile)
	for patient in PATIENTS:
		var profile: Dictionary = patient.duplicate(true)
		profile["patient"] = true
		profile["magic"] = true
		profile["no_lounge"] = true
		profile["family"] = "patient"
		profile["remedies"] = [patient.remedy]
		profile["reward_bonus"] = 60
		_cache.append(profile)
	# The VIP storylines: one profile per visit, with the pet's symptoms.
	for id in VIP_STORIES:
		var story: Dictionary = VIP_STORIES[id]
		var base: Dictionary = {}
		for patient in PATIENTS:
			if patient.model == story.pet or (story.pet == "creature_owl_cat" and patient.model == "creature_owl_cat"):
				base = patient
		for chapter in story.chapters.size():
			var visit: Dictionary = story.chapters[chapter]
			var spots: Array = base.get("spots", [])
			var profile := {
				"who": story.owner, "model": story.pet, "owner_model": story.owner_model, "portrait": base.get("portrait", "fairy"),
				"skin": Color(0.9, 0.74, 0.62), "shirt": story.shirt, "hair_style": "short", "aura": base.get("aura", Color(0.7, 0.6, 1.0)),
				"say": visit.say, "symptoms": base.get("symptoms", ""), "remedy": visit.remedy, "remedies": [visit.remedy],
				"spots": spots.slice(0, mini(spots.size(), int(story.spots) + chapter % 2)),
				"patient": true, "magic": true, "no_lounge": true, "family": "vip_" + id, "vip_story": id, "chapter": chapter,
				"reward_bonus": 120 + 60 * chapter,
			}
			_cache.append(profile)
	return _cache


## The bestiary's touches, on the 3D model (or the drawn body): a light
## looping animation (float, bounce, breath), a flying grimoire, magic
## dust, a second spectral tail, an oversized hat. Looping tweens owned by
## the customer: they stop when it leaves. Relative tweens, so a seated
## customer's offset is kept.
static func add_life(npc: Node3D, profile: Dictionary) -> void:
	var target: Node3D = npc.get_node_or_null("Model")
	if target == null:
		target = npc.get("_body")
	if target == null:
		return
	match str(profile.get("anim", "")):
		"float":
			var drift := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			drift.tween_property(target, "position:y", 0.08, 1.3).as_relative()
			drift.tween_property(target, "position:y", -0.08, 1.3).as_relative()
		"bounce":
			var hop := npc.create_tween().set_loops()
			hop.tween_property(target, "position:y", 0.12, 0.2).as_relative().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			hop.tween_property(target, "position:y", -0.12, 0.2).as_relative().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			hop.tween_interval(randf_range(0.8, 1.6))
		"breath":
			var base := target.scale
			var breathe := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			breathe.tween_property(target, "scale", base * Vector3(1.03, 1.025, 1.03), 1.2)
			breathe.tween_property(target, "scale", base, 1.2)
	if profile.get("sparkles", false):
		npc.add_child(MagicSparkles.make(Vector3(0.4, 0.5, 0.4), Vector3(0, 0.6, 0), 8))
	if profile.get("grimoire", false):
		_flying_grimoire(npc)
	if profile.get("two_tails", false):
		_spirit_tail(npc, profile)
	if profile.get("horn", false):
		_horn(npc)
	if profile.has("hat_scale") and target.name == "Model":
		for hat in target.find_children("Mage_Hat", "Node3D", true, false):
			hat.scale *= float(profile.hat_scale)


## A spellbook that flies in circles around the head, pages flapping.
static func _flying_grimoire(npc: Node3D) -> void:
	var orbit := Node3D.new()
	orbit.name = "Grimoire"
	orbit.position = Vector3(0, 1.05, 0)
	npc.add_child(orbit)
	var book := Node3D.new()
	book.position = Vector3(0.42, 0, 0)
	orbit.add_child(book)
	var cover := _flat_mat(Color(0.45, 0.16, 0.2))
	var paper := _flat_mat(Color(0.96, 0.92, 0.8))
	for side in [-1, 1]:
		var half := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(0.12, 0.015, 0.16)
		half.mesh = slab
		half.material_override = cover
		half.position = Vector3(side * 0.06, 0, 0)
		half.rotation.z = side * 0.35
		book.add_child(half)
		var page := MeshInstance3D.new()
		var sheet := BoxMesh.new()
		sheet.size = Vector3(0.11, 0.01, 0.15)
		page.mesh = sheet
		page.material_override = paper
		page.position = Vector3(side * 0.055, 0.012, 0)
		page.rotation.z = side * 0.3
		book.add_child(page)
	var circle := npc.create_tween().set_loops()
	circle.tween_property(orbit, "rotation:y", TAU, 5.0).as_relative()
	var flap := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	flap.tween_property(book, "position:y", 0.06, 0.5)
	flap.tween_property(book, "position:y", -0.04, 0.5)


## The second tail of a two-tailed fox: a glowing, translucent plume.
static func _spirit_tail(npc: Node3D, profile: Dictionary) -> void:
	var tail := MeshInstance3D.new()
	tail.name = "SpiritTail"
	var plume := CapsuleMesh.new()
	plume.radius = 0.045
	plume.height = 0.38
	tail.mesh = plume
	var glow := StandardMaterial3D.new()
	var color: Color = profile.get("model_tint", Color.WHITE)
	glow.albedo_color = Color(0.7, 0.9, 1.0, 0.55) * Color(color.r, color.g, color.b, 1.0)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.emission_enabled = true
	glow.emission = Color(0.55, 0.85, 1.0)
	glow.emission_energy_multiplier = 1.2
	tail.material_override = glow
	tail.position = Vector3(0.05, 0.3, -0.42)
	tail.rotation = Vector3(-0.8, 0, -0.35)
	npc.add_child(tail)
	var swish := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	swish.tween_property(tail, "rotation:z", 0.35, 0.9)
	swish.tween_property(tail, "rotation:z", -0.35, 0.9)


## A unicorn's spiralled horn, glowing pearl-white (cracked: it flickers).
static func _horn(npc: Node3D) -> void:
	var horn := MeshInstance3D.new()
	horn.name = "Horn"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.035
	cone.height = 0.26
	cone.radial_segments = 10
	horn.mesh = cone
	var pearl := StandardMaterial3D.new()
	pearl.albedo_color = Color(1.0, 0.95, 0.85)
	pearl.emission_enabled = true
	pearl.emission = Color(1.0, 0.9, 0.7)
	pearl.emission_energy_multiplier = 1.2
	horn.material_override = pearl
	horn.position = Vector3(0, 0.62, 0.48)
	horn.rotation.x = 0.6
	npc.add_child(horn)
	var flicker := npc.create_tween().set_loops()
	flicker.tween_property(pearl, "emission_energy_multiplier", 0.3, 0.12)
	flicker.tween_property(pearl, "emission_energy_multiplier", 1.4, 0.5)
	flicker.tween_interval(1.4)


static func _flat_mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material

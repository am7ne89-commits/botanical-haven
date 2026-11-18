class_name Regulars
## Regulars & Stories: four recognisable customers who come back day after
## day (at most once a day each) with a small story in three visits. Each
## visit they ask for a plant; how well they were served (Quality) colours
## what they say next time, and at the end they give the shop a present:
## a one-of-a-kind pot or charm (PotWorkshop) or a rare plant.
##
## Their progress lives in CounterCustomers.regulars (saved with it):
##   {id: {"chapter": 0..3, "last_day": int, "quality": [0..2, ...], "gift": bool}}
## Quality of a visit: 0 left unserved, 1 served, 2 served quickly or with a
## splendid specimen of that plant in the shop (healthy and cared for).

const CAST := {
	"mila": {
		"who": "Mila, artiste peintre", "skin": Color(0.93, 0.8, 0.7), "shirt": Color(0.86, 0.45, 0.5), "hair_style": "bun", "model": "customer_person_b",
		"model_tint": Color(0.95, 0.62, 0.62),
		"wants": [["calathea", "orchid"], ["monstera", "ficus_lyrata"], ["glow_calathea", "spark_bud"]],
		"lines": [
			"Bonjour ! Je peins une fresque végétale et je manque d'inspiration… Vous auriez un(e) %s ?",
			"Ma toile avance grâce à vous ! Il me faudrait maintenant un(e) %s pour les grandes feuilles.",
			"La fresque est presque finie. Pour la lumière finale : un(e) %s, peut-être ?"],
		"good": "Votre plante était sublime, elle est au centre du tableau ! ",
		"poor": "La dernière fois, je suis repartie les mains vides… mais je reviens ! ",
		"gift": {"kind": "pot", "id": "mila", "text": "Mila vous offre un pot qu'elle a peint à la main : « Céramique de Mila » (Atelier des pots)."},
	},
	"theo": {
		"who": "Théo, étudiant stressé", "skin": Color(0.76, 0.58, 0.44), "shirt": Color(0.42, 0.5, 0.72), "hair_style": "short", "model": "customer_person",
		"model_tint": Color(0.6, 0.7, 0.95),
		"wants": [["sansevieria", "pothos"], ["calathea", "fern"], ["potion_infusion", "potion_calm"]],
		"lines": [
			"Euh, bonjour… Mes examens approchent, je n'arrive plus à respirer. Un(e) %s m'aiderait ?",
			"Ma chambre va déjà mieux ! Un(e) %s de plus pour mon bureau ?",
			"C'est la dernière ligne droite. Vous auriez un(e) %s pour me calmer ?"],
		"good": "Votre plante m'a sauvé la semaine, j'ai même dormi ! ",
		"poor": "J'ai un peu paniqué la dernière fois, je n'ai pas pu attendre… ",
		"gift": {"kind": "charm", "id": "theo_bell", "text": "Théo a réussi ses examens ! Il vous offre son grelot porte-bonheur (Atelier des pots)."},
	},
	"ysaline": {
		"who": "Ysaline, herboriste excentrique", "skin": Color(0.88, 0.76, 0.66), "shirt": Color(0.5, 0.62, 0.36), "hair_style": "long", "model": "customer_person_b",
		"model_tint": Color(0.7, 0.85, 0.55),
		"wants": [["moon_flower", "crystal_mushroom"], ["floating_fern", "glow_calathea"], ["spark_bud", "moon_flower"]],
		"lines": [
			"Hmm, ça sent la sève enchantée ici ! Il me faut un(e) %s pour une décoction lunaire.",
			"Ma décoction a fait pousser des champignons qui chantent ! Un(e) %s, vite !",
			"La pleine lune est pour ce soir. Un dernier ingrédient : un(e) %s."],
		"good": "Votre spécimen était d'une pureté rare, mes chaudrons s'en souviennent ! ",
		"poor": "Les étoiles n'étaient pas alignées la dernière fois, tant pis… ",
		"gift": {"kind": "charm", "id": "ysaline_quartz", "text": "Ysaline vous laisse son œil de quartz, un charme qui fait luire les feuilles (Atelier des pots)."},
	},
	"anselme": {
		"who": "Anselme, jardinier retraité", "skin": Color(0.9, 0.78, 0.7), "shirt": Color(0.55, 0.45, 0.32), "hair_style": "short", "model": "customer_person",
		"model_tint": Color(0.8, 0.7, 0.55),
		"wants": [["bonsai", "ficus_lyrata"], ["palm", "monstera"], ["boston_fern", "macrame"]],
		"lines": [
			"Bonjour jeune pousse ! J'ai cultivé pendant quarante ans. Montrez-moi votre plus beau %s.",
			"Pas mal, pas mal ! Voyons si votre %s tient la comparaison.",
			"Mes vieilles mains tremblent, mais j'ai encore la place pour un(e) %s."],
		"good": "La plante que vous m'avez donnée a fait des jaloux au club de jardinage ! ",
		"poor": "Je suis reparti bredouille, mais un jardinier ne perd jamais patience… ",
		"gift": {"kind": "plant", "id": "floating_fern", "text": "Anselme vous confie sa fougère flottante, héritée de sa grand-mère (dans l'inventaire)."},
	},
}


static func state_of(counter: Node, id: String) -> Dictionary:
	if not counter.regulars.has(id):
		counter.regulars[id] = {"chapter": 0, "last_day": -1, "quality": [], "gift": false}
	return counter.regulars[id]


## A regular who may come in today (each once a day, until their story ends).
static func due(counter: Node, day: int) -> String:
	var ids := CAST.keys()
	ids.shuffle()
	for id in ids:
		var s := state_of(counter, id)
		if int(s.chapter) < 3 and int(s.last_day) != day:
			return id
	return ""


## What they ask for this visit (something the shop sells).
static func request(id: String, chapter: int) -> String:
	var options: Array = CAST[id].wants[clampi(chapter, 0, 2)]
	return str(options[randi() % options.size()])


static func line(counter: Node, id: String, item_name: String) -> String:
	var s := state_of(counter, id)
	var chapter := int(s.chapter)
	var cast: Dictionary = CAST[id]
	var lead := ""
	if chapter > 0 and not (s.quality as Array).is_empty():
		var last := int(s.quality[-1])
		lead = TranslationServer.translate(str(cast.good)) if last == 2 else (TranslationServer.translate(str(cast.poor)) if last == 0 else "")
	return lead + TranslationServer.translate(str(cast.lines[clampi(chapter, 0, 2)])) % item_name


## The visit is over: served (quality 1-2) or not (0). Returns the gift text
## when the story ends.
static func finish_visit(counter: Node, id: String, day: int, quality: int) -> String:
	var s := state_of(counter, id)
	s.last_day = day
	(s.quality as Array).append(quality)
	s.chapter = int(s.chapter) + 1
	if int(s.chapter) < 3 or bool(s.gift):
		return ""
	s.gift = true
	var gift: Dictionary = CAST[id].gift
	if str(gift.kind) == "plant":
		var economy := counter.get_tree().get_first_node_in_group("economy")
		if economy:
			economy.stock[str(gift.id)] = economy.stock_of(str(gift.id)) + 1
			economy.stock_changed.emit()
	return TranslationServer.translate(str(gift.text))


## The one-of-a-kind pots and charms the regulars gave the shop.
static func gifts(counter: Node) -> Array:
	var out := []
	if counter == null:
		return out
	for id in CAST:
		if bool(state_of(counter, id).get("gift", false)) and str(CAST[id].gift.kind) != "plant":
			out.append(str(CAST[id].gift.id))
	return out

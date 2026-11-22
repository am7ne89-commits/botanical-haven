extends Node
class_name OwlPost
## The Enchanted Owl Post: urgent contracts from the town's botanical
## places (the Verrières district florist, the Lunar Tea Room, the Botanical
## Observatory, the Conservatory of Rare Plants...), all in the Urban Jungle
## + Magic Charm world. A new letter
## arrives every few minutes while none is waiting; the owl perched by the
## office window hoots and shows a letter in its beak. Clicking the owl
## opens the letter: a number of vials of one remedy, before the deadline,
## for a big gold payout, reputation and a trophy for the shop.
## Kept in save_game.json ("owl_post"): RoomSave writes get_state(); this
## node reads its part of the save itself when it starts.
## Created by economy_ui.

signal changed

const SAVE_PATH := "user://save_game.json"
## Seconds between letters (real time, while playing).
const LETTER_EVERY := Vector2(150.0, 260.0)
const TEMPLATES := [
	{"from": "Salon de Thé Lunaire", "text": "Le Salon de Thé Lunaire a besoin de %d Élixirs d'énergie pour sa nuit des infusions, avant le coucher du soleil.", "remedy": "energy", "count": 3, "reward": 620, "time": 480},
	{"from": "Fleuriste du Quartier des Verrières", "text": "La fleuriste du Quartier des Verrières demande %d Infusions apaisantes pour ses plantes stressées par le grand marché.", "remedy": "calm", "count": 2, "reward": 460, "time": 420},
	{"from": "Galerie des Terrariums", "text": "La Galerie des Terrariums commande %d Élixirs fluorescents pour sa nuit des terrariums lumineux.", "remedy": "fluo", "count": 2, "reward": 540, "time": 480},
	{"from": "Conservatoire des Plantes Rares", "text": "Le Conservatoire des Plantes Rares réclame %d Essences de racines magiques pour un vieux figuier centenaire.", "remedy": "roots", "count": 2, "reward": 520, "time": 450},
	{"from": "Théâtre des Lucioles", "text": "Le Théâtre des Lucioles veut %d Potions d'invisibilité pour son spectacle de jardin enchanté.", "remedy": "invis", "count": 3, "reward": 580, "time": 480},
	{"from": "Serres de la Vieille Gare", "text": "Les Serres de la Vieille Gare attendent %d Huiles végétales pour leurs brumisateurs en laiton grippés.", "remedy": "oil", "count": 2, "reward": 480, "time": 420},
	{"from": "Observatoire Botanique", "text": "L'Observatoire Botanique demande %d Baumes de lumière pour ses cultures de fleurs nocturnes.", "remedy": "light", "count": 2, "reward": 500, "time": 420},
]
## Trophies awarded with a completed contract (catalogue items).
const TROPHIES := ["trophy", "crystal_ball", "grandfather_clock", "raw_crystal"]

## The contract waiting or in progress: {} or {"template", "count", "reward",
## "left" (seconds), "read"}.
var contract := {}
var completed := 0
var _next_letter := 90.0
var _tick := 0.0
var economy: Node
var economy_ui: Control
var _layer: CanvasLayer


func _ready() -> void:
	add_to_group("owl_post")
	_load()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary and data.get("owl_post") is Dictionary:
		set_state(data.owl_post)


func get_state() -> Dictionary:
	return {"contract": contract.duplicate(), "completed": completed, "next_letter": _next_letter}


func set_state(state: Dictionary) -> void:
	contract = state.get("contract", {}) if state.get("contract") is Dictionary else {}
	completed = int(state.get("completed", 0))
	_next_letter = float(state.get("next_letter", 90.0))
	changed.emit()


func has_unread() -> bool:
	return not contract.is_empty() and not bool(contract.get("read", false))


## Once a second: the deadline runs, and a new letter comes when it's time.
func _process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	var dt := _tick
	_tick = 0.0
	if contract.is_empty():
		_next_letter -= dt
		if _next_letter <= 0.0:
			_new_letter()
		return
	contract.left = float(contract.left) - dt
	if float(contract.left) <= 0.0:
		_message(tr("Trop tard : le contrat de %s a expiré.") % tr(str(TEMPLATES[int(contract.template)].from)))
		contract = {}
		_next_letter = randf_range(LETTER_EVERY.x, LETTER_EVERY.y)
		changed.emit()


func _new_letter() -> void:
	var index := randi() % TEMPLATES.size()
	var template: Dictionary = TEMPLATES[index]
	var challenge := GameState.is_challenge()
	contract = {"template": index, "count": int(template.count) + (1 if challenge else 0), "reward": int(template.reward),
		"left": float(template.time) * (0.75 if challenge else 1.0), "read": false}
	Sfx.play("hoot")
	_message(tr("Hou hou ! Le hibou postal apporte une lettre urgente (bureau)."))
	changed.emit()


func _customers() -> Node:
	return get_tree().get_first_node_in_group("counter_customers")


func _remedy_name(id: String) -> String:
	var customers := _customers()
	return tr(str(customers.REMEDIES[id].name)) if customers and customers.REMEDIES.has(id) else id


## Delivers the vials if enough are ready.
func deliver() -> void:
	var customers := _customers()
	if contract.is_empty() or customers == null:
		return
	var template: Dictionary = TEMPLATES[int(contract.template)]
	var remedy: String = template.remedy
	var have := int(customers.prepared.get(remedy, 0))
	if have < int(contract.count):
		_message(tr("Il manque des fioles : %d / %d %s.") % [have, int(contract.count), _remedy_name(remedy)])
		return
	customers.prepared[remedy] = have - int(contract.count)
	if customers.has_method("sync_bottles"):
		customers.sync_bottles()
	var reward := int(contract.reward)
	if economy:
		economy.add_money(reward)
		economy.add_reputation(3 * (2 if GameState.is_challenge() else 1))
		var trophy: String = TROPHIES[completed % TROPHIES.size()]
		if not Catalog.get_item(trophy).is_empty():
			economy.stock[trophy] = int(economy.stock_of(trophy)) + 1
			economy.stock_changed.emit()
			_message(tr("Contrat honoré ! +%d $, réputation, et un trophée : %s (inventaire).") % [reward, tr(str(Catalog.get_item(trophy).name))])
	completed += 1
	Sfx.play("coin")
	Sfx.play("chord", -3.0)
	contract = {}
	_next_letter = randf_range(LETTER_EVERY.x, LETTER_EVERY.y)
	_close()
	changed.emit()


func decline() -> void:
	contract = {}
	_next_letter = randf_range(LETTER_EVERY.x, LETTER_EVERY.y)
	_close()
	changed.emit()


func _message(text: String) -> void:
	if economy_ui and economy_ui.has_method("show_message"):
		economy_ui.show_message(text)


# ----------------------------------------------------------------- letter --

## The owl was clicked: the letter (or "no mail").
func open_letter() -> void:
	Sfx.play("parchment")
	_close()
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.96, 0.9, 0.74)
	paper.set_corner_radius_all(8)
	paper.set_content_margin_all(22)
	paper.border_color = Color(0.6, 0.4, 0.2)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.4)
	paper.shadow_size = 14
	panel.add_theme_stylebox_override("panel", paper)
	panel.custom_minimum_size = Vector2(540, 0)
	_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.2, 0.1))
	box.add_child(title)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(500, 0)
	body.add_theme_color_override("font_color", Color(0.28, 0.18, 0.1))
	box.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	if contract.is_empty():
		title.text = tr("Hibou postal")
		var wait := int(maxf(_next_letter, 0.0))
		body.text = tr("Pas de courrier pour l'instant. Le prochain hibou arrivera dans environ %d min.") % maxi(1, int(ceil(wait / 60.0)))
	else:
		contract["read"] = true
		changed.emit()
		var template: Dictionary = TEMPLATES[int(contract.template)]
		var customers := _customers()
		var have := int(customers.prepared.get(template.remedy, 0)) if customers else 0
		var left := int(contract.left)
		var formula: String = customers._formula(template.remedy) if customers and customers.known.has(template.remedy) else "???"
		title.text = tr("Contrat urgent · %s") % tr(str(template.from))
		body.text = "%s\n\n%s : %s\n%s : %d / %d\n%s : %d $ + %s\n%s : %d:%02d" % [
			tr(str(template.text)) % int(contract.count),
			tr("Recette"), formula,
			tr("Fioles prêtes"), have, int(contract.count),
			tr("Récompense"), int(contract.reward), tr("un trophée"),
			tr("Temps restant"), left / 60, left % 60]
		var give := Button.new()
		give.text = tr("Livrer les fioles")
		give.focus_mode = Control.FOCUS_NONE
		give.disabled = have < int(contract.count)
		give.pressed.connect(deliver)
		row.add_child(give)
		var refuse := Button.new()
		refuse.text = tr("Refuser")
		refuse.focus_mode = Control.FOCUS_NONE
		refuse.pressed.connect(decline)
		row.add_child(refuse)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	row.add_child(close)
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	panel.position = (screen - panel.get_combined_minimum_size()) * 0.5


func _close() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null

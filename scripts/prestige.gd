extends Node
## Prestige (autoload): VIP visitors, botanical critics and prestige rewards.
## Every few days (VISIT_EVERY) a botanical critic or a famous collector
## walks in through the front door, looks round the shop for a moment,
## then gives a verdict: the plants' health and the decor's Harmony & Charm
## earn 1 to 5 prestige stars. Their review is framed behind the counter
## (honor_plaques.glb) and the stars light the crown of the prestige
## terrarium (prestige_terrarium.glb, Blender).
## Prestige tiers unlock rewards: VIP clients come more often (VipOrders),
## legendary seeds (a rare species put in the inventory) and famous
## collectors who buy a specimen at the end of their visit.
## Saved in the economy's state (prestige, reviews, tiers).

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const VISIT_EVERY := 3
const FIRST_DAY := 2
const VISIT_DELAY := 25.0
const INSPECT_TIME := 6.0

const GUESTS := [
	{"name": "Mme Verveine, critique du Journal Botanique", "kind": "critic", "shirt": Color(0.22, 0.32, 0.24), "hair": Color(0.75, 0.72, 0.7),
		"skin": Color(0.95, 0.84, 0.76), "hair_style": "bun"},
	{"name": "Pr. Lindqvist, collectionneur célèbre", "kind": "collector", "shirt": Color(0.42, 0.3, 0.18), "hair": Color(0.9, 0.88, 0.84),
		"skin": Color(0.96, 0.86, 0.8), "hair_style": "short"},
	{"name": "Comtesse de Rosebrume, collectionneuse", "kind": "collector", "shirt": Color(0.45, 0.16, 0.3), "hair": Color(0.2, 0.12, 0.1),
		"skin": Color(0.8, 0.62, 0.5), "hair_style": "long"},
	{"name": "M. Okafor, chroniqueur des jardins", "kind": "critic", "shirt": Color(0.14, 0.2, 0.36), "hair": Color(0.08, 0.06, 0.05),
		"skin": Color(0.48, 0.32, 0.22), "hair_style": "short"},
]
const VERDICTS := [
	"Il reste du travail, mais je sens un vrai potentiel ici.",
	"Une boutique honnête, quelques plantes fatiguées.",
	"Charmant ! Des plantes en forme et un vrai sens du décor.",
	"Remarquable. Chaque recoin respire la jungle urbaine.",
	"Un chef-d'œuvre vivant. J'en parlerai dans tout le pays.",
]
## Prestige tiers: stars needed -> reward.
const TIERS := [
	{"stars": 5, "name": "Boutique remarquée", "reward": "vip", "text": "Les clients VIP viennent plus souvent"},
	{"stars": 10, "name": "Adresse recommandée", "reward": "seed", "text": "Une graine légendaire"},
	{"stars": 18, "name": "Étoile de la ville", "reward": "collectors", "text": "Les collectionneurs célèbres achètent un spécimen"},
	{"stars": 28, "name": "Légende botanique", "reward": "seed", "text": "Une graine légendaire"},
]
const COLLECTOR_PURCHASE := 300

var _guest: Node3D
var _visiting := {}


func _ready() -> void:
	EventBus.day_started.connect(_on_day)


func _economy() -> Node:
	return get_tree().get_first_node_in_group("economy")


func stars() -> int:
	var economy := _economy()
	return int(economy.get("prestige")) if economy else 0


func reviews() -> Array:
	var economy := _economy()
	return economy.get("reviews") if economy else []


func tier_index() -> int:
	var at := -1
	for i in TIERS.size():
		if stars() >= int(TIERS[i].stars):
			at = i
	return at


func has_reward(reward: String) -> bool:
	for i in TIERS.size():
		if str(TIERS[i].reward) == reward and stars() >= int(TIERS[i].stars):
			return true
	return false


## VIP arrivals come this much sooner once the shop is noticed (VipOrders).
func vip_factor() -> float:
	return 0.6 if has_reward("vip") else 1.0


func _on_day(day: int, _event: Dictionary) -> void:
	var economy := _economy()
	if economy == null or day < FIRST_DAY:
		return
	var last := int(economy.get("critic_day"))
	if last > 0 and day - last < VISIT_EVERY:
		return
	economy.set("critic_day", day)
	get_tree().create_timer(VISIT_DELAY).timeout.connect(visit_now)


func _room() -> Node3D:
	var scene := get_tree().current_scene
	return scene.find_child("RoomBuilder", true, false) as Node3D if scene else null


## A critic or a collector walks in, looks round, then gives a verdict.
func visit_now() -> void:
	var room := _room()
	if room == null or is_instance_valid(_guest) or (room.get("door") as Dictionary).is_empty():
		return
	var info: Dictionary = GUESTS[randi() % GUESTS.size()].duplicate()
	_visiting = info
	var look := info.duplicate()
	look["role"] = "VIP"
	look["static"] = true
	look["model"] = "customer_vip"
	look["trousers"] = Color(0.15, 0.13, 0.12)
	_guest = StaticBody3D.new()
	_guest.set_script(VISITOR_SCRIPT)
	_guest.set("room_builder", room)
	_guest.setup(look, Vector3.ZERO)
	_guest.name = "Critic"
	get_tree().current_scene.add_child(_guest)
	_guest.set_marker("★")
	var door: Dictionary = room.door
	var centre := Vector3(float(room.x_min) + float(room.width) * 0.5, 0, float(room.z_min) + float(room.depth) * 0.5)
	_guest.global_position = door.outside
	_guest.set("_target", door.inside)
	_guest.set("_route", [centre] as Array[Vector3])
	_guest.state = _guest.State.WALK
	_toast(tr("Visite de prestige : %s entre dans la boutique") % tr(str(info.name)))
	var distance: float = Vector3(door.outside).distance_to(door.inside) + Vector3(door.inside).distance_to(centre)
	get_tree().create_timer(distance / float(_guest.walk_speed) + 0.5).timeout.connect(_inspect)


func _inspect() -> void:
	if not is_instance_valid(_guest):
		return
	_guest.state = _guest.State.WAIT
	_guest.set("_timer", INF)
	_guest.say(tr("Voyons voir ces plantes…"), 3.0)
	get_tree().create_timer(INSPECT_TIME).timeout.connect(_verdict)


## The plants' health and the room's harmony: 1 to 5 stars.
func score() -> int:
	var total := 0.0
	var count := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			total += float(RoomState.plant(node).get("health", 1.0))
			count += 1
	var health := total / count if count > 0 else 0.5
	return clampi(roundi(health * 2.5 + float(Harmony.score) / 100.0 * 2.5), 1, 5)


func _verdict() -> void:
	award(score(), _visiting)
	if is_instance_valid(_guest):
		var given := int(reviews()[-1].stars) if not reviews().is_empty() else 1
		_guest.set_expression("smile" if given >= 3 else "neutral")
		_guest.say(tr(str(VERDICTS[given - 1])), 4.5)
		get_tree().create_timer(4.5).timeout.connect(_leave)


## Records a review and its stars, then hands out the tiers reached.
func award(given: int, guest: Dictionary) -> void:
	var economy := _economy()
	if economy == null:
		return
	var before := tier_index()
	economy.set("prestige", stars() + given)
	var list: Array = reviews()
	list.append({"who": str(guest.get("name", "")), "stars": given, "day": int(economy.get("critic_day")), "text": VERDICTS[given - 1]})
	while list.size() > 8:
		list.pop_front()
	economy.set("reviews", list)
	Sfx.play("chime", -4.0, 1.1)
	_toast(tr("%s vous accorde %s : prestige %d") % [tr(str(guest.get("name", ""))), "★".repeat(given), stars()])
	if str(guest.get("kind", "")) == "collector" and has_reward("collectors"):
		economy.add_money(COLLECTOR_PURCHASE)
		_toast(tr("Le collectionneur achète un spécimen rare : +%d $") % COLLECTOR_PURCHASE)
	for i in range(before + 1, tier_index() + 1):
		_reach(i)
	get_tree().call_group("prestige_display", "refresh_prestige")


func _reach(i: int) -> void:
	var tier: Dictionary = TIERS[i]
	var economy := _economy()
	if str(tier.reward) == "seed" and economy:
		var rare := _legendary_seed()
		if rare != "":
			economy.stock[rare] = economy.stock_of(rare) + 1
			economy.stock_changed.emit()
			_toast(tr("Palier de prestige « %s » : graine légendaire de %s !") % [tr(str(tier.name)), tr(str(Catalog.get_item(rare).get("name", rare)))])
			return
	_toast(tr("Palier de prestige « %s » : %s") % [tr(str(tier.name)), tr(str(tier.text))])


## The priciest plant species the shop does not have in stock yet.
func _legendary_seed() -> String:
	var economy := _economy()
	var best := ""
	var best_price := -1
	for item in Catalog.items():
		if item.get("category", "") != "plant" or str(item.id) == "hybrid":
			continue
		if economy and economy.stock_of(str(item.id)) > 0:
			continue
		if int(item.get("price", 0)) > best_price:
			best = str(item.id)
			best_price = int(item.get("price", 0))
	return best


func _leave() -> void:
	if not is_instance_valid(_guest):
		return
	var room := _room()
	if room == null:
		_guest.queue_free()
		return
	var door: Dictionary = room.door
	_guest.set("_target", door.inside)
	_guest.set("_route", [door.outside] as Array[Vector3])
	_guest.state = _guest.State.WALK
	var guest := _guest
	_guest = null
	var distance: float = guest.global_position.distance_to(door.inside) + Vector3(door.inside).distance_to(door.outside)
	get_tree().create_timer(distance / float(guest.walk_speed) + 0.5).timeout.connect(guest.queue_free)


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

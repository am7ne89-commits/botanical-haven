extends Node3D
## Clients and contracts. Clients only come to the office (Bureau d'accueil):
## they walk in through the door, sit in the chair facing your desk and wait.
## Click them (or the desk) for the consultation: they explain their project,
## then the contract sheet lets you sign, negotiate (more money or one more
## day; they may refuse) or decline. A signed contract pays the materials
## budget at once and opens the client's room as a job site. Decorate it,
## then deliver from the zone bar: how well the room matches the contract
## decides the fee, the reputation and the review, which the EventManager
## hands out in the evening's summary. Contracts not delivered by their due
## day are lost (reputation -2, a bad review). No clients in sandbox mode.
## The cork job board in the office also pins a few offers each morning,
## which can be accepted straight from it. On a job site, as soon as the
## room meets every requirement, the client comes in person to inspect it
## and pays on the spot.
## A brass bell on the desk calls the next client at once; otherwise one
## comes every two minutes. Only one client is ever in the room.

signal order_changed
signal reviews_changed

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const BELL_SCRIPT := preload("res://scripts/objects/service_bell.gd")
## Clients in the room at once (walking in, seated or leaving).
const MAX_ACTIVE_VISITORS := 1
## Raise asked for with "Négocier le prix".
const PRICE_RAISE := 150
## Where the bell sits on the desk top (desk space).
const BELL_OFFSET := Vector3(0.55, 0.75, 0.2)

@export var controller: Node3D
@export var room_builder: Node3D
@export var economy: Node
@export var weather: Node
@export var style: Node
@export var room_save: Node
@export var dialogue: Control
@export var economy_ui: Control
@export var dialogues: Node
@export var contract_ui: Control
@export var event_manager: Node
@export var arrive_sound: AudioStream
@export var reward_sound: AudioStream
## Coins clinking when a client pays (the advance on signing).
@export var coin_sound: AudioStream
## Seconds between two clients at the desk.
@export var client_interval := Vector2(120.0, 120.0)

var visitor: Node3D
## Latest reviews, newest first: {"name", "stars", "text", "zone"}.
var reviews: Array = []
## Signed contracts still to deliver.
var contracts: Array = []
## The contract the client at the desk is proposing ({} when nobody is there).
var offer := {}
## Offers pinned on the job board today.
var board_offers: Array = []
## Offers pinned each morning.
const BOARD_SIZE := 3

var _spawn_timer := 6.0
var _player: AudioStreamPlayer
var _tracker: PanelContainer
var _tracker_label: Label
var _tracker_timer := 0.0
var _bell: StaticBody3D


func _ready() -> void:
	add_to_group("visitor_manager")
	EventBus.day_started.connect(_on_day_started)
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_build_tracker.call_deferred()
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(_code: String): _refresh_tracker.call_deferred())
	if room_save:
		room_save.zone_changed.connect(func(_z): _respawn_for_zone())
	if economy:
		economy.mode_changed.connect(_on_mode_changed)
	if contract_ui:
		contract_ui.signed.connect(_sign)
		contract_ui.declined.connect(_decline)
	EventBus.interaction.connect(_on_interaction)
	EventBus.object_placed.connect(_on_room_improved)
	EventBus.plant_cared.connect(func(_plant, _action): _on_room_improved(null))


func _on_mode_changed(sandbox: bool) -> void:
	if sandbox:
		_send_away()


# ------------------------------------------------------------------ state ----

func get_state() -> Dictionary:
	return {"contracts": contracts.duplicate(true), "reviews": reviews.duplicate(true), "board": board_offers.duplicate(true)}


func set_state(state: Dictionary) -> void:
	reviews = state.get("reviews", []) if state.get("reviews") is Array else []
	contracts = state.get("contracts", []) if state.get("contracts") is Array else []
	for contract in contracts:
		contract.erase("inspecting")
	board_offers = state.get("board", []) if state.get("board") is Array else []
	reviews_changed.emit()
	order_changed.emit()


func add_review(review: Dictionary) -> void:
	reviews.push_front(review)
	if reviews.size() > 12:
		reviews.resize(12)
	reviews_changed.emit()


func average_rating() -> float:
	if reviews.is_empty():
		return 0.0
	var total := 0.0
	for review in reviews:
		total += float(review.stars)
	return total / reviews.size()


## The signed contract to be delivered in this zone, or {}.
func contract_for_zone(zone_id: String) -> Dictionary:
	for contract in contracts:
		if contract.room == zone_id:
			return contract
	return {}


func _zone_role(zone_id: String) -> String:
	return str(room_save.zone_info(zone_id).get("role", "")) if room_save else ""


## Client rooms nobody has a contract on yet.
func _free_rooms() -> Array:
	var rooms := []
	if room_save == null:
		return rooms
	for zone_id in room_save.zone_order:
		if _zone_role(zone_id) == "client" and contract_for_zone(zone_id).is_empty():
			rooms.append(zone_id)
	return rooms


# ---------------------------------------------------------------- clients ----

func _process(delta: float) -> void:
	_tracker_timer -= delta
	if _tracker_timer <= 0.0:
		_tracker_timer = 0.5
		_refresh_tracker()
		_place_bell()
	if _why_no_client() != "":
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = randf_range(client_interval.x, client_interval.y)
		_spawn()


## Why no client can come in right now ("" when one can).
func _why_no_client() -> String:
	if economy and economy.sandbox:
		return "Pas de clients en mode bac à sable."
	if room_save == null or _zone_role(room_save.current_zone) != "office":
		return "Les clients ne viennent qu'au bureau d'accueil."
	if is_instance_valid(visitor) or _active_visitors() >= MAX_ACTIVE_VISITORS:
		return "Un client est déjà là."
	if contracts.size() >= OrderManager.MAX_CONTRACTS or _free_rooms().is_empty():
		return "Plus de chantier libre : livrez d'abord un contrat."
	if event_manager and not event_manager.is_open():
		return "La boutique est fermée."
	return ""


func _active_visitors() -> int:
	var count := 0
	for child in get_children():
		if child.get_script() == VISITOR_SCRIPT and not child.is_queued_for_deletion():
			count += 1
	return count


## The bell calls the next client right away.
func _ring_bell() -> void:
	var reason := _why_no_client()
	if reason != "":
		if economy_ui:
			economy_ui.show_message(reason)
		return
	_spawn_timer = randf_range(client_interval.x, client_interval.y)
	_spawn()


## Keeps the bell on the office desk (it follows the desk when moved).
func _place_bell() -> void:
	var desk := _desk() if room_save and _zone_role(room_save.current_zone) == "office" else null
	if desk == null:
		if is_instance_valid(_bell):
			_bell.visible = false
			_bell.process_mode = Node.PROCESS_MODE_DISABLED
		return
	if not is_instance_valid(_bell):
		_bell = StaticBody3D.new()
		_bell.set_script(BELL_SCRIPT)
		_bell.name = "ServiceBell"
		add_child(_bell)
	_bell.visible = true
	_bell.process_mode = Node.PROCESS_MODE_INHERIT
	_bell.global_transform = desk.global_transform * Transform3D(Basis(), BELL_OFFSET)


func _spawn() -> void:
	if room_builder == null:
		return
	var vip: bool = event_manager != null and event_manager.wants_vip()
	var person := {}
	if vip:
		var vips: Array = GameData.load_file("orders.json").get("vip_people", [])
		if not vips.is_empty():
			person = vips[randi() % vips.size()]
		event_manager.vip_arrived()
	if person.is_empty():
		var people := GameData.people()
		person = people[randi() % people.size()]
		vip = false
	offer = OrderManager.make_contract(person, _free_rooms(), vip)
	visitor = StaticBody3D.new()
	visitor.set_script(VISITOR_SCRIPT)
	visitor.room_builder = room_builder
	var door: Dictionary = room_builder.door
	var route: Array[Vector3] = []
	var spawn := Vector3(room_builder.x_max() + 1.2, 0, 0)
	if not door.is_empty():
		route.append(door.inside)
		spawn = door.outside
		room_builder.open_door()
	visitor.setup(_with_model(person), spawn, route)
	visitor.clicked.connect(_on_visitor_clicked)
	add_child(visitor)
	var seat := _client_seat()
	if seat:
		visitor.sit_at(seat)
	if arrive_sound:
		_play(arrive_sound)
	EventBus.visitor_arrived.emit(person)
	EventBus.contract_offered.emit(offer)
	if economy_ui:
		economy_ui.show_message(("★ %s (VIP) entre au bureau !" if vip else "%s entre au bureau.") % person.name)


## The chair facing the desk (the armchair closest to it).
func _client_seat() -> Node3D:
	var desk := _desk()
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("armchair.tscn"):
			var d: float = node.global_position.distance_to(desk.global_position) if desk else 0.0
			if d < best_d:
				best_d = d
				best = node
	return best


func _desk() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			return node
	return null


## The office desk gets an Interactable: clicking it starts the consultation.
func _hook_desk() -> void:
	var desk := _desk()
	if desk and Interactable.of(desk) == null and _zone_role(room_save.current_zone) == "office":
		var hook := Interactable.new()
		hook.action = "consult"
		hook.prompt = "Recevoir le client"
		desk.add_child(hook)


## A client in the room sees you add a plant or a piece of decor (or tend
## a plant): hearts over their head.
func _on_room_improved(_object) -> void:
	if not is_instance_valid(visitor):
		return
	var now := Time.get_ticks_msec()
	if now - int(visitor.get_meta("_cheered_at", -10000)) < 2500:
		return
	visitor.set_meta("_cheered_at", now)
	visitor.cheer()


func _on_interaction(_object: Node3D, action: String) -> void:
	if action == "ring_bell":
		_ring_bell()
		return
	if action != "consult":
		return
	if is_instance_valid(visitor) and not offer.is_empty():
		_on_visitor_clicked(visitor)
	elif economy_ui:
		economy_ui.show_message("Personne au bureau pour l'instant.")


func _on_visitor_clicked(_v: Node3D) -> void:
	if dialogues == null or offer.is_empty() or dialogues.is_open() or (contract_ui and contract_ui.is_open()):
		return
	var key := "consult_vip" if offer.get("vip", false) else "consult_intro"
	dialogues.tell_key(offer.person, key, _values(offer), _offer_choices())


## [Accepter] opens the contract sheet to sign, [Négocier] asks +150 $
## (once), [Refuser] sends the client away.
func _offer_choices() -> Array:
	var choices := [["Accepter le contrat", _show_contract]]
	if not offer.get("negotiated", false):
		choices.append([tr("Négocier le prix (+%d $)") % PRICE_RAISE, _negotiate])
	choices.append(["Refuser le client", _decline.bind(offer)])
	return choices


func _values(contract: Dictionary) -> Dictionary:
	return {
		"name": contract.person.get("name", ""),
		# "Salon client" -> "salon".
		"room": tr(room_save.zone_name(contract.room).replace(" client", "").to_lower()) if room_save else contract.room,
		"style": tr(contract.style), "text": tr(contract.text),
		"budget": contract.budget, "money": contract.money, "days": contract.days,
	}


func _show_contract() -> void:
	if contract_ui and not offer.is_empty():
		contract_ui.show_contract(offer, room_save.zone_name(offer.room) if room_save else offer.room)


func _negotiate() -> void:
	if offer.is_empty():
		return
	var reputation: int = economy.reputation if economy else 0
	var countered := OrderManager.negotiate(offer, "price", reputation, PRICE_RAISE)
	var agreed := not countered.is_empty()
	if agreed:
		offer = countered
	else:
		offer.negotiated = true
	if is_instance_valid(visitor):
		visitor.set_expression("smile" if agreed else "thinking")
	var lines := DialogueManager.lines_for("negotiate_yes" if agreed else "negotiate_no", {})
	lines.append(tr("Honoraires : %d $ à la livraison.") % int(offer.money))
	dialogues.tell(offer.person, lines, _offer_choices())


func _sign(contract: Dictionary) -> void:
	offer = {}
	_activate(contract)
	_dismiss("signed", "smile")


## Accepts an offer from the job board.
func accept_board_offer(contract: Dictionary) -> void:
	if contracts.size() >= OrderManager.MAX_CONTRACTS or not contract_for_zone(contract.room).is_empty():
		return
	board_offers.erase(contract)
	_activate(contract)
	get_tree().call_group("job_board", "refresh")


## A new morning: fresh offers on the board.
func _on_day_started(day_number: int, _event: Dictionary) -> void:
	if not board_offers.is_empty() and int(board_offers[0].get("posted_day", -1)) == day_number:
		return
	board_offers.clear()
	var people := GameData.people()
	var rooms := _free_rooms()
	if rooms.is_empty():
		rooms = _client_rooms()
	for i in BOARD_SIZE:
		var person: Dictionary = people[randi() % people.size()]
		var posted := OrderManager.make_contract(person, rooms)
		posted.posted_day = day_number
		board_offers.append(posted)
	get_tree().call_group("job_board", "refresh")


func _client_rooms() -> Array:
	var rooms := []
	if room_save:
		for zone_id in room_save.zone_order:
			if _zone_role(zone_id) == "client":
				rooms.append(zone_id)
	return rooms


## Signs a contract: due date, materials advance, the client's room opens.
func _activate(contract: Dictionary) -> void:
	var signed := contract.duplicate(true)
	var today: int = event_manager.day if event_manager else 1
	signed.signed_day = today
	signed.due_day = today + int(signed.days) - 1
	# Bernard's "fast paperwork" skill: the client gives one more day.
	var staff := get_tree().get_first_node_in_group("staff")
	if staff and staff.skill_active("manager_fast"):
		signed.due_day += 1
	contracts.append(signed)
	if economy:
		economy.add_money(int(signed.budget))
	if coin_sound:
		_play(coin_sound)
	if room_save:
		room_save.open_zone(signed.room)
	EventBus.contract_signed.emit(signed)
	order_changed.emit()
	if economy_ui:
		economy_ui.show_message(tr("Contrat signé : %s, à livrer au plus tard le jour %d. Acompte : +%d $") % [
			room_save.zone_name(signed.room) if room_save else signed.room, signed.due_day, signed.budget])
	if controller:
		controller.layout_changed.emit()


func _decline(_contract: Dictionary) -> void:
	offer = {}
	_dismiss("declined", "thinking")


## The client at the desk says a last word and leaves.
func _dismiss(line_key: String, expression: String) -> void:
	if is_instance_valid(visitor):
		visitor.set_expression(expression)
		visitor.set_marker("")
		var lines := DialogueManager.lines_for(line_key, {})
		if not lines.is_empty():
			visitor.say(lines[0], 3.0)
		visitor.leave(_exit_route())
	visitor = null


func _send_away() -> void:
	offer = {}
	if is_instance_valid(visitor):
		visitor.set_marker("")
		visitor.leave(_exit_route())
	visitor = null


## Out through the door when there is one.
func _exit_route() -> Array[Vector3]:
	var route: Array[Vector3] = []
	if room_builder and not room_builder.door.is_empty():
		route.append(room_builder.door.inside)
		route.append(room_builder.door.outside)
		room_builder.open_door.call_deferred()
	return route


# --------------------------------------------------------------- delivery ----

## Hands over the job site in this room. The client pays in the evening
## (EventManager).
func deliver(contract: Dictionary) -> Dictionary:
	var accuracy: float = OrderManager.evaluate(OrderManager.as_order(contract), get_tree(), weather, style).accuracy
	var today: int = event_manager.day if event_manager else 1
	var outcome := OrderManager.settle(OrderManager.as_order(contract), accuracy, today > int(contract.get("due_day", today)))
	# Paid on the spot (with the plant fair's bonus if it's on today).
	var bonus := float(event_manager.event.get("fee_bonus", 0.0)) if event_manager else 0.0
	# Inès's "persuasive selling" skill: clients pay 20 % more.
	var staff := get_tree().get_first_node_in_group("staff")
	if staff and staff.skill_active("seller_upsell"):
		bonus += 0.2
	outcome.money = roundi(float(outcome.money) * (1.0 + bonus))
	if economy:
		economy.add_money(int(outcome.money))
		EventBus.sale_made.emit(int(outcome.money))
		economy.add_reputation(int(outcome.reputation))
	if coin_sound:
		_play(coin_sound)
	add_review({"name": contract.person.get("name", "?"), "stars": outcome.stars, "text": outcome.text,
		"zone": room_save.zone_name(contract.room) if room_save else "", "order": true})
	contracts.erase(contract)
	EventBus.contract_delivered.emit(contract, outcome)
	EventBus.order_settled.emit(contract.person, outcome)
	if event_manager:
		event_manager.record_delivery(contract, outcome)
	if reward_sound and outcome.stars >= 4:
		_play(reward_sound)
	order_changed.emit()
	if controller:
		controller.layout_changed.emit()
	return outcome


## A contract whose due day has passed: the client gives up.
func fail(contract: Dictionary) -> void:
	contracts.erase(contract)
	if economy:
		economy.add_reputation(-2)
	add_review({"name": contract.person.get("name", "?"), "stars": 1, "order": true,
		"text": "Jamais livré… Je suis très déçu(e).", "zone": room_save.zone_name(contract.room) if room_save else ""})
	EventBus.contract_failed.emit(contract)
	order_changed.emit()


# ----------------------------------------------------------------- helpers ----

## The job site is complete: the client walks in, looks around, then pays.
func client_inspection(contract: Dictionary) -> void:
	if room_builder == null or room_save == null or contract.room != room_save.current_zone:
		return
	# One character at a time: wait for the room to be free.
	if _active_visitors() >= MAX_ACTIVE_VISITORS:
		get_tree().create_timer(3.0).timeout.connect(client_inspection.bind(contract))
		return
	var client := StaticBody3D.new()
	client.set_script(VISITOR_SCRIPT)
	client.room_builder = room_builder
	var center := Vector3(room_builder.x_min + room_builder.width * 0.5, 0, room_builder.z_min + room_builder.depth * 0.5)
	var route: Array[Vector3] = []
	var spawn := Vector3(room_builder.x_max() + 1.2, 0, center.z)
	if not room_builder.door.is_empty():
		route.append(room_builder.door.inside)
		spawn = room_builder.door.outside
		room_builder.open_door()
	route.append(center)
	client.setup(_with_model(contract.person), spawn, route)
	add_child(client)
	if arrive_sound:
		_play(arrive_sound)
	if economy_ui:
		economy_ui.show_message(tr("%s arrive pour inspecter le chantier !") % contract.person.get("name", ""))
	client.say("Oh ! Je viens voir ça tout de suite…", 3.0)
	get_tree().create_timer(9.0).timeout.connect(_finish_inspection.bind(client, contract))


func _finish_inspection(client, contract: Dictionary) -> void:
	if not is_instance_valid(client) or not contracts.has(contract):
		return
	var outcome := deliver(contract)
	var stars := int(outcome.stars)
	client.set_expression("smile" if stars >= 4 else ("thinking" if stars == 3 else "sad"))
	if stars >= 4:
		client.cheer(5)
	client.say("★".repeat(stars) + "☆".repeat(5 - stars) + "\n" + str(outcome.text) + "\n+%d $" % int(outcome.money), 5.0)
	if economy_ui:
		economy_ui.show_message(tr("%s a payé %d $ (%s)") % [contract.person.get("name", ""), int(outcome.money), OrderManager.percent(float(outcome.accuracy))])
	get_tree().create_timer(5.5).timeout.connect(_send_off.bind(client))


func _send_off(client) -> void:
	if is_instance_valid(client):
		client.leave(_exit_route())


func _respawn_for_zone() -> void:
	for contract in contracts:
		contract.erase("inspecting")
	# Clients belong to the room they were in, leaving ones included.
	for child in get_children():
		if child.get_script() == VISITOR_SCRIPT:
			child.queue_free()
	visitor = null
	offer = {}
	if dialogue:
		dialogue.close()
	if contract_ui:
		contract_ui.close()
	_spawn_timer = randf_range(4.0, 8.0)
	_hook_desk.call_deferred()


func _play(stream: AudioStream) -> void:
	_player.stream = stream
	_player.volume_db = -4.0 + GameSettings.effects_db()
	_player.play()


func _refresh_tracker() -> void:
	if _tracker == null:
		return
	if contracts.is_empty() or (economy and economy.sandbox) or room_save == null:
		_tracker.visible = false
		return
	var lines := []
	var here := contract_for_zone(room_save.current_zone)
	# Only inside a client's room: the clinic's HUD stays uncluttered.
	_tracker.visible = not here.is_empty()
	if here.is_empty():
		return
	if not here.is_empty():
		var result := OrderManager.evaluate(OrderManager.as_order(here), get_tree(), weather, style)
		lines.append(tr("Chantier de %s  ·  %s  ·  avant la fin du jour %d") % [here.person.name, OrderManager.percent(result.accuracy), int(here.due_day)])
		lines.append(tr("Style %s") % here.style)
		for line in result.lines:
			lines.append(("✓ " if line.done else "○ ") + line.label)
	else:
		lines.append(tr("Contrats en cours"))
		for contract in contracts:
			lines.append(tr("•  %s · %s · jour %d max") % [tr(str(contract.person.name)), tr(room_save.zone_name(contract.room)), int(contract.due_day)])
	_tracker_label.text = "\n".join(lines)


func _build_tracker() -> void:
	if economy_ui == null:
		return
	_tracker = PanelContainer.new()
	_tracker.visible = false
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tracker.position.y = 300
	_tracker_label = Label.new()
	_tracker_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	_tracker.add_child(_tracker_label)
	economy_ui.add_child(_tracker)


## Visitors get one of the two modelled customers (tinted to their clothes).
func _with_model(person: Dictionary) -> Dictionary:
	if person.has("model") or person.has("creature"):
		return person
	var dressed := person.duplicate()
	dressed["model"] = "customer_person" if randi() % 2 == 0 else "customer_person_b"
	return dressed

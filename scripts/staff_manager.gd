extends Control
## The shop's staff, in the office: Inès the seller stands at the end of
## the counter and Bernard the manager by the shelves. They idle in place
## (visitor.gd's waiting pose: breathing, blinking, glancing around).
##   Seller   hover her and she perks up and offers help; click her for the
##            quick-buy menu (seeds and fertilizer straight into the
##            inventory, at shop price, no waiting).
##   Manager  click him for the dashboard: money and today's projects,
##            reputation, reviews, and the staff (put the seller on duty or
##            on a break; on duty she costs SELLER_WAGE a day).
## Event-driven: hover is checked on mouse motion (at most 10 times a
## second), positions when the room or its furniture changes.

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const SELLER_WAGE := 40
const SELLER := {"model": "char_seller_nat", "name": "Inès", "role": "Vendeuse", "shirt": Color(0.42, 0.62, 0.48), "hair": Color(0.2, 0.12, 0.08),
	"skin": Color(0.84, 0.66, 0.52), "trousers": Color(0.25, 0.24, 0.28), "eyes": Color(0.25, 0.18, 0.1), "hair_style": "bun", "static": true}
const MANAGER := {"model": "char_director", "name": "Bernard", "role": "Manager", "shirt": Color(0.3, 0.36, 0.5), "hair": Color(0.55, 0.52, 0.5),
	"skin": Color(0.93, 0.8, 0.7), "trousers": Color(0.2, 0.2, 0.24), "eyes": Color(0.3, 0.35, 0.4), "hair_style": "short", "static": true}
## The apothecary herself (the player's witch), standing by the counter
## on its working side, next to Inès.
const OWNER := {"model": "char_shopkeeper", "name": "Apothicaire", "role": "Apothicaire", "shirt": Color(0.42, 0.24, 0.46),
	"hair": Color(0.46, 0.18, 0.12), "skin": Color(0.97, 0.82, 0.72), "static": true}
## The apothecary stands a clear metre from Inès's stool.
const OWNER_SPOT := Vector3(-0.8, 0, 0.72)
const MANAGER_DESK := "res://scenes/furniture/manager_desk.tscn"
## The director's glazed office against the back wall (replaces the lone desk).
const DIRECTOR_OFFICE := "res://scenes/furniture/director_office.tscn"
## A sale this big brings Bernard out to congratulate the sellers.
const BIG_SALE := 150
## Inès's stool on the counter's working side (+Z), facing the till.
const INES_SEAT := Vector3(0.3, 0, 0.62)
## Where a customer stands to be served: facing Inès, a clear step in front
## of her (never on top of her or of the apothecary). Marker "CustomerSpot"
## on the counter (CounterCustomers._service_spot); hers is "SellerSpot".
const CUSTOMER_SPOT := Vector3(0.3, 0, 1.5)
## The second customer waits 1.2 m behind the first.
const CUSTOMER_SPOT_2 := Vector3(0.3, 0, 2.7)
## A seated person's root sits this far below the seat (legs 0.7 m long).
const SEAT_DROP := -0.17
## Fair daily pay: paid more, morale rises; paid less, it drops.
const FAIR_WAGE := {"seller": 40, "manager": 50}
const STAFF_NAMES := {"seller": "Inès · vendeuse", "manager": "Bernard · manager"}
## Skills bought in the HR panel (they work while morale is 30 or more).
const SKILLS := [
	{"id": "seller_upsell", "who": "seller", "name": "Vente persuasive", "description": "Les clients paient 20 % plus cher.", "price": 300},
	{"id": "manager_fast", "who": "manager", "name": "Validation express", "description": "Chaque contrat signé donne un jour de plus.", "price": 350},
]
const BONUS_PRICE := 30
## Training: levels 1 to 5, each costs this much times the current level.
const LEVEL_MAX := 5
const TRAIN_PRICE := 120
## What each level brings (shown in the HR panel).
const LEVEL_PERKS := {
	"seller": ["Accueille chaque créature qui arrive au comptoir.",
		"Calme les VIP impatients : leur patience s'allonge.",
		"Arrose d'elle-même les plantes assoiffées de la pièce.",
		"Calme encore mieux les VIP.",
		"Arrose deux fois plus souvent."],
	"manager": ["Tient les comptes au bureau.",
		"Trie les ingrédients : extraits offerts chaque matin.",
		"Assiste au chaudron : parfois une fiole en double.",
		"Plus d'extraits triés chaque matin.",
		"Fioles en double plus souvent."],
}
const OUTFIT_PRICE := 80
## Outfits (a tint of their 3D model): [name, colour].
const OUTFITS := {
	"seller": [["Tenue d'herboriste", Color(1, 1, 1)], ["Cape émeraude", Color(0.62, 1.0, 0.7)], ["Robe de lune", Color(0.8, 0.75, 1.0)]],
	"manager": [["Armure de bureau", Color(1, 1, 1)], ["Tablier d'alchimiste", Color(1.0, 0.8, 0.6)], ["Tenue de mage", Color(0.72, 0.8, 1.0)]],
}
## Quick-buy shelf: everyday seeds.
const QUICK_SEEDS := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy"]

@export var controller: Node3D
@export var economy: Node
@export var room_save: Node
@export var room_builder: Node3D
@export var economy_ui: Control
@export var event_manager: Node
@export var visitors: Node
@export var online_shop: Node
@export var register_sound: AudioStream

## The seller is working (shown at the counter, paid every evening).
var seller_on_duty := true
var wages := {"seller": 40, "manager": 50}
## 0 to 100.
var morale := {"seller": 70.0, "manager": 70.0}
var skills := {}
## Training levels (1..5), outfits worn and outfits bought.
var levels := {"seller": 1, "manager": 1}
var outfit := {"seller": 0, "manager": 0}
var outfits_owned := {"seller": [0], "manager": [0]}
var _duty_timer := 0.0
## The manager's desk has been given in this save (placed or in the inventory).
var manager_desk_given := false
## The glazed office has been built in this save (the lone desk removed).
var office_given := false
## Bernard's routine: seconds to the next outing, and whether he is out.
var _routine := 50.0
var _director_out := false

var _seller: Node3D
var _manager: Node3D
var _owner: Node3D
var _hovered: Node3D
var _last_check := 0
var _quick: PanelContainer
var _quick_list: VBoxContainer
var _board: PanelContainer
var _board_text: Label
var _duty_button: Button
var _ding: AudioStreamPlayer
var _hr: PanelContainer
var _overview: Button
var _focus_light: OmniLight3D
var _hr_list: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group("staff")
	_build_quick()
	_build_board()
	_build_hr()
	_build_overview()
	EventBus.object_interacted.connect(_on_object_clicked)
	if room_save:
		room_save.zone_changed.connect(func(_z): _overview.visible = false)
	EventBus.interaction.connect(_on_desk_action)
	EventBus.sale_made.connect(_on_sale)
	_ding = AudioStreamPlayer.new()
	_ding.stream = register_sound
	add_child(_ding)
	if room_save:
		room_save.zone_changed.connect(func(_z): _place_staff.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _place_staff.call_deferred())
	EventBus.object_placed.connect(func(_o): _place_staff.call_deferred())
	EventBus.day_ended.connect(_on_day_ended)
	EventBus.day_started.connect(func(_d, _e): _morning_sort())
	_place_staff.call_deferred()


# ------------------------------------------------------- staff at work ----

## Every 10 seconds: Inès calms a waiting VIP (level 2+) and waters a
## thirsty plant of the room (level 3+, twice as often at 5).
func _process(delta: float) -> void:
	_director_routine(delta)
	_duty_timer -= delta
	if _duty_timer > 0.0:
		return
	_duty_timer = 10.0
	if not seller_on_duty or not is_instance_valid(_seller):
		return
	var level: int = levels.seller
	var vip := get_tree().current_scene.find_child("VipOrders", true, false) if get_tree().current_scene else null
	if level >= 2 and vip and vip.get("active") is Dictionary and not vip.active.is_empty():
		vip.active.left = int(vip.active.left) + (3 if level < 4 else 5)
	if level >= 3:
		var care := get_tree().current_scene.find_child("PlantCare", true, false) if get_tree().current_scene else null
		if care and care.has_method("plants"):
			var watered := 0
			for plant in care.plants():
				if watered >= (2 if level >= 5 else 1):
					break
				if is_instance_valid(plant) and float(RoomState.plant(plant).water) < 0.35:
					care.water(plant)
					watered += 1
			if watered > 0:
				_seller.say(tr("Je m'occupe de l'arrosage !"), 2.0)


## Inès greets a creature arriving at the counter (called by counter_customers).
func greet(who: String) -> void:
	if seller_on_duty and is_instance_valid(_seller):
		var lines := ["Bienvenue à Botanical Haven !", "Bonjour ! Installez-vous, on s'occupe de vous.", "Oh, quelle belle visite ! Bienvenue !"]
		_seller.say(tr(lines[randi() % lines.size()]), 2.5)
		Emotes.joy(_seller)


## Bernard's assistance at the cauldron: the chance of a bonus vial.
func bonus_brew() -> bool:
	var level: int = levels.manager
	if level < 3 or not is_instance_valid(_manager):
		return false
	return randf() < (0.12 if level < 5 else 0.22)


## Each morning Bernard sorts the ingredients: free extracts (level 2+).
func _morning_sort() -> void:
	var level: int = levels.manager
	if level < 2:
		return
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if customers == null:
		return
	var count := 1 if level < 4 else 2
	var kinds: Array = customers.EXTRACTS.keys()
	for i in count:
		var id: String = kinds[randi() % kinds.size()]
		customers.extracts[id] = int(customers.extracts.get(id, 0)) + 1
	if economy_ui:
		economy_ui.show_message(tr("Bernard a trié les ingrédients : +%d extrait(s)") % count)


func _train(who: String) -> void:
	var price: int = TRAIN_PRICE * int(levels[who])
	if int(levels[who]) >= LEVEL_MAX:
		return
	if economy and not economy.spend(price, tr("Pas assez d'argent pour cette formation")):
		return
	levels[who] = int(levels[who]) + 1
	morale[who] = minf(100.0, morale[who] + 10.0)
	var npc := _seller if who == "seller" else _manager
	if is_instance_valid(npc):
		Emotes.joy(npc)
	Sfx.play("chord", -6.0)
	if economy_ui:
		economy_ui.show_message(tr("%s passe au niveau %d !") % [tr(STAFF_NAMES[who]), levels[who]])
	_refresh_hr()
	if room_save:
		room_save.save_layout()


func _choose_outfit(who: String, index: int) -> void:
	var owned: Array = outfits_owned[who]
	if not owned.has(index):
		if economy and not economy.spend(OUTFIT_PRICE, tr("Pas assez d'argent pour cette tenue")):
			return
		owned.append(index)
	outfit[who] = index
	_dress(who)
	Sfx.play("sparkle", -8.0)
	_refresh_hr()
	if room_save:
		room_save.save_layout()


## Their 3D model takes the outfit's colour.
func _dress(who: String) -> void:
	var npc := _seller if who == "seller" else _manager
	if is_instance_valid(npc):
		var color: Color = OUTFITS[who][int(outfit[who])][1]
		ModelLibrary.tint_model(npc, color, 0.0, false)


func get_state() -> Dictionary:
	return {"seller_on_duty": seller_on_duty, "wages": wages.duplicate(), "morale": morale.duplicate(), "skills": skills.keys(), "manager_desk_given": manager_desk_given, "office_given": office_given,
		"levels": levels.duplicate(), "outfit": outfit.duplicate(), "outfits_owned": outfits_owned.duplicate(true)}


func set_state(state: Dictionary) -> void:
	seller_on_duty = bool(state.get("seller_on_duty", true))
	for who in ["seller", "manager"]:
		if state.get("wages") is Dictionary and state.wages.has(who):
			wages[who] = int(state.wages[who])
		if state.get("morale") is Dictionary and state.morale.has(who):
			morale[who] = clampf(float(state.morale[who]), 0.0, 100.0)
	manager_desk_given = bool(state.get("manager_desk_given", false))
	office_given = bool(state.get("office_given", false))
	skills.clear()
	for id in state.get("skills", []):
		skills[str(id)] = true
	for who in ["seller", "manager"]:
		if state.get("levels") is Dictionary and state.levels.has(who):
			levels[who] = clampi(int(state.levels[who]), 1, LEVEL_MAX)
		if state.get("outfit") is Dictionary and state.outfit.has(who):
			outfit[who] = clampi(int(state.outfit[who]), 0, OUTFITS[who].size() - 1)
		if state.get("outfits_owned") is Dictionary and state.outfits_owned.get(who) is Array:
			var owned: Array = []
			for k in state.outfits_owned[who]:
				owned.append(int(k))
			if not owned.has(0):
				owned.append(0)
			outfits_owned[who] = owned
	_place_staff.call_deferred()


# ------------------------------------------------------------ placement ----

func _in_office() -> bool:
	return room_save != null and str(room_save.zone_info(room_save.current_zone).get("role", "")) == "office"


func _find(scene_suffix: String) -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with(scene_suffix):
			return node
	return null


func _place_staff() -> void:
	var office := _in_office()
	var desk := _find("/desk.tscn") if office else null
	# The seller: at the right end of the counter, facing the room.
	if desk:
		_retail_props(desk)
	if desk and seller_on_duty:
		_seller = _ensure(_seller, SELLER)
		var marker := desk.get_node("InesSeatPos") as Node3D
		# Her stool's cushion is 0.51 m high.
		_seller.place_on_seat(Transform3D(marker.global_basis, marker.global_position + Vector3(0, 0.51, 0)),
			Transform3D(marker.global_basis, marker.global_position + Vector3(0, SEAT_DROP, 0)))
		_start_selling(_seller)
	else:
		_seller = _remove(_seller)
	# The apothecary: behind the counter, facing the room.
	if desk:
		_owner = _ensure(_owner, OWNER)
		var marker := desk.get_node("InesSeatPos") as Node3D
		# Facing the room (the opposite way from Inès at her till).
		_owner.global_transform = Transform3D(marker.global_basis.rotated(Vector3.UP, PI), desk.global_transform * OWNER_SPOT)
	else:
		_owner = _remove(_owner)
	if office:
		_ensure_office()
	var manager_desk := _desk_or_office() if office else null
	# The manager: in his armchair at his desk, working...
	if manager_desk and room_builder:
		if is_instance_valid(_manager) and not _manager.has_meta("_at_desk"):
			_manager = _remove(_manager)
		_manager = _ensure(_manager, MANAGER)
		var seat: Transform3D = manager_desk.seat_transform()
		# His armchair's seat is 0.5 m high.
		_manager.place_on_seat(Transform3D(seat.basis, seat.origin + Vector3(0, 0.5, 0)), Transform3D(seat.basis, seat.origin + Vector3(0, SEAT_DROP, 0)))
		_start_working(_manager)
	# ...or by the shelves (or the back corner) without one.
	elif office and room_builder:
		if is_instance_valid(_manager) and _manager.has_meta("_at_desk"):
			_manager = _remove(_manager)
		_manager = _ensure(_manager, MANAGER)
		var shelf := _find("shelf.tscn")
		var spot: Vector3
		if shelf:
			spot = shelf.global_position + shelf.global_basis.z * 0.75 + Vector3(0.45, 0, 0)
		else:
			spot = Vector3(room_builder.x_min + 0.8, 0, room_builder.z_min + 0.9)
		spot.y = 0
		_manager.global_position = spot
		_manager.rotation.y = PI * 0.25
	else:
		_manager = _remove(_manager)


## Bernard's workplace: the glazed office, else the old lone desk.
func _desk_or_office() -> Node3D:
	var office := _find("/director_office.tscn")
	return office if office else _find("manager_desk.tscn")


## The glazed office is built once against the back wall of the office
## room; the old lone desk in the middle of the room goes. Without room
## along the back wall, it waits in the inventory.
func _ensure_office() -> void:
	if office_given or controller == null or room_builder == null:
		return
	office_given = true
	manager_desk_given = true
	var old := _find("manager_desk.tscn")
	if old:
		old.remove_from_group("draggable")
		old.queue_free()
	if _find("/director_office.tscn") or (economy and economy.stock_of("director_office") > 0):
		return
	var room: Node3D = load(DIRECTOR_OFFICE).instantiate()
	room.set_meta("turns", 0)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	parent.add_child(room)
	var door: Vector3 = room_builder.door.get("inside", Vector3(INF, 0, INF))
	var counter := _find("/desk.tscn")
	var none: Array[Node3D] = []
	if old:
		none.append(old)
	var best := Vector3.INF
	var best_score := INF
	var depth := 2.6
	var x: float = room_builder.x_min + 1.7
	while x <= room_builder.x_max() - 1.7:
		var spot: Vector3 = controller._snap_floor_object(room, Vector3(x, 0, room_builder.z_min + depth * 0.5 + 0.02))
		var far_door := Vector2(spot.x - door.x, spot.z - door.z).length() > 2.4
		var far_counter := counter == null or Vector2(spot.x - counter.global_position.x, spot.z - counter.global_position.z).length() > 2.6
		if far_door and far_counter and controller._is_free(room, spot, none):
			# Towards a back corner, away from the middle of the shop.
			var score := -absf(spot.x - (room_builder.x_min + room_builder.x_max()) * 0.5)
			if score < best_score:
				best_score = score
				best = spot
		x += 0.5
	if best == Vector3.INF:
		room.queue_free()
		if economy:
			economy.stock["director_office"] = economy.stock_of("director_office") + 1
			economy.stock_changed.emit()
		return
	room.global_position = best
	controller.layout_changed.emit()
	EventBus.object_placed.emit(room)


## The manager's desk arrives once in the office, on a free spot near the
## back wall (away from the door); with no room, it waits in the inventory.
func _ensure_manager_desk() -> void:
	if manager_desk_given or controller == null or room_builder == null:
		return
	manager_desk_given = true
	if _find("manager_desk.tscn") or (economy and economy.stock_of("manager_desk") > 0):
		return
	var desk: Node3D = load(MANAGER_DESK).instantiate()
	desk.set_meta("turns", 0)
	var parent: Node = controller.furniture_parent if controller.furniture_parent else controller
	parent.add_child(desk)
	var door: Vector3 = room_builder.door.get("inside", Vector3(INF, 0, INF))
	var counter := _find("/desk.tscn")
	var best := Vector3.INF
	var best_score := INF
	var x: float = room_builder.x_min + 0.8
	while x <= room_builder.x_max() - 0.8:
		var z: float = room_builder.z_min + 0.7
		while z <= room_builder.z_max() - 0.7:
			var spot: Vector3 = controller._snap_floor_object(desk, Vector3(x, 0, z))
			var far_door := Vector2(spot.x - door.x, spot.z - door.z).length() > 1.6
			var far_counter := counter == null or Vector2(spot.x - counter.global_position.x, spot.z - counter.global_position.z).length() > 1.7
			if far_door and far_counter and controller._is_free(desk, spot, [] as Array[Node3D]):
				# Near the back wall first, then away from the middle of the floor.
				var score: float = (spot.z - room_builder.z_min) * 2.0 - absf(spot.x - (room_builder.x_min + room_builder.x_max()) * 0.5) * 0.3
				if score < best_score:
					best_score = score
					best = spot
			z += 0.5
		x += 0.5
	if best == Vector3.INF:
		desk.queue_free()
		if economy:
			economy.stock["manager_desk"] = economy.stock_of("manager_desk") + 1
			economy.stock_changed.emit()
		return
	desk.global_position = best
	controller.layout_changed.emit()
	EventBus.object_placed.emit(desk)


## Seated at the desk: types on the laptop, then picks up a contract sheet
## and reads it, over and over (one looping tween, nothing per frame).
func _start_working(npc: Node3D) -> void:
	if npc.has_meta("_at_desk"):
		return
	npc.set_meta("_at_desk", true)
	npc.set_meta("seat", "desk")
	_sit(npc)
	var arms: Array = npc.get("_arms")
	var head: Node3D = npc.get("_head")
	var paper := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.17, 0.003, 0.23)
	paper.mesh = sheet
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 0.96, 0.92)
	paper.material_override = white
	paper.position = Vector3(-0.05, -0.5, 0.05)
	paper.rotation.x = 1.2
	paper.visible = false
	arms[1].add_child(paper)
	var tween := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(head, "rotation:x", 0.25, 0.4)
	for i in 12:
		tween.tween_property(arms[0], "rotation:x", -1.0, 0.1)
		tween.parallel().tween_property(arms[1], "rotation:x", -1.12, 0.1)
		tween.tween_property(arms[0], "rotation:x", -1.12, 0.1)
		tween.parallel().tween_property(arms[1], "rotation:x", -1.0, 0.1)
	tween.tween_interval(0.6)
	tween.tween_callback(paper.show)
	tween.tween_property(arms[1], "rotation:x", -1.5, 0.45)
	tween.parallel().tween_property(arms[0], "rotation:x", -0.55, 0.45)
	tween.parallel().tween_property(head, "rotation:x", 0.4, 0.45)
	tween.tween_interval(2.8)
	tween.tween_property(arms[1], "rotation:x", -1.05, 0.4)
	tween.parallel().tween_property(head, "rotation:x", 0.15, 0.4)
	tween.tween_callback(paper.hide)
	tween.tween_interval(0.8)


## The sitting pose (sit_working): legs forward, the idle loop no longer
## touches the arms, so a looping tween can animate them.
func _sit(npc: Node3D) -> void:
	npc.state = npc.State.SIT
	npc.set("_stay", true)
	npc.set("_timer", INF)
	for leg in npc.get("_legs"):
		leg.rotation.x = -1.45


## Inès on her stool: taps the till now and then, glances at the seed stand.
func _start_selling(npc: Node3D) -> void:
	if npc.has_meta("_seated"):
		return
	npc.set_meta("_seated", true)
	npc.set_meta("seat", "stool")
	_sit(npc)
	var arms: Array = npc.get("_arms")
	var head: Node3D = npc.get("_head")
	for arm in arms:
		arm.rotation.x = -0.5
	var tween := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_interval(2.5)
	tween.tween_property(arms[0], "rotation:x", -1.15, 0.35)
	for i in 3:
		tween.tween_property(arms[0], "rotation:x", -1.05, 0.12)
		tween.tween_property(arms[0], "rotation:x", -1.15, 0.12)
	tween.tween_property(arms[0], "rotation:x", -0.5, 0.35)
	tween.tween_interval(2.0)
	tween.tween_property(head, "rotation:x", 0.3, 0.4)
	tween.tween_interval(1.4)
	tween.tween_property(head, "rotation:x", 0.1, 0.4)


## The seller's counter: a modern till, a seed-packet stand and two small
## welcome plants, added once on the counter (pure decoration).
func _retail_props(desk: Node3D) -> void:
	if desk.has_node("RetailProps"):
		return
	var props := Node3D.new()
	props.name = "RetailProps"
	desk.add_child(props)
	_varnish(desk)
	# Inès's seat, as a marker the staff code lines her up on.
	var marker := Marker3D.new()
	marker.name = "InesSeatPos"
	marker.transform = Transform3D(Basis(Vector3.UP, PI), INES_SEAT)
	desk.add_child(marker)
	var seller_spot := Marker3D.new()
	seller_spot.name = "SellerSpot"
	seller_spot.transform = marker.transform
	desk.add_child(seller_spot)
	var customer_spot := Marker3D.new()
	customer_spot.name = "CustomerSpot"
	customer_spot.transform = Transform3D(Basis(), CUSTOMER_SPOT)
	desk.add_child(customer_spot)
	# The named anchors, each in its own place (never on top of another):
	# Inès at the till, the first and second customer in front, 1.2 m apart.
	for entry in [["SellerCounterSpot", seller_spot.transform], ["CustomerCounterSpot_1", Transform3D(Basis(), CUSTOMER_SPOT)],
			["CustomerCounterSpot_2", Transform3D(Basis(), CUSTOMER_SPOT_2)]]:
		var anchor := Marker3D.new()
		anchor.name = entry[0]
		anchor.transform = entry[1]
		desk.add_child(anchor)
	# Her stool: a chrome post on a round base and a cushioned seat.
	var chrome := _prop_mat(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	var cushion := _prop_mat(Color(0.32, 0.5, 0.4), 0.5, 0.0)
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.18
	disc.bottom_radius = 0.2
	disc.height = 0.03
	base.mesh = disc
	base.material_override = chrome
	base.position = INES_SEAT + Vector3(0, 0.015, 0)
	props.add_child(base)
	var post := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.025
	rod.bottom_radius = 0.025
	rod.height = 0.44
	post.mesh = rod
	post.material_override = chrome
	post.position = INES_SEAT + Vector3(0, 0.24, 0)
	props.add_child(post)
	var seat := MeshInstance3D.new()
	var pad := CylinderMesh.new()
	pad.top_radius = 0.19
	pad.bottom_radius = 0.17
	pad.height = 0.06
	seat.mesh = pad
	seat.material_override = cushion
	seat.position = INES_SEAT + Vector3(0, 0.48, 0)
	props.add_child(seat)
	var dark := _prop_mat(Color(0.14, 0.15, 0.16), 0.35, 0.6)
	var white := _prop_mat(Color(0.94, 0.94, 0.92), 0.25, 0.0)
	var wood := _prop_mat(Color(0.55, 0.38, 0.24), 0.4, 0.0)
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.25, 0.45, 0.4)
	screen.emission_enabled = true
	screen.emission = Color(0.5, 0.95, 0.8)
	screen.emission_energy_multiplier = 1.1
	# A vintage brass cash register: drawer, sloped key bed facing Inès,
	# a "BH" sale flag on top and a crank on the side.
	var brass := _prop_mat(Color(0.86, 0.66, 0.32), 0.3, 0.9)
	var brass_dark := _prop_mat(Color(0.6, 0.44, 0.2), 0.35, 0.9)
	_prop_box(props, Vector3(0.28, 0.06, 0.22), Vector3(0.45, 0.78, -0.13), wood)
	_prop_box(props, Vector3(0.26, 0.13, 0.15), Vector3(0.45, 0.875, -0.16), brass)
	var keys := _prop_box(props, Vector3(0.26, 0.012, 0.11), Vector3(0.45, 0.86, -0.04), brass_dark)
	keys.rotation.x = 0.45
	for row in 3:
		for k in 5:
			var key := _prop_box(props, Vector3(0.02, 0.012, 0.02), Vector3(0.37 + k * 0.04, 0.852 + row * 0.014, -0.075 + row * 0.03), white)
			key.rotation.x = 0.45
	var flag := _prop_box(props, Vector3(0.14, 0.06, 0.01), Vector3(0.45, 0.975, -0.2), white)
	flag.rotation.x = -0.15
	_prop_box(props, Vector3(0.02, 0.06, 0.02), Vector3(0.6, 0.88, -0.14), brass_dark)
	_prop_box(props, Vector3(0.06, 0.015, 0.015), Vector3(0.62, 0.91, -0.14), brass_dark)
	# Brass balance scale.
	_prop_box(props, Vector3(0.12, 0.015, 0.08), Vector3(0.12, 0.757, 0.3), brass_dark)
	_prop_box(props, Vector3(0.012, 0.18, 0.012), Vector3(0.12, 0.85, 0.3), brass)
	_prop_box(props, Vector3(0.24, 0.008, 0.01), Vector3(0.12, 0.94, 0.3), brass)
	for side in [-1, 1]:
		_prop_box(props, Vector3(0.003, 0.08, 0.003), Vector3(0.12 + side * 0.11, 0.9, 0.3), brass)
		var pan := MeshInstance3D.new()
		var dish := CylinderMesh.new()
		dish.top_radius = 0.045
		dish.bottom_radius = 0.03
		dish.height = 0.012
		pan.mesh = dish
		pan.material_override = brass
		pan.position = Vector3(0.12 + side * 0.11, 0.86, 0.3)
		props.add_child(pan)
	# Three glowing vials on the back corner.
	var vial_colors := [Color(0.61, 0.69, 0.57), Color(0.72, 0.64, 0.81), Color(0.95, 0.78, 0.38)]
	for i in vial_colors.size():
		var liquid := _prop_mat(vial_colors[i], 0.15, 0.0)
		liquid.emission_enabled = true
		liquid.emission = vial_colors[i]
		liquid.emission_energy_multiplier = 1.0
		var vial := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.016
		tube.bottom_radius = 0.022
		tube.height = 0.08
		vial.mesh = tube
		vial.material_override = liquid
		vial.position = Vector3(0.62 + i * 0.035, 0.79, -0.27)
		props.add_child(vial)
	props.add_child(MagicSparkles.make(Vector3(0.14, 0.12, 0.06), Vector3(0.66, 0.88, -0.27), 4))
	# Seed stand: a little stepped wooden rack of colourful packets.
	var packet_colors := [Color(0.95, 0.6, 0.45), Color(0.6, 0.8, 0.5), Color(0.98, 0.85, 0.4), Color(0.7, 0.6, 0.9), Color(0.5, 0.75, 0.9), Color(0.95, 0.55, 0.7)]
	for row in 2:
		_prop_box(props, Vector3(0.24, 0.02, 0.07), Vector3(-0.58, 0.76 + row * 0.07, -0.26 + row * 0.07), wood)
		for i in 3:
			var packet := _prop_box(props, Vector3(0.06, 0.09, 0.006), Vector3(-0.66 + i * 0.075, 0.82 + row * 0.07, -0.25 + row * 0.07),
				_prop_mat(packet_colors[row * 3 + i], 0.6, 0.0))
			packet.rotation.x = -0.25
	_prop_box(props, Vector3(0.24, 0.16, 0.02), Vector3(-0.58, 0.83, -0.31), wood)
	# Two welcome succulents in white pots.
	for at in [Vector3(-0.68, 0.75, 0.3)]:
		var pot := MeshInstance3D.new()
		var pot_mesh := CylinderMesh.new()
		pot_mesh.top_radius = 0.05
		pot_mesh.bottom_radius = 0.038
		pot_mesh.height = 0.08
		pot_mesh.radial_segments = 14
		pot.mesh = pot_mesh
		pot.material_override = white
		pot.position = at + Vector3(0, 0.04, 0)
		props.add_child(pot)
		var leaf := _prop_mat(Color(0.42, 0.62, 0.42), 0.35, 0.0)
		for j in 6:
			var rosette := MeshInstance3D.new()
			var blade := SphereMesh.new()
			blade.radius = 0.025
			blade.height = 0.05
			blade.radial_segments = 8
			blade.rings = 4
			rosette.mesh = blade
			rosette.material_override = leaf
			var angle := j * TAU / 6.0
			rosette.position = at + Vector3(cos(angle) * 0.03, 0.095 + (j % 2) * 0.012, sin(angle) * 0.03)
			rosette.scale = Vector3(0.8, 1.5, 0.8)
			props.add_child(rosette)


## Varnished wood: soft, warm reflections on the counter's own materials.
func _varnish(furniture: Node3D) -> void:
	for mesh in furniture.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() is Node3D and mesh.get_parent().name == "RetailProps":
			continue
		var source: Material = mesh.material_override
		if source == null and mesh.mesh and mesh.mesh.get_surface_count() > 0:
			source = mesh.get_active_material(0)
		if not source is StandardMaterial3D or source.emission_enabled or source.metallic > 0.5:
			continue
		var material: StandardMaterial3D = source.duplicate()
		# Dark varnished wood ("Mystic Cottage") for anything wooden.
		var tone := material.albedo_color
		if tone.r > tone.b * 1.15:
			material.albedo_color = tone.darkened(0.42)
		material.roughness = minf(material.roughness, 0.34)
		material.metallic_specular = 0.65
		mesh.material_override = material


func _prop_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _prop_box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


# ----------------------------------------------------------- camera focus ----

## A click on the manager's desk frames his corner (and lights his lamp);
## a click on the counter frames the sales area.
func _on_object_clicked(object: Node) -> void:
	if not object is Node3D:
		return
	if object.scene_file_path.ends_with("manager_desk.tscn") or object.scene_file_path.ends_with("/director_office.tscn"):
		_focus("manager", object)
	elif object.scene_file_path.ends_with("/desk.tscn"):
		_focus("sales", object)


## The laptop opens the HR panel once the camera is on the manager's corner
## (the first click only brings the camera in).
func _on_desk_action(_object: Node3D, action: String) -> void:
	if action != "manager_computer":
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or str(camera.get("focus")) == "manager":
		open_hr()


func _focus(spot: String, furniture: Node3D) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not camera.has_method("focus_on") or camera.get("focus") == spot:
		return
	var point := furniture.global_position + Vector3(0, 0.75, 0)
	if spot == "manager":
		if furniture.get("lamp_on") == false and furniture.has_method("interact_lamp"):
			furniture.interact_lamp()
		_warm_light(furniture.global_position + furniture.global_basis.z * 0.9 + Vector3(0, 1.6, 0))
		camera.focus_on(spot, point, 3.4)
	else:
		_warm_light(furniture.global_position + furniture.global_basis.z * 1.1 + Vector3(0, 1.7, 0))
		camera.focus_on(spot, point + furniture.global_basis.z * 0.3, 3.6)
	_overview.visible = true


## A soft warm light over the framed corner while the camera is close.
func _warm_light(at: Vector3) -> void:
	if not is_instance_valid(_focus_light):
		_focus_light = OmniLight3D.new()
		_focus_light.light_color = Color(1.0, 0.8, 0.58)
		_focus_light.omni_range = 3.2
		_focus_light.omni_attenuation = 1.2
		_focus_light.shadow_enabled = false
		var parent: Node = get_tree().current_scene if get_tree().current_scene else self
		parent.add_child(_focus_light)
	_focus_light.global_position = at
	_focus_light.light_energy = 0.0
	_focus_light.visible = true
	_focus_light.create_tween().tween_property(_focus_light, "light_energy", 0.7, 0.9)


func _show_overview() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("reset_view"):
		camera.reset_view()
	_overview.visible = false
	if is_instance_valid(_focus_light):
		var light := _focus_light
		var fade := light.create_tween()
		fade.tween_property(light, "light_energy", 0.0, 0.6)
		fade.tween_callback(func(): light.visible = false)


func _build_overview() -> void:
	_overview = Button.new()
	_overview.text = "Vue d'ensemble"
	_overview.visible = false
	_overview.focus_mode = Control.FOCUS_NONE
	_overview.anchor_left = 0.5
	_overview.anchor_right = 0.5
	_overview.offset_left = -90
	_overview.offset_right = 90
	_overview.offset_top = 140
	_overview.offset_bottom = 174
	_overview.pressed.connect(_show_overview)
	# A floating HUD badge: hidden while a window is open (UIManager).
	_overview.add_to_group("hud_floating")
	add_child(_overview)


func _ensure(npc: Node3D, info: Dictionary) -> Node3D:
	if is_instance_valid(npc):
		return npc
	npc = StaticBody3D.new()
	npc.set_script(VISITOR_SCRIPT)
	npc.room_builder = room_builder
	npc.setup(info, Vector3.ZERO)
	npc.name = str(info.role)
	npc.clicked.connect(_on_staff_clicked)
	# Their faces react to the shop's moments (CharacterLook.react).
	npc.add_to_group("expressive")
	var parent: Node = get_tree().current_scene if get_tree().current_scene else self
	parent.add_child(npc)
	npc.set_marker("")
	var who := "seller" if info.get("role", "") == "Vendeuse" else "manager"
	if info.get("role", "") != "Apothicaire" and int(outfit[who]) > 0:
		var color: Color = OUTFITS[who][int(outfit[who])][1]
		ModelLibrary.tint_model(npc, color, 0.0, false)
	return npc


## Bernard leaves his desk to stand beside the counter during a creature
## consultation (in the cinematic shot), then goes back.
var _consult_from: Transform3D
var _consulting := false


func join_consultation(counter_spot: Vector3, customer_at: Vector3) -> void:
	if not is_instance_valid(_manager) or _consulting:
		return
	_consulting = true
	_consult_from = _manager.global_transform
	var side := (counter_spot - customer_at)
	side.y = 0
	var across := Vector3.UP.cross(side.normalized()) if side.length() > 0.01 else Vector3.RIGHT
	# On the side of the counter the camera sees.
	var camera := get_viewport().get_camera_3d()
	var at := counter_spot + across * 0.75 + side.normalized() * 0.2
	var other := counter_spot - across * 0.75 + side.normalized() * 0.2
	if camera and camera.global_position.distance_to(other) < camera.global_position.distance_to(at):
		at = other
	at.y = 0.0
	_manager.global_position = at
	var to := counter_spot - at
	_manager.rotation.y = atan2(to.x, to.z)
	ModelLibrary.play(_manager, "idle")
	_manager.set_expression("thinking")


func leave_consultation() -> void:
	if not _consulting:
		return
	_consulting = false
	if is_instance_valid(_manager):
		_manager.global_transform = _consult_from
		ModelLibrary.play(_manager, "sit" if _manager.has_meta("_at_desk") else "idle")
		_manager.set_expression("smile")


func _remove(npc: Node3D) -> Node3D:
	if is_instance_valid(npc):
		npc.queue_free()
	return null


# ----------------------------------------------------------- interaction ----

## The seller notices the cursor resting on her.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion or not is_instance_valid(_seller):
		return
	var now := Time.get_ticks_msec()
	if now - _last_check < 100:
		return
	_last_check = now
	var under: Node = null
	if controller and controller.has_method("_interactive_under"):
		under = controller._interactive_under(event.position)
	if under == _seller and _hovered != _seller:
		_seller.set_expression("smile")
		_seller.wave()
		_seller.say("Bonjour ! Des graines ou de l'engrais ?", 2.5)
	_hovered = under as Node3D


func _on_staff_clicked(npc: Node3D) -> void:
	if npc == _seller:
		var counter := _find("/desk.tscn")
		if counter:
			_focus("sales", counter)
		_seller.set_expression("smile")
		_seller.wave()
		if register_sound:
			_ding.volume_db = -10.0 + GameSettings.effects_db()
			_ding.play()
		open_quick_buy()
	elif npc == _owner:
		_owner.set_expression("smile")
		_owner.wave()
	elif npc == _manager:
		var desk := _desk_or_office()
		if desk:
			_focus("manager", desk)
		_manager.set_expression("smile")
		_manager.say("Voici le bilan de la boutique.", 2.0)
		open_dashboard()


## Evening payroll: each one on duty is paid; morale follows the pay.
func _on_day_ended(_day: int, _summary: Dictionary) -> void:
	var paid := payroll()
	if paid > 0 and economy and not economy.sandbox:
		economy.add_money(-paid)
		if economy_ui:
			economy_ui.show_message(tr("Salaires du personnel : -%d $") % paid)
	for who in ["seller", "manager"]:
		if who == "seller" and not seller_on_duty:
			morale[who] = minf(100.0, morale[who] + 5.0)
			continue
		morale[who] = clampf(morale[who] + (wages[who] - FAIR_WAGE[who]) * 0.4 - 2.0, 0.0, 100.0)
		if morale[who] < 30.0 and economy_ui:
			economy_ui.show_message(tr("%s est démotivé(e) : ses compétences ne marchent plus.") % tr(STAFF_NAMES[who]))


## Today's wages for the staff on duty.
func payroll() -> int:
	return (int(wages.seller) if seller_on_duty else 0) + int(wages.manager)


func skill_active(id: String) -> bool:
	if not skills.has(id):
		return false
	for skill in SKILLS:
		if skill.id == id:
			if skill.who == "seller" and not seller_on_duty:
				return false
			return morale[skill.who] >= 30.0
	return false


# ------------------------------------------------------------- HR panel ----

func open_hr() -> void:
	_quick.visible = false
	_board.visible = false
	_refresh_hr()
	_hr.visible = true
	if is_instance_valid(_manager):
		_manager.say("Voyons le planning de l'équipe.", 2.0)


func _refresh_hr() -> void:
	for child in _hr_list.get_children():
		child.queue_free()
	for who in ["seller", "manager"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var title := Label.new()
		var duty := "" if who == "manager" or seller_on_duty else " · " + tr("en pause")
		title.text = tr(STAFF_NAMES[who]) + duty
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
		box.add_child(title)
		var mood_row := HBoxContainer.new()
		var mood_label := Label.new()
		mood_label.text = tr("Moral") + " %d %%" % roundi(morale[who])
		mood_label.custom_minimum_size = Vector2(110, 0)
		mood_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		mood_row.add_child(mood_label)
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = morale[who]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.modulate = Color(0.55, 0.85, 0.5) if morale[who] >= 60 else (Color(0.95, 0.75, 0.35) if morale[who] >= 30 else Color(0.9, 0.4, 0.35))
		mood_row.add_child(bar)
		var bonus := Button.new()
		bonus.text = tr("Prime %d $ (+15 moral)") % BONUS_PRICE
		bonus.focus_mode = Control.FOCUS_NONE
		bonus.disabled = morale[who] >= 100.0
		bonus.pressed.connect(_give_bonus.bind(who))
		mood_row.add_child(bonus)
		box.add_child(mood_row)
		var wage_row := HBoxContainer.new()
		var wage_label := Label.new()
		wage_label.text = tr("Salaire") + " %d $ / %s" % [wages[who], tr("jour")]
		wage_label.custom_minimum_size = Vector2(150, 0)
		wage_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		wage_row.add_child(wage_label)
		var slider := HSlider.new()
		slider.min_value = 20
		slider.max_value = 120
		slider.step = 5
		slider.value = wages[who]
		slider.focus_mode = Control.FOCUS_NONE
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(_set_wage.bind(who, wage_label))
		wage_row.add_child(slider)
		box.add_child(wage_row)
		# Training level and what it brings.
		var level_row := HBoxContainer.new()
		var level_text := Label.new()
		var perks: Array = LEVEL_PERKS[who]
		var next_perk := tr("Prochain niveau : %s") % tr(perks[int(levels[who])]) if int(levels[who]) < LEVEL_MAX else tr("Tous les talents sont maîtrisés.")
		level_text.text = tr("Niveau %d / %d") % [levels[who], LEVEL_MAX] + " · " + next_perk
		level_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		level_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level_text.add_theme_font_size_override("font_size", 13)
		level_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
		level_row.add_child(level_text)
		var train := Button.new()
		train.focus_mode = Control.FOCUS_NONE
		train.custom_minimum_size = Vector2(130, 30)
		if int(levels[who]) >= LEVEL_MAX:
			train.text = tr("Niveau max")
			train.disabled = true
		else:
			train.text = tr("Former · %d $") % (TRAIN_PRICE * int(levels[who]))
			train.pressed.connect(_train.bind(who))
		level_row.add_child(train)
		box.add_child(level_row)
		# Outfits.
		var outfit_row := HBoxContainer.new()
		outfit_row.add_theme_constant_override("separation", 6)
		for k in OUTFITS[who].size():
			var wear := Button.new()
			wear.focus_mode = Control.FOCUS_NONE
			var owned: bool = (outfits_owned[who] as Array).has(k)
			wear.text = tr(str(OUTFITS[who][k][0])) + ("" if owned else " · %d $" % OUTFIT_PRICE)
			wear.disabled = int(outfit[who]) == k
			wear.pressed.connect(_choose_outfit.bind(who, k))
			outfit_row.add_child(wear)
		box.add_child(outfit_row)
		for skill in SKILLS:
			if skill.who != who:
				continue
			var skill_row := HBoxContainer.new()
			var text := Label.new()
			text.text = "%s · %s" % [tr(skill.name), tr(skill.description)]
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			text.add_theme_font_size_override("font_size", 13)
			text.add_theme_color_override("font_color", Color(0.45, 0.38, 0.3))
			skill_row.add_child(text)
			var unlock := Button.new()
			unlock.focus_mode = Control.FOCUS_NONE
			unlock.custom_minimum_size = Vector2(130, 30)
			if skills.has(skill.id):
				unlock.text = tr("Acquise") if skill_active(skill.id) else tr("En veille")
				unlock.disabled = true
			else:
				unlock.text = tr("Débloquer · %d $") % int(skill.price)
				unlock.pressed.connect(_unlock_skill.bind(skill))
			skill_row.add_child(unlock)
			box.add_child(skill_row)
		box.add_child(HSeparator.new())
		_hr_list.add_child(box)
	var total := Label.new()
	total.text = tr("Masse salariale : %d $ / jour") % payroll()
	total.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	_hr_list.add_child(total)


func _set_wage(value: float, who: String, label: Label) -> void:
	wages[who] = int(value)
	label.text = tr("Salaire") + " %d $ / %s" % [wages[who], tr("jour")]
	if room_save:
		room_save.save_layout()


func _give_bonus(who: String) -> void:
	if economy and not economy.spend(BONUS_PRICE, tr("Pas assez d'argent pour la prime")):
		return
	morale[who] = minf(100.0, morale[who] + 15.0)
	var npc := _seller if who == "seller" else _manager
	if is_instance_valid(npc):
		npc.cheer(2)
		npc.say("Merci, ça fait plaisir !", 2.0)
	_refresh_hr()
	if room_save:
		room_save.save_layout()


func _unlock_skill(skill: Dictionary) -> void:
	if economy and not economy.spend(int(skill.price), tr("Pas assez d'argent pour cette formation")):
		return
	skills[skill.id] = true
	morale[skill.who] = minf(100.0, morale[skill.who] + 10.0)
	if economy_ui:
		economy_ui.show_message(tr("Compétence débloquée : %s") % tr(skill.name))
	_refresh_hr()
	if room_save:
		room_save.save_layout()


func _build_hr() -> void:
	var parts := _panel("Ressources humaines · équipe", 480)
	_hr = parts[0]
	var note := Label.new()
	note.text = "Salaires payés chaque soir. Bien payés, ils gardent le moral et leurs compétences."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(450, 0)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	parts[1].add_child(note)
	_hr_list = VBoxContainer.new()
	_hr_list.add_theme_constant_override("separation", 6)
	parts[1].add_child(_hr_list)


# ------------------------------------------------------------- quick buy ----

func open_quick_buy() -> void:
	_board.visible = false
	for child in _quick_list.get_children():
		child.queue_free()
	for id in QUICK_SEEDS:
		var item := Catalog.get_item(id)
		if not item.is_empty():
			_quick_list.add_child(_quick_row(tr(item.name), int(item.price), _buy_seed.bind(id)))
	_quick_list.add_child(_quick_row("Engrais bio (×3)", 45, _buy_fertilizer))
	if online_shop:
		var catalogue := Button.new()
		catalogue.text = tr("Tout le catalogue de la boutique")
		catalogue.focus_mode = Control.FOCUS_NONE
		catalogue.custom_minimum_size = Vector2(0, 34)
		catalogue.pressed.connect(_open_full_shop)
		_quick_list.add_child(catalogue)
	_quick.visible = true


func _open_full_shop() -> void:
	_quick.visible = false
	online_shop.open()


func _buy_seed(id: String) -> void:
	if economy and economy.buy(id):
		_seller.say("Et voilà, c'est dans ton inventaire !", 2.0)
		economy_ui.show_message(tr("%s ajouté à l'inventaire") % Catalog.get_item(id).name)


func _buy_fertilizer() -> void:
	if economy and economy.spend(45, "Pas assez d'argent pour l'engrais"):
		economy.add_fertilizer(3)
		_seller.say("Trois doses d'engrais, bonne pousse !", 2.0)
		economy_ui.show_message(tr("Engrais : +3 doses (%d en stock)") % economy.fertilizer)


func _quick_row(label: String, price: int, action: Callable) -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	row.add_child(name_label)
	var buy := Button.new()
	buy.text = "%d $" % price
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(70, 30)
	buy.pressed.connect(action)
	row.add_child(buy)
	return row


# ------------------------------------------------------------- dashboard ----

func open_dashboard() -> void:
	_quick.visible = false
	_refresh_board()
	_board.visible = true


func _refresh_board() -> void:
	var lines := []
	var today := 0
	if event_manager:
		for entry in event_manager.ledger:
			today += int(entry.outcome.money)
	lines.append("FINANCES")
	lines.append(tr("Trésorerie : %d $") % (economy.money if economy else 0))
	lines.append(tr("Projets payés aujourd'hui : %d $") % today)
	lines.append(tr("Salaires : %d $ / jour") % payroll())
	var upkeep := get_tree().get_first_node_in_group("maintenance")
	if upkeep:
		lines.append(tr("Propreté de la boutique : %d %%") % upkeep.cleanliness())
	var vip := get_tree().get_first_node_in_group("vip_orders")
	if vip:
		lines.append(tr("Commandes VIP livrées : %d") % int(vip.completed))
	if online_shop:
		lines.append(tr("Livraisons en attente : %d") % online_shop.deliveries.size())
	lines.append("")
	lines.append("RÉPUTATION")
	if economy:
		var stars: int = economy.stars()
		var next: int = economy.points_to_next_star()
		lines.append("%s  (%d points%s)" % ["★".repeat(stars) + "☆".repeat(5 - stars), economy.reputation,
			tr(", encore %d pour l'étoile suivante") % next if next > 0 else ""])
	if visitors:
		lines.append(tr("Avis clients : %.1f / 5 sur %d avis") % [visitors.average_rating(), visitors.reviews.size()])
		lines.append(tr("Contrats en cours : %d") % visitors.contracts.size())
	lines.append("")
	lines.append("PERSONNEL")
	lines.append(tr("Inès, vendeuse : %s · moral %d %%") % ["en service" if seller_on_duty else "en pause", roundi(morale.seller)])
	lines.append(tr("Bernard, manager : en service · moral %d %%") % roundi(morale.manager))
	_board_text.text = "\n".join(lines)
	_duty_button.text = "Mettre Inès en pause" if seller_on_duty else tr("Remettre Inès en service (%d $ / jour)") % int(wages.seller)


func _toggle_seller() -> void:
	seller_on_duty = not seller_on_duty
	_place_staff()
	_refresh_board()
	if room_save:
		room_save.save_layout()


# ------------------------------------------------------------------- UI ----

func _panel(title_text: String, width: float) -> Array:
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
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	return [panel, column]


func _build_quick() -> void:
	var parts := _panel("Inès · achat rapide", 360)
	_quick = parts[0]
	var note := Label.new()
	note.text = "Prix boutique, tout de suite dans l'inventaire."
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	parts[1].add_child(note)
	_quick_list = VBoxContainer.new()
	_quick_list.add_theme_constant_override("separation", 4)
	parts[1].add_child(_quick_list)


func _build_board() -> void:
	var parts := _panel("Bureau du manager · tableau de bord", 440)
	_board = parts[0]
	_board_text = Label.new()
	_board_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	parts[1].add_child(_board_text)
	_duty_button = Button.new()
	_duty_button.focus_mode = Control.FOCUS_NONE
	_duty_button.custom_minimum_size = Vector2(0, 34)
	_duty_button.pressed.connect(_toggle_seller)
	parts[1].add_child(_duty_button)
	var hr := Button.new()
	hr.text = "Ressources humaines"
	hr.focus_mode = Control.FOCUS_NONE
	hr.custom_minimum_size = Vector2(0, 34)
	hr.pressed.connect(open_hr)
	parts[1].add_child(hr)


# ---------------------------------------------------- the director's day ----

## Bernard's day in his glazed office: he keeps his ledgers at the desk;
## now and then he walks out to look closely at a rare plant, and after a
## big sale he comes to congratulate the sellers, then goes back to work.
func _director_routine(delta: float) -> void:
	if _director_out or _consulting or not is_instance_valid(_manager) or not _manager.has_meta("_at_desk"):
		return
	if _find("/director_office.tscn") == null:
		return
	_routine -= delta
	if _routine > 0.0:
		return
	_routine = randf_range(55.0, 95.0)
	var plant := _rare_plant()
	if plant:
		var from_office := (_find("/director_office.tscn").global_position - plant.global_position)
		from_office.y = 0
		var spot: Vector3 = plant.global_position + from_office.normalized() * 0.8
		spot.y = 0
		_outing(spot, plant.global_position, tr("Quel spécimen remarquable…"), "thinking", null)


func _on_sale(amount: int) -> void:
	if amount < BIG_SALE or _director_out or _consulting or not is_instance_valid(_manager) or not is_instance_valid(_seller):
		return
	if _find("/director_office.tscn") == null:
		return
	var spot: Vector3 = _seller.global_position + _seller.global_basis.z * 0.9 + _seller.global_basis.x * 0.4
	spot.y = 0
	_outing(spot, _seller.global_position, tr("Bravo Inès, superbe vente !"), "smile", _seller)


## A rare plant of the room, at random (rare, exotic or magic).
func _rare_plant() -> Node3D:
	var rare := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.is_inside_tree():
			var item := Catalog.by_scene(node.scene_file_path)
			if str(item.get("rarity", "")) in ["Rare", "Exotique", "Légendaire"] or Synergy.is_magic(item):
				rare.append(node)
	return rare[randi() % rare.size()] if not rare.is_empty() else null


## Out of the office (through its door) to `spot`, a look at `look_at`, a
## few words, then back to the chair.
func _outing(spot: Vector3, look_at: Vector3, line: String, mood: String, cheer: Node3D) -> void:
	var office := _find("/director_office.tscn")
	if office == null or not is_instance_valid(_manager):
		return
	_director_out = true
	var seat: Transform3D = office.seat_transform()
	var beside: Vector3 = seat.origin + seat.basis.x * 0.55
	beside.y = 0
	var doors: Array = office.door_points()
	# Up from the chair, beside it.
	_manager.remove_meta("seat_anchor")
	_manager.global_position = beside
	_manager.set("_stay", false)
	var out: Array = doors.duplicate()
	out.append(spot)
	_walk_route(_manager, out, func():
		var to := look_at - _manager.global_position
		_manager.rotation.y = atan2(to.x, to.z)
		_manager.set_expression(mood)
		_manager.say(line, 3.0)
		if cheer and is_instance_valid(cheer):
			Emotes.heart(cheer)
			cheer.set_expression("smile")
		get_tree().create_timer(4.5).timeout.connect(func():
			if not is_instance_valid(_manager):
				_director_out = false
				return
			var back: Array = doors.duplicate()
			back.reverse()
			back.append(beside)
			_walk_route(_manager, back, func():
				_manager.place_on_seat(Transform3D(seat.basis, seat.origin + Vector3(0, 0.5, 0)), Transform3D(seat.basis, seat.origin + Vector3(0, SEAT_DROP, 0)))
				_sit(_manager)
				_manager.set_expression("smile")
				_director_out = false)))


## Walks a staff member along points (the visitor's own walk), then calls
## `done` once at the last one (or after a generous time limit).
func _walk_route(npc: Node3D, points: Array, done: Callable) -> void:
	if points.is_empty() or not is_instance_valid(npc):
		done.call()
		return
	var route: Array[Vector3] = []
	for p in points.slice(1):
		route.append(p)
	npc.set("_seat", null)
	npc.set("_route", route)
	npc.set("_target", points[0])
	npc.state = npc.State.WALK
	var total := 0.0
	var last: Vector3 = npc.global_position
	for p in points:
		total += last.distance_to(p)
		last = p
	_wait_arrival(npc, points[-1], Time.get_ticks_msec() + int((total / float(npc.walk_speed) + 6.0) * 1000.0), done)


func _wait_arrival(npc: Node3D, goal: Vector3, give_up_ms: int, done: Callable) -> void:
	if not is_instance_valid(npc):
		done.call()
		return
	var flat := Vector3(npc.global_position.x, 0, npc.global_position.z)
	if (flat.distance_to(Vector3(goal.x, 0, goal.z)) < 0.12 and npc.state != npc.State.WALK) or npc.state in [npc.State.ADMIRE, npc.State.WAIT] \
			or Time.get_ticks_msec() > give_up_ms:
		# Stay put (no wandering off): the routine says what comes next.
		npc.state = npc.State.WAIT
		npc.set("_timer", INF)
		done.call()
		return
	get_tree().create_timer(0.2).timeout.connect(_wait_arrival.bind(npc, goal, give_up_ms, done))

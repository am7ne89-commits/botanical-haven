extends Control
## VIP clients: now and then a well-dressed client walks in through the
## front door to Inès's counter and asks for a plant composition (several
## species, from your inventory). A timer starts; deliver it in time for a
## big bonus, or the VIP leaves disappointed (reputation -1). Click the VIP
## (or the timer tag at the top) to see the order. Event-driven: one Timer
## for arrivals, one 1-second Timer for the countdown.

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const FIRST_DELAY := 75.0
const DELAY := Vector2(180.0, 320.0)
const SPECIES := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy", "bamboo", "monstera", "orchid", "boston_fern", "palm", "bonsai"]
const VIP_PEOPLE := [
	{"name": "Mme Delacroix", "shirt": Color(0.12, 0.12, 0.14), "hair": Color(0.85, 0.75, 0.55), "skin": Color(0.95, 0.82, 0.72), "hair_style": "bun"},
	{"name": "M. Haddad", "shirt": Color(0.45, 0.12, 0.16), "hair": Color(0.1, 0.08, 0.07), "skin": Color(0.78, 0.6, 0.45), "hair_style": "short"},
	{"name": "Lady Ashford", "shirt": Color(0.2, 0.25, 0.45), "hair": Color(0.55, 0.25, 0.12), "skin": Color(0.96, 0.85, 0.78), "hair_style": "long"},
	{"name": "Señor Robles", "shirt": Color(0.85, 0.82, 0.76), "hair": Color(0.25, 0.2, 0.18), "skin": Color(0.82, 0.64, 0.5), "hair_style": "short"},
]
const REQUESTS := [
	"Une composition pour mon hall d'hôtel, s'il vous plaît.",
	"Il me faut un arrangement pour un gala ce soir !",
	"Pour la réception de mon ambassade : du chic et du vert.",
	"Une composition signature pour ma nouvelle boutique.",
]

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node
@export var room_builder: Node3D

## The order being prepared: {"person", "request", "items": {id: n}, "time", "left", "pay"}, or {}.
var active := {}
var completed := 0
var failed := 0

var _vip: Node3D
var _arrivals: Timer
var _clock: Timer
var _tag: Button
var _panel: PanelContainer
var _text: Label
var _deliver: Button


func _ready() -> void:
	add_to_group("vip_orders")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_arrivals = Timer.new()
	_arrivals.one_shot = true
	_arrivals.timeout.connect(_try_arrival)
	add_child(_arrivals)
	_clock = Timer.new()
	_clock.wait_time = 1.0
	_clock.timeout.connect(_tick)
	add_child(_clock)
	if room_save:
		room_save.zone_changed.connect(func(_z): _on_zone.call_deferred())
	if economy:
		economy.stock_changed.connect(_refresh)
	_on_zone.call_deferred()
	_arrivals.start(FIRST_DELAY)


func get_state() -> Dictionary:
	return {"active": active.duplicate(true), "completed": completed, "failed": failed}


func set_state(state: Dictionary) -> void:
	active = state.get("active", {}) if state.get("active") is Dictionary else {}
	completed = int(state.get("completed", 0))
	failed = int(state.get("failed", 0))


func _in_shop() -> bool:
	return room_save != null and str(room_save.zone_info(room_save.current_zone).get("role", "")) == "office"


func _counter() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/desk.tscn"):
			return node
	return null


func _on_zone() -> void:
	if not active.is_empty():
		_clock.start()
		if _in_shop():
			_spawn_vip(true)
		elif is_instance_valid(_vip):
			_vip.queue_free()
			_vip = null
	_refresh()


## A VIP comes in when the shop is open, Inès is at the counter and no
## other VIP is waiting.
func _try_arrival() -> void:
	var staff := get_tree().get_first_node_in_group("staff")
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if not active.is_empty() or not _in_shop() or _counter() == null or room_builder.door.is_empty() \
			or (staff and not staff.seller_on_duty) or (customers and customers.busy()):
		_arrivals.start(60.0)
		return
	var person: Dictionary = VIP_PEOPLE[randi() % VIP_PEOPLE.size()]
	var pool := SPECIES.duplicate()
	pool.shuffle()
	var items := {}
	var count := 0
	var value := 0
	for i in randi_range(2, 3):
		var n := randi_range(1, 2)
		items[pool[i]] = n
		count += n
		value += int(Catalog.get_item(pool[i]).get("price", 30)) * n
	var seconds := 150 + count * 30
	active = {"person": person.name, "look": VIP_PEOPLE.find(person), "request": REQUESTS[randi() % REQUESTS.size()],
		"items": items, "time": seconds, "left": seconds, "pay": roundi(value * 1.6 / 10.0) * 10 + 150}
	_spawn_vip(false)
	_clock.start()
	if economy_ui:
		economy_ui.show_message(tr("Un client VIP arrive au comptoir : %s") % person.name)
	_refresh()
	if room_save:
		room_save.save_layout()


func _spawn_vip(at_counter: bool) -> void:
	var counter := _counter()
	if counter == null or room_builder.door.is_empty():
		return
	if not is_instance_valid(_vip):
		var look: Dictionary = VIP_PEOPLE[clampi(int(active.get("look", 0)), 0, VIP_PEOPLE.size() - 1)].duplicate()
		look["role"] = "VIP"
		look["static"] = true
		look["model"] = "customer_vip"
		look["trousers"] = Color(0.12, 0.12, 0.14)
		_vip = StaticBody3D.new()
		_vip.set_script(VISITOR_SCRIPT)
		_vip.room_builder = room_builder
		_vip.setup(look, Vector3.ZERO)
		_vip.name = "VIP"
		_vip.clicked.connect(func(_v): open())
		var parent: Node = get_tree().current_scene if get_tree().current_scene else self
		parent.add_child(_vip)
	var spot: Vector3 = counter.global_transform * Vector3(1.15, 0, 0.45)
	spot.y = 0
	_vip.set_marker("VIP")
	if at_counter:
		_vip.global_position = spot
		_face_counter(counter)
		return
	# Walks in through the door to the counter, then waits there.
	var door: Dictionary = room_builder.door
	_vip.global_position = door.outside
	_vip.set("_target", door.inside)
	_vip.set("_route", [spot] as Array[Vector3])
	_vip.state = _vip.State.WALK
	var distance: float = door.outside.distance_to(door.inside) + door.inside.distance_to(spot)
	get_tree().create_timer(distance / float(_vip.walk_speed) + 0.4).timeout.connect(_on_vip_arrived.bind(counter))


func _on_vip_arrived(counter: Node3D) -> void:
	if not is_instance_valid(_vip) or active.is_empty():
		return
	_vip.state = _vip.State.WAIT
	_vip.set("_timer", INF)
	_face_counter(counter)
	_vip.set_expression("smile")
	_vip.say(tr(str(active.request)), 4.0)


func _face_counter(counter: Node3D) -> void:
	var to := counter.global_position - _vip.global_position
	_vip.rotation.y = atan2(to.x, to.z)


func _tick() -> void:
	if active.is_empty():
		_clock.stop()
		return
	active.left = int(active.left) - 1
	if int(active.left) <= 0:
		_fail()
		return
	_refresh()


## Hands over the composition from the inventory and pays the bonus.
func deliver() -> void:
	if active.is_empty() or not _can_deliver():
		return
	for id in active.items:
		economy.stock[id] = economy.stock_of(id) - int(active.items[id])
	economy.stock_changed.emit()
	var pay := int(active.pay)
	economy.add_money(pay)
	economy.add_reputation(2)
	completed += 1
	if economy_ui:
		economy_ui.show_message(tr("Commande VIP livrée à temps : +%d $") % pay)
	if is_instance_valid(_vip):
		_vip.cheer(4)
		_vip.say("Magnifique ! Exactement ce qu'il me fallait.", 3.0)
	_finish()


func _fail() -> void:
	failed += 1
	if economy:
		economy.add_reputation(-1)
	if economy_ui:
		economy_ui.show_message(tr("Le client VIP est parti : commande non livrée (réputation -1)"))
	if is_instance_valid(_vip):
		_vip.set_expression("sad")
		_vip.say("Tant pis, j'irai ailleurs…", 3.0)
	_finish()


func _finish() -> void:
	active = {}
	_clock.stop()
	_panel.visible = false
	if is_instance_valid(_vip):
		var vip := _vip
		_vip = null
		vip.set_marker("")
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(vip):
				vip.leave([room_builder.door.inside, room_builder.door.outside] if not room_builder.door.is_empty() else []))
	# A noticed shop (Prestige) draws VIPs more often.
	# Plants under the Bioluminescent Aura fascinate VIPs: they come sooner (Spells).
	var aura := 0.7 if not Spells.charmed(get_tree(), "aura").is_empty() else 1.0
	# A thriving Mother Tree draws them too.
	var tree_pull: float = preload("res://scripts/objects/mother_tree.gd").vip_factor(get_tree())
	_arrivals.start(randf_range(DELAY.x, DELAY.y) * Prestige.vip_factor() * aura * tree_pull)
	_refresh()
	if room_save:
		room_save.save_layout()


func _can_deliver() -> bool:
	if economy == null or active.is_empty():
		return false
	for id in active.items:
		if economy.stock_of(id) < int(active.items[id]):
			return false
	return true


# ------------------------------------------------------------------- UI ----

func open() -> void:
	if active.is_empty():
		return
	_panel.visible = true
	_refresh()


func _refresh() -> void:
	_tag.visible = not active.is_empty()
	if active.is_empty():
		return
	var left := int(active.left)
	var clock := "%d:%02d" % [left / 60, left % 60]
	_tag.text = "VIP · %s · %s" % [active.person, clock]
	_tag.modulate = Color(1, 0.55, 0.45) if left < 45 else Color.WHITE
	if not _panel.visible:
		return
	var lines := ["%s : « %s »" % [active.person, tr(str(active.request))], ""]
	for id in active.items:
		var have: int = economy.stock_of(id) if economy else 0
		lines.append("%s %d × %s  (%s : %d)" % ["✓" if have >= int(active.items[id]) else "·", int(active.items[id]),
			tr(str(Catalog.get_item(id).get("name", id))), tr("En stock"), have])
	lines.append("")
	lines.append(tr("Temps restant : %s · Prime : %d $") % [clock, int(active.pay)])
	_text.text = "\n".join(lines)
	_deliver.disabled = not _can_deliver()


func _build_ui() -> void:
	_tag = Button.new()
	_tag.visible = false
	_tag.focus_mode = Control.FOCUS_NONE
	# Top centre, under the top bar.
	_tag.anchor_left = 0.5
	_tag.anchor_right = 0.5
	_tag.offset_left = -120
	_tag.offset_right = 120
	_tag.offset_top = 100
	_tag.offset_bottom = 132
	_tag.add_theme_color_override("font_color", Color(0.55, 0.38, 0.08))
	_tag.pressed.connect(open)
	_tag.add_to_group("hud_top_stack")
	_tag.set_meta("hud_order", 20)
	add_child(_tag)
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(420, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Commande VIP"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.6, 0.45, 0.12))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(390, 0)
	_text.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_text)
	var note := Label.new()
	note.text = "Les plantes sont prises dans ton inventaire. Achète celles qui manquent à la boutique."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(390, 0)
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	column.add_child(note)
	var buttons := HBoxContainer.new()
	_deliver = Button.new()
	_deliver.text = "Livrer la composition"
	_deliver.focus_mode = Control.FOCUS_NONE
	_deliver.custom_minimum_size = Vector2(0, 36)
	_deliver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deliver.pressed.connect(deliver)
	buttons.add_child(_deliver)
	var refuse := Button.new()
	refuse.text = "Refuser"
	refuse.focus_mode = Control.FOCUS_NONE
	refuse.custom_minimum_size = Vector2(110, 36)
	refuse.pressed.connect(_fail)
	buttons.add_child(refuse)
	column.add_child(buttons)

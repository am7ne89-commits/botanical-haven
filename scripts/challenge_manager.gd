extends Control
## Timed challenges pinned on the cork board: three each morning, picked
## from CHALLENGES. Accept one and a small tracker shows its countdown and
## progress; finish it in time for a big reward in money and reputation.
## Progress is counted from EventBus events; a one-shot Timer ends the
## challenge and a 1-second Timer refreshes the tracker (nothing per frame).
## Saved: today's offers and the running challenge with its time left.

## kind: what counts (see _on_* below); n: how many; seconds: time allowed.
const CHALLENGES := [
	{"id": "hybrids", "text": "Créer 2 plantes hybrides en 5 minutes", "kind": "hybrid", "n": 2, "seconds": 300, "money": 350, "reputation": 2},
	{"id": "golden", "text": "Créer un Cactus doré en 6 minutes (cactus + orchidée)", "kind": "golden", "n": 1, "seconds": 360, "money": 450, "reputation": 3},
	{"id": "neon", "text": "Créer une Fleur néon en 6 minutes (fougère + orchidée)", "kind": "neon", "n": 1, "seconds": 360, "money": 450, "reputation": 3},
	{"id": "water", "text": "Arroser 6 plantes en 2 minutes", "kind": "water", "n": 6, "seconds": 120, "money": 120, "reputation": 1},
	{"id": "care", "text": "Soigner 5 plantes (sécateur, chiffon, spray) en 3 minutes", "kind": "care", "n": 5, "seconds": 180, "money": 160, "reputation": 1},
	{"id": "rare", "text": "Placer 3 plantes rares ou exotiques en 4 minutes", "kind": "rare", "n": 3, "seconds": 240, "money": 220, "reputation": 2},
	{"id": "contract", "text": "Livrer un contrat en 10 minutes", "kind": "contract", "n": 1, "seconds": 600, "money": 380, "reputation": 2},
]
const DAILY := 3

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node

## Today's offers (challenge dictionaries) and the running one ({} if none).
var offers: Array = []
var active := {}
var posted_day := -1

var _deadline: Timer
var _tick: Timer
var _tracker: PanelContainer
var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group("challenges")
	_deadline = Timer.new()
	_deadline.one_shot = true
	_deadline.timeout.connect(_on_time_up)
	add_child(_deadline)
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(_refresh_tracker)
	add_child(_tick)
	_build_tracker()
	EventBus.day_started.connect(_on_day_started)
	EventBus.hybrid_created.connect(_on_hybrid)
	EventBus.plant_cared.connect(_on_plant_cared)
	EventBus.object_placed.connect(_on_placed)
	EventBus.contract_delivered.connect(func(_c, _o): _count("contract"))


func get_state() -> Dictionary:
	var running := active.duplicate()
	if not running.is_empty():
		running.left = _deadline.time_left
	return {"offers": offers.duplicate(true), "active": running, "posted_day": posted_day}


func set_state(state: Dictionary) -> void:
	offers = state.get("offers", []) if state.get("offers") is Array else []
	posted_day = int(state.get("posted_day", -1))
	active = state.get("active", {}) if state.get("active") is Dictionary else {}
	if not active.is_empty():
		_start_timers(maxf(float(active.get("left", active.seconds)), 1.0))
	_refresh_tracker()


func _on_day_started(day: int, _event: Dictionary) -> void:
	if day == posted_day and not offers.is_empty():
		return
	posted_day = day
	var pool := CHALLENGES.duplicate(true)
	pool.shuffle()
	offers = pool.slice(0, DAILY)
	get_tree().call_group("job_board", "refresh")


## Starts an offered challenge (one at a time).
func accept(challenge: Dictionary) -> bool:
	if not active.is_empty():
		economy_ui.show_message(tr("Un défi est déjà en cours."))
		return false
	offers.erase(challenge)
	active = challenge.duplicate()
	active.progress = 0
	_start_timers(float(active.seconds))
	economy_ui.show_message(tr("Défi lancé : %s") % tr(active.text))
	_refresh_tracker()
	_save()
	return true


func _start_timers(seconds: float) -> void:
	_deadline.start(seconds)
	_tick.start()


func _count(kind: String) -> void:
	if active.is_empty() or active.kind != kind:
		return
	active.progress = int(active.progress) + 1
	if int(active.progress) >= int(active.n):
		_succeed()
	else:
		_refresh_tracker()


func _on_hybrid(_plant: Node3D, info: Dictionary) -> void:
	_count("hybrid")
	match str(info.get("name", "")):
		"Cactus doré":
			_count("golden")
		"Fleur néon":
			_count("neon")


func _on_plant_cared(_plant: Node3D, action: String) -> void:
	if action == "water":
		_count("water")
	elif action in ["prune", "wipe", "spray"]:
		_count("care")


func _on_placed(object: Node3D) -> void:
	if not is_instance_valid(object) or not object.has_meta("fresh_from_shop"):
		return
	var item := Catalog.by_scene(object.scene_file_path)
	if item.get("category", "") == "plant" and str(item.get("rarity", "")) in [Catalog.RARE, Catalog.EXOTIC]:
		_count("rare")


func _succeed() -> void:
	var done := active
	active = {}
	_deadline.stop()
	_tick.stop()
	if economy:
		economy.add_money(int(done.money))
		economy.add_reputation(int(done.reputation))
	economy_ui.show_message(tr("Défi réussi ! +%d $, +%d ★") % [int(done.money), int(done.reputation)])
	_refresh_tracker()
	_save()


func _on_time_up() -> void:
	if active.is_empty():
		return
	economy_ui.show_message(tr("Temps écoulé : défi manqué (%d / %d)") % [int(active.progress), int(active.n)])
	active = {}
	_tick.stop()
	_refresh_tracker()
	_save()


func _save() -> void:
	if room_save:
		room_save.save_layout()


func _refresh_tracker() -> void:
	if active.is_empty():
		_tracker.visible = false
		return
	_tracker.visible = true
	var left := int(_deadline.time_left)
	_label.text = "%s\n%d / %d  ·  %d:%02d" % [tr(active.text), int(active.progress), int(active.n), left / 60, left % 60]


func _build_tracker() -> void:
	_tracker = PanelContainer.new()
	_tracker.visible = false
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tracker.add_to_group("hud_top_stack")
	_tracker.set_meta("hud_order", 10)
	add_child(_tracker)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.55, 0.3, 0.15))
	_tracker.add_child(_label)

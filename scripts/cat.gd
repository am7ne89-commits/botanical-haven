extends StaticBody3D
## A small low-poly cat that lives in whichever zone you're in. It naps
## (curled up, with little "z"), sits and swishes its tail, wanders to a free
## spot on the floor, or hops up onto furniture (armchair, table, rug...).
## Click it to pet it: hearts, a purr, and a cosy-ambience bonus on plant
## income; a sleepy cat wakes up with a stretch.
## It is also the shop's familiar: once adopted (FamiliarUI) it becomes a
## Calico Witch-Cat (patches and a witch's hat), a Pocket Ember-Dragon or a
## Starlight Barn Owl, and passively makes magical customers more patient
## and more generous (familiar_bonus()). Saved in save_game.json ("familiar"):
## RoomSave writes get_state(); this node reads its part when it starts.

enum State { SLEEP, SIT, WALK }
## The shop's own cat (before or without a familiar): the Blender botanical
## cat (brass collar, golden leaf).
const SHOP_CAT_MODEL := "botanical_cat"
## Waiting customers within this distance of an awake cat lose patience
## more slowly (CounterCustomers).
const SOOTHE_RANGE := 3.0

const SAVE_PATH := "user://save_game.json"
const FAMILIARS := {
	"cat": {"name": "Chat botanique", "model": "botanical_cat", "patience": 1.15, "tips": 1.10,
		"text": "Un chat roux au collier de laiton et à la feuille dorée. Il ronronne au soleil et rassure les clients."},
	"dragon": {"name": "Dragon de braise", "model": "familiar_dragon", "patience": 1.05, "tips": 1.20,
		"text": "Un jeune dragon aux ailes de braise et aux cornes dorées. Sa queue porte une flamme douce ; les clients, émerveillés, donnent plus."},
	"owl": {"name": "Chouette effraie stellaire", "model": "familiar_owl", "patience": 1.25, "tips": 1.05,
		"text": "Une chouette au plumage semé d'étoiles. Sa sérénité rend les créatures bien plus patientes."},
}

@export var room_builder: Node3D
@export var purr_sound: AudioStream
@export var meow_sound: AudioStream
@export var fur_color := Color(0.95, 0.7, 0.45)
@export var walk_speed := 0.55
## Petting gives the plants this income bonus for a while.
@export var plant_care: Node
@export var economy_ui: Control
@export var bonus := 1.2
@export var bonus_seconds := 60.0

var state := State.SLEEP
## The familiar adopted ("" : the plain shop cat), see FAMILIARS.
var kind := ""
## The adoption card was shown once.
var offered := false
var _fur: StandardMaterial3D
var _model: Node3D

var _target := Vector3.ZERO
var _timer := 3.0
var _time := 0.0
var _petted := 0.0
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _zzz: Label3D
var _player: AudioStreamPlayer3D
var _hopping := false
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _hop_peak := 0.0
## Where this walk ends in a nap: "" (no), "sun" or "basket".
var _nap_goal := ""


func _ready() -> void:
	add_to_group("familiar")
	collision_layer = 2
	collision_mask = 0
	# Big enough to read well from the isometric camera.
	scale = Vector3.ONE * 1.6
	_build()
	_player = AudioStreamPlayer3D.new()
	_player.unit_size = 6.0
	add_child(_player)
	if room_builder:
		room_builder.room_changed.connect(_respawn)
	_load()
	_dress()
	_respawn.call_deferred()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary and data.get("familiar") is Dictionary:
		set_state(data.familiar)


const MENAGERIE := preload("res://scripts/menagerie.gd")


func get_state() -> Dictionary:
	return {"kind": kind, "offered": offered, "residents": MENAGERIE.residents.duplicate()}


func set_state(saved: Dictionary) -> void:
	kind = str(saved.get("kind", "")) if FAMILIARS.has(str(saved.get("kind", ""))) else ""
	offered = bool(saved.get("offered", false))
	# The Magical Menagerie's residents; a dragon or owl adopted as the
	# familiar before becomes a resident, and the cat stays the shop cat.
	var list: Array = saved.get("residents", []) if saved.get("residents") is Array else []
	if kind in ["dragon", "owl"] and not list.has(kind):
		list.append(kind)
	if kind in ["dragon", "owl"]:
		kind = "cat"
	MENAGERIE.set_residents(list)
	if is_inside_tree() and _body:
		_dress()


## The familiar's passive bonus on magical customers ("patience", "tips").
func familiar_bonus(key: String) -> float:
	var own := float(FAMILIARS[kind].get(key, 1.0)) if FAMILIARS.has(kind) else 1.0
	return own * MENAGERIE.bonus(key)


func familiar_name() -> String:
	return tr(str(FAMILIARS[kind].name)) if FAMILIARS.has(kind) else tr("Chat de la boutique")


## Adopts (or swaps for) another familiar.
func adopt(new_kind: String) -> void:
	if not FAMILIARS.has(new_kind):
		return
	kind = new_kind
	offered = true
	_dress()
	_set_state(State.SIT)
	_timer = 4.0
	_hearts()
	Sfx.play("chime", -3.0)
	var room_save := get_tree().get_first_node_in_group("room_save")
	if room_save:
		room_save.save_layout()


## The look of the familiar: the drawn cat (calico with a witch's hat for
## the Witch-Cat), or the dragon / owl model.
func _dress() -> void:
	if is_instance_valid(_model):
		_model.queue_free()
	_model = null
	var model_id := str(FAMILIARS.get(kind, {}).get("model", SHOP_CAT_MODEL))
	var drawn := model_id == "" or not ModelLibrary.has_model(model_id)
	for part in [_body, _head, _tail]:
		part.visible = drawn
	for leg in _legs:
		leg.visible = drawn and state != State.SLEEP
	_fur.albedo_color = Color(0.97, 0.94, 0.88) if kind == "cat" else fur_color
	for part in [_body, _head]:
		for child in part.get_children():
			if child.has_meta("familiar_part"):
				child.queue_free()
	if kind == "cat":
		var ginger := StandardMaterial3D.new()
		ginger.albedo_color = Color(0.92, 0.55, 0.22)
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(0.16, 0.13, 0.12)
		# Calico patches on the back and the head.
		_wear(_body, _part(_sphere(0.075), ginger, Vector3(0.04, 0.05, -0.06), Vector3.ZERO, Vector3(1.1, 0.5, 1.3)))
		_wear(_body, _part(_sphere(0.06), ink, Vector3(-0.05, 0.055, 0.07), Vector3.ZERO, Vector3(1.0, 0.45, 1.2)))
		_wear(_head, _part(_sphere(0.05), ginger, Vector3(0.04, 0.045, -0.01), Vector3.ZERO, Vector3(1.0, 0.6, 1.0)))
		# The witch's hat, a little askew.
		var felt := StandardMaterial3D.new()
		felt.albedo_color = Color(0.3, 0.16, 0.42)
		felt.roughness = 0.9
		var band := StandardMaterial3D.new()
		band.albedo_color = Color(0.95, 0.75, 0.3)
		band.metallic = 0.6
		var hat := Node3D.new()
		hat.name = "WitchHat"
		hat.position = Vector3(0, 0.1, -0.01)
		hat.rotation = Vector3(-0.2, 0, 0.25)
		_wear(_head, hat)
		var brim := CylinderMesh.new()
		brim.top_radius = 0.1
		brim.bottom_radius = 0.1
		brim.height = 0.01
		hat.add_child(_part(brim, felt, Vector3.ZERO))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.055
		cone.height = 0.15
		hat.add_child(_part(cone, felt, Vector3(0, 0.078, 0)))
		var ribbon := CylinderMesh.new()
		ribbon.top_radius = 0.05
		ribbon.bottom_radius = 0.056
		ribbon.height = 0.018
		hat.add_child(_part(ribbon, band, Vector3(0, 0.014, 0)))
	if not drawn:
		_model = Node3D.new()
		_model.name = "FamiliarModel"
		add_child(_model)
		ModelLibrary.apply(_model, model_id, Vector2.ZERO)
		var model := _model.get_node_or_null("Model") as Node3D
		if model:
			var box := ModelLibrary._bounds(_model)
			# The dragon stands tall (about a metre with its wings up).
			var height := 0.6 if kind == "dragon" else (0.32 if model_id == SHOP_CAT_MODEL else 0.32)
			if box.size.y > 0.001:
				model.scale *= height / box.size.y
				# Feet on the floor.
				model.position.y -= ModelLibrary._bounds(_model).position.y
				# The owl's idle pose sits lower than its rest pose.
				model.set_meta("base_position", model.position)
		if kind == "dragon":
			# Its wings beat slowly (the Blender model's "Wings" piece).
			var wings := _model.find_child("Wings", true, false) as Node3D
			if wings:
				var flap := wings.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
				flap.tween_property(wings, "scale", Vector3(0.82, 1.08, 1.0), 0.7)
				flap.tween_property(wings, "scale", Vector3.ONE, 0.7)
		if kind == "owl":
			ModelLibrary.tint_model(_model, Color(0.85, 0.78, 0.95), 0.12, true)
			# Starlight in its feathers.
			var stars := MagicSparkles.make(Vector3(0.25, 0.3, 0.25), Vector3(0, 0.2, 0), 6)
			_model.add_child(stars)
	_animate_model()


## A piece of the Witch-Cat's look (removed when the familiar changes).
func _wear(parent: Node3D, node: Node3D) -> void:
	node.set_meta("familiar_part", true)
	parent.add_child(node)


## The model's pose follows the familiar's state.
func _animate_model() -> void:
	if _model == null:
		return
	ModelLibrary.play(_model, "walk" if state == State.WALK else "idle")


func interact() -> void:
	EventBus.pet_interacted.emit(self, "pet")
	_petted = 2.5
	var was_asleep := state == State.SLEEP
	_set_state(State.SIT)
	_timer = 4.0
	var sound := meow_sound if was_asleep else purr_sound
	if kind == "dragon":
		Sfx.play("sparkle", -2.0, 1.3)
		_embers()
	elif kind == "owl":
		Sfx.play("hoot", -4.0, 1.15)
	elif sound:
		_player.stream = sound
		_player.volume_db = -4.0 + GameSettings.effects_db()
		_player.play()
	_hearts()
	# A purr and a little burst of sparkles.
	add_child(MagicSparkles.make(Vector3(0.25, 0.2, 0.25), Vector3(0, 0.25, 0), 10))
	if plant_care and plant_care.has_method("add_boost"):
		var fresh: bool = plant_care.add_boost(bonus, bonus_seconds)
		if fresh and economy_ui and economy_ui.has_method("show_message"):
			economy_ui.show_message(tr("Ambiance câline : +%d %% de revenus pendant %d s") % [roundi((bonus - 1.0) * 100.0), roundi(bonus_seconds)])
	# Happy little hop (or a stretch when woken up).
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	if _model:
		tween.tween_property(_model, "rotation:y", TAU, 0.6)
		tween.tween_callback(func(): if is_instance_valid(_model): _model.rotation.y = 0.0)
	elif was_asleep:
		tween.tween_property(_body, "scale", Vector3(1.25, 0.8, 1.0), 0.35)
		tween.tween_property(_body, "scale", Vector3.ONE, 0.3)
	else:
		tween.tween_property(_body, "position:y", _body.position.y + 0.06, 0.12)
		tween.tween_property(_body, "position:y", _body.position.y, 0.15)


func _process(delta: float) -> void:
	_time += delta
	_timer -= delta
	_petted = maxf(0.0, _petted - delta)
	match state:
		State.SLEEP:
			_body.scale = Vector3(1.0, 0.92 + sin(_time * 1.6) * 0.04, 1.0)
			_tail.rotation.y = 1.9
			_zzz.modulate.a = 0.5 + 0.5 * sin(_time * 1.5)
			_zzz.position.y = 0.42 + fmod(_time * 0.12, 0.15)
		State.SIT:
			_tail.rotation.y = sin(_time * (5.0 if _petted > 0.0 else 1.6)) * 0.5
			_head.rotation.z = sin(_time * 0.7) * 0.08
		State.WALK:
			if _hopping:
				return
			var to := _target - global_position
			to.y = 0
			var climb := absf(_target.y - global_position.y) > 0.05
			# Hop down first when leaving a perch, hop up when next to one.
			if climb and (global_position.y > 0.05 and _target.y < global_position.y or to.length() < 0.55):
				var landing := _target if to.length() < 0.55 else Vector3(global_position.x, 0, global_position.z) + to.normalized() * 0.45
				_hop(landing)
				return
			if to.length() < 0.05:
				if _nap_goal != "":
					# Curled up in a sunbeam or in its basket.
					_nap_goal = ""
					_set_state(State.SLEEP)
					_timer = randf_range(18.0, 30.0)
				elif _on_rug() and randf() < 0.7:
					_set_state(State.SLEEP)
					_timer = randf_range(12.0, 22.0)
				else:
					_set_state(State.SIT)
					_timer = randf_range(3.0, 6.0)
			else:
				var step := to.normalized() * walk_speed * delta
				global_position += step if step.length() < to.length() else to
				rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 8.0, 0.0, 1.0))
				for i in _legs.size():
					_legs[i].rotation.x = sin(_time * 10.0 + (PI if i % 2 else 0.0)) * 0.6
				_body.position.y = 0.18 + (0.5 - 0.5 * cos(_time * 20.0)) * 0.01
				_tail.rotation.y = sin(_time * 3.0) * 0.3
	if _model:
		var tail := _model.find_child("Tail", true, false) as Node3D
		if tail:
			tail.rotation.z = sin(_time * (5.0 if _petted > 0.0 else 1.4)) * (0.05 if state == State.SLEEP else 0.25)
		var head := _model.find_child("Head", true, false) as Node3D
		if head:
			head.rotation.x = 0.25 if state == State.SLEEP else sin(_time * 0.6) * 0.06
		match state:
			State.SLEEP:
				_model.position.y = 0.0
				_model.scale = Vector3(1.0, 0.94 + sin(_time * 1.6) * 0.04, 1.0)
			State.WALK:
				_model.scale = Vector3.ONE
				# A soft stride, no hopping.
				_model.position.y = (0.5 - 0.5 * cos(_time * 18.0)) * 0.012
			_:
				_model.scale = Vector3.ONE
				_model.position.y = 0.0
	for eye in _eyes:
		var closed := state == State.SLEEP or _petted > 0.0
		eye.scale.y = 0.2 if closed else 1.0
	if _timer <= 0.0:
		_choose_next()


func _choose_next() -> void:
	var roll := randf()
	if state == State.SLEEP:
		if roll < 0.6:
			_wander()
		else:
			_set_state(State.SIT)
			_timer = randf_range(4.0, 8.0)
	elif roll < 0.55:
		_wander()
	elif roll < 0.85:
		_set_state(State.SLEEP)
		_timer = randf_range(12.0, 25.0)
	else:
		_timer = randf_range(3.0, 6.0)


## Awake and close to `pos`: a waiting customer there is soothed.
func soothes(pos: Vector3) -> bool:
	return state != State.SLEEP and Vector2(pos.x - global_position.x, pos.z - global_position.z).length() < SOOTHE_RANGE


## A floor spot in a sunbeam (in front of a window) by day, or INF.
func _sun_spot() -> Vector3:
	var weather := get_tree().get_first_node_in_group("weather")
	if room_builder == null or weather == null or int(weather.mode) != 0 or (weather.has_method("is_night_time") and weather.is_night_time()):
		return Vector3.INF
	var windows: Array = room_builder.get("windows").duplicate() if room_builder.get("windows") is Array else []
	windows.shuffle()
	for window in windows:
		var spot: Vector3 = window.center + window.basis.z * 0.7
		spot.y = 0.0
		if _is_open(spot):
			return spot
	return Vector3.INF


func _basket_spot() -> Vector3:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("/cat_basket.tscn"):
			return node.global_position + Vector3(0, 0.08, 0)
	return Vector3.INF


## Near the customer waiting at the counter (to keep them company).
func _customer_spot() -> Vector3:
	var counter := get_tree().get_first_node_in_group("counter_customers")
	var npc = counter.get("_npc") if counter else null
	if not is_instance_valid(npc):
		return Vector3.INF
	var spot: Vector3 = npc.global_position + npc.global_basis.z * 0.7 + npc.global_basis.x * 0.4
	spot.y = 0.0
	return spot if _is_open(spot) else Vector3.INF


func _wander() -> void:
	# A nap in a sunbeam, in its basket, or company for a waiting customer.
	var roll := randf()
	var special := Vector3.INF
	if roll < 0.25:
		special = _sun_spot()
		_nap_goal = "sun" if special != Vector3.INF else ""
	elif roll < 0.45:
		special = _basket_spot()
		_nap_goal = "basket" if special != Vector3.INF else ""
	elif roll < 0.65:
		special = _customer_spot()
	if special != Vector3.INF:
		_target = special
		_set_state(State.WALK)
		_timer = 20.0
		return
	_nap_goal = ""
	# Naps on a rug now and then.
	if randf() < 0.25:
		var rug := _rug_spot()
		if rug != Vector3.INF:
			_target = rug
			_set_state(State.WALK)
			_timer = 20.0
			return
	# Its favourite nap spot: the armchair cushion.
	if randf() < 0.3:
		var cushion := _armchair_spot()
		if cushion != Vector3.INF:
			_target = cushion
			_set_state(State.WALK)
			_timer = 20.0
			return
	# Now and then, look for a spot up on the furniture.
	if randf() < 0.4:
		for attempt in 10:
			var spot := global_position + Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
			var height := _perch_height(spot)
			if height > 0.0:
				_target = Vector3(spot.x, height, spot.z)
				_set_state(State.WALK)
				_timer = 20.0
				return
	for attempt in 12:
		var candidate := global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		if _is_open(candidate) and _is_open((candidate + global_position) * 0.5):
			_target = candidate
			_set_state(State.WALK)
			_timer = 20.0
			return
	_timer = 2.0


## Inside the room, on bare floor (or a rug), with nothing standing there.
func _is_open(pos: Vector3) -> bool:
	if room_builder:
		if pos.x < room_builder.x_min + 0.3 or pos.x > room_builder.x_max() - 0.3:
			return false
		if pos.z < room_builder.z_min + 0.3 or pos.z > room_builder.z_max() - 0.3:
			return false
	var query := PhysicsRayQueryParameters3D.create(Vector3(pos.x, 4.0, pos.z), Vector3(pos.x, -0.5, pos.z), 3)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	# Only the floor or something flat like a rug.
	return hit.position.y < 0.15 and not (hit.collider is Node and hit.collider.is_in_group("draggable") and not hit.collider.is_in_group("rug"))


## Height of a furniture top the cat can sit on here, or -1.
func _perch_height(pos: Vector3) -> float:
	if room_builder and (pos.x < room_builder.x_min + 0.3 or pos.x > room_builder.x_max() - 0.3 \
			or pos.z < room_builder.z_min + 0.3 or pos.z > room_builder.z_max() - 0.3):
		return -1.0
	var query := PhysicsRayQueryParameters3D.create(Vector3(pos.x, 4.0, pos.z), Vector3(pos.x, -0.5, pos.z), 3)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.8:
		return -1.0
	var collider = hit.collider
	if not (collider is Node and collider.is_in_group("furniture")):
		return -1.0
	var y: float = hit.position.y
	return y if y > 0.25 and y < 1.2 else -1.0


## A little arcing jump onto (or off) something.
func _hop(landing: Vector3) -> void:
	_hopping = true
	var start := global_position
	var flat := landing - start
	flat.y = 0
	if flat.length() > 0.01:
		rotation.y = atan2(flat.x, flat.z)
	var peak := maxf(start.y, landing.y) + 0.35
	for leg in _legs:
		leg.rotation.x = -0.6
	_hop_from = start
	_hop_to = landing
	_hop_peak = peak
	var tween := create_tween()
	tween.tween_method(_hop_step, 0.0, 1.0, 0.45)
	tween.tween_callback(_landed)


func _hop_step(t: float) -> void:
	var p := _hop_from.lerp(_hop_to, t)
	# Quadratic Bezier through the peak height.
	p.y = (1.0 - t) * (1.0 - t) * _hop_from.y + 2.0 * (1.0 - t) * t * _hop_peak + t * t * _hop_to.y
	global_position = p


func _landed() -> void:
	_hopping = false
	for leg in _legs:
		leg.rotation.x = 0.0
	var to := _target - global_position
	to.y = 0
	if to.length() < 0.1 and absf(_target.y - global_position.y) < 0.05:
		# Settled on the perch: a nap is very likely, and certain on an armchair.
		if randf() < 0.6 or _on_armchair():
			_set_state(State.SLEEP)
			_timer = randf_range(10.0, 20.0)
		else:
			_set_state(State.SIT)
			_timer = randf_range(4.0, 8.0)


## A new zone (or a bigger room): pop up somewhere free and take a nap.
func _respawn() -> void:
	if room_builder == null:
		return
	for attempt in 40:
		var pos := Vector3(randf_range(room_builder.x_min + 0.5, room_builder.x_max() - 0.5), 0,
			randf_range(room_builder.z_min + 0.5, room_builder.z_max() - 0.5))
		if _is_open(pos):
			global_position = pos
			break
	_set_state(State.SLEEP)
	_timer = randf_range(6.0, 12.0)


func _set_state(new_state: State) -> void:
	state = new_state
	if _zzz == null:
		return
	_zzz.visible = state == State.SLEEP
	var asleep := state == State.SLEEP
	_head.position = Vector3(0, 0.17, 0.16) if asleep else Vector3(0, 0.3, 0.17)
	_body.position.y = 0.12 if asleep else 0.18
	for leg in _legs:
		leg.visible = not asleep and _model == null
		leg.rotation.x = 0.0
	if state == State.SIT:
		_body.scale = Vector3.ONE
	_animate_model()


## The dragon's happy puff of golden embers.
func _embers() -> void:
	for i in 6:
		var spark := Label3D.new()
		spark.text = "✦"
		spark.font_size = 48
		spark.pixel_size = 0.004
		spark.modulate = Color(1.0, 0.6 + randf() * 0.3, 0.2)
		spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spark.no_depth_test = true
		add_child(spark)
		spark.position = Vector3(0, 0.25, 0.15)
		var drift := Vector3(randf_range(-0.2, 0.2), randf_range(0.25, 0.45), randf_range(0.0, 0.25))
		var tween := spark.create_tween().set_parallel()
		tween.tween_property(spark, "position", spark.position + drift, 0.8).set_delay(i * 0.05)
		tween.tween_property(spark, "modulate:a", 0.0, 0.8).set_delay(i * 0.05)
		tween.chain().tween_callback(spark.queue_free)


func _hearts() -> void:
	for i in 4:
		var heart := Label3D.new()
		heart.text = "♥"
		heart.font_size = 64
		heart.pixel_size = 0.004
		heart.modulate = Color(1.0, 0.5, 0.62)
		heart.outline_size = 0
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.no_depth_test = true
		add_child(heart)
		heart.position = Vector3(randf_range(-0.12, 0.12), 0.4, randf_range(-0.05, 0.05))
		var tween := heart.create_tween().set_parallel()
		tween.tween_property(heart, "position:y", 0.8 + i * 0.06, 1.0).set_delay(i * 0.12)
		tween.tween_property(heart, "modulate:a", 0.0, 1.0).set_delay(i * 0.12)
		tween.chain().tween_callback(heart.queue_free)


func _build() -> void:
	var fur := StandardMaterial3D.new()
	fur.albedo_color = fur_color
	fur.roughness = 0.9
	_fur = fur
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.98, 0.92, 0.82)
	cream.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.12, 0.1)
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color(0.95, 0.6, 0.65)

	_body = Node3D.new()
	add_child(_body)
	_body.add_child(_part(_capsule(0.1, 0.36), fur, Vector3(0, 0, 0), Vector3(PI / 2.0, 0, 0)))
	_body.add_child(_part(_capsule(0.08, 0.26), cream, Vector3(0, -0.03, 0.02), Vector3(PI / 2.0, 0, 0)))

	_head = Node3D.new()
	add_child(_head)
	_head.add_child(_part(_sphere(0.09), fur, Vector3.ZERO))
	_head.add_child(_part(_sphere(0.045), cream, Vector3(0, -0.03, 0.06), Vector3.ZERO, Vector3(1.2, 0.8, 1)))
	_head.add_child(_part(_sphere(0.012), pink, Vector3(0, -0.005, 0.088)))
	for side in [-1, 1]:
		var ear := PrismMesh.new()
		ear.size = Vector3(0.07, 0.07, 0.03)
		_head.add_child(_part(ear, fur, Vector3(side * 0.05, 0.085, 0), Vector3(0, 0, side * -0.25)))
		var eye := _part(_sphere(0.014), dark, Vector3(side * 0.035, 0.015, 0.078))
		_head.add_child(eye)
		_eyes.append(eye)

	_tail = Node3D.new()
	add_child(_tail)
	_tail.position = Vector3(0, 0.17, -0.2)
	_tail.add_child(_part(_capsule(0.025, 0.26), fur, Vector3(0, 0.03, -0.11), Vector3(-1.1, 0, 0)))

	for x in [-0.06, 0.06]:
		for z in [-0.12, 0.12]:
			var leg := Node3D.new()
			add_child(leg)
			leg.position = Vector3(x, 0.14, z)
			leg.add_child(_part(_capsule(0.025, 0.15), fur, Vector3(0, -0.07, 0)))
			_legs.append(leg)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.4, 0.55)
	shape.shape = box
	shape.position = Vector3(0, 0.2, 0)
	add_child(shape)

	_zzz = Label3D.new()
	_zzz.text = "z z"
	_zzz.font_size = 48
	_zzz.pixel_size = 0.004
	_zzz.modulate = Color(0.55, 0.6, 0.8)
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.no_depth_test = true
	_zzz.position = Vector3(0.05, 0.42, 0.1)
	add_child(_zzz)
	_set_state(State.SLEEP)


func _part(mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation = rot
	instance.scale = scl
	return instance


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = height
	capsule.radial_segments = 10
	capsule.rings = 3
	return capsule


func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	return sphere


## The seat of an armchair in this room, or Vector3.INF if there is none.
func _armchair_spot() -> Vector3:
	var chairs := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("armchair.tscn") and not node.has_meta("_occupied"):
			chairs.append(node)
	chairs.shuffle()
	for chair in chairs:
		var spot: Vector3 = chair.global_position
		var height := _perch_height(spot)
		if height > 0.0:
			return Vector3(spot.x, height, spot.z)
	return Vector3.INF


## A free spot on one of the room's rugs, or Vector3.INF.
func _rug_spot() -> Vector3:
	var rugs := []
	for node in get_tree().get_nodes_in_group("rug"):
		if node is Node3D and node.is_inside_tree():
			rugs.append(node)
	rugs.shuffle()
	for rug in rugs:
		var spot: Vector3 = rug.global_position + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.3, 0.3))
		if _is_open(spot):
			return Vector3(spot.x, 0.0, spot.z)
	return Vector3.INF


func _on_rug() -> bool:
	for node in get_tree().get_nodes_in_group("rug"):
		if node is Node3D and Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length() < 0.8:
			return true
	return false


func _on_armchair() -> bool:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("armchair.tscn") \
				and Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length() < 0.6:
			return true
	return false

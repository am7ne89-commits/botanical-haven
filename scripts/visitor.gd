extends StaticBody3D
## A visiting friend or client, with an expressive stylised face: eyes with
## iris, pupil and a highlight that blink, brows, a mouth that smiles or
## gasps, rosy cheeks, one of several hairstyles, and clothes with a woven
## fabric texture. Comes in through the door (or the open side outdoors),
## admires plants with little speech bubbles, sits in an armchair, and waits
## for you to talk. A "!" floats above them while they have something to say.

signal clicked(visitor: Node3D)
## A generous click box round every person (and the badge over their head),
## on its own physics layer: the room editor checks it before anything else,
## so a click on a customer, seated or standing, always reaches them and
## never the furniture behind (DragSnapController._customer_under).
const CLICK_LAYER := 16
signal left(visitor: Node3D)

enum State { ARRIVE, ADMIRE, WALK, SIT, WAIT, LEAVE }

const REACTIONS := [
	"Quelle belle plante !", "Ça sent bon la verdure…", "Trop mignon, ce coin !",
	"J'adore cette lumière.", "Il faut que j'en prenne une comme ça !", "♥",
	"On se croirait en forêt…", "Waouh !",
]

@export var room_builder: Node3D
@export var walk_speed := 0.9

var info := {}
var state := State.ARRIVE
## While a CustomerFSM walks this person, the visitor's own state machine
## (wandering, arriving, sitting) stands aside.
var scripted := false
## A scripted gesture (a wave) owns the arms while true.
var gesturing := false

var _route: Array[Vector3] = []
var _target := Vector3.ZERO
## Waypoints already routed round the furniture (CustomerWaypoints.path).
var _via: Array = []
var _timer := 0.0
var _time := 0.0
## Current walking pace (eases in and out; see _walk).
var _pace := 0.0
var _blink := 3.0
var _seat: Node3D
## Waiting gestures of a seated customer with a model (SitGestures).
var _gestures: SitGestures
## Sits until told to leave (clients at the office desk).
var _stay := false
var _body: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
## Sculpted characters: the shins (knee pivots), bent when seated.
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _mouth: Array[Node3D] = []
var _marker: Label3D
var _bubble: Label3D
var _bubble_tween: Tween


## info: {"name", "shirt", "hair", "skin", "trousers", "eyes", "hair_style"}.
## route: points to walk through first (e.g. outside the door, then inside).
func setup(visitor_info: Dictionary, spawn: Vector3, route: Array[Vector3] = []) -> void:
	info = visitor_info
	position = spawn
	_route = route.duplicate()


## True when a real 3D model (ModelLibrary, info "model") replaced the body.
var _has_model := false
var _anim := ""


func _ready() -> void:
	# Customers, visitors and staff: magic plants notice them walking past.
	add_to_group("people")
	collision_layer = 2
	collision_mask = 0
	_build()
	# The new sculpted characters replace every human model (staff and
	# customers); creatures keep their own models.
	var model_id := str(info.get("model", ""))
	var human_kit := _head != null and _head.has_meta("kit") and not model_id.begins_with("creature")
	if not human_kit and ModelLibrary.apply(self, model_id, Vector2.ZERO):
		_has_model = true
		_body.visible = false
		var settings := ModelLibrary.settings(str(info.model))
		# A bestiary variant brings its own size and colour.
		get_node("Model").scale *= float(info.get("model_scale", settings.get("character_scale", 1.0)))
		if info.has("model_tint") or float(info.get("model_glow", 0.0)) > 0.0:
			ModelLibrary.tint_model(self, info.get("model_tint", Color.WHITE), float(info.get("model_glow", 0.0)), bool(info.get("model_hue", false)))
		# A modern herbalist look: no pointed wizard hats on anyone.
		for hat in get_node("Model").find_children("*Hat*", "", true, false):
			if hat is Node3D:
				(hat as Node3D).visible = false
	if info.get("static", false):
		# Greeter: stays put, idling, until clicked.
		state = State.WAIT
		_timer = INF
		set_expression("smile")
	elif _route.is_empty():
		_next_destination()
	else:
		_target = _route.pop_front()
		state = State.ARRIVE


func interact() -> void:
	set_expression("smile")
	clicked.emit(self)


func set_marker(text: String) -> void:
	_marker.text = text
	_marker.visible = not text.is_empty()


## Longest line shown in full above a head; longer ones become an icon.
const BUBBLE_MAX := 30


## A small contextual icon for a long line ("?" a question, "!" an
## exclamation, "…" anything else).
static func bubble_icon(text: String) -> String:
	if text.contains("?"):
		return "?"
	if text.contains("!"):
		return "!"
	return "…"


## A stylised speech bubble above the head for a few seconds. A long line
## shows as a discreet icon; the whole line appears when the mouse is over
## the person (HudLayout).
func say(text: String, seconds := 3.0) -> void:
	_bubble.set_meta("full_text", text)
	_bubble.set_meta("icon_text", text if text.length() <= BUBBLE_MAX else bubble_icon(text))
	_bubble.text = str(_bubble.get_meta("icon_text"))
	_bubble.visible = true
	_bubble.modulate.a = 0.0
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble_tween = create_tween()
	_bubble_tween.tween_property(_bubble, "modulate:a", 1.0, 0.2)
	_bubble_tween.tween_interval(seconds)
	_bubble_tween.tween_property(_bubble, "modulate:a", 0.0, 0.4)
	_bubble_tween.tween_callback(func(): _bubble.visible = false)
	# Speaking: the mouth moves, the head nods, a hand gestures.
	talk(minf(seconds, 2.6))


## Talking for a while (lip-flap, nods and a hand gesture; _update_talk).
var _expression := "neutral"
var _talk_until := 0
var _flap := 0.0
var _mouth_open := false
var _was_talking := false


func talk(seconds := 2.0) -> void:
	_talk_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func _update_talk(delta: float) -> void:
	var talking := Time.get_ticks_msec() < _talk_until
	if talking:
		_was_talking = true
		_flap -= delta
		if _flap <= 0.0 and not _mouth_shapes.is_empty():
			_flap = randf_range(0.08, 0.16)
			_mouth_open = not _mouth_open
			var shut := "MouthSmile" if _expression == "smile" else "MouthNeutral"
			for key in _mouth_shapes:
				(_mouth_shapes[key] as Node3D).visible = key == ("MouthO" if _mouth_open else shut)
		_head.rotation.x = sin(_time * 7.0) * 0.07
		if not gesturing and _arms.size() > 1 and state != State.WALK and state != State.ARRIVE and state != State.LEAVE:
			(_arms[1] as Node3D).rotation.x = -0.45 + sin(_time * 4.0) * 0.25
	elif _was_talking:
		_was_talking = false
		_mouth_open = false
		set_expression(_expression)
		_head.rotation.x = 0.0
		if not gesturing and _arms.size() > 1:
			(_arms[1] as Node3D).rotation.x = 0.0


## A joyful little nod (a sale done, a thank-you).
func nod() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		tween.tween_property(_head, "rotation:x", 0.22, 0.14)
		tween.tween_property(_head, "rotation:x", 0.0, 0.14)


## Little hearts floating up over the head, with a smile.
## A friendly wave with the right hand.
func wave() -> void:
	if gesturing:
		return
	gesturing = true
	var arm: Node3D = _arms[1]
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(arm, "rotation:z", 2.5, 0.25)
	for i in 3:
		tween.tween_property(arm, "rotation:z", 2.15, 0.16)
		tween.tween_property(arm, "rotation:z", 2.6, 0.16)
	tween.tween_property(arm, "rotation:z", 0.0, 0.3)
	tween.tween_callback(func(): gesturing = false)


func cheer(hearts := 3) -> void:
	set_expression("smile")
	for i in hearts:
		var heart := Label3D.new()
		heart.text = "♥"
		heart.font_size = 64
		heart.pixel_size = 0.004
		heart.modulate = Color(0.95, 0.42, 0.5)
		heart.outline_modulate = Color(1, 1, 1, 0.9)
		heart.outline_size = 10
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.no_depth_test = true
		heart.position = Vector3(randf_range(-0.2, 0.2), 1.9, randf_range(-0.1, 0.1))
		add_child(heart)
		var tween := heart.create_tween().set_parallel()
		tween.tween_property(heart, "position:y", 2.6 + randf() * 0.2, 1.4).set_delay(i * 0.18)
		tween.tween_property(heart, "modulate:a", 0.0, 1.4).set_delay(i * 0.18)
		tween.chain().tween_callback(heart.queue_free)


## "neutral", "smile", "surprised" or "thinking".
func set_expression(expression: String) -> void:
	_expression = expression
	# The sculpted face: one mouth shape shown per expression.
	if not _mouth_shapes.is_empty():
		var wanted: String = MOUTHS.get(expression, "MouthNeutral")
		for key in _mouth_shapes:
			(_mouth_shapes[key] as Node3D).visible = key == wanted
	# A model with a face from Blender blends its Happy / Surprised /
	# Sad_Sick shapes.
	if _has_model:
		CharacterLook.set_expression(self, expression)
	# Mouth: five dots shaped into a line, a smile, an "o" or a little pout.
	for i in _mouth.size():
		var x := (i - 2) * 0.014
		var y := 0.0
		match expression:
			"smile":
				y = absf(i - 2) * absf(i - 2) * 0.004
			"surprised":
				var a := i / 5.0 * TAU
				x = cos(a) * 0.012
				y = sin(a) * 0.014
			"thinking":
				y = (i - 2) * 0.003
			"sad":
				y = -absf(i - 2) * absf(i - 2) * 0.004
		_mouth[i].position = Vector3(x, -0.07 + y, 0.142)
	var lift: float = {"smile": 0.008, "surprised": 0.018, "thinking": -0.004, "sad": 0.004}.get(expression, 0.0)
	for i in _brows.size():
		_brows[i].position.y = 0.065 + lift
		var tilt := 0.0
		if expression == "thinking" and i == 0:
			tilt = 0.15
		elif expression == "sad":
			# Inner ends raised: a worried, let-down look.
			tilt = -0.25
		_brows[i].rotation.z = tilt * (1 if i == 0 else -1)


## A soft push away from anyone closer than PERSONAL_SPACE.
const PERSONAL_SPACE := 0.6


func _keep_apart() -> Vector3:
	var push := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("people"):
		if other == self or not (other is Node3D) or not (other as Node3D).is_visible_in_tree():
			continue
		var away := global_position - (other as Node3D).global_position
		away.y = 0.0
		var d := away.length()
		if d < PERSONAL_SPACE and d > 0.001:
			push += away / d * (PERSONAL_SPACE - d) * 2.0
	return push


## Every walk goes round the furniture: a new target is routed on the
## shop's walkable grid (CustomerWaypoints), its corners put in front of it.
func _plan_around_furniture() -> void:
	if _via.has(_target) or room_builder == null or not is_inside_tree():
		return
	var net := CustomerWaypoints.of(get_tree())
	if net == null:
		_via = [_target]
		return
	var points: Array = net.path(global_position, _target)
	_via = points.duplicate()
	if points.size() <= 1:
		_via = [_target]
		return
	for i in range(points.size() - 1, 0, -1):
		_route.push_front(points[i])
	_target = points[0]


## Walks back out (through the door when there is one).
## Accepts any array of points (typed or not): each one is copied into the
## typed route, so a plain [a, b] from another script never fails.
func leave(route: Array = []) -> void:
	if is_instance_valid(_seat):
		_set_standing()
	_seat = null
	state = State.LEAVE
	_route.clear()
	for point in route:
		if point is Vector3:
			_route.append(point)
	if _route.is_empty():
		_route.append(Vector3(room_builder.x_max() + 1.5, 0, global_position.z) if room_builder else global_position + Vector3(6, 0, 0))
	_target = _route.pop_front()


func _process(delta: float) -> void:
	_time += delta
	_marker.position.y = 1.95 + sin(_time * 3.0) * 0.04
	# Micro-vision (the magnifier close-up): no bubbles or badges behind it.
	var hidden := bool(Engine.get_meta("inspecting", false)) or bool(Engine.get_meta("hud_hidden", false))
	if hidden:
		_bubble.visible = false
		if _marker.visible:
			_marker.visible = false
			set_meta("_marker_hidden", true)
	elif has_meta("_marker_hidden"):
		remove_meta("_marker_hidden")
		_marker.visible = not _marker.text.is_empty()
	_update_talk(delta)
	_blink -= delta
	if _blink <= 0.0:
		_blink = randf_range(3.0, 5.0)
		# A Blender face blinks with its eyelids (the Blink shape).
		if _has_model:
			CharacterLook.blink(self)
		var tween := create_tween()
		for eye in _eyes:
			tween.parallel().tween_property(eye, "scale:y", 0.1, 0.06)
		tween.tween_interval(0.05)
		for eye in _eyes:
			tween.parallel().tween_property(eye, "scale:y", 1.0, 0.08)
	_update_gestures()
	if scripted:
		return
	match state:
		State.ARRIVE, State.WALK, State.LEAVE:
			_walk(delta)
		State.ADMIRE, State.WAIT:
			_idle(delta)
			_timer -= delta
			if _timer <= 0.0:
				set_expression("neutral")
				_next_destination()
		State.SIT:
			_anim_to("sit")
			_timer -= delta
			_head.rotation.y = sin(_time * 0.4) * 0.25
			if _timer <= 0.0 and not _stay:
				_set_standing()
				_next_destination()


## Customers (not the staff) seated with a model read, sip tea, check the
## time... and grow restless when the wait drags on.
func _update_gestures() -> void:
	var seated := state == State.SIT and _has_model and not info.has("role")
	if seated:
		if _gestures == null:
			_gestures = SitGestures.attach(self)
			if _gestures:
				_gestures.restart()
		elif not _gestures.active:
			_gestures.restart()
	elif _gestures and _gestures.active:
		_gestures.stop()


## Switches the model's animation (only when it changes, never per frame).
func _anim_to(name: String) -> void:
	if _has_model and _anim != name:
		_anim = name
		ModelLibrary.play(self, name)


## Walking on the spot (pushed against a wall or someone else): after
## WALK_GIVE_UP seconds within 20 cm of one place, this stop is given up.
var _walk_best := INF
var _walk_stuck := 0.0
var _walk_target := Vector3.INF
var _walk_anchor := Vector3.ZERO
const WALK_GIVE_UP := 4.0


func _walk(delta: float) -> void:
	_anim_to("walk")
	_plan_around_furniture()
	var to := _target - global_position
	to.y = 0
	if _target != _walk_target:
		_walk_target = _target
		_walk_best = INF
		_walk_stuck = 0.0
	var here := Vector3(global_position.x, 0.0, global_position.z)
	if _walk_best == INF or here.distance_to(_walk_anchor) > 0.2:
		_walk_anchor = here
		_walk_best = 0.0
		_walk_stuck = 0.0
	else:
		_walk_stuck += delta
	if to.length() < 0.06 or _walk_stuck > WALK_GIVE_UP:
		_walk_best = INF
		_walk_stuck = 0.0
		if not _route.is_empty():
			_target = _route.pop_front()
			return
		_arrived()
		return
	# Natural walking: speed up and slow down, turn before setting off, and
	# a walk cycle at the real pace (ModelLibrary.sync_walk).
	var heading := atan2(to.x, to.z)
	var turn := absf(wrapf(heading - rotation.y, -PI, PI))
	var wanted := 0.0 if turn > 1.4 else walk_speed * clampf(1.0 - turn / PI * 1.3, 0.35, 1.0)
	if _route.is_empty():
		wanted = minf(wanted, sqrt(2.8 * to.length()) + 0.15)
	_pace = move_toward(_pace, wanted, (1.8 if wanted > _pace else 2.8) * delta)
	if _has_model:
		ModelLibrary.sync_walk(self, _pace, _time)
	var step := to.normalized() * _pace * delta
	global_position += step if step.length() < to.length() else to
	# Step 1: staff and visitors walking on their own tell the RVO avoidance
	# where they go, so customers (CustomerFSM agents) step around them.
	var agent := get_node_or_null("NavAgent") as NavigationAgent3D
	if agent == null:
		agent = NavigationAgent3D.new()
		agent.name = "NavAgent"
		agent.radius = 0.42
		agent.max_speed = 2.2
		agent.avoidance_enabled = true
		add_child(agent)
	agent.velocity = to.normalized() * _pace
	# Personal space: people gently step aside from each other, so no two
	# ever walk through one another or stand in the same spot.
	global_position += _keep_apart() * delta
	global_position.y = 0
	rotation.y = lerp_angle(rotation.y, heading, clampf(delta * 8.0, 0.0, 1.0))
	var swing := sin(_time * 8.0) * 0.5 * clampf(_pace / maxf(walk_speed, 0.1), 0.0, 1.0)
	for i in _legs.size():
		_legs[i].rotation.x = swing * (1 if i == 0 else -1)
		_arms[i].rotation.x = -swing * 0.7 * (1 if i == 0 else -1)
	# A subtle stride (at most 1.5 cm, smooth), no bounce.
	_body.position.y = (0.5 - 0.5 * cos(_time * 16.0)) * 0.015 * clampf(_pace / maxf(walk_speed, 0.1), 0.0, 1.0)
	_head.rotation.y = lerpf(_head.rotation.y, 0.0, 0.1)


## Leg and arm swing at a walking pace (CustomerFSM moves the sculpted
## characters itself and calls this; 0 = standing).
func stride(pace: float) -> void:
	var amount := clampf(pace / maxf(walk_speed, 0.1), 0.0, 1.0)
	var swing := sin(_time * 8.0) * 0.5 * amount
	for i in _legs.size():
		_legs[i].rotation.x = swing * (1 if i == 0 else -1)
	for i in _arms.size():
		if not gesturing:
			_arms[i].rotation.x = -swing * 0.7 * (1 if i == 0 else -1)
	_body.position.y = (0.5 - 0.5 * cos(_time * 16.0)) * 0.015 * amount


func _idle(_delta: float) -> void:
	_anim_to("idle")
	var agent := get_node_or_null("NavAgent") as NavigationAgent3D
	if agent and agent.velocity != Vector3.ZERO and not get("scripted"):
		agent.velocity = Vector3.ZERO
	if _pace > 0.0:
		_pace = 0.0
		if _has_model:
			ModelLibrary.sync_walk(self, 0.0, 0.0)
	for i in _legs.size():
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 0.0, 0.2)
		if not gesturing:
			_arms[i].rotation.x = lerpf(_arms[i].rotation.x, 0.0, 0.2)
	_body.position.y = sin(_time * 1.5) * 0.008
	_head.rotation.x = sin(_time * 0.8) * 0.06 + 0.1


func _arrived() -> void:
	if state == State.LEAVE:
		left.emit(self)
		queue_free()
	elif (state == State.WALK or (state == State.ARRIVE and _stay)) and is_instance_valid(_seat):
		_sit_down()
	elif state == State.ARRIVE:
		_next_destination()
	else:
		state = State.ADMIRE if randf() < 0.7 else State.WAIT
		_timer = randf_range(5.0, 9.0)
		if _face_nearest_plant() and randf() < 0.75:
			set_expression("smile" if randf() < 0.7 else "surprised")
			say(REACTIONS[randi() % REACTIONS.size()], 2.6)


## Goes to look at a plant, or to an armchair to sit down.
func _next_destination() -> void:
	_seat = null
	var chairs := []
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if not node is Node3D:
			continue
		if node.scene_file_path.ends_with("armchair.tscn") and not node.has_meta("_occupied"):
			chairs.append(node)
		elif Catalog.is_plant(node) and node.global_position.y < 0.1:
			plants.append(node)
	if not chairs.is_empty() and randf() < 0.35:
		_seat = chairs[randi() % chairs.size()]
		# Stand in front of the seat (its +Z side), then sit.
		_target = _seat.global_position + _seat.global_basis.z * 0.75
	elif not plants.is_empty():
		var plant: Node3D = plants[randi() % plants.size()]
		var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_target = plant.global_position + side * 0.7
	else:
		_target = global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	if room_builder:
		_target.x = clampf(_target.x, room_builder.x_min + 0.4, room_builder.x_max() - 0.4)
		_target.z = clampf(_target.z, room_builder.z_min + 0.4, room_builder.z_max() - 0.4)
	_target.y = 0
	state = State.WALK


## Walks to a given seat (after the current route) and stays there.
func sit_at(seat: Node3D) -> void:
	_seat = seat
	_stay = true
	var spot := seat.global_position + seat.global_basis.z * 0.75
	spot.y = 0
	if state == State.ARRIVE:
		_route.append(spot)
	else:
		_target = spot
		state = State.WALK


## Sits on a seat. `anchor`: the seat's surface (centre of the cushion, at
## its height), facing the way the sitter faces; models are set on it by
## their measured pelvis (ModelLibrary). `legacy`: where the drawn body (no
## model) stands to look seated.
func place_on_seat(anchor: Transform3D, legacy: Transform3D) -> void:
	if _has_model:
		set_meta("seat_anchor", true)
		global_transform = anchor
		_anim = ""
	else:
		global_transform = legacy


## The seated legs: thighs forward, and for a sculpted character knees
## bent so the shins drop and the feet rest on the floor. With a tween,
## animated over 0.5 s. seated = false straightens them.
func seat_pose(seated: bool, tween: Tween = null) -> void:
	var hip := (-1.2 if not _shins.is_empty() else -1.45) if seated else 0.0
	var knee := 1.2 if seated else 0.0
	for leg in _legs:
		if tween:
			tween.tween_property(leg, "rotation:x", hip, 0.5)
		else:
			leg.rotation.x = hip
	for shin in _shins:
		if tween:
			tween.tween_property(shin, "rotation:x", knee, 0.5)
		else:
			shin.rotation.x = knee


func is_seated() -> bool:
	return state == State.SIT


func _sit_down() -> void:
	state = State.SIT
	set_meta("seat", "chair")
	_timer = randf_range(14.0, 24.0)
	_seat.set_meta("_occupied", true)
	# Collision off while seated (back on when standing up).
	if not has_meta("_layer"):
		set_meta("_layer", collision_layer)
	collision_layer = 0
	# The armchair's cushion: 0.48 m high, a little forward of its centre;
	# the customer glides onto it facing forward.
	var start := global_transform
	var basis := Basis(Vector3.UP, _seat.global_rotation.y)
	place_on_seat(Transform3D(basis, _seat.global_position + Vector3(0, 0.48, 0) + _seat.global_basis.z * 0.06),
		Transform3D(basis, _seat.global_position + Vector3(0, 0.3, 0) + _seat.global_basis.z * 0.05))
	var goal := global_transform
	global_transform = start
	var glide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_property(self, "global_transform", goal, 0.6)
	seat_pose(true, glide)
	for arm in _arms:
		arm.rotation.x = -0.3
	set_expression("smile")
	if _stay:
		say("Bonjour ! Je peux vous parler de mon projet ?", 3.5)
		set_marker("!")
	else:
		say("Qu'est-ce qu'on est bien ici…", 3.0)


func _set_standing() -> void:
	if has_meta("_layer"):
		collision_layer = int(get_meta("_layer"))
		remove_meta("_layer")
	if state == State.SIT:
		var seat_pos := global_position
		global_position = Vector3(seat_pos.x, 0, seat_pos.z) + global_basis.z * 0.7
	if is_instance_valid(_seat):
		_seat.remove_meta("_occupied")
	seat_pose(false)


func _face_nearest_plant() -> bool:
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			var d := global_position.distance_to(node.global_position)
			if d < best_d:
				best_d = d
				best = node
	if best and best_d < 2.0:
		var to := best.global_position - global_position
		rotation.y = atan2(to.x, to.z)
		return true
	return false


func _build() -> void:
	var shirt := _fabric(info.get("shirt", Color(0.55, 0.7, 0.6)))
	var trousers := _fabric(info.get("trousers", Color(0.3, 0.32, 0.4)))
	var skin_color: Color = info.get("skin", Color(0.95, 0.8, 0.68))
	var skin := _material(skin_color, 0.55)
	# Skin lets a little light through: soft, warm shading instead of plastic.
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.4
	skin.subsurf_scatter_skin_mode = true
	skin.rim_enabled = true
	skin.rim = 0.15
	var hair := _material(info.get("hair", Color(0.3, 0.2, 0.14)), 0.55)
	var shoes := _material(Color(0.22, 0.18, 0.16), 0.6)
	_body = Node3D.new()
	add_child(_body)
	# Sculpted Blender characters (tools/blender_stylized_characters.py):
	# the same pivots (hips, shoulders, neck) with modelled parts instead of
	# capsules; the face (eyes, brows, mouth) stays this script's own.
	var kit := _character_kit()
	if kit != "":
		_build_from_kit(kit)
	else:
		_build_primitive_body(shirt, trousers, skin, shoes, skin_color)
	var white := _material(Color(0.98, 0.98, 0.97), 0.3)
	var iris := _material(info.get("eyes", Color(0.35, 0.25, 0.15)), 0.3)
	var dark := _material(Color(0.08, 0.06, 0.06), 0.2)
	var shine := _material(Color(1, 1, 1), 0.1)
	shine.emission_enabled = true
	shine.emission = Color(1, 1, 1)
	var blush := _material(Color(1.0, 0.55, 0.55), 0.9)
	blush.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blush.albedo_color.a = 0.45
	var brow_material := _material((info.get("hair", Color(0.3, 0.2, 0.14)) as Color).darkened(0.2), 0.8)
	if ResourceLoader.exists(FACE_KIT):
		_build_sculpted_face(info.get("eyes", Color(0.35, 0.25, 0.15)), skin_color, (info.get("hair", Color(0.3, 0.2, 0.14)) as Color).darkened(0.2))
	for side in ([] if not _mouth_shapes.is_empty() else [-1, 1]):
		var eye := Node3D.new()
		_head.add_child(eye)
		eye.position = Vector3(side * 0.055, 0.02, 0.125)
		eye.add_child(_part(_sphere(0.03), white, Vector3.ZERO, Vector3(1.0, 1.15, 0.6)))
		eye.add_child(_part(_sphere(0.019), iris, Vector3(0, -0.002, 0.014), Vector3(1.0, 1.0, 0.5)))
		eye.add_child(_part(_sphere(0.01), dark, Vector3(0, -0.002, 0.021), Vector3(1.0, 1.0, 0.5)))
		eye.add_child(_part(_sphere(0.005), shine, Vector3(0.007, 0.008, 0.024)))
		_eyes.append(eye)
		var brow := Node3D.new()
		_head.add_child(brow)
		brow.position = Vector3(side * 0.058, 0.065, 0.13)
		brow.add_child(_part(_capsule(0.007, 0.05), brow_material, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2.0)))
		_brows.append(brow)
		_head.add_child(_part(_sphere(0.026), blush, Vector3(side * 0.085, -0.04, 0.12), Vector3(1.0, 0.6, 0.4)))
	var lips := _material(Color(0.62, 0.28, 0.3), 0.5)
	for i in (0 if not _mouth_shapes.is_empty() else 5):
		var dot := _part(_sphere(0.008), lips, Vector3.ZERO)
		_head.add_child(dot)
		_mouth.append(dot)
	set_expression("neutral")
	# The sculpted heads have their own hair and hat.
	if not _head.has_meta("kit"):
		_build_hair(hair)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 1.75, 0.4)
	shape.shape = box
	shape.position = Vector3(0, 0.87, 0)
	add_child(shape)
	var hitbox := Area3D.new()
	hitbox.name = "ClickHitbox"
	hitbox.collision_layer = CLICK_LAYER
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	hitbox.monitorable = false
	var reach := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.35
	reach.shape = capsule
	reach.position = Vector3(0, 1.15, 0)
	hitbox.add_child(reach)
	add_child(hitbox)

	_marker = Label3D.new()
	_marker.font_size = 72
	_marker.pixel_size = 0.005
	_marker.outline_size = 10
	_marker.modulate = Color(1.0, 0.8, 0.3)
	_marker.outline_modulate = Color(0.35, 0.22, 0.1)
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.visible = false
	add_child(_marker)

	_bubble = Label3D.new()
	_bubble.font_size = 44
	_bubble.pixel_size = 0.004
	_bubble.outline_size = 28
	_bubble.modulate = Color(0.32, 0.22, 0.15)
	_bubble.outline_modulate = Color(1, 0.99, 0.96)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.width = 380
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.position = Vector3(0, 2.15, 0)
	_bubble.visible = false
	add_child(_bubble)


## Which sculpted character this person is ("" = the old rounded shapes):
## info "archetype", else one of the three customers chosen by their name.
const KITS := ["customer_villager", "customer_scholar", "customer_collector"]
const KIT_DIR := "res://assets/models/characters/%s.glb"


func _character_kit() -> String:
	var wanted := str(info.get("archetype", ""))
	var model_id := str(info.get("model", ""))
	if model_id.begins_with("creature"):
		return ""
	# The shop's own people wear the botanist's apron.
	if wanted == "" and (model_id.contains("seller") or model_id.contains("shopkeeper")):
		wanted = "player_botanist"
	if wanted == "":
		wanted = KITS[absi(hash(str(info.get("name", info.get("who", "?"))))) % KITS.size()]
	return wanted if ResourceLoader.exists(KIT_DIR % wanted) else ""


## The sculpted parts on the Visitor's pivots, recoloured for this person
## (materials "Shirt", "Hair", "Skin").
func _build_from_kit(kit: String) -> void:
	var scene := (load(KIT_DIR % kit) as PackedScene).instantiate() as Node3D
	var colours := {"Shirt": info.get("shirt", null), "Hair": info.get("hair", null), "Skin": info.get("skin", Color("#f1c8a6"))}
	var pivots := {}
	for part_name in ["Torso", "Head", "ArmL", "ArmR", "LegL", "LegR", "ShinL", "ShinR"]:
		var part := scene.find_child(part_name, true, false) as Node3D
		if part == null:
			continue
		var pivot := Node3D.new()
		pivot.name = part_name + "Pivot"
		# A shin hangs from its thigh, pivoting at the knee.
		var thigh: String = ("Leg" + part_name.substr(4)) if part_name.begins_with("Shin") else ""
		if thigh != "" and pivots.has(thigh):
			(pivots[thigh] as Node3D).add_child(pivot)
			pivot.position = part.position - (pivots[thigh] as Node3D).position
		else:
			_body.add_child(pivot)
			pivot.position = part.position
		part.owner = null
		for child in part.find_children("*", "", true, false):
			child.owner = null
		part.get_parent().remove_child(part)
		pivot.add_child(part)
		part.transform = Transform3D.IDENTITY
		pivots[part_name] = pivot
		var meshes: Array = part.find_children("*", "MeshInstance3D", true, false)
		if part is MeshInstance3D:
			meshes.append(part)
		for mesh in meshes:
			var instance := mesh as MeshInstance3D
			if instance.mesh == null:
				continue
			for i in instance.mesh.get_surface_count():
				var source := instance.mesh.surface_get_material(i) as BaseMaterial3D
				# "SkinFace" (the painted face texture) takes the skin tone too.
				var key: String = "Skin" if source and source.resource_name.begins_with("Skin") else (source.resource_name if source else "")
				if source and colours.get(key) is Color:
					var tinted := source.duplicate() as BaseMaterial3D
					tinted.albedo_color = colours[key]
					instance.set_surface_override_material(i, tinted)
	scene.free()
	for key in ["LegL", "LegR"]:
		if pivots.has(key):
			_legs.append(pivots[key])
	for key in ["ArmL", "ArmR"]:
		if pivots.has(key):
			_arms.append(pivots[key])
	for key in ["ShinL", "ShinR"]:
		if pivots.has(key):
			_shins.append(pivots[key])
	if pivots.has("Head"):
		_head = pivots["Head"]
	else:
		_head = Node3D.new()
		_body.add_child(_head)
		_head.position = Vector3(0, 1.48, 0)
	_head.set_meta("kit", true)


## The sculpted face parts (tools/blender_face_kit.py): glossy eyes with a
## domed iris in the person's colour and catch-lights, eyelids with a lash
## line, arched brows in their hair colour, soft cheeks and a mouth shape
## for each expression. The meshes are shared by everyone (loaded once).
const FACE_KIT := "res://assets/models/characters/face_kit.glb"
const MOUTHS := {"neutral": "MouthNeutral", "smile": "MouthSmile", "surprised": "MouthO", "thinking": "MouthThinking", "sad": "MouthSad"}
static var _face_meshes := {}
var _mouth_shapes := {}


static func _face_mesh(part: String) -> Mesh:
	if _face_meshes.is_empty():
		var scene := (load(FACE_KIT) as PackedScene).instantiate()
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			_face_meshes[String(node.name)] = (node as MeshInstance3D).mesh
		scene.free()
	return _face_meshes.get(part)


## A mesh of the kit, its named materials recoloured for this person.
func _face_part(part: String, colours: Dictionary, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = _face_mesh(part)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if instance.mesh:
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i) as BaseMaterial3D
			if source and colours.has(source.resource_name):
				var tinted := source.duplicate() as BaseMaterial3D
				tinted.albedo_color = Color(colours[source.resource_name], tinted.albedo_color.a)
				instance.set_surface_override_material(i, tinted)
	parent.add_child(instance)
	instance.position = pos
	return instance


func _build_sculpted_face(iris: Color, skin: Color, brow: Color) -> void:
	for side in [-1, 1]:
		var eye := Node3D.new()
		_head.add_child(eye)
		eye.position = Vector3(side * 0.055, 0.02, 0.125)
		_face_part("Eye", {"Iris": iris}, Vector3.ZERO, eye)
		_eyes.append(eye)
		var lid := _face_part("Lid", {"Skin": skin}, Vector3(side * 0.055, 0.02, 0.125), _head)
		lid.scale.x = side
		var brow_node := Node3D.new()
		_head.add_child(brow_node)
		brow_node.position = Vector3(side * 0.058, 0.065, 0.13)
		var brow_mesh := _face_part("Brow", {"Brow": brow}, Vector3.ZERO, brow_node)
		brow_mesh.scale.x = side
		_brows.append(brow_node)
		_face_part("Blush", {}, Vector3(side * 0.085, -0.04, 0.12), _head)
	var mouth := Node3D.new()
	mouth.name = "Mouth"
	_head.add_child(mouth)
	mouth.position = Vector3(0, -0.07, 0.142)
	for key in ["MouthNeutral", "MouthSmile", "MouthO", "MouthThinking", "MouthSad"]:
		var shape := _face_part(key, {}, Vector3.ZERO, mouth)
		shape.visible = key == "MouthNeutral"
		_mouth_shapes[key] = shape


## The old rounded body (capsules and spheres), when no character model exists.
func _build_primitive_body(shirt: Material, trousers: Material, skin: Material, shoes: Material, skin_color: Color) -> void:
	# Torso, neck, legs with shoes, arms with hands.
	_body.add_child(_part(_capsule(0.17, 0.62), shirt, Vector3(0, 0.98, 0)))
	_body.add_child(_part(_capsule(0.05, 0.14), skin, Vector3(0, 1.3, 0)))
	for side in [-1, 1]:
		var leg := Node3D.new()
		_body.add_child(leg)
		leg.position = Vector3(side * 0.08, 0.7, 0)
		leg.add_child(_part(_capsule(0.065, 0.66), trousers, Vector3(0, -0.32, 0)))
		leg.add_child(_part(_sphere(0.06), shoes, Vector3(0, -0.66, 0.03), Vector3(1.0, 0.6, 1.5)))
		_legs.append(leg)
		var arm := Node3D.new()
		_body.add_child(arm)
		arm.position = Vector3(side * 0.22, 1.2, 0)
		arm.add_child(_part(_capsule(0.05, 0.46), shirt, Vector3(0, -0.2, 0)))
		arm.add_child(_part(_sphere(0.045), skin, Vector3(0, -0.46, 0)))
		_arms.append(arm)

	# Head and face, all facing +Z.
	_head = Node3D.new()
	_body.add_child(_head)
	_head.position = Vector3(0, 1.48, 0)
	_head.add_child(_part(_sphere(0.15), skin, Vector3.ZERO, Vector3(1.0, 1.08, 1.0)))
	for side in [-1, 1]:
		_head.add_child(_part(_sphere(0.035), skin, Vector3(side * 0.15, -0.005, 0)))
	_head.add_child(_part(_sphere(0.022), _material(skin_color.darkened(0.08), 0.7), Vector3(0, -0.025, 0.15)))


## Five hairstyles built from a few rounded shapes.
func _build_hair(hair: Material) -> void:
	var style := str(info.get("hair_style", "bob"))
	_head.add_child(_part(_sphere(0.158), hair, Vector3(0, 0.045, -0.012), Vector3(1.04, 0.86, 1.04)))
	match style:
		"bob":
			_head.add_child(_part(_sphere(0.16), hair, Vector3(0, -0.03, -0.04), Vector3(1.1, 0.9, 0.95)))
			_head.add_child(_part(_capsule(0.04, 0.24), hair, Vector3(0, 0.085, 0.11), Vector3(1, 1, 0.6), Vector3(0, 0, PI / 2.0)))
		"bun":
			_head.add_child(_part(_sphere(0.07), hair, Vector3(0, 0.15, -0.09)))
		"curly":
			for i in 9:
				var a := i / 9.0 * TAU
				_head.add_child(_part(_sphere(0.055), hair, Vector3(cos(a) * 0.12, 0.08 + sin(i * 1.7) * 0.02, sin(a) * 0.1 - 0.02)))
		"long":
			_head.add_child(_part(_capsule(0.12, 0.42), hair, Vector3(0, -0.14, -0.07), Vector3(1.1, 1, 0.6)))
		_:
			pass


func _material(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## Cloth: a soft woven noise in the colour, with a matching bump.
func _fabric(color: Color) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.25
	var texture := NoiseTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.seamless = true
	texture.noise = noise
	# Only a light weave: from almost white to white.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.84, 0.84, 0.84))
	ramp.set_color(1, Color(1, 1, 1))
	texture.color_ramp = ramp
	var bump := NoiseTexture2D.new()
	bump.width = 64
	bump.height = 64
	bump.seamless = true
	bump.as_normal_map = true
	bump.bump_strength = 4.0
	bump.noise = noise
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.normal_enabled = true
	material.normal_texture = bump
	material.normal_scale = 0.4
	material.uv1_scale = Vector3(6, 6, 6)
	material.roughness = 0.95
	# Keep the colour true: the noise only adds a light weave.
	material.detail_enabled = false
	material.albedo_color = color.lightened(0.12)
	return material


func _part(mesh: Mesh, material: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale = scl
	instance.rotation = rot
	return instance


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = height
	capsule.radial_segments = 12
	capsule.rings = 4
	return capsule


func _sphere(radius: float) -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	return sphere

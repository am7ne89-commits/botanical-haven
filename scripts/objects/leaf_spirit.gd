extends StaticBody3D
## Pousse, the shop's leaf spirit (Urban Jungle mascot, beside the cat).
## A little glowing sprite that floats from pot to pot, naps on the woven
## rug by the sunny window, and visits customers who are waiting: they pet
## it, it purrs and glows, and for a while their patience runs down at half
## speed (CounterCustomers.comfort). A click from the player: it glows, and
## mists the plants around it (a little humidity).
## Model: assets/models/creatures/leaf_spirit.glb (tools/blender_urban_jungle.py).

enum Mode { WANDER, HOVER, NAP, VISIT, CUDDLE }

const MODEL := "res://assets/models/creatures/leaf_spirit.glb"
const SPEED := 0.7
const CRUISE := 1.05
const COMFORT_SECONDS := 25.0

var mode := Mode.HOVER
var _target := Vector3.ZERO
var _rest_height := 0.35
var _timer := 2.0
var _time := randf() * 10.0
var _visit: Node3D
var _model: Node3D
var _light: OmniLight3D
var _zzz: Label3D
var _glow := 0.0
var _last_visit := -100000


func _ready() -> void:
	add_to_group("mascot")
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.22
	shape.shape = sphere
	shape.position.y = 0.18
	add_child(shape)
	if ResourceLoader.exists(MODEL):
		_model = (load(MODEL) as PackedScene).instantiate() as Node3D
		_model.scale = Vector3.ONE * 1.3
		add_child(_model)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 1.0, 0.7)
	_light.omni_range = 1.3
	_light.light_energy = 0.35
	_light.shadow_enabled = false
	_light.position.y = 0.25
	add_child(_light)
	_zzz = Label3D.new()
	_zzz.text = "z z"
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.modulate = Color(0.85, 1.0, 0.85)
	_zzz.font_size = 40
	_zzz.outline_size = 8
	_zzz.pixel_size = 0.005
	_zzz.position = Vector3(0.15, 0.55, 0)
	_zzz.visible = false
	add_child(_zzz)


func _process(delta: float) -> void:
	_time += delta
	_timer -= delta
	_glow = move_toward(_glow, 0.0, delta * 0.5)
	_light.light_energy = 0.35 + _glow * 1.2 + (0.0 if mode != Mode.NAP else -0.15)
	match mode:
		Mode.WANDER, Mode.VISIT:
			_fly(delta)
		Mode.HOVER, Mode.NAP, Mode.CUDDLE:
			if mode == Mode.CUDDLE and is_instance_valid(_visit):
				_face(_visit.global_position)
			if _timer <= 0.0:
				_choose()
	# Bobbing in the air (slower and lower while napping).
	if _model:
		var bob := sin(_time * (1.2 if mode == Mode.NAP else 2.4)) * (0.015 if mode == Mode.NAP else 0.035)
		_model.position.y = bob
		_model.rotation.z = sin(_time * 1.7) * 0.08
	_zzz.visible = mode == Mode.NAP
	if _zzz.visible:
		_zzz.position.y = 0.55 + fmod(_time * 0.2, 0.15)


func _fly(delta: float) -> void:
	var to := _target - global_position
	var flat := Vector3(to.x, 0, to.z)
	# Cruise above the furniture, come down on arrival.
	var height := CRUISE if flat.length() > 0.6 else _target.y
	var step := flat.normalized() * minf(SPEED * delta, flat.length())
	global_position += step
	global_position.y = move_toward(global_position.y, height, delta * 0.8)
	if flat.length() > 0.05:
		_face(global_position + flat)
	if flat.length() < 0.05 and absf(global_position.y - _target.y) < 0.03:
		_arrived()


func _face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 0.15)


func _arrived() -> void:
	if mode == Mode.VISIT:
		if is_instance_valid(_visit):
			_cuddle()
		else:
			_hover(2.0)
		return
	if _target.y < 0.2:
		mode = Mode.NAP
		_timer = randf_range(14.0, 24.0)
	else:
		_hover(randf_range(4.0, 8.0))


func _hover(seconds: float) -> void:
	mode = Mode.HOVER
	_timer = seconds


## Next thing to do: visit a waiting customer, nap on the rug, or drift to a plant.
func _choose() -> void:
	var customer := _waiting_customer()
	if customer and Time.get_ticks_msec() - _last_visit > 20000 and randf() < 0.7:
		_visit = customer
		_last_visit = Time.get_ticks_msec()
		mode = Mode.VISIT
		var side := customer.global_basis.x * 0.45 + customer.global_basis.z * 0.3
		_target = customer.global_position + side
		_target.y = 0.75 if customer.has_method("is_seated") and customer.is_seated() else 0.95
		return
	if randf() < 0.3:
		var rug := _nap_spot()
		if rug != Vector3.INF:
			mode = Mode.WANDER
			_target = rug + Vector3(0, 0.08, 0)
			return
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.is_inside_tree() and Catalog.is_plant(node) and not node.is_in_group("ceiling_hung"):
			plants.append(node)
	mode = Mode.WANDER
	if plants.is_empty():
		_target = global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		_target.y = 0.5
	else:
		var plant: Node3D = plants[randi() % plants.size()]
		var a := randf() * TAU
		_target = plant.global_position + Vector3(cos(a), 0, sin(a)) * 0.45
		_target.y = 0.75


func _waiting_customer() -> Node3D:
	var counter := get_tree().get_first_node_in_group("counter_customers")
	if counter == null:
		return null
	var options := []
	if is_instance_valid(counter.get("_npc")):
		options.append(counter._npc)
	for npc in counter.get("_waiting_npcs").values():
		if is_instance_valid(npc):
			options.append(npc)
	return options[randi() % options.size()] if not options.is_empty() else null


## The woven rug nearest a window, or the floor by the sunny window.
func _nap_spot() -> Vector3:
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) if get_tree().current_scene else null
	var window := Vector3.INF
	if builder and not builder.windows.is_empty():
		var w: Dictionary = builder.windows[0]
		for candidate in builder.windows:
			if int(candidate.wall) == 1:
				w = candidate
				break
		window = Vector3(w.center.x, 0, w.center.z) + (w.basis as Basis).z * 0.9
	var best := Vector3.INF
	var best_d := INF
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and "rug" in str(Catalog.by_scene(node.scene_file_path).get("id", "")):
			var d: float = node.global_position.distance_to(window) if window != Vector3.INF else 0.0
			if d < best_d:
				best_d = d
				best = node.global_position
	return best if best != Vector3.INF else window


## The customer pets the spirit: hearts, a purr, a glow, and patience.
func _cuddle() -> void:
	mode = Mode.CUDDLE
	_timer = 4.0
	_glow = 1.0
	Sfx.play("sparkle", -12.0, 0.7)
	Emotes.heart(_visit)
	if _visit.has_method("set_expression"):
		_visit.set_expression("smile")
	if _visit.has_method("say") and randf() < 0.5:
		_visit.say(tr("Oh, qu'il est mignon !"), 2.0)
	var counter := get_tree().get_first_node_in_group("counter_customers")
	if counter and counter.has_method("comfort"):
		counter.comfort(COMFORT_SECONDS)


## The player clicks it: it glows and mists the plants around.
func interact() -> void:
	_glow = 1.0
	Sfx.play("sparkle", -8.0, 1.1)
	Emotes.heart(self)
	var misted := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.global_position.distance_to(global_position) < 2.0:
			var state := RoomState.plant(node)
			state.humidity = minf(1.0, float(state.get("humidity", 0.5)) + 0.15)
			misted += 1
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Pousse brille de joie et brumise %d plantes autour de lui.") % misted if misted > 0 else tr("Pousse brille de joie !"))
	if mode == Mode.NAP:
		_hover(2.0)


## A new room: appear near the middle, take a breath.
func respawn(builder: Node) -> void:
	global_position = Vector3(builder.x_min + builder.width * 0.5, 0.75, builder.z_min + builder.depth * 0.5)
	_hover(2.0)

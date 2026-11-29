extends Node3D
## Feature 3, the Moss-Wisp familiar (assets/models/props/moss_wisp.glb,
## tools/blender_overhaul_assets.py, 408 triangles): once the Mother Tree's
## harmony reaches AWAKEN_HARMONY %, a small glowing ball of moss awakens
## and helps on its own while you serve, brew and ship:
##   - it flies to the thirstiest plant and waters it (PlantManager.water);
##   - it gathers the coins the plants drop (PlantManager.collect);
##   - with nothing to do, it circles the Mother Tree.
## It flies at about 2 m/s, 1.3 m up, bobbing, with a soft green light and
## a glow (no shadow). Below the harmony threshold it falls asleep (hidden).
## Added by RoomBuilder with every room.

const MODEL := "res://assets/models/props/moss_wisp.glb"
const SPELL_FX := preload("res://scripts/objects/spell_fx.gd")
const AWAKEN_HARMONY := 50
const SPEED := 2.0
const HEIGHT := 1.3
const WORK_PAUSE := 0.8

var _target: Node3D
var _task := ""
var _pause := 0.0
var _scan := 0.5
var _time := 0.0
var _orbit := 0.0
var _awake := false
static var _announced := false


func _ready() -> void:
	name = "MossWisp"
	visible = false
	if ResourceLoader.exists(MODEL):
		var model := (load(MODEL) as PackedScene).instantiate() as Node3D
		model.name = "Model"
		add_child(model)
		for mesh in model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := Sprite3D.new()
	glow.texture = SPELL_FX.soft_dot()
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.modulate = Color(0.55, 1.0, 0.75, 0.55)
	glow.pixel_size = 0.006
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.7)
	light.light_energy = 0.4
	light.omni_range = 1.6
	light.shadow_enabled = false
	add_child(light)


func _manager() -> Node:
	return get_tree().get_first_node_in_group("plant_manager")


func _process(delta: float) -> void:
	_time += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.5
		_check_awake()
		if _awake and (_target == null or not is_instance_valid(_target)) and _pause <= 0.0:
			_pick_task()
	if not _awake:
		return
	var goal := _goal()
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	var step := SPEED * delta
	if flat.length() > step:
		global_position += flat.normalized() * step
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), clampf(delta * 6.0, 0.0, 1.0))
	else:
		global_position = Vector3(goal.x, global_position.y, goal.z)
		if _target != null and is_instance_valid(_target):
			_pause += delta
			if _pause >= WORK_PAUSE:
				_do_task()
	global_position.y = lerpf(global_position.y, HEIGHT + sin(_time * 2.4) * 0.08, clampf(delta * 3.0, 0.0, 1.0))


func _check_awake() -> void:
	var harmony := get_node_or_null("/root/Harmony")
	var wanted: bool = harmony != null and int(harmony.score) >= AWAKEN_HARMONY and _manager() != null
	if wanted == _awake:
		return
	_awake = wanted
	visible = wanted
	if wanted:
		var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
		global_position = (tree.global_position if tree else Vector3.ZERO) + Vector3(0, HEIGHT, 0)
		scale = Vector3.ONE * 0.1
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector3.ONE, 0.6)
		if not _announced:
			_announced = true
			_toast(tr("L'harmonie atteint %d %% : un feu-follet de mousse s'éveille et vient t'aider (arrosage, pièces).") % AWAKEN_HARMONY)


## Coins first (they fade), then the thirstiest plant.
func _pick_task() -> void:
	var manager := _manager()
	if manager == null:
		return
	_task = ""
	_target = null
	var coins := manager.get_node_or_null("Coins")
	if coins:
		var best := INF
		for coin in coins.get_children():
			if coin is Node3D and coin.is_processing():
				var d: float = coin.global_position.distance_to(global_position)
				if d < best:
					best = d
					_target = coin as Node3D
					_task = "coin"
	if _target:
		return
	var limit := float(manager.get("thirsty_level")) if manager.get("thirsty_level") != null else 0.25
	var driest := limit
	for plant in manager.plants():
		var water := float(RoomState.plant(plant).get("water", 1.0))
		if water < driest:
			driest = water
			_target = plant
			_task = "water"


func _goal() -> Vector3:
	if _target != null and is_instance_valid(_target):
		return _target.global_position
	# Idle: a slow circle round the Mother Tree.
	_orbit += get_process_delta_time() * 0.5
	var tree := get_tree().get_first_node_in_group("mother_tree") as Node3D
	var centre: Vector3 = tree.global_position if tree else global_position
	return centre + Vector3(cos(_orbit), 0, sin(_orbit)) * 1.6


func _do_task() -> void:
	var manager := _manager()
	if manager and is_instance_valid(_target):
		if _task == "coin" and _target.is_processing():
			manager.collect(_target)
		elif _task == "water":
			manager.water(_target)
	_target = null
	_task = ""
	_pause = 0.0
	_scan = 0.6


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

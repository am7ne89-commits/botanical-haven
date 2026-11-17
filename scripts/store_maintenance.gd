extends Node3D
## Keeping the shop tidy: every so often a few dead leaves fall on the floor
## or a smudge appears on the shop windows and the glass door (outside).
## Click one to sweep / wipe it. Cleanliness is 100 % with nothing left;
## each evening a spotless shop earns +1 reputation and a messy one (3 or
## more) costs 1. Event-driven: one Timer; messes are saved with the game.

const MAX_MESSES := 6
const DELAY := Vector2(45.0, 95.0)
const LEAF_COLORS := [Color(0.72, 0.42, 0.16), Color(0.62, 0.3, 0.12), Color(0.8, 0.58, 0.22), Color(0.48, 0.36, 0.16)]

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node
@export var room_builder: Node3D
@export var sweep_sound: AudioStream

## [{"type": "leaves" | "smudge", "pos": [x, y, z], "yaw": float}]
var messes: Array = []

var _nodes: Array[Node3D] = []
var _timer: Timer
var _player: AudioStreamPlayer


func _ready() -> void:
	add_to_group("maintenance")
	_player = AudioStreamPlayer.new()
	_player.stream = sweep_sound
	add_child(_player)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_timer)
	add_child(_timer)
	EventBus.day_ended.connect(_on_day_ended)
	if room_save:
		room_save.zone_changed.connect(func(_z): _rebuild.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _rebuild.call_deferred())
	_rebuild.call_deferred()
	_timer.start(randf_range(DELAY.x, DELAY.y))


func get_state() -> Dictionary:
	return {"messes": messes.duplicate(true)}


func set_state(state: Dictionary) -> void:
	messes = state.get("messes", []) if state.get("messes") is Array else []
	if is_node_ready():
		_rebuild.call_deferred()


## 0 to 100.
func cleanliness() -> int:
	return clampi(100 - messes.size() * 15, 0, 100)


func _in_shop() -> bool:
	return room_save != null and str(room_save.zone_info(room_save.current_zone).get("role", "")) == "office"


func _on_timer() -> void:
	_timer.start(randf_range(DELAY.x, DELAY.y))
	if not _in_shop() or messes.size() >= MAX_MESSES or room_builder == null:
		return
	var mess := _smudge_spot() if randf() < 0.4 else _leaf_spot()
	if mess.is_empty():
		return
	messes.append(mess)
	_rebuild()
	if room_save:
		room_save.save_layout()


## A free bit of floor, away from the furniture.
func _leaf_spot() -> Dictionary:
	for attempt in 12:
		var p := Vector3(randf_range(room_builder.x_min + 0.4, room_builder.x_max() - 0.4), 0.0,
			randf_range(room_builder.z_min + 0.4, room_builder.z_max() - 0.4))
		var free := true
		for node in get_tree().get_nodes_in_group("furniture"):
			if not node is Node3D:
				continue
			var size: Vector2 = node.get_meta("footprint", Vector2(0.6, 0.6))
			if absf(node.global_position.x - p.x) * 2.0 < size.x + 0.5 and absf(node.global_position.z - p.z) * 2.0 < size.y + 0.5:
				free = false
				break
		if free:
			return {"type": "leaves", "pos": [p.x, 0.0, p.z], "yaw": randf() * TAU}
	return {}


## On the outside of a shop window or of the glass door.
func _smudge_spot() -> Dictionary:
	var spots := []
	for window in room_builder.windows:
		if int(window.wall) == 1:
			var size: Vector2 = window.size
			spots.append(window.center + Vector3(-0.09, randf_range(-0.3, 0.3) * size.y, randf_range(-0.35, 0.35) * size.x))
	if not room_builder.door.is_empty():
		spots.append(Vector3(room_builder.x_min - 0.16, randf_range(1.2, 1.8), float(room_builder.door.along) + randf_range(-0.3, 0.3)))
	if spots.is_empty():
		return _leaf_spot()
	var p: Vector3 = spots[randi() % spots.size()]
	return {"type": "smudge", "pos": [p.x, p.y, p.z], "yaw": randf() * TAU}


func _rebuild() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()
	if not _in_shop():
		return
	for mess in messes:
		_nodes.append(_build(mess))


func _build(mess: Dictionary) -> Node3D:
	var body := StaticBody3D.new()
	body.set_script(preload("res://scripts/objects/mess_spot.gd"))
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	var p: Array = mess.pos
	body.global_position = Vector3(p[0], p[1], p[2])
	body.clicked.connect(_clean.bind(mess))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(p))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if mess.type == "smudge":
		var dirt := StandardMaterial3D.new()
		dirt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dirt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dirt.albedo_color = Color(0.45, 0.4, 0.32, 0.38)
		dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
		for i in 4:
			var blot := MeshInstance3D.new()
			var disc := QuadMesh.new()
			disc.size = Vector2(rng.randf_range(0.1, 0.22), rng.randf_range(0.06, 0.16))
			blot.mesh = disc
			blot.material_override = dirt
			blot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			blot.rotation = Vector3(0, -PI * 0.5, rng.randf() * TAU)
			blot.position = Vector3(-0.002 * i, rng.randf_range(-0.1, 0.1), rng.randf_range(-0.12, 0.12))
			body.add_child(blot)
		box.size = Vector3(0.1, 0.4, 0.45)
	else:
		for i in 7:
			var leaf := MeshInstance3D.new()
			var blade := SphereMesh.new()
			blade.radius = 0.07
			blade.height = 0.14
			blade.radial_segments = 6
			blade.rings = 3
			leaf.mesh = blade
			var material := StandardMaterial3D.new()
			material.albedo_color = LEAF_COLORS[rng.randi() % LEAF_COLORS.size()]
			material.roughness = 0.8
			leaf.material_override = material
			leaf.scale = Vector3(1.0, 0.12, 0.55)
			var angle := rng.randf() * TAU
			var distance := rng.randf_range(0.0, 0.22)
			leaf.position = Vector3(cos(angle) * distance, 0.008 + i * 0.002, sin(angle) * distance)
			leaf.rotation.y = rng.randf() * TAU
			body.add_child(leaf)
		box.size = Vector3(0.55, 0.08, 0.55)
		shape.position.y = 0.04
	shape.shape = box
	body.add_child(shape)
	return body


func _clean(spot: Node3D, mess: Dictionary) -> void:
	messes.erase(mess)
	_nodes.erase(spot)
	spot.collision_layer = 0
	var tween := spot.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(spot, "scale", Vector3.ONE * 0.01, 0.3)
	tween.tween_callback(spot.queue_free)
	if sweep_sound:
		_player.volume_db = -6.0 + GameSettings.effects_db()
		_player.pitch_scale = randf_range(0.95, 1.08)
		_player.play()
	if economy_ui:
		var what := tr("Vitrine nettoyée") if mess.type == "smudge" else tr("Feuilles balayées")
		economy_ui.show_message("%s · %s %d %%" % [what, tr("propreté"), cleanliness()])
	if room_save:
		room_save.save_layout()


func _on_day_ended(_day: int, _summary: Dictionary) -> void:
	if economy == null:
		return
	if messes.is_empty():
		economy.add_reputation(1)
		if economy_ui:
			economy_ui.show_message(tr("Boutique impeccable : réputation +1"))
	elif messes.size() >= 3:
		economy.add_reputation(-1)
		if economy_ui:
			economy_ui.show_message(tr("Boutique en désordre : réputation -1"))

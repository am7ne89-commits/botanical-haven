extends Node3D
## Plant care and income. Every plant has a water level that slowly drops.
## A watered plant earns money every production cycle, more when it gets
## light (near a window or under a grow light) and more for rarer plants;
## the money appears as a sparkling coin to click. A thirsty plant shows a
## drop icon and stops earning until it is watered.

signal coin_collected(amount: int)

const COIN_SCRIPT := preload("res://scripts/objects/coin.gd")

@export var controller: Node3D
@export var room_builder: Node3D
@export var economy: Node
@export var drop_icon: Texture2D
@export var coin_sound: AudioStream
## Seconds between two payouts of a healthy plant.
@export var production_interval := 10.0
## Seconds for a full plant to become thirsty.
@export var water_duration := 180.0
@export var thirsty_level := 0.25
## Grow lights help plants within this distance.
@export var grow_light_range := 2.6

var _tick := 0.0
var _coins := {}
var _coin_root: Node3D
var _player: AudioStreamPlayer
## Temporary income multiplier (petting the cat) and when it ends (msec).
var _boost := 1.0
var _boost_until := 0


func _ready() -> void:
	_coin_root = Node3D.new()
	_coin_root.name = "Coins"
	add_child(_coin_root)
	_player = AudioStreamPlayer.new()
	_player.stream = coin_sound
	_player.volume_db = -6.0 + GameSettings.effects_db()
	add_child(_player)
	if controller:
		controller.plant_watered.connect(water)


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	var step := _tick
	_tick = 0.0
	for plant in plants():
		_update_plant(plant, step)


func plants() -> Array:
	var result := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			result.append(node)
	return result


## Removes every coin waiting to be collected (when leaving a zone).
func clear_coins() -> void:
	for coin in _coin_root.get_children():
		coin.queue_free()
	_coins.clear()


func water(plant: Node3D) -> void:
	plant.set_meta("water", 1.0)
	_update_icon(plant)


func water_of(plant: Node) -> float:
	return float(plant.get_meta("water", 1.0))


## 0.4 to 1.0 depending on windows and grow lights nearby.
func light_of(plant: Node3D) -> float:
	var light: float = room_builder.window_light_at(plant.global_position) if room_builder else 1.0
	for lamp in get_tree().get_nodes_in_group("grow_light"):
		if lamp is Node3D and bool(lamp.get("on")) and lamp.global_position.distance_to(plant.global_position) <= grow_light_range:
			return 1.0
	return light


## Dollars per production cycle right now (0 when thirsty).
func income_of(plant: Node3D) -> int:
	if water_of(plant) < thirsty_level:
		return 0
	var item := Catalog.by_scene(plant.scene_file_path)
	var boost := _boost if Time.get_ticks_msec() < _boost_until else 1.0
	return maxi(1, roundi(float(item.get("income", 5)) * light_of(plant) * boost))


## Starts (or extends) an income bonus. Returns true if none was running.
func add_boost(multiplier: float, seconds: float) -> bool:
	var fresh := Time.get_ticks_msec() >= _boost_until
	_boost = multiplier
	_boost_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	return fresh


func describe(plant: Node3D) -> Dictionary:
	var item := Catalog.by_scene(plant.scene_file_path)
	return {
		"name": item.get("name", plant.name),
		"rarity": item.get("rarity", ""),
		"water": water_of(plant),
		"light": light_of(plant),
		"income": income_of(plant),
		"thirsty": water_of(plant) < thirsty_level,
	}


func collect(coin: Node3D) -> void:
	var amount: int = coin.value
	for key in _coins.keys():
		if _coins[key] == coin:
			_coins.erase(key)
	if economy:
		economy.add_money(amount)
	coin_collected.emit(amount)
	if coin_sound:
		_player.pitch_scale = randf_range(0.95, 1.1)
		_player.play()
	coin.set_process(false)
	coin.collision_layer = 0
	var tween := coin.create_tween().set_parallel()
	tween.tween_property(coin, "position:y", coin.position.y + 0.5, 0.35)
	tween.tween_property(coin, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(coin.queue_free)


func _update_plant(plant: Node3D, seconds: float) -> void:
	var water := maxf(0.0, water_of(plant) - seconds / water_duration)
	plant.set_meta("water", water)
	_update_icon(plant)
	if water < thirsty_level:
		return
	var timer := float(plant.get_meta("_production", 0.0)) + seconds
	if timer >= production_interval:
		timer -= production_interval
		_pay(plant, income_of(plant))
	plant.set_meta("_production", timer)


func _pay(plant: Node3D, amount: int) -> void:
	var id := plant.get_instance_id()
	var existing = _coins.get(id)
	if is_instance_valid(existing):
		existing.add_value(amount)
		return
	var coin := StaticBody3D.new()
	coin.set_script(COIN_SCRIPT)
	coin.setup(amount, self, plant.global_position + Vector3(0, _top_of(plant) + 0.25, 0))
	_coin_root.add_child(coin)
	_coins[id] = coin


## Height of the top of the plant above its origin, from its collision box.
func _top_of(plant: Node3D) -> float:
	var shape := plant.get_node_or_null("Collision") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return shape.position.y + (shape.shape as BoxShape3D).size.y * 0.5
	return 0.8


func _update_icon(plant: Node3D) -> void:
	var thirsty := water_of(plant) < thirsty_level
	var icon := plant.get_node_or_null("ThirstIcon") as Sprite3D
	if thirsty and icon == null and drop_icon:
		icon = Sprite3D.new()
		icon.name = "ThirstIcon"
		icon.texture = drop_icon
		icon.pixel_size = 0.005
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.no_depth_test = true
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plant.add_child(icon)
		var tween := icon.create_tween().set_loops()
		tween.tween_property(icon, "modulate:a", 0.55, 0.6)
		tween.tween_property(icon, "modulate:a", 1.0, 0.6)
	if icon:
		icon.visible = thirsty
		icon.position = Vector3(0, _top_of(plant) + 0.2, 0)

extends Node
## UrbanLife (autoload): the living Urban Jungle shop.
##   - Pousse, the leaf spirit mascot (LeafSpirit), lives in every room of
##     the shop, beside the cat.
##   - the synergy halo under a pot while it is carried (SynergyHalo), and
##     the Sunlight Grid on the floor while placing (SunlightMap).
##   - the Golden Hour: night bloomers open (NightBloom), and a word when
##     it begins (night collectors come to the counter).
## Checks the room once a second; nothing per frame.

const SPIRIT_SCRIPT := preload("res://scripts/objects/leaf_spirit.gd")

var _builder: Node
var _spirit: Node3D
var _controller: Node
var _halo: Node3D
var _golden := false
## The balcony's striped awning is unrolled (Balcony).
var awning_open := false
var _awning: Node3D
var _warned_cold := false
var _light_map: MeshInstance3D
var _map_told := false
var _tick := 0.0


func _ready() -> void:
	EventBus.weather_changed.connect(_on_weather)


## A word on what the weather changes in the shop.
func _on_weather(mode: int) -> void:
	var text := ""
	match mode:
		1:
			text = tr("Pluie douce : les plantes tropicales poussent plus vite, et des clients cherchent des élixirs réconfortants.")
		3:
			text = tr("Brume matinale : l'air humide fait du bien aux fougères et aux Calathéas.")
		0:
			text = tr("Soleil doré : les boutures s'enracinent plus vite sur le rebord de la fenêtre.")
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if text != "" and ui and ui.has_method("show_message"):
		ui.show_message(text)


func _process(delta: float) -> void:
	_update_light_map()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	var scene := get_tree().current_scene
	if scene == null:
		return
	_hook_controller()
	_night_bloomers()
	_soil_bags()
	_balcony()
	_cork_boards()
	var builder := scene.find_child("RoomBuilder", true, false)
	if builder != _builder:
		_builder = builder
		if _builder and _builder.has_signal("room_changed"):
			_builder.room_changed.connect(_on_room)
		_on_room()


## Cork boards without their pinned photos yet (just placed, room loaded).
func _cork_boards() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and str(node.get("action")) == "corkboard" and not node.has_node("Pinned"):
			PhotoStudio.refresh_boards()
			return


func get_state() -> Dictionary:
	return {"awning_open": awning_open}


func set_state(state: Dictionary) -> void:
	awning_open = bool(state.get("awning_open", false))


## The balcony: the awning against the back parapet, and a word when the
## evening turns cold or it rains on the plants outside.
func _balcony() -> void:
	if not Balcony.here():
		_warned_cold = false
		return
	if not is_instance_valid(_awning) and _builder:
		var path := "res://assets/models/props/balcony_awning.glb"
		if ResourceLoader.exists(path):
			_awning = StaticBody3D.new()
			_awning.set_script(preload("res://scripts/objects/awning.gd"))
			_awning.name = "BalconyAwning"
			_awning.collision_layer = 2
			_awning.add_child((load(path) as PackedScene).instantiate())
			_builder.add_child(_awning)
			_awning.position = Vector3(_builder.x_min + _builder.width * 0.5, 2.2, _builder.z_min + 0.02)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(2.0, 0.4, 0.7)
			shape.shape = box
			shape.position = Vector3(0, -0.15, 0.32)
			_awning.add_child(shape)
			_awning.call("show_state", awning_open, false)
	if Balcony.harsh() and not awning_open and not _warned_cold:
		_warned_cold = true
		_say(tr("Le soir fraîchit sur le balcon : déroule le store (clique dessus) ou rentre les plantes !"))
	elif not Balcony.harsh():
		_warned_cold = false


func toggle_awning() -> void:
	awning_open = not awning_open
	if is_instance_valid(_awning):
		_awning.call("show_state", awning_open, true)
	_say(tr("Store déroulé : les plantes du balcon sont à l'abri.") if awning_open else tr("Store replié : plein soleil sur le balcon !"))
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()


## The three special mixes (SoilMixes) stand beside the potting workshop.
func _soil_bags() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("care_station.tscn") and not node.has_node("SoilBags"):
			var path := "res://assets/models/props/soil_bags.glb"
			if not ResourceLoader.exists(path):
				return
			var bags := (load(path) as PackedScene).instantiate() as Node3D
			bags.name = "SoilBags"
			bags.position = Vector3(0.75, 0, 0.1)
			bags.rotation.y = -0.4
			node.add_child(bags)


## Gives every night-blooming plant its bloom, and announces the golden hour.
func _night_bloomers() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and not node.has_node("NightBloom") and Catalog.is_plant(node):
			if GoldenHour.NIGHT_BLOOMERS.has(str(Catalog.by_scene(node.scene_file_path).get("id", ""))):
				var bloom := Node3D.new()
				bloom.set_script(preload("res://scripts/objects/night_bloom.gd"))
				bloom.name = "NightBloom"
				node.add_child(bloom)
	var golden := GoldenHour.active(get_tree())
	if golden and not _golden:
		_say(tr("Heure Dorée : les fleurs nocturnes s'ouvrent, et des collectionneurs viennent chercher des plantes lumineuses !"))
		Sfx.play("chime", -6.0, 0.8)
	_golden = golden


func _say(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


## The light map shows only while something is being placed.
func _update_light_map() -> void:
	if not is_instance_valid(_light_map) or not is_instance_valid(_controller):
		return
	var placing: bool = _controller.get("_held") != null or bool(_controller.get("decorate_mode"))
	if placing != _light_map.visible:
		_light_map.visible = placing
		if placing and not _map_told:
			_map_told = true
			_say(tr("Carte de lumière : doré = plein soleil, vert = mi-ombre, lavande = ombre. Chaque plante pousse mieux dans son exposition idéale."))


func _hook_controller() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller == _controller:
		return
	_controller = controller
	if _controller == null:
		return
	_controller.target_moved.connect(_on_carried)
	_controller.object_dropped.connect(func(_o): _hide_halo())
	_controller.object_removed.connect(func(_o): _hide_halo())


## A pot being carried: the synergy halo follows it.
func _on_carried(object: Node3D) -> void:
	if not Catalog.is_plant(object):
		return
	if not is_instance_valid(_halo):
		_halo = Node3D.new()
		_halo.set_script(preload("res://scripts/synergy_halo.gd"))
		_halo.name = "SynergyHalo"
		get_tree().current_scene.add_child(_halo)
	var plants := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			plants.append(node)
	_halo.follow(object, plants)


func _hide_halo() -> void:
	if is_instance_valid(_halo):
		_halo.follow(null, [])


func _on_room() -> void:
	if _builder == null or not is_instance_valid(_builder):
		return
	if not is_instance_valid(_light_map):
		_light_map = MeshInstance3D.new()
		_light_map.set_script(preload("res://scripts/sunlight_map.gd"))
		_light_map.name = "SunlightMap"
		get_tree().current_scene.add_child(_light_map)
	_light_map.fit(_builder)
	if not is_instance_valid(_spirit):
		_spirit = StaticBody3D.new()
		_spirit.set_script(SPIRIT_SCRIPT)
		_spirit.name = "LeafSpirit"
		get_tree().current_scene.add_child(_spirit)
	_spirit.respawn(_builder)

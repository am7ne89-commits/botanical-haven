extends Node3D
## Garage & Livraison: the delivery garage and loading bay (zone "garage").
## Dressed with the open double garage door (assets/models/architecture/
## garage_door.glb), the green delivery truck parked inside the bay, the
## shipping manifest desk, a wall rack of garden tools, stacked plant
## crates, soil bags and warm workshop lamps.
##   - Click the truck: the day's bulk shipping orders (DeliveryVan's
##     panel): pack crates, send the truck. When it leaves, the garage's
##     truck drives out through the door and comes back.
##   - Click the manifest desk: upgrade the crate capacity (4 -> 6 -> 8)
##     and the delivery speed (DeliveryVan.upgrade).
## Added by ZoneDressing in the garage.

const TRUCK := "res://assets/models/vehicles/delivery_truck.glb"
const DOOR := "res://assets/models/architecture/garage_door.glb"
const RACK := "res://assets/models/furniture/garage_tool_rack.glb"
const DESK := "res://assets/models/furniture/desk.glb"
const CRATE := "res://assets/models/props/supply_crate.glb"
const SOIL := "res://assets/models/props/soil_bags.glb"
const LAMP := "res://assets/models/furniture/rattan_pendant.glb"
const LANTERN := "res://assets/models/furniture/amber_lantern.glb"

var room_builder: Node3D
var _truck: Node3D
var _truck_home := Vector3.ZERO
var _was_driving := false
var _layer: CanvasLayer
var _list: VBoxContainer


func _ready() -> void:
	name = "Garage"
	add_to_group("garage")
	_build.call_deferred()


func _at(u: float, v: float) -> Vector3:
	return Vector3(float(room_builder.x_min) + u * float(room_builder.width), 0.0, float(room_builder.z_min) + v * float(room_builder.depth))


func _model(path: String, at: Vector3, height: float, yaw := 0.0, width := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var holder := Node3D.new()
	add_child(holder)
	var model := (load(path) as PackedScene).instantiate() as Node3D
	holder.add_child(model)
	var box := ModelLibrary._bounds(model)
	var fit := height / maxf(box.size.y, 0.001)
	if width > 0.0:
		fit = width / maxf(box.size.x, 0.001)
	model.scale = Vector3.ONE * fit
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * fit
	holder.global_position = at
	holder.rotation.y = deg_to_rad(yaw)
	holder.set_meta("size", box.size * fit)
	return holder


func _clickable(holder: Node3D, action: Callable, layer_solid := true) -> void:
	var size: Vector3 = holder.get_meta("size", Vector3.ONE)
	var body := StaticBody3D.new()
	body.collision_layer = 2 | (1 if layer_solid else 0)
	body.collision_mask = 0
	body.set_script(preload("res://scripts/garage_click.gd"))
	body.set("action", action)
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	holder.add_child(body)


func _build() -> void:
	if room_builder == null or not is_inside_tree():
		return
	# The open garage door on the front wall (+Z side), the bay behind it.
	var door := _model(DOOR, _at(0.5, 0.98), 2.9, 0.0, 3.6)
	# The truck in the loading bay, nose to the door.
	_truck = _model(TRUCK, _at(0.5, 0.62), 1.9, -90.0)
	if _truck:
		_truck_home = _truck.global_position
		_clickable(_truck, _open_shipping)
		var label := _label(tr("Camion de livraison · clic"), _truck, 2.3)
		label.visible = true
	var desk := _model(DESK, _at(0.16, 0.3), 0.8, 90.0)
	if desk:
		_clickable(desk, _open_upgrades)
		_label(tr("Bureau des expéditions · clic"), desk, 1.4)
		# The shipping manifest on the desk: a clipboard of papers.
		var paper := _model("res://assets/models/props/botanical_journal.glb", desk.global_position + Vector3(0, 0.8, 0), 0.06)
		if paper:
			paper.rotation.y = 0.4
	_model(RACK, _at(0.84, 0.04), 1.4)
	for k in 5:
		_model(CRATE, _at(0.86 + (k % 2) * 0.07, 0.35 + (k / 2) * 0.12) + Vector3(0, (k % 3) * 0.0, 0), 0.45, randf_range(-10, 10))
	_model(SOIL, _at(0.12, 0.75), 0.5, 30.0)
	_model(SOIL, _at(0.12, 0.86), 0.5, -20.0)
	for u in [0.3, 0.7]:
		var lamp := _model(LAMP, _at(u, 0.45) + Vector3(0, 2.2, 0), 0.6)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.8, 0.55)
		light.light_energy = 1.2
		light.omni_range = 4.5
		light.shadow_enabled = false
		add_child(light)
		light.global_position = _at(u, 0.45) + Vector3(0, 2.0, 0)
	_model(LANTERN, _at(0.04, 0.5), 0.5)
	var delivery := get_tree().get_first_node_in_group("delivery_van")
	if delivery and delivery.has_method("is_driving"):
		_was_driving = delivery.is_driving()


func _label(text: String, holder: Node3D, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 10
	label.modulate = Color("#F6EFE2")
	label.outline_modulate = Color("#2B2620")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	holder.add_child(label)
	label.position = Vector3(0, height, 0)
	return label


func _process(_delta: float) -> void:
	var delivery := get_tree().get_first_node_in_group("delivery_van")
	if delivery == null or not delivery.has_method("is_driving") or _truck == null:
		return
	var driving: bool = delivery.is_driving()
	if driving and not _was_driving:
		_drive_out()
	_was_driving = driving


## The garage's truck drives out through the door and comes back.
func _drive_out() -> void:
	var out := _truck_home + Vector3(0, 0, 9.0)
	var trip: float = get_tree().get_first_node_in_group("delivery_van").trip_factor()
	var tween := _truck.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_truck, "global_position", out, 1.8 * trip).set_ease(Tween.EASE_IN)
	tween.tween_interval(2.5 * trip)
	tween.tween_property(_truck, "global_position", _truck_home, 2.0 * trip).set_ease(Tween.EASE_OUT)
	Sfx.play("truck", -6.0)


func _open_shipping() -> void:
	var delivery := get_tree().get_first_node_in_group("delivery_van")
	if delivery and delivery.has_method("open_panel"):
		delivery.open_panel()


# ------------------------------------------------------------ upgrades ---

func _open_upgrades() -> void:
	if _layer == null:
		_build_panel()
	_refresh()
	_layer.visible = true
	Sfx.play("parchment")


func _build_panel() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 14
	add_child(_layer)
	var panel := PanelContainer.new()
	panel.theme = preload("res://ui/botanical_theme.tres")
	panel.custom_minimum_size = Vector2(460, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	panel.add_child(_list)


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var delivery := get_tree().get_first_node_in_group("delivery_van")
	var title := Label.new()
	title.text = "🚚 " + tr("Bureau des expéditions")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#3E6B48"))
	_list.add_child(title)
	if delivery == null:
		return
	var info := Label.new()
	info.text = tr("Caisses par voyage : %d  ·  Vitesse de livraison : niveau %d") % [int(delivery.capacity()), int(delivery.speed_level) + 1]
	info.add_theme_color_override("font_color", Color("#2B2620"))
	_list.add_child(info)
	for kind in ["capacity", "speed"]:
		var cost: int = delivery.upgrade_cost(kind)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 44)
		var what := tr("Agrandir la soute (+2 caisses)") if kind == "capacity" else tr("Moteur révisé (livraisons plus rapides)")
		button.text = ("%s · %d $" % [what, cost]) if cost > 0 else ("%s · %s" % [what, tr("au maximum")])
		button.disabled = cost <= 0
		button.pressed.connect(func():
			if delivery.upgrade(kind):
				Sfx.play("register", -6.0)
			_refresh())
		_list.add_child(button)
	var ship := Button.new()
	ship.text = tr("Voir les commandes à expédier")
	ship.focus_mode = Control.FOCUS_NONE
	ship.pressed.connect(func():
		_layer.visible = false
		_open_shipping())
	_list.add_child(ship)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _layer.visible = false)
	_list.add_child(close)

extends "res://scripts/objects/model_prop.gd"
## The giant living terrarium (Interactive Living Terrarium): a blown-glass
## cloche on a carved walnut plinth with a whole miniature world inside
## (assets/models/furniture/giant_terrarium.glb, Blender). Click it to fly
## inside: mist it (humidity), breathe magic into it (a golden petal from
## the infusion corner, or a few coins), plant rare micro-plants in its three
## soil patches and harvest them grown. When humidity and magic are both in
## balance, the micro-plants grow twice as fast and tiny firefly spirits
## (firefly_spirit.glb) fly round the glowing mushrooms.
## Saved with the object (get_state / set_state).

const MICRO_MODEL := "res://assets/models/props/micro_plants.glb"
const SPIRIT_MODEL := "res://assets/models/props/firefly_spirit.glb"
const MICRO := {
	"micro_fern": {"name": "Micro-fougère", "price": 10, "node": "Micro_Fern", "seconds": 150.0, "reward": 30},
	"micro_moss": {"name": "Mousse étoilée", "price": 15, "node": "Micro_Moss", "seconds": 200.0, "reward": 45},
	"micro_bloom": {"name": "Fleur-luciole", "price": 25, "node": "Micro_Bloom", "seconds": 260.0, "reward": 75},
}
## The soil patches, in the model's space.
const SLOTS := [Vector3(-0.22, 0.27, 0.12), Vector3(-0.04, 0.27, 0.24), Vector3(0.24, 0.27, -0.12)]
const SPIRITS := 6

var humidity := 0.55
var magic := 0.3
## [{"id": "micro_fern", "growth": 0..1}] or {} per patch.
var slots: Array = [{}, {}, {}]

var _slow := 0.0
var _micro_nodes: Array = [null, null, null]
var _spirits: Array = []
var _spirit_time := 0.0
var _camera: Camera3D
var _previous_camera: Camera3D
var _layer: CanvasLayer
var _info: Label
var _buttons: VBoxContainer


func _ready() -> void:
	super()
	set_process(true)


func get_state() -> Dictionary:
	return {"humidity": humidity, "magic": magic, "slots": slots.duplicate(true)}


func set_state(state: Dictionary) -> void:
	humidity = float(state.get("humidity", humidity))
	magic = float(state.get("magic", magic))
	var saved = state.get("slots", [])
	if saved is Array and saved.size() == 3:
		slots = saved


func balanced() -> bool:
	return humidity >= 0.4 and humidity <= 0.9 and magic >= 0.35 and magic <= 0.9


func _process(delta: float) -> void:
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		_tick_world(1.0)
	_fly_spirits(delta)


func _tick_world(dt: float) -> void:
	humidity = maxf(0.0, humidity - dt * 0.003)
	magic = maxf(0.0, magic - dt * 0.002)
	var rate := 2.0 if balanced() else (1.0 if humidity > 0.2 else 0.0)
	for i in 3:
		var slot: Dictionary = slots[i]
		if slot.is_empty() or float(slot.growth) >= 1.0:
			continue
		slot.growth = minf(1.0, float(slot.growth) + dt / float(MICRO[slot.id].seconds) * rate)
	_show_micro()
	_show_spirits(balanced())
	if _layer and _layer.visible:
		_refresh()


# --------------------------------------------------------- the world ----

func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


func _show_micro() -> void:
	var model := _model()
	if model == null or not ResourceLoader.exists(MICRO_MODEL):
		return
	for i in 3:
		var slot: Dictionary = slots[i]
		var node = _micro_nodes[i]
		if slot.is_empty():
			if is_instance_valid(node):
				node.queue_free()
			_micro_nodes[i] = null
			continue
		if not is_instance_valid(node) or node.get_meta("micro", "") != slot.id:
			if is_instance_valid(node):
				node.queue_free()
			var kit := (load(MICRO_MODEL) as PackedScene).instantiate() as Node3D
			for child in kit.get_children():
				child.visible = String(child.name) == str(MICRO[slot.id].node)
			kit.set_meta("micro", slot.id)
			kit.position = SLOTS[i]
			model.add_child(kit)
			_micro_nodes[i] = kit
			node = kit
		node.scale = Vector3.ONE * lerpf(0.25, 1.0, float(slot.growth))


## The firefly spirits round the mushrooms, when the world is in balance.
func _show_spirits(on: bool) -> void:
	var model := _model()
	if model == null:
		return
	if on and _spirits.is_empty() and ResourceLoader.exists(SPIRIT_MODEL):
		for i in SPIRITS:
			var spirit := (load(SPIRIT_MODEL) as PackedScene).instantiate() as Node3D
			spirit.scale = Vector3.ONE * 1.6
			model.add_child(spirit)
			_spirits.append(spirit)
		var light := OmniLight3D.new()
		light.name = "SpiritLight"
		light.light_color = Color(0.85, 1.0, 0.55)
		light.light_energy = 0.5
		light.omni_range = 0.9
		light.shadow_enabled = false
		light.position = Vector3(0, 0.45, 0)
		model.add_child(light)
		_spirits.append(light)
	elif not on and not _spirits.is_empty():
		for spirit in _spirits:
			if is_instance_valid(spirit):
				spirit.queue_free()
		_spirits.clear()


func _fly_spirits(delta: float) -> void:
	if _spirits.is_empty():
		return
	_spirit_time += delta
	for i in _spirits.size():
		var spirit = _spirits[i]
		if not (spirit is Node3D) or spirit is OmniLight3D:
			continue
		var a := _spirit_time * (0.6 + i * 0.07) + i * TAU / SPIRITS
		var r := 0.16 + 0.08 * sin(_spirit_time * 0.9 + i)
		spirit.position = Vector3(cos(a) * r + 0.05, 0.36 + 0.06 * sin(_spirit_time * 1.7 + i * 1.3), sin(a) * r - 0.02)
		spirit.rotation.y = -a


# -------------------------------------------------------- inside view ----

func interact() -> void:
	_enter()


func _enter() -> void:
	var current := get_viewport().get_camera_3d()
	if current == null or current == _camera:
		return
	_previous_camera = current
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.near = 0.02
	add_child(_camera)
	_camera.global_transform = current.global_transform
	_camera.current = true
	var goal := global_transform * Transform3D(Basis.looking_at(Vector3(0.12, -0.5, -0.75)), Vector3(-0.1, 0.72, 0.5))
	# Through the glass: the cloche fades away as the camera slips inside.
	_glass_visible(false)
	_camera.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(_camera, "global_transform", goal, 1.3)
	_ensure_panel()
	_refresh()
	_layer.visible = true
	Sfx.play("sparkle", -10.0, 0.8)


func _glass_visible(on: bool) -> void:
	var model := _model()
	if model == null:
		return
	for name in ["Glass", "Knob"]:
		var node := model.find_child(name, true, false) as Node3D
		if node:
			node.visible = on


func _leave() -> void:
	_glass_visible(true)
	if _layer:
		_layer.visible = false
	if is_instance_valid(_previous_camera):
		_previous_camera.current = true
	if is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null


func _mist() -> void:
	humidity = minf(1.0, humidity + 0.25)
	Sfx.play("glug", -10.0, 1.4)
	_refresh()
	_save()


func _breathe_magic() -> void:
	var brewing := get_node_or_null("/root/Brewing")
	if brewing and int(brewing.stock.get("golden_petal", 0)) > 0:
		brewing.stock.golden_petal = int(brewing.stock.golden_petal) - 1
	else:
		var economy := get_tree().get_first_node_in_group("economy")
		if economy and not economy.spend(15, tr("Pas assez d'argent pour la magie")):
			return
	magic = minf(1.0, magic + 0.3)
	Sfx.play("sparkle", -6.0, 1.2)
	_refresh()
	_save()


func _plant(index: int, id: String) -> void:
	var economy := get_tree().get_first_node_in_group("economy")
	if economy and not economy.spend(int(MICRO[id].price), tr("Pas assez d'argent pour cette micro-plante")):
		return
	slots[index] = {"id": id, "growth": 0.0}
	_show_micro()
	_refresh()
	_save()


func _harvest(index: int) -> void:
	var slot: Dictionary = slots[index]
	if slot.is_empty() or float(slot.growth) < 1.0:
		return
	var reward := int(MICRO[slot.id].reward)
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(reward)
	slots[index] = {}
	Sfx.play("coin", -4.0)
	_show_micro()
	_toast(tr("Micro-plante récoltée : +%d $") % reward)
	_refresh()
	_save()


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.28, 0.22, 0.88)
	style.border_color = Color(0.75, 0.62, 0.35)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(320, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Terrarium vivant")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	column.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.92, 0.95, 0.88))
	column.add_child(_info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _refresh() -> void:
	if _info == null:
		return
	var state := tr("En équilibre : les esprits-lucioles dansent, les micro-plantes poussent deux fois plus vite.") if balanced() else \
		tr("Garde l'humidité et la magie entre les deux repères pour réveiller les esprits-lucioles.")
	_info.text = "%s  %s\n%s  %s\n\n%s" % [tr("Humidité"), _bar(humidity), tr("Magie"), _bar(magic), state]
	for child in _buttons.get_children():
		child.queue_free()
	_add(tr("Brumiser"), _mist)
	_add(tr("Insuffler de la magie (pétale doré ou 15 $)"), _breathe_magic)
	for i in 3:
		var slot: Dictionary = slots[i]
		if slot.is_empty():
			var row := HFlowContainer.new()
			for id in MICRO:
				var b := Button.new()
				b.text = "%s · %d $" % [tr(str(MICRO[id].name)), int(MICRO[id].price)]
				b.focus_mode = Control.FOCUS_NONE
				b.pressed.connect(_plant.bind(i, id))
				row.add_child(b)
			_buttons.add_child(row)
		elif float(slot.growth) >= 1.0:
			_add(tr("Récolter : %s (+%d $)") % [tr(str(MICRO[slot.id].name)), int(MICRO[slot.id].reward)], _harvest.bind(i))
		else:
			var l := Label.new()
			l.text = "%s · %d %%" % [tr(str(MICRO[slot.id].name)), roundi(float(slot.growth) * 100.0)]
			l.add_theme_color_override("font_color", Color(0.85, 0.95, 0.8))
			_buttons.add_child(l)
	_add(tr("Sortir du terrarium"), _leave)


func _bar(value: float) -> String:
	var n := roundi(value * 10.0)
	return "[" + "■".repeat(n) + "□".repeat(10 - n) + "]"


func _add(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	_buttons.add_child(b)


func _toast(text: String) -> void:
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

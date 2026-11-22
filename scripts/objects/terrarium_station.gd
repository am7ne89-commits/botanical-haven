extends "res://scripts/objects/model_prop.gd"
## The live terrarium station (Blender: assets/models/furniture/
## terrarium_station.glb): a brass-framed bench with three blown-glass
## cloches. Click it to build a little ecosystem in each one, layer by
## layer: potting soil, moss, a fern, then a crystal (a golden petal from
## the infusion corner, or coins). A finished terrarium lights up with
## fireflies inside and sells for a fine price. Saved with the object.

const LAYERS := ["Soil", "Moss", "Fern", "Crystal"]
const LAYER_NAMES := ["Terreau", "Mousse", "Fougère", "Cristal"]
const LAYER_COST := [5, 10, 15, 30]
const PRICE := 260

## Layers built in each cloche (0 empty .. 4 finished).
var jars := [0, 0, 0]

var _flies := {}
var _layer: CanvasLayer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"jars": jars.duplicate()}


func set_state(state: Dictionary) -> void:
	var saved = state.get("jars", [])
	if saved is Array and saved.size() == 3:
		jars = [int(saved[0]), int(saved[1]), int(saved[2])]
	_show.call_deferred()


func _ready() -> void:
	super._ready()
	add_to_group("terrarium_station")
	EventBus.object_placed.connect(_on_placed)
	_show.call_deferred()


func _on_placed(object: Node3D) -> void:
	if object == self:
		_show.call_deferred()


## Each cloche shows the layers built so far, fireflies once finished.
func _show() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	for i in 3:
		for k in LAYERS.size():
			var node := model.find_child("%s_%d" % [LAYERS[k], i + 1], true, false) as Node3D
			if node:
				node.visible = jars[i] > k
		var done: bool = jars[i] >= LAYERS.size()
		if done and not _flies.has(i):
			var mark := model.find_child("Jar_%d" % (i + 1), true, false) as Node3D
			var flies := MagicSparkles.make(Vector3(0.2, 0.2, 0.2), mark.position if mark else Vector3(0, 0.95, 0), 6)
			var light := OmniLight3D.new()
			light.light_color = Color(0.9, 1.0, 0.6)
			light.light_energy = 0.35
			light.omni_range = 0.5
			light.shadow_enabled = false
			light.set_meta("own_evening", true)
			flies.add_child(light)
			model.add_child(flies)
			_flies[i] = flies
		elif not done and _flies.has(i):
			_flies[i].queue_free()
			_flies.erase(i)


func add_layer(i: int) -> void:
	var k: int = jars[i]
	if k >= LAYERS.size():
		return
	var economy := get_tree().get_first_node_in_group("economy")
	# The crystal grows from a golden petal when there is one.
	if k == 3 and int(Brewing.stock.get("golden_petal", 0)) > 0:
		Brewing.stock["golden_petal"] = int(Brewing.stock.get("golden_petal", 0)) - 1
	elif economy and not economy.spend(int(LAYER_COST[k]), tr("Pas assez d'argent pour cette couche")):
		return
	jars[i] = k + 1
	Sfx.play("sparkle" if jars[i] == LAYERS.size() else "clink", -6.0, 1.1)
	_show()
	if jars[i] == LAYERS.size():
		_toast(tr("Terrarium terminé : des lucioles s'y allument !"))
	_refresh()


func sell(i: int) -> void:
	if jars[i] < LAYERS.size():
		return
	jars[i] = 0
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.add_money(PRICE)
	Sfx.play("coin", -4.0)
	_toast(tr("Terrarium vivant vendu : +%d $") % PRICE)
	_show()
	_refresh()


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.88, 0.96)
	style.border_color = Color(0.7, 0.55, 0.25)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(440, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = tr("Station de terrariums vivants")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.36, 0.45, 0.28))
	_body.add_child(title)
	for i in 3:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var built := []
		for k in jars[i]:
			built.append(tr(str(LAYER_NAMES[k])))
		var label := Label.new()
		label.text = "%s %d : %s" % [tr("Cloche"), i + 1, " → ".join(built) if not built.is_empty() else tr("vide")]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", Color(0.3, 0.24, 0.18))
		row.add_child(label)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		if jars[i] >= LAYERS.size():
			b.text = tr("Vendre · %d $") % PRICE
			b.pressed.connect(sell.bind(i))
		else:
			var k: int = jars[i]
			var cost := tr("1 pétale doré") if k == 3 and int(Brewing.stock.get("golden_petal", 0)) > 0 else "%d $" % int(LAYER_COST[k])
			b.text = "%s %s · %s" % [tr("Ajouter"), tr(str(LAYER_NAMES[k])).to_lower(), cost]
			b.pressed.connect(add_layer.bind(i))
		row.add_child(b)
		_body.add_child(row)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	_body.add_child(close)


func _close() -> void:
	_layer.visible = false


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

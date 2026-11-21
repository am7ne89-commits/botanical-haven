extends "res://scripts/objects/model_prop.gd"
## The Grimoire of Enchantments (assets/models/furniture/spell_lectern.glb,
## Blender): a carved oak lectern, an old grimoire open on glowing pages of
## runes, three rune stones floating round it.
## Click it to cast a charm (Spells) on a plant of the shop within REACH:
## Croissance Rapide, Aura Bioluminescente, Floraison Cristalline.

const REACH := 6.0

var _runes: Array = []
var _layer: CanvasLayer
var _body: VBoxContainer


func _ready() -> void:
	super._ready()
	add_to_group("spell_lectern")
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	if _runes.is_empty():
		var model := get_node_or_null("Model")
		if model:
			for i in 3:
				var rune := model.find_child("Rune_%d" % (i + 1), true, false) as Node3D
				if rune:
					rune.set_meta("_rest", rune.position)
					_runes.append(rune)
	for i in _runes.size():
		var rune: Node3D = _runes[i]
		var rest: Vector3 = rune.get_meta("_rest")
		rune.position = rest + Vector3(0, sin(_time * 1.3 + i * 2.1) * 0.04, 0)
		rune.rotation.y = _time * 0.6 + i


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


func _plants() -> Array:
	var out := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.has_meta("plant_state") \
				and (node as Node3D).global_position.distance_to(global_position) <= REACH:
			out.append(node)
	out.sort_custom(func(a, b): return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	return out.slice(0, 6)


func _cast(plant: Node3D, id: String) -> void:
	var economy := get_tree().get_first_node_in_group("economy")
	if not is_instance_valid(plant):
		return
	if economy and not economy.spend(int(Spells.SPELLS[id].price), tr("Pas assez d'argent pour ce charme")):
		return
	Spells.cast(plant, id)
	_rune_flash()
	_toast(tr("Charme lancé : %s sur %s") % [tr(str(Spells.SPELLS[id].name)), _name_of(plant)])
	_refresh()


func _name_of(plant: Node) -> String:
	return plant.display_name() if plant.has_method("display_name") else tr(str(Catalog.by_scene(plant.scene_file_path).get("name", "")))


## The rune stones spin fast and glow for a moment.
func _rune_flash() -> void:
	for rune in _runes:
		var spin := (rune as Node3D).create_tween()
		spin.tween_property(rune, "scale", Vector3.ONE * 1.4, 0.2)
		spin.tween_property(rune, "scale", Vector3.ONE, 0.4)


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.2, 0.95)
	style.border_color = Color(0.55, 0.95, 0.85)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(560, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Grimoire d'Enchantements"), 20, Color(0.6, 1.0, 0.88)))
	var legend := ""
	for id in Spells.SPELLS:
		legend += "%s · %d $\n" % [tr(str(Spells.SPELLS[id].name)), int(Spells.SPELLS[id].price)]
	_body.add_child(_label(legend.strip_edges(), 13, Color(0.85, 0.82, 0.92)))
	var plants := _plants()
	if plants.is_empty():
		_body.add_child(_label(tr("Aucune plante assez proche du grimoire."), 14, Color(0.9, 0.8, 0.7)))
	for plant in plants:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var state := RoomState.plant(plant)
		var current := Spells.active(plant)
		var text := "%s · %s%s" % [_name_of(plant), tr(str(RoomState.STAGE_NAMES[clampi(int(state.stage), 0, 3)])),
			("  ✦ " + tr(str(Spells.SPELLS[current].name))) if current != "" else ""]
		var name_label := _label(text, 14, Color(0.95, 0.92, 0.85))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		for id in Spells.SPELLS:
			var b := Button.new()
			b.text = tr(str(Spells.SPELLS[id].name)).get_slice(" ", 0)
			b.tooltip_text = tr(str(Spells.SPELLS[id].name))
			b.focus_mode = Control.FOCUS_NONE
			b.disabled = (id == "grow" and int(state.stage) >= 3) or current == id
			b.pressed.connect(_cast.bind(plant, id))
			row.add_child(b)
		_body.add_child(row)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	_body.add_child(close)


func _close() -> void:
	_layer.visible = false


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)

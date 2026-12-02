extends Node
## The Magical Menagerie catalogue, in the botanical parchment theme: six
## illustrated cards in two rows (the shop cat, the Ember Dragon, the
## Starlight Owl, the living Mandrake, the Moon Moth, the Moss Golem), each
## with a live 3D portrait turning on a coloured band, its words, its job in
## the shop, its bonuses as chips, its price and an "Adopter" button in its
## colour. Residents show a gold "Résident" ribbon (several live together,
## Menagerie). Adopting pays, closes the window, brings the creature
## onto the floor in front of the camera with a burst of sparkles, and the
## camera takes a short close-up of it, so you see who joined the shop.
## Opened by the "Familier" button of the top bar, and once by itself a
## little after the first arrival. Created by economy_ui.

const OFFER_AFTER := 25.0
const MENAGERIE := preload("res://scripts/menagerie.gd")
const THEME := preload("res://ui/botanical_theme.tres")
const PARCHMENT := Color("#F6EFE2")
const INK := Color("#2B2620")
const SAGE := Color("#3E6B48")
const BRASS := Color("#B5894C")
const ACCENTS := {"cat": Color("#C9773A"), "dragon": Color("#D0532B"), "owl": Color("#4F6FB0")}
const MODELS := {"cat": "res://assets/models/creatures/botanical_cat.glb",
	"dragon": "res://assets/models/creatures/familiar_dragon.glb",
	"owl": "res://assets/models/creatures/familiar_owl.glb"}

var _layer: CanvasLayer
var _turntables: Array[Node3D] = []


func _ready() -> void:
	get_tree().create_timer(OFFER_AFTER).timeout.connect(_offer)


func _familiar() -> Node:
	return get_tree().get_first_node_in_group("familiar")


## First visit: the window opens by itself once.
func _offer() -> void:
	var familiar := _familiar()
	if familiar == null or familiar.offered or str(familiar.kind) != "":
		return
	var ui := get_parent() as Control
	if ui and ui.modulate.a < 0.99:
		get_tree().create_timer(10.0).timeout.connect(_offer)
		return
	familiar.offered = true
	if not is_instance_valid(_layer):
		toggle()


func _process(delta: float) -> void:
	for table in _turntables:
		if is_instance_valid(table):
			table.rotation.y += delta * 0.6


func toggle() -> void:
	if is_instance_valid(_layer):
		_close()
		return
	var familiar := _familiar()
	if familiar == null:
		return
	Sfx.play("parchment")
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var veil := ColorRect.new()
	veil.color = Color(0.1, 0.08, 0.06, 0.45)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close())
	_layer.add_child(veil)
	var panel := PanelContainer.new()
	panel.theme = THEME
	var page := StyleBoxFlat.new()
	page.bg_color = PARCHMENT
	page.border_color = BRASS
	page.set_border_width_all(3)
	page.set_corner_radius_all(18)
	page.set_content_margin_all(24)
	page.shadow_color = Color(0, 0, 0, 0.3)
	page.shadow_size = 16
	panel.add_theme_stylebox_override("panel", page)
	_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "❦ " + tr("Ménagerie magique")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", SAGE)
	head.add_child(title)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(110, 38)
	close.pressed.connect(_close)
	head.add_child(close)
	var intro := Label.new()
	intro.text = tr("Des créatures mi-botaniques mi-magiques qui vivent dans la boutique : chacune a son travail (soigner, arroser, polliniser, chasser les parasites…). Tu peux en adopter plusieurs.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(760, 0)
	intro.add_theme_color_override("font_color", INK)
	box.add_child(intro)
	var rule := ColorRect.new()
	rule.color = BRASS
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	_turntables.clear()
	var ids := ["cat"] + MENAGERIE.CREATURES.keys()
	var row: HBoxContainer = null
	for i in ids.size():
		if i % 3 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			box.add_child(row)
		row.add_child(_card(familiar, str(ids[i])))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.25)
	_recenter.call_deferred(panel)


## One companion: a coloured band, its live portrait, words, bonus chips
## and the button, all the same height as its neighbours.
func _info(familiar: Node, id: String) -> Dictionary:
	if id == "cat":
		var cat: Dictionary = familiar.FAMILIARS["cat"].duplicate()
		cat["price"] = 0
		cat["job"] = "Rassure les clients qui attendent"
		cat["model"] = MODELS["cat"]
		return cat
	return MENAGERIE.CREATURES[id]


func _card(familiar: Node, id: String) -> Control:
	var info := _info(familiar, id)
	var accent: Color = info.get("color", ACCENTS.get(id, SAGE))
	var mine := id == "cat" or MENAGERIE.owns(id)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(250, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#FFFaF0")
	style.border_color = Color("#D9A441") if mine else accent.lerp(PARCHMENT, 0.35)
	style.set_border_width_all(4 if mine else 2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_bottom = 14
	style.content_margin_top = 0
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	# The portrait on a coloured band.
	var band := PanelContainer.new()
	var band_style := StyleBoxFlat.new()
	band_style.bg_color = accent.lerp(PARCHMENT, 0.72)
	band_style.corner_radius_top_left = 12
	band_style.corner_radius_top_right = 12
	band_style.expand_margin_left = 14
	band_style.expand_margin_right = 14
	band.add_theme_stylebox_override("panel", band_style)
	column.add_child(band)
	band.add_child(_portrait(id))
	if mine:
		var ribbon := Label.new()
		ribbon.text = "★ " + tr("Résident de la boutique")
		ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ribbon.add_theme_color_override("font_color", Color("#8A5A12"))
		ribbon.add_theme_font_size_override("font_size", 14)
		column.add_child(ribbon)
	var name_label := Label.new()
	name_label.text = tr(str(info.name))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.add_theme_color_override("font_color", accent.darkened(0.25))
	column.add_child(name_label)
	var text := Label.new()
	text.text = tr(str(info.text))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(222, 0)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 13)
	text.add_theme_color_override("font_color", INK)
	column.add_child(text)
	var job := Label.new()
	job.text = "✦ " + tr(str(info.get("job", "")))
	job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	job.custom_minimum_size = Vector2(222, 0)
	job.add_theme_font_size_override("font_size", 13)
	job.add_theme_color_override("font_color", accent.darkened(0.3))
	column.add_child(job)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 6)
	if float(info.get("patience", 1.0)) > 1.0:
		chips.add_child(_chip(tr("Patience +%d %%") % roundi((float(info.patience) - 1.0) * 100.0)))
	if float(info.get("tips", 1.0)) > 1.0:
		chips.add_child(_chip(tr("Pourboires +%d %%") % roundi((float(info.tips) - 1.0) * 100.0)))
	column.add_child(chips)
	var adopt := Button.new()
	adopt.text = tr("Résident ✓") if mine else tr("Adopter · %d $") % int(info.get("price", 0))
	adopt.disabled = mine
	adopt.focus_mode = Control.FOCUS_NONE
	adopt.custom_minimum_size = Vector2(0, 42)
	adopt.add_theme_font_size_override("font_size", 17)
	var normal := StyleBoxFlat.new()
	normal.bg_color = accent
	normal.set_corner_radius_all(10)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.12)
	var done := normal.duplicate() as StyleBoxFlat
	done.bg_color = Color("#D9A441")
	adopt.add_theme_stylebox_override("normal", normal)
	adopt.add_theme_stylebox_override("hover", hover)
	adopt.add_theme_stylebox_override("pressed", hover)
	adopt.add_theme_stylebox_override("disabled", done)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		adopt.add_theme_color_override(key, Color.WHITE)
	adopt.pressed.connect(_adopt.bind(id))
	column.add_child(adopt)
	return card


func _chip(text: String) -> Control:
	var chip := Label.new()
	chip.text = text
	chip.add_theme_font_size_override("font_size", 12)
	chip.add_theme_color_override("font_color", SAGE.darkened(0.2))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#E4EEDC")
	style.set_corner_radius_all(9)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	chip.add_theme_stylebox_override("normal", style)
	return chip


## A small live 3D portrait: the companion's model turning slowly, lit
## warmly, in its own little world (only while the window is open).
func _portrait(id: String) -> Control:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(222, 150)
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.85)
	env.ambient_light_energy = 0.7
	environment.environment = env
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-35, 30, 0)
	world.add_child(sun)
	var table := Node3D.new()
	world.add_child(table)
	var size := 0.4
	var familiar := _familiar()
	var path: String = str(_info(familiar, id).get("model", MODELS.get(id, ""))) if familiar else str(MODELS.get(id, ""))
	if path != "" and ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		table.add_child(model)
		var box := ModelLibrary._bounds(model)
		var tallest := maxf(box.size.y, maxf(box.size.x, box.size.z))
		var fit := 0.4 / maxf(tallest, 0.001)
		model.scale = Vector3.ONE * fit
		model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * fit
		size = box.size.y * fit
	_turntables.append(table)
	var camera := Camera3D.new()
	camera.fov = 32.0
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, size * 0.75 + 0.12, 0.95), Vector3(0, size * 0.45, 0), Vector3.UP)
	return frame


func _recenter(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	var wanted := panel.get_combined_minimum_size()
	# Too big for a small window: scaled down to fit, with a margin.
	var fit := minf(1.0, minf((screen.x - 40.0) / wanted.x, (screen.y - 40.0) / wanted.y))
	panel.scale = Vector2.ONE * fit
	panel.position = (screen - wanted * fit) * 0.5


func _adopt(id: String) -> void:
	var familiar := _familiar()
	var menagerie := get_tree().get_first_node_in_group("menagerie")
	if familiar == null or menagerie == null:
		return
	var creature: Node3D = menagerie.adopt(id)
	if creature == null:
		return
	_close()
	_welcome(creature)
	var ui := get_parent()
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Bienvenue à %s ! Son travail : %s.") % [tr(str(MENAGERIE.CREATURES[id].name)), tr(str(MENAGERIE.CREATURES[id].job))])


## The new familiar comes right into view: set down on the floor in the
## middle of the screen, with a ring of light and sparkles.
func _welcome(familiar: Node) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not (familiar is Node3D):
		return
	var pet := familiar as Node3D
	# Right in the middle of the screen, on the floor (indoors the camera
	# aims a little past its pivot, so the pivot can hide behind a plant).
	var aim := pet.global_position
	if camera.has_method("_floor_under"):
		var middle: Vector3 = camera._floor_under(get_viewport().get_visible_rect().size * Vector2(0.5, 0.75))
		if middle != Vector3.INF:
			aim = middle
	var spot := Vector3(aim.x, 0.0, aim.z)
	if familiar.has_method("_is_open"):
		for attempt in 24:
			var a := attempt * 0.9
			var tryspot := spot + Vector3(cos(a), 0, sin(a)) * (0.6 + attempt * 0.08)
			if familiar._is_open(tryspot):
				spot = tryspot
				break
	pet.global_position = spot
	# A creature of the menagerie stays a moment where it arrived.
	if pet.get("_target") != null:
		pet.set("_target", spot)
		pet.set("_wander_timer", 6.0)
	var magic := get_node_or_null("/root/NatureMagic")
	if magic:
		magic._ring(spot, Color(1.0, 0.85, 0.45), 1.4)
		magic._spray(spot + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.55), 0.4)
	var juice := get_node_or_null("/root/Juice")
	if juice:
		juice.glow(pet, Color(1.0, 0.85, 0.45), 2.0)
	# A short close-up on the newcomer (aimed right at it), then back.
	if camera.has_method("cinematic"):
		camera.cinematic(spot + Vector3(0, 0.3, 0), 3.0, 30.0, float(camera.get("_target_yaw")), 1.2)
		get_tree().create_timer(4.0).timeout.connect(func():
			if is_instance_valid(camera) and camera.has_method("end_cinematic"):
				camera.end_cinematic(1.2))


func _close() -> void:
	_turntables.clear()
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null

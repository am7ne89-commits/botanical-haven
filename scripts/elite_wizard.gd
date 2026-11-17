extends Control
## The Elite Wizard: an imposing mage (pointed starry hat, long violet robe,
## staff with a glowing crystal) behind his arcane counter. Magical
## customers go to him; click him to buy rare ingredients, mystic seeds
## (the magical flora) and ready-made vial essences.

const VISITOR_SCRIPT := preload("res://scripts/visitor.gd")
const LOOK := {"model": "npc_elite_wizard", "name": "Maître Elzéar", "role": "Sorcier Élite", "shirt": Color(0.3, 0.2, 0.5), "hair": Color(0.92, 0.92, 0.95),
	"skin": Color(0.9, 0.78, 0.68), "trousers": Color(0.22, 0.14, 0.32), "eyes": Color(0.4, 0.6, 0.9), "hair_style": "long", "static": true}
const SEEDS := ["crystal_mushroom", "neon_flytrap", "moon_flower", "volatile_herb"]
const EXTRACT_PRICE := 12
const ESSENCE_PRICE := 75

@export var economy: Node
@export var economy_ui: Control
@export var room_save: Node
@export var room_builder: Node3D

var _wizard: Node3D
var _panel: PanelContainer
var _list: VBoxContainer


func _ready() -> void:
	add_to_group("elite_wizard")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	if room_save:
		room_save.zone_changed.connect(func(_z): _place.call_deferred())
	EventBus.object_placed.connect(func(_o): _place.call_deferred())
	_place.call_deferred()


func station() -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("wizard_station.tscn"):
			return node
	return null


func _place() -> void:
	var desk := station()
	if desk == null:
		if is_instance_valid(_wizard):
			_wizard.queue_free()
		_wizard = null
		return
	if not is_instance_valid(_wizard):
		_wizard = StaticBody3D.new()
		_wizard.set_script(VISITOR_SCRIPT)
		_wizard.room_builder = room_builder
		_wizard.setup(LOOK, Vector3.ZERO)
		_wizard.name = "EliteWizard"
		_wizard.clicked.connect(func(_w): open())
		var parent: Node = get_tree().current_scene if get_tree().current_scene else self
		parent.add_child(_wizard)
		if not ModelLibrary.has_model("npc_elite_wizard"):
			_dress(_wizard)
		_wizard.set_marker(tr("Sorcier Élite"))
	_wizard.global_transform = desk.wizard_transform()


## Robe, starry hat, beard and a staff with a crystal.
func _dress(npc: Node3D) -> void:
	npc.scale = Vector3.ONE * 1.08
	var head: Node3D = npc.get("_head")
	var body: Node3D = npc.get("_body")
	var robe := StandardMaterial3D.new()
	robe.albedo_color = Color(0.3, 0.2, 0.5)
	robe.roughness = 0.8
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.85, 0.4)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.8, 0.35)
	gold.emission_energy_multiplier = 0.8
	var skirt := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = 0.34
	cone.height = 0.8
	skirt.mesh = cone
	skirt.material_override = robe
	skirt.position.y = 0.4
	body.add_child(skirt)
	var hem := MeshInstance3D.new()
	var band := CylinderMesh.new()
	band.top_radius = 0.345
	band.bottom_radius = 0.345
	band.height = 0.04
	hem.mesh = band
	hem.material_override = gold
	hem.position.y = 0.03
	body.add_child(hem)
	var hat := MeshInstance3D.new()
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.16
	tip.height = 0.5
	hat.mesh = tip
	hat.material_override = robe
	hat.position = Vector3(0, 0.36, -0.02)
	hat.rotation.x = -0.15
	head.add_child(hat)
	var brim := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.28
	disc.bottom_radius = 0.28
	disc.height = 0.025
	brim.mesh = disc
	brim.material_override = robe
	brim.position.y = 0.13
	head.add_child(brim)
	for i in 4:
		var star := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.018
		dot.height = 0.036
		star.mesh = dot
		star.material_override = gold
		star.position = Vector3(sin(i * 1.7) * 0.07, 0.22 + i * 0.07, 0.07 - i * 0.015)
		head.add_child(star)
	var beard := MeshInstance3D.new()
	var tuft := CylinderMesh.new()
	tuft.top_radius = 0.11
	tuft.bottom_radius = 0.02
	tuft.height = 0.4
	beard.mesh = tuft
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.94, 0.94, 0.96)
	beard.material_override = white
	beard.position = Vector3(0, -0.2, 0.09)
	head.add_child(beard)
	var arms: Array = npc.get("_arms")
	var staff := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.018
	rod.bottom_radius = 0.022
	rod.height = 1.6
	staff.mesh = rod
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.2, 0.12)
	staff.material_override = wood
	staff.position = Vector3(0.05, -0.2, 0.08)
	arms[1].add_child(staff)
	var crystal := MeshInstance3D.new()
	var gem := SphereMesh.new()
	gem.radius = 0.05
	gem.height = 0.12
	crystal.mesh = gem
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(0.55, 0.8, 1.0)
	shine.emission_enabled = true
	shine.emission = Color(0.55, 0.8, 1.0)
	shine.emission_energy_multiplier = 1.8
	crystal.material_override = shine
	crystal.position = Vector3(0.05, 0.62, 0.08)
	arms[1].add_child(crystal)
	crystal.add_child(MagicSparkles.make(Vector3(0.15, 0.15, 0.15), Vector3.ZERO, 5))
	# A slow, regal idle: the staff arm forward, the head turning.
	npc.set("gesturing", true)
	arms[1].rotation.x = -0.35
	var idle := npc.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	idle.tween_property(head, "rotation:y", 0.35, 2.4)
	idle.tween_property(head, "rotation:y", -0.35, 2.4)


func open() -> void:
	if is_instance_valid(_wizard):
		_wizard.say(tr("Ingrédients rares, graines mystiques, essences… Choisis bien."), 2.5)
	_refresh()
	_panel.visible = true


func _customers() -> Node:
	return get_tree().get_first_node_in_group("counter_customers")


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	_section(tr("Ingrédients rares"))
	var customers := _customers()
	if customers:
		for id in customers.EXTRACTS:
			_row(tr(customers.EXTRACTS[id].name) + "  (%d)" % int(customers.extracts[id]), EXTRACT_PRICE, _buy_extract.bind(id), "")
	_section(tr("Graines d'espèces mystiques"))
	for id in SEEDS:
		var item := Catalog.get_item(id)
		if not item.is_empty():
			_row(tr(item.name), int(item.price), _buy_seed.bind(id), str(item.icon))
	_section(tr("Essences de fioles (prêtes à l'emploi)"))
	if customers:
		for id in customers.REMEDIES:
			if customers.known.has(id):
				_row(tr(customers.REMEDIES[id].name) + "  (×%d)" % int(customers.prepared.get(id, 0)), ESSENCE_PRICE, _buy_essence.bind(id), "")


func _section(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.42, 0.3, 0.6))
	_list.add_child(label)


func _row(text: String, price: int, action: Callable, icon_path: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if icon_path != "" and ResourceLoader.exists(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	row.add_child(label)
	var buy := Button.new()
	buy.text = "%d $" % price
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(70, 30)
	buy.pressed.connect(action)
	row.add_child(buy)
	_list.add_child(row)


func _buy_extract(id: String) -> void:
	if economy and not economy.spend(EXTRACT_PRICE, tr("Pas assez d'argent pour cet extrait")):
		return
	var customers := _customers()
	customers.extracts[id] = int(customers.extracts[id]) + 1
	_done(tr("Extrait acheté : %s") % tr(customers.EXTRACTS[id].name))


func _buy_seed(id: String) -> void:
	if economy == null or not economy.buy(id):
		return
	_done(tr("%s ajouté à l'inventaire") % tr(Catalog.get_item(id).name))


func _buy_essence(id: String) -> void:
	if economy and not economy.spend(ESSENCE_PRICE, tr("Pas assez d'argent pour cette essence")):
		return
	var customers := _customers()
	customers.prepared[id] = int(customers.prepared.get(id, 0)) + 1
	_done(tr("Essence achetée : %s") % tr(customers.REMEDIES[id].name))


func _done(message: String) -> void:
	if economy_ui:
		economy_ui.show_message(message)
	if room_save:
		room_save.save_layout()
	_refresh()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Maître Elzéar · Sorcier Élite"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.42, 0.3, 0.6))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

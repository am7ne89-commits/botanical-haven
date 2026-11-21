extends Control
## The collection book (Codex du Botaniste, key C): a bound green book on the manager's desk. Opening it
## shows every species (discovered ones named, the others "???"), the hybrids
## made at the lab and the achievements. Every unlocked achievement puts a
## small golden trophy on top of the shelves. Discoveries are saved.
## Event-driven: species are counted when a plant is put down; the book and
## trophies are rebuilt when the room changes or an achievement unlocks.

const BOOK_OFFSET := Vector3(0.42, 0.75, 0.16)
const SHELF_TOP := 1.6

@export var economy_ui: Control
@export var achievements: Node
@export var room_save: Node
@export var room_builder: Node3D

## Species ids already seen in the shop's rooms.
var species := {}
## Magic variants grown from cuttings: {species id: [variant ids]}.
var variants := {}
## Hybrid recipes discovered (greenhouse, botanist's table): {"a+b": {a, b, name}}.
var hybrid_recipes := {}
## Collector tiers already rewarded (indexes in TIERS).
var claimed_tiers := []

## Collector's rewards by tier: species discovered -> what the tier gives
## (claimed from the "Collection" page of the field guide).
const TIERS := [
	{"count": 4, "name": "Herboriste en herbe", "money": 120},
	{"count": 8, "name": "Botaniste confirmé", "money": 300, "seed": true},
	{"count": 12, "name": "Gardien des serres", "money": 500, "reputation": 3},
	{"count": 18, "name": "Maître du Codex", "money": 900, "reputation": 5, "seed": true},
]

var _book: Node3D
var _trophies: Node3D
var _panel: PanelContainer
var _species_list: GridContainer
var _goal_list: VBoxContainer
var _count: Label


func _ready() -> void:
	add_to_group("encyclopedia")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel()
	EventBus.object_placed.connect(_on_placed)
	EventBus.object_placed.connect(func(_o): _place_props.call_deferred())
	EventBus.hybrid_created.connect(func(_p, _i): discover("hybrid"))
	EventBus.hybrid_created.connect(func(_p, info): record_hybrid(info))
	EventBus.plant_propagated.connect(_on_propagated)
	if achievements:
		achievements.unlocked.connect(func(_id): _place_props.call_deferred())
	if room_save:
		room_save.zone_changed.connect(func(_z): _on_room.call_deferred())
	if room_builder:
		room_builder.room_changed.connect(func(): _on_room.call_deferred())
	_on_room.call_deferred()


func get_state() -> Dictionary:
	return {"species": species.keys(), "variants": variants.duplicate(true), "hybrid_recipes": hybrid_recipes.duplicate(true), "claimed_tiers": claimed_tiers.duplicate()}


func set_state(state: Dictionary) -> void:
	species.clear()
	for id in state.get("species", []):
		species[str(id)] = true
	variants = {}
	var saved = state.get("variants", {})
	if saved is Dictionary:
		for id in saved:
			variants[str(id)] = Array(saved[id])
	hybrid_recipes = {}
	var recipes = state.get("hybrid_recipes", {})
	if recipes is Dictionary:
		hybrid_recipes = recipes.duplicate(true)
	claimed_tiers = []
	for i in state.get("claimed_tiers", []):
		claimed_tiers.append(int(i))


## All species in the catalogue (the hybrid counts as one).
static func all_species() -> Array:
	var list := []
	for item in Catalog.items():
		if item.get("category", "") == "plant":
			list.append(item)
	return list


func discovered_count() -> int:
	return species.size()


func discover(id: String) -> void:
	if id.is_empty() or species.has(id):
		return
	species[id] = true
	economy_ui.show_message(tr("Tampon « Découvert » dans le Codex du Botaniste : %s") % tr(str(Catalog.get_item(id).get("name", id))))
	Sfx.play("chime", -10.0)
	if achievements:
		achievements.check()


## A new hybrid recipe (two parent species) written into the codex.
func record_hybrid(info: Dictionary) -> void:
	var a := str(info.get("a", ""))
	var b := str(info.get("b", ""))
	if a == "" or b == "":
		return
	var pair := [a, b]
	pair.sort()
	var key := "%s+%s" % pair
	if hybrid_recipes.has(key):
		return
	hybrid_recipes[key] = {"a": pair[0], "b": pair[1], "name": str(info.get("name", ""))}
	economy_ui.show_message(tr("Nouvelle recette d'hybridation dans le Codex : %s") % str(info.get("name", key)))


## The next collector tier that can be claimed, or -1.
func claimable_tier() -> int:
	for i in TIERS.size():
		if not claimed_tiers.has(i) and discovered_count() >= int(TIERS[i].count):
			return i
	return -1


## Gives a tier's reward: coins, reputation, and a legendary seed (a rare
## species not grown yet, put in the inventory).
func claim_tier(i: int) -> void:
	if i < 0 or i >= TIERS.size() or claimed_tiers.has(i) or discovered_count() < int(TIERS[i].count):
		return
	claimed_tiers.append(i)
	var tier: Dictionary = TIERS[i]
	var economy := get_tree().get_first_node_in_group("economy")
	var bits := []
	if economy:
		if int(tier.get("money", 0)) > 0:
			economy.add_money(int(tier.money))
			bits.append("+%d $" % int(tier.money))
		if int(tier.get("reputation", 0)) > 0:
			economy.add_reputation(int(tier.reputation))
			bits.append(tr("réputation +%d") % int(tier.reputation))
		if bool(tier.get("seed", false)):
			var seed_id := _rare_seed()
			if seed_id != "":
				economy.stock[seed_id] = economy.stock_of(seed_id) + 1
				economy.stock_changed.emit()
				bits.append(tr("graine légendaire : %s") % tr(str(Catalog.get_item(seed_id).get("name", seed_id))))
	Sfx.play("chime", -4.0, 1.2)
	economy_ui.show_message(tr("Palier de collectionneur « %s » : %s") % [tr(str(tier.name)), ", ".join(bits)])
	_refresh()


func _rare_seed() -> String:
	var best := ""
	var best_price := -1
	for item in all_species():
		var id := str(item.id)
		if species.has(id) or id == "hybrid":
			continue
		if int(item.get("price", 0)) > best_price:
			best = id
			best_price = int(item.get("price", 0))
	return best


## A cutting grew into a rare variant: a new line in the codex.
func _on_propagated(_plant: Node3D, id: String, variant: String) -> void:
	discover(id)
	if variant == "":
		return
	var list: Array = variants.get(id, [])
	if not list.has(variant):
		list.append(variant)
		variants[id] = list
		economy_ui.show_message(tr("Nouvelle variante dans le Codex : %s %s") % [tr(str(Catalog.get_item(id).get("name", id))), PlantVariants.label(variant)])


func _on_placed(object: Node3D) -> void:
	if Catalog.is_plant(object):
		discover(str(Catalog.by_scene(object.scene_file_path).get("id", "")))


func _on_room() -> void:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
			if not id.is_empty() and not species.has(id):
				species[id] = true
	if achievements:
		achievements.check()
	_place_props()


# ------------------------------------------------------------ 3D props ----

func _find(scene_suffix: String) -> Node3D:
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with(scene_suffix):
			return node
	return null


func _place_props() -> void:
	# On the manager's desk, or on the counter when there is none.
	var desk := (_find("director_office.tscn") if _find("director_office.tscn") else _find("manager_desk.tscn"))
	var offset := Transform3D(Basis(Vector3.UP, -0.25), Vector3(-0.58, 0.76, 0.1))
	if desk == null:
		desk = _find("/desk.tscn")
		offset = Transform3D(Basis(Vector3.UP, 0.35), BOOK_OFFSET)
	if desk:
		if not is_instance_valid(_book):
			_book = _make_book()
			desk.get_parent().add_child(_book)
		_book.global_transform = desk.global_transform * offset
	elif is_instance_valid(_book):
		_book.queue_free()
		_book = null
	_place_trophies()


## One golden trophy per unlocked achievement, in a row on the shelf top.
func _place_trophies() -> void:
	if is_instance_valid(_trophies):
		_trophies.queue_free()
		_trophies = null
	var shelf := _find("shelf.tscn")
	var won: int = achievements.done.size() if achievements else 0
	if shelf == null or won == 0:
		return
	_trophies = Node3D.new()
	_trophies.name = "GoldTrophies"
	shelf.get_parent().add_child(_trophies)
	_trophies.global_transform = shelf.global_transform * Transform3D(Basis(), Vector3(0, SHELF_TOP + 0.025, 0.02))
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.76, 0.3)
	gold.metallic = 0.9
	gold.roughness = 0.22
	gold.emission_enabled = true
	gold.emission = Color(0.5, 0.36, 0.08)
	gold.emission_energy_multiplier = 0.25
	var plinth := StandardMaterial3D.new()
	plinth.albedo_color = Color(0.16, 0.13, 0.11)
	plinth.roughness = 0.4
	var count := mini(won, 8)
	for i in count:
		var cup := _trophy(gold, plinth)
		cup.position = Vector3((i - (count - 1) * 0.5) * 0.19, 0, 0)
		_trophies.add_child(cup)


func _trophy(gold: Material, plinth: Material) -> Node3D:
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.09, 0.035, 0.09)
	base.mesh = base_mesh
	base.material_override = plinth
	base.position.y = 0.0175
	root.add_child(base)
	var stem := MeshInstance3D.new()
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.008
	stem_mesh.bottom_radius = 0.02
	stem_mesh.height = 0.06
	stem_mesh.radial_segments = 10
	stem.mesh = stem_mesh
	stem.material_override = gold
	stem.position.y = 0.065
	root.add_child(stem)
	var bowl := MeshInstance3D.new()
	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.045
	bowl_mesh.bottom_radius = 0.015
	bowl_mesh.height = 0.07
	bowl_mesh.radial_segments = 14
	bowl.mesh = bowl_mesh
	bowl.material_override = gold
	bowl.position.y = 0.13
	root.add_child(bowl)
	for side in [-1, 1]:
		var handle := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.012
		ring.outer_radius = 0.02
		ring.rings = 8
		ring.ring_segments = 6
		handle.mesh = ring
		handle.material_override = gold
		handle.rotation.x = PI * 0.5
		handle.position = Vector3(side * 0.048, 0.135, 0)
		root.add_child(handle)
	return root


func _make_book() -> Node3D:
	var book := StaticBody3D.new()
	book.set_script(preload("res://scripts/objects/book_prop.gd"))
	book.name = "CollectionBook"
	book.clicked.connect(func(_b): open())
	return book


# ------------------------------------------------------------------- UI ----
# The Codex du Botaniste: an illustrated herbarium. Left page: every species
# as a little picture (a silhouette until it is grown in the shop). Right
# page: the chosen species, its preferences (light, watering, elixir), the
# magic variants grown from its cuttings, and a "Découvert" stamp.

const LIGHT_TEXT := {"sun": "Plein soleil, près d'une fenêtre", "half": "Mi-ombre, lumière douce", "shade": "Ombre douce, loin des vitres"}
const PAPER := Color(0.97, 0.93, 0.84)
const INK := Color(0.32, 0.24, 0.16)
const GREEN_INK := Color(0.25, 0.42, 0.26)

var _detail: VBoxContainer
var _recipe_list: VBoxContainer
var _tier_list: VBoxContainer
var _tabs := {}
var _pages := {}
var _selected := ""


func open() -> void:
	_refresh()
	_panel.visible = true
	Sfx.play("parchment")


func _unhandled_input(event: InputEvent) -> void:
	# C opens and closes the codex.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C and not event.ctrl_pressed:
		if _panel.visible:
			_panel.visible = false
		else:
			open()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for child in _species_list.get_children():
		child.queue_free()
	for child in _goal_list.get_children():
		child.queue_free()
	var all := all_species()
	_count.text = tr("%d / %d espèces découvertes") % [discovered_count(), all.size()]
	for item in all:
		var id := str(item.id)
		var known := species.has(id)
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(76, 86)
		cell.focus_mode = Control.FOCUS_NONE
		cell.flat = id != _selected
		cell.tooltip_text = tr(str(item.name)) if known else "???"
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(str(item.get("icon", ""))):
			icon.texture = load(str(item.icon))
		icon.modulate = Color.WHITE if known else Color(0.2, 0.25, 0.2, 0.35)
		box.add_child(icon)
		var name_label := Label.new()
		name_label.text = tr(str(item.name)) if known else "???"
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_text = true
		name_label.custom_minimum_size.x = 72
		name_label.add_theme_font_size_override("font_size", 11)
		name_label.add_theme_color_override("font_color", INK if known else Color(0.6, 0.57, 0.53))
		box.add_child(name_label)
		cell.add_child(box)
		cell.pressed.connect(_select.bind(id))
		_species_list.add_child(cell)
	if _selected == "" and not all.is_empty():
		_selected = str(all[0].id)
	_show_detail(_selected)
	_refresh_recipes()
	_refresh_collection()
	if achievements == null:
		return
	for goal in achievements.GOALS:
		var won: bool = achievements.done.has(goal.id)
		var row := Label.new()
		row.text = "%s  %s · %s  (%s)" % ["★" if won else "☆", tr(goal.name), tr(goal.description), achievements.progress_text(goal.id)]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(640, 0)
		row.add_theme_font_size_override("font_size", 13)
		row.add_theme_color_override("font_color", Color(0.7, 0.52, 0.12) if won else Color(0.5, 0.45, 0.4))
		_goal_list.add_child(row)


func _select(id: String) -> void:
	_selected = id
	Sfx.play("parchment", -8.0, 1.2)
	_refresh()


## The right page: one species.
func _show_detail(id: String) -> void:
	for child in _detail.get_children():
		child.queue_free()
	var item := Catalog.get_item(id)
	if item.is_empty():
		return
	var known := species.has(id)
	var top := CenterContainer.new()
	top.custom_minimum_size = Vector2(300, 150)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(140, 140)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(str(item.get("icon", ""))):
		picture.texture = load(str(item.icon))
	picture.modulate = Color.WHITE if known else Color(0.2, 0.25, 0.2, 0.3)
	top.add_child(picture)
	if known:
		picture.add_child(_stamp())
	_detail.add_child(top)
	_detail.add_child(_line(tr(str(item.name)) if known else "???", 20, GREEN_INK))
	_detail.add_child(_line("%s · %d $" % [tr(str(item.get("rarity", ""))), int(item.get("price", 0))], 13, Color(0.55, 0.45, 0.35)))
	if not known:
		_detail.add_child(_line(tr("Cultive cette plante dans la boutique pour remplir sa page et recevoir le tampon « Découvert »."), 14, INK))
		return
	var needs: Dictionary = item.get("needs", {})
	var humid := bool(needs.get("humid", false))
	_detail.add_child(_line("☀  " + tr(str(LIGHT_TEXT.get(str(needs.get("light", "half")), "Mi-ombre, lumière douce"))), 14, INK))
	_detail.add_child(_line("💧  " + (tr("Arrosage régulier, aime l'air humide (brumisateur, pluie)") if humid else tr("Laisser sécher la terre entre deux arrosages")), 14, INK))
	_detail.add_child(_line("🌫  " + tr("Humidité idéale : %s") % (tr("forte, 60 à 80 %") if humid else tr("modérée, 30 à 50 %")), 14, INK))
	var magic := str(item.get("rarity", "")) == "Exotique"
	_detail.add_child(_line("⚗  " + (tr("Élixir conseillé : Nectar de Fleur de Lune") if magic else tr("Élixir conseillé : Élixir de Pousse Rapide")), 14, INK))
	_detail.add_child(_line("💰  " + tr("Revenu : %d $ par cycle quand elle est en forme") % int(item.get("income", 0)), 14, INK))
	if Propagation.CUTTABLE.has(id):
		_detail.add_child(_line(tr("Bouturage (table de rempotage)"), 15, GREEN_INK))
		var recipes := {"lumineuse": tr("élixir lunaire"), "variegata": tr("cristal"), "variegata_lunaire": tr("élixir lunaire") + " + " + tr("cristal")}
		for variant in PlantVariants.VARIANTS:
			var grown: bool = variants.get(id, []).has(variant)
			_detail.add_child(_line("%s  %s %s  ·  %s" % ["✦" if grown else "✧", tr(str(item.name)), PlantVariants.label(variant) if grown else "???", recipes[variant]], 13,
				Color(0.65, 0.48, 0.1) if grown else Color(0.55, 0.5, 0.45)))


## The red-ink "Découvert" stamp, tilted on the corner of the picture.
func _stamp() -> Control:
	var stamp := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(0.72, 0.18, 0.14, 0.85)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4)
	stamp.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = tr("DÉCOUVERT")
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.72, 0.18, 0.14, 0.9))
	stamp.add_child(label)
	stamp.position = Vector2(30, 100)
	stamp.rotation = -0.22
	return stamp


func _line(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 300
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## The "Hybridations" page: every pair crossed so far and what it gave.
func _refresh_recipes() -> void:
	for child in _recipe_list.get_children():
		child.queue_free()
	_recipe_list.add_child(_line(tr("Recettes d'hybridation découvertes : %d") % hybrid_recipes.size(), 16, GREEN_INK))
	if hybrid_recipes.is_empty():
		_recipe_list.add_child(_line(tr("Croise deux plantes en fleur dans la serre d'hybridation ou à la table du botaniste pour écrire ta première recette."), 14, INK))
	for key in hybrid_recipes:
		var r: Dictionary = hybrid_recipes[key]
		var a := tr(str(Catalog.get_item(str(r.a)).get("name", r.a)))
		var b := tr(str(Catalog.get_item(str(r.b)).get("name", r.b)))
		var row := _line("✿  %s  ×  %s   →   %s" % [a, b, str(r.get("name", ""))], 14, INK)
		row.custom_minimum_size.x = 640
		_recipe_list.add_child(row)


## The "Collection" page: the collector's tiers and their rewards.
func _refresh_collection() -> void:
	for child in _tier_list.get_children():
		child.queue_free()
	_tier_list.add_child(_line(tr("Espèces découvertes : %d") % discovered_count(), 16, GREEN_INK))
	for i in TIERS.size():
		var tier: Dictionary = TIERS[i]
		var reward := ["%d $" % int(tier.get("money", 0))]
		if int(tier.get("reputation", 0)) > 0:
			reward.append(tr("réputation +%d") % int(tier.reputation))
		if bool(tier.get("seed", false)):
			reward.append(tr("une graine légendaire"))
		var row := HBoxContainer.new()
		var done := claimed_tiers.has(i)
		var reached := discovered_count() >= int(tier.count)
		var text := _line("%s  %s · %d %s  →  %s" % ["★" if done else ("✦" if reached else "☆"), tr(str(tier.name)), int(tier.count), tr("espèces"),
			", ".join(reward)], 14, Color(0.7, 0.52, 0.12) if done else (GREEN_INK if reached else Color(0.5, 0.45, 0.4)))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = tr("Reçu") if done else tr("Recevoir")
		button.disabled = done or not reached
		button.pressed.connect(claim_tier.bind(i))
		row.add_child(button)
		_tier_list.add_child(row)


func _show_page(page: String) -> void:
	for key in _pages:
		_pages[key].visible = key == page
		_tabs[key].flat = key != page


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(720, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = Color(0.36, 0.5, 0.34)
	style.set_border_width_all(6)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Codex du Botaniste"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GREEN_INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	for key in ["Espèces", "Hybridations", "Collection", "Succès et trophées"]:
		var tab := Button.new()
		tab.text = key
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_show_page.bind(key))
		header.add_child(tab)
		_tabs[key] = tab
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	_count = Label.new()
	_count.add_theme_color_override("font_color", INK)
	column.add_child(_count)
	# Species: the herbarium spread over two pages.
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 14)
	var left := ScrollContainer.new()
	left.custom_minimum_size = Vector2(350, 400)
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_species_list = GridContainer.new()
	_species_list.columns = 4
	left.add_child(_species_list)
	spread.add_child(left)
	spread.add_child(VSeparator.new())
	var right := ScrollContainer.new()
	right.custom_minimum_size = Vector2(330, 400)
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	right.add_child(_detail)
	spread.add_child(right)
	column.add_child(spread)
	_pages["Espèces"] = spread
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_goal_list = VBoxContainer.new()
	scroll.add_child(_goal_list)
	column.add_child(scroll)
	_pages["Succès et trophées"] = scroll
	var recipes_scroll := ScrollContainer.new()
	recipes_scroll.custom_minimum_size = Vector2(680, 400)
	recipes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_recipe_list = VBoxContainer.new()
	_recipe_list.add_theme_constant_override("separation", 6)
	recipes_scroll.add_child(_recipe_list)
	column.add_child(recipes_scroll)
	_pages["Hybridations"] = recipes_scroll
	var tiers_scroll := ScrollContainer.new()
	tiers_scroll.custom_minimum_size = Vector2(680, 400)
	tiers_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tier_list = VBoxContainer.new()
	_tier_list.add_theme_constant_override("separation", 8)
	tiers_scroll.add_child(_tier_list)
	column.add_child(tiers_scroll)
	_pages["Collection"] = tiers_scroll
	_show_page("Espèces")

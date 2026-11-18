extends Node
## Courier (autoload): Seed Packs & the Morning Courier. Each morning a
## botanical courier walks up to the shop door and leaves a kraft parcel
## (assets/models/props/seed_packets.glb, node "Parcel") with three
## illustrated seed packets (common, rare, or a rare "mystery" one) and,
## now and then, a special order from the town for the delivery van.
## Click the parcel: the packets flip open one by one (a little sparkle),
## each revealing a seed that goes to the inventory, ready to plant in the
## nursery. Saved ("courier").

const KIT := "res://assets/models/props/seed_packets.glb"
const COMMON_SEEDS := ["bush", "cactus", "mini_cactus", "fern", "pothos", "ivy", "bamboo", "calathea", "sansevieria"]
const RARE_SEEDS := ["monstera", "orchid", "ficus_lyrata", "palm", "bonsai", "dwarf_olive", "boston_fern"]
const MYSTERY_SEEDS := ["glow_calathea", "spark_bud", "moon_flower", "star_fern", "floating_fern", "enchanted_citrus", "star_cactus", "moon_lavender",
	"crystal_mushroom"]
const KINDS := {
	"common": {"name": "Sachet commun", "color": Color(0.5, 0.7, 0.36)},
	"rare": {"name": "Sachet rare", "color": Color(0.36, 0.5, 0.77)},
	"mystery": {"name": "Sachet mystère", "color": Color(0.36, 0.25, 0.48)},
}

## The waiting parcel: [{"kind": "common", "seed": "fern", "open": false}], or [].
var parcel: Array = []
var day := -1

var _tick := 0.0
var _box: Node3D
var _walker: Node3D
var _layer: CanvasLayer
var _panel: PanelContainer
var _cards: HBoxContainer


func _ready() -> void:
	EventBus.day_started.connect(func(new_day, _event): _morning(int(new_day)))


func get_state() -> Dictionary:
	return {"parcel": parcel.duplicate(true), "day": day}


func set_state(state: Dictionary) -> void:
	parcel = state.get("parcel", []) if state.get("parcel") is Array else []
	day = int(state.get("day", -1))


func _morning(new_day: int) -> void:
	if new_day == day:
		return
	day = new_day
	parcel = []
	for i in 3:
		var roll := randf()
		var kind := "mystery" if roll < 0.08 else ("rare" if roll < 0.35 else "common")
		var pool: Array = {"common": COMMON_SEEDS, "rare": RARE_SEEDS, "mystery": MYSTERY_SEEDS}[kind]
		parcel.append({"kind": kind, "seed": str(pool[randi() % pool.size()]), "open": false})
	_town_order()
	_walk_in()


## Now and then the town orders a few plants for the delivery van.
func _town_order() -> void:
	if randf() > 0.5:
		return
	var van := get_tree().current_scene.find_child("DeliveryVan", true, false) if get_tree().current_scene else null
	if van == null or not (van.get("orders") is Array):
		return
	var id: String = ["fern", "pothos", "calathea", "monstera"][randi() % 4]
	var item := Catalog.get_item(id)
	var n := randi_range(2, 3)
	van.orders.append({"id": id, "n": n, "pay": roundi(float(item.get("price", 30)) * n * 1.5 / 5.0) * 5, "town": true})
	_say(tr("Le coursier apporte aussi une commande de la mairie : %d × %s (camionnette).") % [n, tr(str(item.get("name", id)))])


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	if day < 0:
		var calendar := get_tree().get_first_node_in_group("event_manager")
		_morning(int(calendar.day) if calendar else 1)
	if _has_parcel() and not is_instance_valid(_box) and not is_instance_valid(_walker):
		_place_box()


func _has_parcel() -> bool:
	return parcel.any(func(p): return not p.open)


func _builder() -> Node:
	var scene := get_tree().current_scene
	return scene.find_child("RoomBuilder", true, false) if scene else null


## The courier walks from the street to the door, leaves the parcel, goes.
func _walk_in() -> void:
	var builder := _builder()
	if builder == null or builder.door.is_empty() or not ModelLibrary.has_model("customer_person"):
		return
	_walker = Node3D.new()
	_walker.name = "Courier"
	get_tree().current_scene.add_child(_walker)
	ModelLibrary.apply(_walker, "customer_person", Vector2.ZERO)
	ModelLibrary.tint_model(_walker, Color(0.95, 0.7, 0.35))
	var outside: Vector3 = builder.door.outside
	var inside: Vector3 = builder.door.inside
	_walker.global_position = outside
	_walker.look_at(Vector3(inside.x, 0, inside.z), Vector3.UP, true)
	ModelLibrary.play(_walker, "walk")
	var tween := _walker.create_tween()
	tween.tween_property(_walker, "global_position", inside, 3.0)
	tween.tween_callback(func():
		_place_box()
		ModelLibrary.play(_walker, "idle")
		_say(tr("Le coursier botanique a déposé un colis de graines devant la porte !"))
		Sfx.play("bell", -6.0))
	tween.tween_interval(1.2)
	tween.tween_callback(func():
		_walker.look_at(Vector3(outside.x, 0, outside.z), Vector3.UP, true)
		ModelLibrary.play(_walker, "walk"))
	tween.tween_property(_walker, "global_position", outside + (outside - inside).normalized() * 2.0, 3.0)
	tween.tween_callback(_walker.queue_free)


func _place_box() -> void:
	var builder := _builder()
	if builder == null or builder.door.is_empty() or not ResourceLoader.exists(KIT) or is_instance_valid(_box):
		return
	_box = StaticBody3D.new()
	_box.set_script(preload("res://scripts/objects/seed_parcel.gd"))
	_box.name = "SeedParcel"
	_box.collision_layer = 2
	builder.add_child(_box)
	var inside: Vector3 = builder.door.inside
	_box.global_position = inside + Vector3(0.5, 0, 0.6)
	var kit := (load(KIT) as PackedScene).instantiate()
	for child in kit.get_children():
		child.visible = String(child.name) == "Parcel"
	_box.add_child(kit)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.3, 0.32)
	shape.shape = box
	shape.position.y = 0.12
	_box.add_child(shape)
	_box.scale = Vector3.ONE * 0.05
	_box.create_tween().set_trans(Tween.TRANS_ELASTIC).tween_property(_box, "scale", Vector3.ONE, 0.7)


# -------------------------------------------------------- opening -------

func open_parcel() -> void:
	_ensure_panel()
	_refresh()
	_panel.visible = true


func open_packet(index: int, card: Button) -> void:
	var entry: Dictionary = parcel[index]
	if entry.open:
		return
	entry.open = true
	var economy := get_tree().get_first_node_in_group("economy")
	if economy:
		economy.stock[str(entry.seed)] = economy.stock_of(str(entry.seed)) + 1
		economy.stock_changed.emit()
	# Flip the packet over and reveal the seed, with a puff of sparkles.
	card.pivot_offset = card.size * 0.5
	var tween := card.create_tween()
	tween.tween_property(card, "scale", Vector2(0.0, 1.05), 0.16)
	tween.tween_callback(func(): _show_seed(card, entry))
	tween.tween_property(card, "scale", Vector2(1.08, 1.08), 0.18).set_trans(Tween.TRANS_BACK)
	tween.tween_property(card, "scale", Vector2.ONE, 0.12)
	Sfx.play("sparkle", -4.0, 1.3 if entry.kind != "mystery" else 0.9)
	var burst := CPUParticles2D.new()
	burst.one_shot = true
	burst.amount = 30
	burst.lifetime = 0.9
	burst.explosiveness = 0.9
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 80.0
	burst.initial_velocity_max = 180.0
	burst.gravity = Vector2(0, 160)
	burst.scale_amount_min = 3.0
	burst.scale_amount_max = 6.0
	burst.color = Color(1.0, 0.85, 0.45) if entry.kind != "mystery" else Color(0.85, 0.65, 1.0)
	burst.position = card.size * 0.5
	card.add_child(burst)
	burst.emitting = true
	_save()
	if not _has_parcel():
		get_tree().create_timer(1.5).timeout.connect(func():
			if is_instance_valid(_box):
				_box.queue_free())


func _show_seed(card: Button, entry: Dictionary) -> void:
	var item := Catalog.get_item(str(entry.seed))
	card.text = "%s\n%s" % [tr(str(item.get("name", entry.seed))), tr("dans l'inventaire")]
	card.icon = load(str(item.icon)) if ResourceLoader.exists(str(item.get("icon", ""))) else null
	card.disabled = true


func _ensure_panel() -> void:
	if _panel and is_instance_valid(_panel):
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.77, 0.6, 0.42, 0.98)
	style.border_color = Color(0.55, 0.4, 0.26)
	style.set_border_width_all(4)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = tr("Colis de graines du matin")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	var hint := Label.new()
	hint.text = tr("Clique sur un sachet pour l'ouvrir : la graine va dans l'inventaire, prête à planter en pépinière.")
	hint.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	column.add_child(hint)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 14)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cards)


func _refresh() -> void:
	for child in _cards.get_children():
		child.queue_free()
	for i in parcel.size():
		var entry: Dictionary = parcel[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(160, 210)
		card.focus_mode = Control.FOCUS_NONE
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.expand_icon = true
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var style := StyleBoxFlat.new()
		style.bg_color = KINDS[entry.kind].color
		style.set_corner_radius_all(8)
		style.border_color = Color(0.96, 0.92, 0.82)
		style.set_border_width_all(4)
		for state in ["normal", "hover", "pressed", "disabled"]:
			card.add_theme_stylebox_override(state, style)
		card.add_theme_color_override("font_color", Color(1, 0.98, 0.92))
		card.add_theme_color_override("font_disabled_color", Color(1, 0.98, 0.92))
		card.add_theme_color_override("icon_disabled_color", Color.WHITE)
		if entry.open:
			_show_seed(card, entry)
		else:
			card.text = "%s\n\n%s" % [tr(str(KINDS[entry.kind].name)), "?" if entry.kind != "mystery" else "✦ ? ✦"]
			card.pressed.connect(open_packet.bind(i, card))
		_cards.add_child(card)


func _say(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

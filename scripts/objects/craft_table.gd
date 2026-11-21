extends "res://scripts/objects/model_prop.gd"
## The Botanical Craft Table (assets/models/furniture/craft_table.glb, Blender):
## linen ribbon rolls, brass secateurs and twine, a wicker tray of trimmings,
## and three crafts on show.
## The leaves and flowers cut from the shop's plants (PlantManager.prune)
## are no longer thrown away: they land in the tray. Click the table to make
##   a dried-leaf wreath, a bouquet of glowing flowers, a vial of magic
##   pot-pourri (golden petal from the infusion corner, Brewing).
## The finished crafts wait on the table and the counter customers buy one
## on top of their order (CounterCustomers._pay): a high margin, the
## trimmings cost nothing. Saved with the object.

const RECIPES := {
	"wreath": {"name": "Couronne murale de feuilles séchées", "leaf": 6, "flower": 0, "petal": 0, "price": 90, "node": "Wreath"},
	"bouquet": {"name": "Bouquet de fleurs lumineuses", "leaf": 2, "flower": 3, "petal": 0, "price": 140, "node": "Bouquet"},
	"potpourri": {"name": "Fiole de pot-pourri magique", "leaf": 3, "flower": 2, "petal": 1, "price": 180, "node": "Potpourri"},
}
const MAX_CRAFTS := 3
## A plant gives trimmings at most once per this many seconds.
const TRIM_REST := 45.0

var leaves := 0
var flowers := 0
var crafts := {"wreath": 0, "bouquet": 0, "potpourri": 0}
var sold := 0

var _layer: CanvasLayer
var _body: VBoxContainer


func get_state() -> Dictionary:
	return {"leaves": leaves, "flowers": flowers, "crafts": crafts.duplicate(), "sold": sold}


func set_state(state: Dictionary) -> void:
	leaves = int(state.get("leaves", 0))
	flowers = int(state.get("flowers", 0))
	var saved: Dictionary = state.get("crafts", {})
	for id in crafts:
		crafts[id] = int(saved.get(id, 0))
	sold = int(state.get("sold", 0))
	_show_crafts.call_deferred()


func _ready() -> void:
	super()
	add_to_group("craft_table")
	EventBus.object_placed.connect(_on_placed)
	_show_crafts.call_deferred()


func _on_placed(object: Node3D) -> void:
	if object == self:
		_show_crafts.call_deferred()


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


## Secateurs on a plant: its trimmings go to the tray (PlantManager.prune).
## dead: the yellowed leaves cut off. Healthy grown plants give a leaf, a
## blooming or magic one a flower too.
func collect_from(plant: Node3D, dead: int) -> void:
	if Time.get_ticks_msec() < int(plant.get_meta("_craft_trim_until", 0)):
		return
	var state := RoomState.plant(plant)
	var stage := int(state.get("stage", 0))
	var got_leaves := dead + (1 if stage >= 2 else 0)
	var got_flowers := 1 if stage >= 3 or Synergy.is_magic(Catalog.by_scene(plant.scene_file_path)) else 0
	if got_leaves + got_flowers == 0:
		return
	plant.set_meta("_craft_trim_until", Time.get_ticks_msec() + int(TRIM_REST * 1000.0))
	leaves += got_leaves
	flowers += got_flowers
	var bits := []
	if got_leaves > 0:
		bits.append(tr("%d feuille(s)") % got_leaves)
	if got_flowers > 0:
		bits.append(tr("%d fleur(s)") % got_flowers)
	_toast(tr("Pour l'atelier floral : %s") % ", ".join(bits))
	_show_crafts()
	if _layer and _layer.visible:
		_refresh()


func can_make(id: String) -> bool:
	var r: Dictionary = RECIPES[id]
	return leaves >= int(r.leaf) and flowers >= int(r.flower) and int(Brewing.stock.get("golden_petal", 0)) >= int(r.petal) \
		and int(crafts[id]) < MAX_CRAFTS


func make(id: String) -> void:
	if not can_make(id):
		return
	var r: Dictionary = RECIPES[id]
	leaves -= int(r.leaf)
	flowers -= int(r.flower)
	if int(r.petal) > 0:
		Brewing.stock["golden_petal"] = int(Brewing.stock.get("golden_petal", 0)) - int(r.petal)
	crafts[id] = int(crafts[id]) + 1
	Sfx.play("sparkle", -6.0, 1.1)
	_sparkle()
	_show_crafts()
	_toast(tr("Création terminée : %s, en vente au comptoir") % tr(str(r.name)))
	_refresh()


## A counter customer buys one finished craft on top of their order, the
## priciest first; returns the money it brings (0 when none is ready).
func sell_one() -> int:
	var best := ""
	for id in crafts:
		if int(crafts[id]) > 0 and (best == "" or int(RECIPES[id].price) > int(RECIPES[best].price)):
			best = id
	if best == "":
		return 0
	crafts[best] = int(crafts[best]) - 1
	sold += 1
	_show_crafts()
	_toast(tr("Un client emporte aussi : %s, +%d $") % [tr(str(RECIPES[best].name)), int(RECIPES[best].price)])
	return int(RECIPES[best].price)


func crafts_ready() -> int:
	var n := 0
	for id in crafts:
		n += int(crafts[id])
	return n


## The crafts on show on the table: only the ones in stock.
func _show_crafts() -> void:
	var model := get_node_or_null("Model")
	if model == null:
		return
	for id in RECIPES:
		var node := model.find_child(str(RECIPES[id].node), true, false) as Node3D
		if node:
			node.visible = int(crafts[id]) > 0
	var tray := model.find_child("Tray", true, false) as Node3D
	if tray:
		tray.visible = leaves + flowers > 0


func _sparkle() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 1.4
	p.explosiveness = 0.6
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, -0.2, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.88, 0.55)
	quad.material = m
	p.mesh = quad
	add_child(p)
	p.position = Vector3(0, 1.0, 0)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.94, 0.88, 0.96)
	style.border_color = Color(0.55, 0.42, 0.26)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(460, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Atelier de couronnes & bouquets"), 20, Color(0.36, 0.45, 0.28)))
	_body.add_child(_label(tr("Taille tes plantes : leurs feuilles et fleurs arrivent ici au lieu d'être jetées."), 14, Color(0.4, 0.32, 0.22)))
	_body.add_child(_label(tr("Dans le panier : %d feuille(s), %d fleur(s), %d pétale(s) doré(s)") % [leaves, flowers, int(Brewing.stock.get("golden_petal", 0))],
		15, Color(0.3, 0.24, 0.18)))
	for id in RECIPES:
		var r: Dictionary = RECIPES[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var needs := tr("%d feuilles") % int(r.leaf)
		if int(r.flower) > 0:
			needs += " · " + tr("%d fleurs") % int(r.flower)
		if int(r.petal) > 0:
			needs += " · " + tr("%d pétale doré") % int(r.petal)
		var text := _label("%s\n%s  →  %d $  (%s : %d)" % [tr(str(r.name)), needs, int(r.price), tr("prêtes"), int(crafts[id])], 14, Color(0.3, 0.24, 0.18))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var b := _button(tr("Créer"), make.bind(id))
		b.disabled = not can_make(id)
		row.add_child(b)
		_body.add_child(row)
	_body.add_child(_label(tr("Les créations prêtes partent au comptoir avec les commandes des clients."), 13, Color(0.5, 0.42, 0.34)))
	_body.add_child(_button(tr("Fermer"), _close))


func _close() -> void:
	_layer.visible = false


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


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

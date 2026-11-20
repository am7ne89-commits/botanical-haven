extends "res://scripts/objects/model_prop.gd"
## The Herbal Tea Corner (assets/models/furniture/tea_cart.glb, Blender): a
## little oak trolley with a glass teapot of flowers infusing, handmade cups
## and jars of lunar mint, starry chamomile and verbena.
## Click it to serve an infusion to a customer waiting on the sofa: offered
## (free, the warmest welcome) or sold (a few coins). Their satisfaction
## rises at once: more patience, a bigger tip when they are served, and now
## and then a confidence (reputation) or a bonus purchase.

const PRICE := 8
## Tip multiplier when they are served at the counter (CounterCustomers._pay).
const TIP_FREE := 1.25
const TIP_PAID := 1.1
const PATIENCE_BONUS := 60
const CONFIDENCES := [
	"Vous savez… cette boutique me rappelle le jardin de ma grand-mère.",
	"Entre nous, je compte offrir une plante à toute ma famille cette année.",
	"Je vais parler de vous à mon club de lecture, promis.",
	"Cette camomille étoilée… j'en voudrais un sachet pour la maison !",
]

var _layer: CanvasLayer
var _body: VBoxContainer


func interact() -> void:
	_ensure_panel()
	_refresh()
	_layer.visible = true


func _counter() -> Node:
	return get_tree().get_first_node_in_group("counter_customers")


func serve(guest: Dictionary, free: bool) -> void:
	var counter := _counter()
	if counter == null or guest.has("tea"):
		return
	var economy := get_tree().get_first_node_in_group("economy")
	if not free and economy:
		economy.add_money(PRICE)
	guest["tea"] = TIP_FREE if free else TIP_PAID
	guest["left"] = int(guest.get("left", 0)) + PATIENCE_BONUS
	var npcs: Dictionary = counter.get("_waiting_npcs")
	var npc = npcs.get(int(guest.get("seat", -1)))
	_steam()
	Sfx.play("glug", -6.0, 1.2)
	if is_instance_valid(npc):
		npc.set_expression("smile")
		Emotes.heart(npc)
		if randf() < 0.35:
			npc.say(tr(CONFIDENCES[randi() % CONFIDENCES.size()]), 4.0)
			if economy:
				if randf() < 0.5:
					economy.add_reputation(1)
					_toast(tr("Une confidence autour d'une tisane : réputation +1"))
				else:
					economy.add_money(25)
					_toast(tr("Commande bonus : un sachet de tisane pour la maison, +25 $"))
		else:
			npc.say(tr("Merci, c'est délicieux !"), 2.5)
	_refresh()
	if counter.has_method("_save"):
		counter._save()


## A puff of fragrant steam from the teapot's spout.
func _steam() -> void:
	var model := get_node_or_null("Model")
	var spout := model.find_child("Steam", true, false) as Node3D if model else null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 16
	p.lifetime = 2.0
	p.explosiveness = 0.3
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.18
	p.gravity = Vector3(0, 0.03, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.3)
	quad.material = m
	p.mesh = quad
	add_child(p)
	p.global_position = spout.global_position if spout else global_position + Vector3(0, 1.0, 0)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)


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
	_body.custom_minimum_size = Vector2(440, 0)
	_body.add_theme_constant_override("separation", 8)
	panel.add_child(_body)


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Coin tisanerie"), 20, Color(0.36, 0.45, 0.28)))
	_body.add_child(_label(tr("Menthe lunaire, camomille étoilée, verveine : une infusion pour les clients assis sur le canapé."), 14, Color(0.4, 0.32, 0.22)))
	var counter := _counter()
	var waiting: Array = counter.get("waiting") if counter else []
	if waiting.is_empty():
		_body.add_child(_label(tr("Personne n'attend sur le canapé pour l'instant."), 14, Color(0.55, 0.42, 0.3)))
	for guest in waiting:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name_label := _label(tr(str(counter._who_of(guest))), 15, Color(0.3, 0.24, 0.18))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if guest.has("tea"):
			row.add_child(_label(tr("déjà servi(e)"), 13, Color(0.45, 0.6, 0.4)))
		else:
			row.add_child(_button(tr("Offrir"), serve.bind(guest, true)))
			row.add_child(_button(tr("Servir · %d $") % PRICE, serve.bind(guest, false)))
		_body.add_child(row)
	_body.add_child(_button(tr("Fermer"), func(): _layer.visible = false))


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

extends "res://scripts/objects/model_prop.gd"
## Interactive Bonsai Shaping: a bonsai master's cedar turntable with
## blackened steel shears and an Ethereal Bonsai made to be shaped
## (assets/models/furniture/bonsai_studio.glb, Blender: "Turntable", "Pot",
## "Trunk", and four articulated "Branch_0..3", each carrying its foliage
## pad, with their origin at the joint on the trunk).
## Click it: the camera comes close, the player turns the tree on its
## turntable, trims branches and swings them round to shape the silhouette.
## The piece is scored live on balance (how evenly the pads sit round the
## trunk) and harmony (an odd number of branches, as the masters like),
## and can be shown at auction to VIP collectors once a day; then a new
## young tree takes its place. Saved with the object.

const BRANCHES := 4
## The flowering variant (pink blossoms, golden hearts): collectors pay
## record prices for it.
const BLOOM_MODEL := "res://assets/models/furniture/bonsai_studio_bloom.glb"
const PLAIN_MODEL := "res://assets/models/furniture/bonsai_studio.glb"
const BLOOM_CHANCE := 0.35
const BLOOM_FACTOR := 1.6
const SWING := 0.55
const COLLECTORS := ["Madame Ishikawa", "le Comte de Vergy", "Maître Oduya", "Lady Penrose", "Don Alvaro"]
const MIN_SCORE := 40

## Per branch: trimmed off, and its swing (-1, 0, 1).
var trimmed: Array = [false, false, false, false]
var swing: Array = [0, 0, 0, 0]
## The current tree is the flowering variant.
var bloom := false
var turn := 0
var sold_day := -1

var _applied := false
var _pivot: Node3D
var _camera: Camera3D
var _previous_camera: Camera3D
var _layer: CanvasLayer
var _info: Label
var _buttons: VBoxContainer
var _bidding := false


func get_state() -> Dictionary:
	return {"trimmed": trimmed.duplicate(), "swing": swing.duplicate(), "turn": turn, "sold_day": sold_day, "bloom": bloom}


func set_state(state: Dictionary) -> void:
	if state.get("trimmed") is Array and state.trimmed.size() == BRANCHES:
		trimmed = state.trimmed
	if state.get("swing") is Array and state.swing.size() == BRANCHES:
		swing = state.swing
	turn = int(state.get("turn", 0))
	sold_day = int(state.get("sold_day", -1))
	bloom = bool(state.get("bloom", false))
	_applied = false


func _ready() -> void:
	super()
	set_process(true)


func _process(delta: float) -> void:
	super(delta)
	if not _applied and has_node("Model"):
		_applied = true
		_match_variant()
		_build_pivot()
		_apply(false)


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


## Shows the plain or the flowering tree (same nodes in both models).
func _match_variant() -> void:
	var model := _model()
	var wanted := BLOOM_MODEL if bloom else PLAIN_MODEL
	if model == null or str(model.get_meta("_variant", PLAIN_MODEL)) == wanted or not ResourceLoader.exists(wanted):
		return
	var fresh := (load(wanted) as PackedScene).instantiate() as Node3D
	for key in model.get_meta_list():
		fresh.set_meta(key, model.get_meta(key))
	fresh.set_meta("_variant", wanted)
	fresh.transform = model.transform
	remove_child(model)
	model.queue_free()
	fresh.name = "Model"
	add_child(fresh)
	_pivot = null


## The turntable, pot and tree turn together round the turntable's centre.
func _build_pivot() -> void:
	# Already built on this model (a fresh model clears it).
	if _pivot and is_instance_valid(_pivot) and _pivot.is_inside_tree():
		return
	var model := _model()
	var table := model.find_child("Turntable", true, false) as Node3D
	if table == null:
		return
	_pivot = Node3D.new()
	_pivot.name = "TurnPivot"
	model.add_child(_pivot)
	_pivot.global_transform = Transform3D(global_transform.basis, table.global_position)
	for name in ["Turntable", "Pot", "Trunk"] + range(BRANCHES).map(func(i): return "Branch_%d" % i):
		var node := model.find_child(name, true, false) as Node3D
		if node and node.get_parent() != _pivot:
			node.set_meta("_rest_yaw", node.rotation.y)
			node.reparent(_pivot, true)


func _branch(i: int) -> Node3D:
	return _pivot.get_node_or_null("Branch_%d" % i) as Node3D if _pivot else null


func _apply(animate: bool) -> void:
	if _pivot == null:
		return
	var yaw := turn * PI / 4.0
	if animate:
		_pivot.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_pivot, "rotation:y", yaw, 0.5)
	else:
		_pivot.rotation.y = yaw
	for i in BRANCHES:
		var branch := _branch(i)
		if branch == null:
			continue
		var target := float(branch.get_meta("_rest_yaw", 0.0)) + int(swing[i]) * SWING
		if trimmed[i]:
			if animate and branch.visible:
				var cut := branch.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				cut.tween_property(branch, "scale", Vector3.ONE * 0.05, 0.35)
				cut.tween_callback(func(): branch.visible = false)
			else:
				branch.visible = false
		else:
			branch.visible = true
			branch.scale = Vector3.ONE
			if animate:
				branch.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(branch, "rotation:y", target, 0.4)
			else:
				branch.rotation.y = target


# -------------------------------------------------------------- scoring ----

## Where each remaining pad sits round the trunk (horizontal, in the tree's
## own space).
func _pad_offsets() -> Array:
	var out := []
	for i in BRANCHES:
		var branch := _branch(i)
		if branch == null or trimmed[i]:
			continue
		var reach := 0.0
		var tip := Vector3.ZERO
		var meshes: Array = branch.find_children("*", "MeshInstance3D", true, false)
		if branch is MeshInstance3D:
			meshes.append(branch)
		for mesh in meshes:
			var box: AABB = (mesh as MeshInstance3D).get_aabb()
			tip = box.get_center()
			reach = maxf(reach, Vector2(tip.x, tip.z).length())
		var dir := Basis(Vector3.UP, branch.rotation.y) * Vector3(tip.x, 0, tip.z)
		out.append(dir)
	return out


## 0..1: how evenly the pads sit round the trunk.
func balance() -> float:
	var pads := _pad_offsets()
	if pads.is_empty():
		return 0.0
	var total := Vector3.ZERO
	var reach := 0.0
	for p in pads:
		total += p
		reach += p.length()
	return clampf(1.0 - total.length() / maxf(reach, 0.001) * 1.6, 0.0, 1.0)


## 0..1: an odd number of branches, neither bare nor overgrown.
func harmony() -> float:
	var n := trimmed.count(false)
	return {0: 0.0, 1: 0.25, 2: 0.6, 3: 1.0, 4: 0.75}.get(n, 0.5)


func score() -> int:
	return roundi(100.0 * (0.55 * balance() + 0.45 * harmony()))


# -------------------------------------------------------------- actions ----

func turn_table(step: int) -> void:
	turn = posmod(turn + step, 8)
	_apply(true)
	Sfx.play("clink", -12.0, 2.0)
	_changed()


func trim(i: int) -> void:
	if trimmed[i] or trimmed.count(false) <= 1:
		return
	trimmed[i] = true
	_apply(true)
	Sfx.play("clink", -6.0, 1.6)
	_snip_leaves(i)
	_changed()


func swing_branch(i: int) -> void:
	if trimmed[i]:
		return
	swing[i] = (int(swing[i]) + 2) % 3 - 1
	_apply(true)
	_changed()


func _changed() -> void:
	_refresh()
	_save()


## A few leaves flutter down from a cut branch.
func _snip_leaves(i: int) -> void:
	var branch := _branch(i)
	if branch == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 14
	p.lifetime = 1.4
	p.explosiveness = 0.8
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.4
	p.gravity = Vector3(0, -0.9, 0)
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.018)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.5, 0.8, 0.62)
	m.emission_enabled = true
	m.emission = Color(0.55, 1.0, 0.8)
	m.emission_energy_multiplier = 0.4
	quad.material = m
	p.mesh = quad
	add_child(p)
	p.global_position = branch.global_position + Vector3(0, 0.05, 0)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _today() -> int:
	var calendar := get_tree().get_first_node_in_group("event_manager")
	return int(calendar.day) if calendar else 0


func can_auction() -> bool:
	return not _bidding and sold_day != _today() and score() >= MIN_SCORE


## The VIP collectors bid on the piece; the best bid wins and a young tree
## takes its place.
func auction() -> void:
	if not can_auction():
		return
	_bidding = true
	var value := 60 + score() * 4 + randi_range(0, 40)
	if bloom:
		value = roundi(value * BLOOM_FACTOR)
	var names := COLLECTORS.duplicate()
	names.shuffle()
	var bids := [roundi(value * 0.6), roundi(value * 0.82), value]
	for k in 3:
		get_tree().create_timer(0.9 * (k + 1)).timeout.connect(func():
			Sfx.play("coin", -10.0, 1.0 + k * 0.15)
			_info.text = "%s\n%s" % [_info.text, tr("%s enchérit : %d $") % [str(names[k]), int(bids[k])]])
	get_tree().create_timer(3.6).timeout.connect(func():
		var economy := get_tree().get_first_node_in_group("economy")
		if economy:
			economy.add_money(value)
		Sfx.play("chord", -4.0)
		_toast(tr("Bonsaï adjugé à %s pour %d $ !") % [str(names[2]), value])
		sold_day = _today()
		trimmed = [false, false, false, false]
		swing = range(BRANCHES).map(func(_i): return randi_range(-1, 1))
		_bidding = false
		# The next young tree: now and then a flowering one.
		bloom = randf() < BLOOM_CHANCE
		_applied = false
		if bloom:
			_toast(tr("Le prochain bonsaï est en fleurs : les collectionneurs paieront un prix record."))
		_changed())
	_refresh_buttons()


# ----------------------------------------------------------- close view ----

func interact() -> void:
	var current := get_viewport().get_camera_3d()
	if current == null or current == _camera:
		return
	_previous_camera = current
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.03
	add_child(_camera)
	_camera.global_transform = current.global_transform
	_camera.current = true
	var goal := global_transform * Transform3D(Basis.looking_at(Vector3(0.3, -0.22, -1.0)), Vector3(-0.42, 1.12, 1.55))
	_camera.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(_camera, "global_transform", goal, 1.1)
	_ensure_panel()
	_refresh()
	_layer.visible = true


func leave() -> void:
	if _layer:
		_layer.visible = false
	if is_instance_valid(_previous_camera):
		_previous_camera.current = true
	if is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null


func _ensure_panel() -> void:
	if _layer:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 13
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.17, 0.13, 0.92)
	style.border_color = Color(0.66, 0.39, 0.25)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(360, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Atelier de bonsaï")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	column.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	column.add_child(_info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _refresh() -> void:
	if _info == null:
		return
	var s := score()
	var stars := roundi(s / 20.0)
	var header := (tr("Variante fleurie : prix record aux enchères") + "\n") if bloom else ""
	_info.text = header + "%s : %d / 100  %s\n%s %d %%   ·   %s %d %%" % [tr("Note"), s, "★".repeat(stars) + "☆".repeat(5 - stars), tr("Équilibre"),
		roundi(balance() * 100.0), tr("Harmonie"), roundi(harmony() * 100.0)]
	_refresh_buttons()


func _refresh_buttons() -> void:
	for child in _buttons.get_children():
		child.queue_free()
	var row := HBoxContainer.new()
	row.add_child(_button(tr("◀ Tourner"), turn_table.bind(-1)))
	row.add_child(_button(tr("Tourner ▶"), turn_table.bind(1)))
	_buttons.add_child(row)
	for i in BRANCHES:
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = tr("Branche %d") % (i + 1)
		label.custom_minimum_size = Vector2(110, 0)
		label.add_theme_color_override("font_color", Color(0.75, 0.72, 0.68) if trimmed[i] else Color(0.85, 1.0, 0.9))
		line.add_child(label)
		if trimmed[i]:
			var cut := Label.new()
			cut.text = tr("taillée")
			cut.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6))
			line.add_child(cut)
		else:
			line.add_child(_button(tr("Orienter"), swing_branch.bind(i)))
			line.add_child(_button(tr("Tailler"), trim.bind(i)))
		_buttons.add_child(line)
	var sell := _button(tr("Vendre aux enchères VIP"), auction)
	sell.disabled = not can_auction()
	if sold_day == _today():
		sell.text = tr("Prochaine vente aux enchères demain")
	elif score() < MIN_SCORE:
		sell.text = tr("Note minimale pour les enchères : %d") % MIN_SCORE
	_buttons.add_child(sell)
	_buttons.add_child(_button(tr("Fermer l'atelier"), leave))


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()

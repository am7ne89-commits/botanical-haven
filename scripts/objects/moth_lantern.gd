extends "res://scripts/objects/wall_prop.gd"
## Living Pollination: the moth-house lantern in brass and frosted glass
## (assets/models/furniture/butterfly_lantern.glb, Blender), home of two
## moon moths (moon_moths.glb: a midnight-blue "Celestial" one with silver
## stars and a cream-and-gold "Golden" one with amber eyespots).
## When two flowering plants (stage Floraison) stand close together, the
## moths leave the lantern and flutter from one flower to the other, leaving
## a fine trail of golden pollen; after a few crossings a rare hybrid seed
## ripens: a magic dandelion clock (dandelion_seeds.glb, "Puff") sways next
## to the pair until it is gathered from the lantern (it goes to the
## inventory as a hybrid of the two plants). A few glowing dandelion seeds
## drift round the lantern. Saved with the object.

const MOTHS := "res://assets/models/props/moon_moths.glb"
const SEEDS := "res://assets/models/props/dandelion_seeds.glb"
const SPECIES := ["Celestial", "Golden"]
const PAIR_DISTANCE := 1.6
const CROSSINGS := 4
const LEG_TIME := 2.2
const PLANT_REST_MS := 300000
const MOTH_SCALE := 3.0

## Ripe hybrid seeds waiting: [{"a": id, "b": id, "at": [x, y, z]}].
var ripe: Array = []

var _scan := 0.0
var _flight: Dictionary = {}
var _moths: Array = []
var _puffs: Array = []
var _drift: CPUParticles3D
var _layer: CanvasLayer
var _info: Label
var _buttons: VBoxContainer


func get_state() -> Dictionary:
	return {"ripe": ripe.duplicate(true)}


func set_state(state: Dictionary) -> void:
	if state.get("ripe") is Array:
		ripe = state.ripe
	_show_puffs()


func _ready() -> void:
	super()
	set_process(true)


func _process(delta: float) -> void:
	super(delta)
	if _drift == null and has_node("Model"):
		_make_drift()
		_show_puffs()
	if _flight.is_empty():
		_scan -= delta
		if _scan <= 0.0:
			_scan = 2.0
			var pair := find_pair()
			if not pair.is_empty():
				_start_flight(pair[0], pair[1])
	else:
		_fly(delta)


# ------------------------------------------------------------ the pairs ----

func _flowering(plant: Node) -> bool:
	return plant is Node3D and Catalog.is_plant(plant) and plant.is_inside_tree() and int(RoomState.plant(plant).get("stage", 0)) >= 3 \
		and Time.get_ticks_msec() >= int(plant.get_meta("_pollinated_until", 0))


## Two flowering plants close together, or [].
func find_pair() -> Array:
	var flowers := get_tree().get_nodes_in_group("draggable").filter(_flowering)
	for i in flowers.size():
		for j in range(i + 1, flowers.size()):
			if (flowers[i] as Node3D).global_position.distance_to((flowers[j] as Node3D).global_position) <= PAIR_DISTANCE:
				return [flowers[i], flowers[j]]
	return []


func _door() -> Vector3:
	var model := get_node_or_null("Model")
	var glow := model.find_child("Glow", true, false) as Node3D if model else null
	return glow.global_position + global_transform.basis.z * 0.12 if glow else global_position + Vector3(0, 0.35, 0.25)


# -------------------------------------------------------------- flight ----

func _start_flight(a: Node3D, b: Node3D) -> void:
	for plant in [a, b]:
		plant.set_meta("_pollinated_until", Time.get_ticks_msec() + PLANT_REST_MS)
	_flight = {"a": a, "b": b, "leg": 0, "t": 0.0}
	_moths.clear()
	if not ResourceLoader.exists(MOTHS):
		return
	var kit := (load(MOTHS) as PackedScene).instantiate()
	for k in SPECIES.size():
		var species: String = SPECIES[k]
		var moth := Node3D.new()
		moth.name = "Moth_%s" % species
		for part in ["Body_", "WingL_", "WingR_"]:
			var node := kit.find_child(part + species, true, false) as Node3D
			if node:
				node.get_parent().remove_child(node)
				node.owner = null
				node.position = Vector3.ZERO
				moth.add_child(node)
		moth.scale = Vector3.ONE * MOTH_SCALE
		get_tree().current_scene.add_child(moth)
		moth.global_position = _door()
		moth.add_child(_pollen_trail(Color(1.0, 0.85, 0.4) if k == 1 else Color(0.85, 0.9, 1.0)))
		moth.set_meta("phase", k * 1.7)
		_moths.append(moth)
	kit.queue_free()
	Sfx.play("sparkle", -12.0, 1.5)


## The legs of the flight: lantern -> A -> B -> A -> B ... -> lantern.
func _leg_points(leg: int) -> Array:
	var a: Node3D = _flight.a
	var b: Node3D = _flight.b
	var flower := func(p: Node3D) -> Vector3: return p.global_position + Vector3(0, 0.55, 0)
	var stops := [_door()]
	for i in CROSSINGS + 1:
		stops.append(flower.call(a if i % 2 == 0 else b))
	stops.append(_door())
	return [stops[leg], stops[leg + 1]]


func _fly(delta: float) -> void:
	var a = _flight.a
	var b = _flight.b
	if not is_instance_valid(a) or not is_instance_valid(b):
		_end_flight(false)
		return
	_flight.t = float(_flight.t) + delta / LEG_TIME
	var legs := CROSSINGS + 2
	if float(_flight.t) >= 1.0:
		_flight.t = 0.0
		_flight.leg = int(_flight.leg) + 1
		if int(_flight.leg) >= 1 and int(_flight.leg) <= CROSSINGS + 1:
			Sfx.play("sparkle", -18.0, 1.8 + 0.1 * int(_flight.leg))
		if int(_flight.leg) >= legs:
			_end_flight(true)
			return
	var points := _leg_points(int(_flight.leg))
	var u := float(_flight.t)
	var time := Time.get_ticks_msec() / 1000.0
	for k in _moths.size():
		var moth: Node3D = _moths[k]
		if not is_instance_valid(moth):
			continue
		var phase := float(moth.get_meta("phase", 0.0))
		var from: Vector3 = points[0]
		var to: Vector3 = points[1]
		var side := (to - from).cross(Vector3.UP).normalized() * (0.15 if k == 0 else -0.15)
		var arc := Vector3(0, 0.35, 0) * sin(u * PI) + side * sin(u * PI)
		var wobble := Vector3(sin(time * 3.1 + phase) * 0.04, sin(time * 4.3 + phase) * 0.05, cos(time * 2.7 + phase) * 0.04)
		var pos := from.lerp(to, smoothstep(0.0, 1.0, u)) + arc + wobble
		var heading := pos - moth.global_position
		moth.global_position = pos
		if heading.length() > 0.0005:
			moth.look_at(pos + heading, Vector3.UP)
		var flap := sin(time * 22.0 + phase) * 0.9
		var left := moth.find_child("WingL_*", false, false) as Node3D
		var right := moth.find_child("WingR_*", false, false) as Node3D
		if left:
			left.rotation.z = -flap
		if right:
			right.rotation.z = flap


func _end_flight(success: bool) -> void:
	for moth in _moths:
		if is_instance_valid(moth):
			moth.queue_free()
	_moths.clear()
	if success:
		var a: Node3D = _flight.a
		var b: Node3D = _flight.b
		var at := a.global_position.lerp(b.global_position, 0.5) + Vector3(0, 0, 0.15)
		ripe.append({"a": str(Catalog.by_scene(a.scene_file_path).get("id", "")), "b": str(Catalog.by_scene(b.scene_file_path).get("id", "")),
			"at": [at.x, at.y, at.z]})
		_show_puffs()
		Sfx.play("chime", -8.0, 1.2)
		_toast(tr("Pollinisation réussie : une graine hybride rare est prête (nichoir à papillons)."))
		_save()
	_flight = {}


# -------------------------------------------------------- pollen & seeds ----

func _pollen_trail(color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.6
	p.local_coords = false
	p.direction = Vector3.DOWN
	p.spread = 30.0
	p.initial_velocity_min = 0.01
	p.initial_velocity_max = 0.05
	p.gravity = Vector3(0, -0.12, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	quad.material = m
	p.mesh = quad
	p.emitting = true
	return p


func _seed_part(name: String) -> MeshInstance3D:
	if not ResourceLoader.exists(SEEDS):
		return null
	var kit := (load(SEEDS) as PackedScene).instantiate()
	var node := kit.find_child(name, true, false) as MeshInstance3D
	if node:
		node.get_parent().remove_child(node)
		node.owner = null
	kit.queue_free()
	return node


## A few magic dandelion seeds always drift round the lantern.
func _make_drift() -> void:
	var seed := _seed_part("Seed")
	if seed == null:
		return
	_drift = CPUParticles3D.new()
	_drift.mesh = seed.mesh
	seed.queue_free()
	_drift.amount = 6
	_drift.lifetime = 7.0
	_drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_drift.emission_sphere_radius = 0.25
	_drift.direction = Vector3(0.3, 1, 0.2)
	_drift.spread = 50.0
	_drift.gravity = Vector3(0, 0.01, 0)
	_drift.initial_velocity_min = 0.03
	_drift.initial_velocity_max = 0.08
	_drift.scale_amount_min = 2.0
	_drift.scale_amount_max = 3.0
	_drift.position = Vector3(0, 0.4, 0.3)
	add_child(_drift)
	_drift.emitting = true


func _show_puffs() -> void:
	for puff in _puffs:
		if is_instance_valid(puff):
			puff.queue_free()
	_puffs.clear()
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	for entry in ripe:
		var puff := _seed_part("Puff")
		if puff == null:
			return
		var holder := Node3D.new()
		holder.name = "HybridSeed"
		get_tree().current_scene.add_child(holder)
		var at: Array = entry.get("at", [0, 0, 0])
		holder.global_position = Vector3(at[0], at[1], at[2])
		puff.position = Vector3(-0.105, 0, 0)
		holder.add_child(puff)
		holder.scale = Vector3.ONE * 2.0
		var sway := holder.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(holder, "rotation:z", 0.08, 1.4)
		sway.tween_property(holder, "rotation:z", -0.08, 1.4)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.9, 0.6)
		light.light_energy = 0.35
		light.omni_range = 0.6
		light.shadow_enabled = false
		light.position = Vector3(0, 0.12, 0)
		holder.add_child(light)
		_puffs.append(holder)


## Gathers the ripe hybrid seeds: they go to the inventory as hybrids.
func gather() -> int:
	var economy := get_tree().get_first_node_in_group("economy")
	if economy == null or ripe.is_empty():
		return 0
	var count := ripe.size()
	for entry in ripe:
		economy.add_hybrid({"a": str(entry.a), "b": str(entry.b), "name": "", "hue": randf()})
	for puff in _puffs:
		if is_instance_valid(puff):
			_release(puff)
	_puffs.clear()
	ripe.clear()
	Sfx.play("harp", -6.0, 1.1)
	_toast(tr("%d graine(s) hybride(s) dans l'inventaire") % count)
	_save()
	if _layer and _layer.visible:
		_refresh()
	return count


## The clock blows away in a puff of glowing seeds.
func _release(holder: Node3D) -> void:
	var seed := _seed_part("Seed")
	if seed:
		var p := CPUParticles3D.new()
		p.mesh = seed.mesh
		seed.queue_free()
		p.one_shot = true
		p.amount = 16
		p.lifetime = 2.5
		p.explosiveness = 0.8
		p.direction = Vector3.UP
		p.spread = 60.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.5
		p.gravity = Vector3(0, 0.02, 0)
		p.scale_amount_min = 1.5
		p.scale_amount_max = 2.0
		p.local_coords = false
		get_tree().current_scene.add_child(p)
		p.global_position = holder.global_position + Vector3(0, 0.25, 0)
		p.emitting = true
		get_tree().create_timer(3.0).timeout.connect(p.queue_free)
	holder.queue_free()


# --------------------------------------------------------------- panel ----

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
	style.bg_color = Color(0.14, 0.15, 0.27, 0.92)
	style.border_color = Color(0.79, 0.64, 0.31)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(360, 0)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Nichoir à papillons de lune")
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.95, 0.88, 0.6))
	column.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0))
	column.add_child(_info)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 5)
	column.add_child(_buttons)


func _refresh() -> void:
	var lines := []
	if not _flight.is_empty():
		lines.append(tr("Les papillons de lune pollinisent deux fleurs…"))
	elif find_pair().is_empty():
		lines.append(tr("Place deux plantes en fleur côte à côte : les papillons de lune viendront les polliniser."))
	else:
		lines.append(tr("Deux fleurs voisines attirent les papillons de lune."))
	if not ripe.is_empty():
		lines.append(tr("Graines hybrides prêtes : %d") % ripe.size())
	_info.text = "\n".join(lines)
	for child in _buttons.get_children():
		child.queue_free()
	if not ripe.is_empty():
		var b := Button.new()
		b.text = tr("Récolter les graines hybrides")
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(gather)
		_buttons.add_child(b)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _layer.visible = false)
	_buttons.add_child(close)


func _toast(text: String) -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(text)


func _save() -> void:
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()


func _exit_tree() -> void:
	for node in _moths + _puffs:
		if is_instance_valid(node):
			node.queue_free()

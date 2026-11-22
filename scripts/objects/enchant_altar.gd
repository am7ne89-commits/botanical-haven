extends "res://scripts/objects/spell_lectern.gd"
## The Enchantment Altar (assets/models/furniture/enchant_altar.glb,
## Blender): a dark oak botanical altar inlaid with brass vines and a brass
## moon, an open grimoire with glowing golden pages, three engraved rune
## stones orbiting it.
## Click it, choose a charm in the grimoire, then click a plant of the
## shop: a streak of light flies from the book to the plant, a rune circle
## lights up under the pot, threads of energy rise, the plant floats and a
## crystal chime rings (Spells, SpellFx):
##   Charme de Floraison Instantanée (gold & pink), Aura Bioluminescente
##   (cyan & emerald), Charme de Sérénité (soft violet).
## Esc or a right click puts the charm away.

var _pending := ""


var _lit_runes := false


func _ready() -> void:
	super._ready()
	add_to_group("enchant_altar")
	_rune_circle()


## A glowing rune circle on the floor round the altar, always there,
## turning slowly (gold and emerald).
func _rune_circle() -> void:
	var circle := MeshInstance3D.new()
	circle.name = "RuneCircle"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	circle.mesh = quad
	var shader := Shader.new()
	shader.code = preload("res://scripts/objects/spell_fx.gd").HALO_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", Color(1.0, 0.82, 0.4))
	material.set_shader_parameter("tint2", Color(0.35, 1.0, 0.65))
	material.set_shader_parameter("fade", 0.85)
	circle.material_override = material
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	circle.position = Vector3(0, 0.015, 0)
	add_child(circle)
	var spin := circle.create_tween().set_loops()
	spin.tween_property(circle, "rotation:y", TAU, 40.0).from(0.0)
	print("✨ Cercle runique permanent sous l'autel du grimoire")


func _process(delta: float) -> void:
	super._process(delta)
	# Each rune stone carries a little golden glow and its sparkles.
	if not _lit_runes and not _runes.is_empty():
		_lit_runes = true
		for rune in _runes:
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.82, 0.45)
			glow.light_energy = 0.5
			glow.omni_range = 0.7
			glow.shadow_enabled = false
			glow.set_meta("own_evening", true)
			(rune as Node3D).add_child(glow)
			var dust := CPUParticles3D.new()
			dust.amount = 8
			dust.lifetime = 1.6
			dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			dust.emission_sphere_radius = 0.06
			dust.gravity = Vector3(0, -0.05, 0)
			dust.initial_velocity_min = 0.01
			dust.initial_velocity_max = 0.04
			var quad := QuadMesh.new()
			quad.size = Vector2(0.025, 0.025)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 0.88, 0.5)
			m.albedo_texture = preload("res://scripts/objects/spell_fx.gd").soft_dot()
			quad.material = m
			dust.mesh = quad
			(rune as Node3D).add_child(dust)


func _unhandled_input(event: InputEvent) -> void:
	if _pending == "":
		return
	var cancel: bool = (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)
	if cancel:
		_choose("")
		get_viewport().set_input_as_handled()


## The charm in hand (the next plant clicked receives it), or "".
func pending() -> String:
	return _pending


func _choose(id: String) -> void:
	_pending = id
	if id == "":
		if Engine.has_meta("pending_spell"):
			Engine.remove_meta("pending_spell")
		_toast(tr("Charme rangé."))
		return
	Engine.set_meta("pending_spell", get_instance_id())
	if _layer:
		_layer.visible = false
	_toast(tr("%s prêt : clique une plante pour le lancer (Échap pour annuler).") % tr(str(Spells.SPELLS[id].name)))
	Sfx.play("sparkle", -6.0, 1.3)


## A plant was clicked while a charm was ready (DragSnapController).
func cast_on(plant: Node3D) -> void:
	var id := _pending
	_pending = ""
	if Engine.has_meta("pending_spell"):
		Engine.remove_meta("pending_spell")
	if id == "" or not is_instance_valid(plant):
		return
	var economy := get_tree().get_first_node_in_group("economy")
	if economy and not economy.spend(int(Spells.SPELLS[id].price), tr("Pas assez d'argent pour ce charme")):
		return
	_streak(plant, id)
	_rune_flash()


## A streak of light from the grimoire to the plant, then the charm.
func _streak(plant: Node3D, id: String) -> void:
	var colour: Color = Spells.SPELLS[id].color
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour.lightened(0.3)
	sphere.material = m
	orb.mesh = sphere
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = 1.2
	light.omni_range = 1.4
	light.shadow_enabled = false
	orb.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 30
	trail.lifetime = 0.6
	trail.local_coords = false
	trail.spread = 25.0
	trail.initial_velocity_min = 0.05
	trail.initial_velocity_max = 0.15
	trail.gravity = Vector3.ZERO
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tm.albedo_color = Spells.SPELLS[id].color2
	quad.material = tm
	trail.mesh = quad
	orb.add_child(trail)
	get_tree().current_scene.add_child(orb)
	var from := global_position + Vector3(0, 1.05, 0)
	var to := plant.global_position + Vector3(0, 0.6, 0)
	var mid := from.lerp(to, 0.5) + Vector3(0, 0.9, 0)
	orb.global_position = from
	var flight := orb.create_tween()
	flight.tween_method(_arc.bind(orb, from, mid, to), 0.0, 1.0, clampf(from.distance_to(to) / 3.0, 0.5, 1.6))
	flight.tween_callback(_land.bind(plant, id))
	flight.tween_property(orb, "scale", Vector3.ONE * 0.01, 0.25)
	flight.tween_callback(orb.queue_free)


func _arc(t: float, orb: Node3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	if is_instance_valid(orb):
		orb.global_position = a.lerp(b, t).lerp(b.lerp(c, t), t)


func _land(plant: Node3D, id: String) -> void:
	if not is_instance_valid(plant):
		return
	Spells.cast(plant, id)
	_toast(tr("Charme lancé : %s sur %s") % [tr(str(Spells.SPELLS[id].name)), _name_of(plant)])


func _refresh() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		child.queue_free()
	_body.add_child(_label(tr("Autel d'Enchantement"), 20, Color(1.0, 0.86, 0.5)))
	_body.add_child(_label(tr("Choisis un charme, puis clique une plante de la boutique."), 14, Color(0.9, 0.86, 0.78)))
	var texts := {
		"bloom": "Fait éclore des fleurs lumineuses et accélère la croissance de 300 % (1 jour).",
		"aura": "Les feuilles brillent, surtout la nuit, et attirent les clients VIP fascinés (2 jours).",
		"serenity": "Une brume d'étoiles remonte la patience des clients proches (2 jours).",
	}
	for id in Spells.ALTAR:
		var info: Dictionary = Spells.SPELLS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var swatch := ColorRect.new()
		swatch.color = info.color
		swatch.custom_minimum_size = Vector2(10, 44)
		row.add_child(swatch)
		var text := _label("%s · %d $\n%s" % [tr(str(info.name)), int(info.price), tr(str(texts[id]))], 14, Color(0.95, 0.92, 0.85))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var b := Button.new()
		b.text = tr("Préparer")
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_choose.bind(id))
		row.add_child(b)
		_body.add_child(row)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	_body.add_child(close)

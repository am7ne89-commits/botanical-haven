extends StaticBody3D
## A decoration shown by a real 3D model (assets/models/furniture/<id>.glb,
## put in place by ModelSwapper, fitted to the footprint and set on the
## floor). This script only gives it a collision box and, for a few, a
## click action (a quick click calls interact()):
##   candles  the flames go out / light up again, in turn warm, violet, cyan
##   board    the notice board: the creatures' current orders
##   glow_potion / glow_crystal / glow_lantern   a small light of its colour
##                                               (Blender wizarding props)
##   brew       the hero cauldron: opens the brewing bench; a green glow
##   distill    the alembic: bubbles, and its amber burner glow
##   herb_prep  the mortar station: grinds fresh herbs, so the next potions
##              come out better (CounterCustomers.prep_herbs)
##   purr       the sleeping witch-cat: purrs, hearts
##   propagate  the potting table: cuttings and magic variants (Propagation)
##   sing       the botanical hand chime: the plants around sing (PlantSong)
##   corkboard  the cork board: the Polaroid album, pinned photos (PhotoStudio)
##   gramophone the vintage gramophone: changes the shop's music (Soundscape)
##   chime      the wind chime: its tubes sway, ring when someone walks by
##   garland / candle_lantern   warm lights that come on as evening falls
##              (the model's "Glow" parts brighten with them)
## A prop in the "ceiling_hung" group hangs from a beam: its box is below it.
## Until the model is applied, a plain box stands in.

@export var height := 1.0
@export var action := ""

var _light: OmniLight3D
var _hue := 0
const HUES := [Color(1.0, 0.75, 0.45), Color(0.75, 0.5, 1.0), Color(0.45, 0.85, 1.0)]


func _ready() -> void:
	collision_layer = 3
	collision_mask = 0
	var footprint: Vector2 = get_meta("footprint", Vector2(0.5, 0.5))
	var centre_y := -height * 0.5 if is_in_group("ceiling_hung") else height * 0.5
	var stand_in := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(footprint.x * 0.9, height, footprint.y * 0.9)
	stand_in.mesh = box
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.4, 0.28)
	stand_in.material_override = wood
	stand_in.position.y = centre_y
	add_child(stand_in)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var collision := BoxShape3D.new()
	collision.size = Vector3(footprint.x, height, footprint.y)
	shape.shape = collision
	shape.position.y = centre_y
	add_child(shape)
	var glows := {"glow_potion": [Color(0.3, 1.0, 0.5), 0.5, 1.2, 0.18], "glow_crystal": [Color(0.7, 0.5, 1.0), 0.7, 1.8, 0.35],
		"glow_lantern": [Color(1.0, 0.7, 0.4), 1.1, 3.2, -0.45]}
	if action == "brew":
		glows["brew"] = [Color(0.35, 1.0, 0.5), 0.8, 2.2, 0.9]
	elif action == "distill":
		glows["distill"] = [Color(1.0, 0.6, 0.25), 0.7, 1.8, 0.9]
	elif action == "herb_prep":
		glows["herb_prep"] = [Color(0.45, 1.0, 0.5), 0.35, 1.0, 0.95]
	if action == "glow":
		glows["glow"] = [get_meta("glow_color", Color(1.0, 0.85, 0.5)), 0.45, 1.1, height * 0.45]
	if glows.has(action):
		var spec: Array = glows[action]
		var light := OmniLight3D.new()
		light.light_color = spec[0]
		light.light_energy = spec[1]
		light.omni_range = spec[2]
		light.shadow_enabled = false
		light.position.y = spec[3]
		add_child(light)
	if action in ["garland", "candle_lantern", "wall_garland"]:
		_evening_lights()
	if action in ["chime", "garland", "candle_lantern", "wall_garland", "gramophone"]:
		set_process(true)
	else:
		set_process(false)
	if action == "candles":
		_light = OmniLight3D.new()
		_light.light_color = HUES[0]
		_light.light_energy = 0.8
		_light.omni_range = 2.5
		_light.position.y = height + 0.15
		add_child(_light)


# ------------------------------------------- chime and evening lights --

var _evening: Array = []
var _glow_materials: Array = []
var _time := randf() * 10.0
var _swing := 0.0
var _tick := 0.0
var _chime: Node3D


## Small warm lights without shadows: one for a lantern, three along a garland.
func _evening_lights() -> void:
	var spots: Array = [Vector3(0, 0.17, 0)] if action == "candle_lantern" else [Vector3(-0.8, -0.3, 0), Vector3(0, -0.4, 0), Vector3(0.8, -0.3, 0)]
	if action == "wall_garland":
		spots = [Vector3(-0.4, 0.25, 0.15), Vector3(0.4, 0.25, 0.15)]
	for spot in spots:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.76, 0.45)
		light.omni_range = 2.2 if action == "garland" else 1.6
		light.shadow_enabled = false
		light.light_energy = 0.0
		light.position = spot
		light.set_meta("own_evening", true)
		add_child(light)
		_evening.append(light)


func _process(delta: float) -> void:
	_time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_slow_update()
	# The gramophone's record turns while music plays.
	if action == "gramophone":
		var record := get_node_or_null("Model/Record") as Node3D
		if record == null and has_node("Model"):
			record = get_node("Model").find_child("Record", true, false) as Node3D
		if record and Soundscape.mood != "silence":
			record.rotation.y += delta * 3.5
	if _chime:
		_swing = move_toward(_swing, 0.04, delta * 0.05)
		_chime.rotation = Vector3(sin(_time * 1.7) * _swing, 0, sin(_time * 1.3 + 1.0) * _swing * 0.8)


func _slow_update() -> void:
	var model := get_node_or_null("Model")
	if action == "chime":
		if _chime == null and model:
			_chime = model.find_child("Chime", true, false) as Node3D
		if _chime and _swing < 0.12 and _someone_near(1.2):
			ring()
		return
	var evening := AmbienceDirector.evening_in(get_tree())
	for light in _evening:
		light.light_energy = (0.15 + 0.85 * evening) * (0.55 if action == "garland" else 0.7)
	if _glow_materials.is_empty() and model:
		var glow := model.find_child("Glow", true, false)
		if glow:
			for mesh in glow.find_children("*", "MeshInstance3D", true, false) + ([glow] if glow is MeshInstance3D else []):
				for i in mesh.get_surface_override_material_count():
					var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
					if material and material.emission_enabled:
						material = material.duplicate()
						mesh.set_surface_override_material(i, material)
						material.set_meta("_day_glow", material.emission_energy_multiplier)
						_glow_materials.append(material)
	for material in _glow_materials:
		material.emission_energy_multiplier = float(material.get_meta("_day_glow")) * (0.25 + 0.75 * evening)


func _someone_near(radius: float) -> bool:
	for person in get_tree().get_nodes_in_group("people"):
		if person is Node3D:
			var d: Vector3 = person.global_position - global_position
			d.y = 0
			if d.length() < radius:
				return true
	return false


## The chime swings and rings (a click, or someone walking by).
func ring() -> void:
	_swing = 0.18
	Sfx.play("sparkle", -16.0, randf_range(1.4, 1.8))


func interact() -> void:
	match action:
		"chime":
			ring()
		"propagate":
			Propagation.open_table(self)
		"gramophone":
			Soundscape.next_mood()
			_hop()
		"corkboard":
			PhotoStudio.open_album()
		"lunar":
			LunarCycle.open_panel()
		"sing":
			_sing()
		"candles":
			_cycle_candles()
		"board":
			_show_orders()
		"brew":
			var customers := get_tree().get_first_node_in_group("counter_customers")
			if customers and customers.has_method("open_bench"):
				Sfx.play("glug", -4.0)
				customers.open_bench()
		"distill":
			Sfx.play("glug", -6.0, 1.4)
			_hop()
		"herb_prep":
			var customers := get_tree().get_first_node_in_group("counter_customers")
			if customers and customers.has_method("prep_herbs"):
				customers.prep_herbs()
			_hop()
		"purr":
			Sfx.play("purr", -4.0)
			Emotes.heart(self)
			_hop()


## The hand chime rings: the plants within reach sway and grow faster today.
func _sing() -> void:
	var chime := get_node_or_null("Model")
	if chime:
		chime = chime.find_child("Chime", true, false)
	if chime is Node3D:
		var tween := create_tween()
		for i in 5:
			tween.tween_property(chime, "rotation:x", 0.25, 0.14).set_trans(Tween.TRANS_SINE)
			tween.tween_property(chime, "rotation:x", -0.2, 0.14).set_trans(Tween.TRANS_SINE)
		tween.tween_property(chime, "rotation:x", 0.0, 0.2)
	var listened := PlantSong.play(self)
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(tr("Le carillon chante : %d plante(s) ondulent et poussent plus vite aujourd'hui.") % listened if listened > 0 else
			tr("Rapproche le carillon des plantes pour qu'elles l'entendent."))


## A happy little hop of the model.
func _hop() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	var base := model.position
	var tween := create_tween()
	tween.tween_property(model, "position:y", base.y + 0.05, 0.1)
	tween.tween_property(model, "position:y", base.y, 0.15)


## Off -> warm -> violet -> cyan -> off...
func _cycle_candles() -> void:
	if _light == null:
		return
	if not _light.visible:
		_light.visible = true
		_hue = 0
	else:
		_hue += 1
		if _hue >= HUES.size():
			_light.visible = false
	if _light.visible:
		_light.light_color = HUES[_hue]
	var model := get_node_or_null("Model")
	if model:
		ModelLibrary.tint_model(self, HUES[_hue] if _light.visible else Color(0.55, 0.55, 0.6), 0.9 if _light.visible else 0.0)
	Sfx.play("sparkle", -12.0, 1.3)


## The creatures' orders: the one at the counter and those waiting.
func _show_orders() -> void:
	Sfx.play("parchment")
	var customers := get_tree().get_first_node_in_group("counter_customers")
	var lines := []
	if customers:
		var entries := []
		if customers.current.get("kind", "") == "strange":
			entries.append(customers.current)
		for guest in customers.waiting:
			if guest.get("kind", "") == "strange":
				entries.append(guest)
		for entry in entries:
			var profile: Dictionary = customers._strange()[int(entry.index)]
			var remedy := str(entry.get("remedy", ""))
			var formula: String = customers._formula(remedy) if customers.known.has(remedy) else "???"
			lines.append("• %s\n    %s : %s  (%s)" % [tr(str(profile.who)), tr("Commande"),
				tr(str(customers.REMEDIES.get(remedy, {}).get("name", remedy))), formula])
	var text := "\n".join(lines) if not lines.is_empty() else tr("Aucune commande de créature pour l'instant.")
	OrderBoard.show_text(get_tree(), tr("Commandes des créatures"), text)

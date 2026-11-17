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
	if action == "candles":
		_light = OmniLight3D.new()
		_light.light_color = HUES[0]
		_light.light_energy = 0.8
		_light.omni_range = 2.5
		_light.position.y = height + 0.15
		add_child(_light)


func interact() -> void:
	match action:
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

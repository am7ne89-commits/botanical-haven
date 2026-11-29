extends Node
## Harmony (autoload): the Cozy Vibe Meter, "Harmonie & Charme" (0-100),
## worked out every two seconds from the shop around the player:
##   variety      different species in the room           up to 35
##   tidiness     plants without dead leaves, pests,
##                thirst or tired soil                      up to 25
##   ambience     music playing and warm lights on          up to 20
##   magic        magic flora and enchanted decorations     up to 20
## A cosy shop keeps customers patient longer, earns bigger tips, and from
## 70 on, soft fireflies drift round its finest plants. A small chip under
## the top bar shows the score (its tooltip, the breakdown).

const MAGIC_DECOR := ["crystal_ball", "raw_crystal", "arcane_crystal_cluster", "enchanted_lectern", "magic_lantern", "wind_chime",
	"grimoire_lectern", "familiar_witch_cat", "brass_hanging_lantern", "spell_lectern", "enchant_altar", "mother_tree", "resonance_geode_amethyst", "resonance_geode_citrine",
	"resonance_geode_emerald"]
const LIGHT_ACTIONS := ["garland", "candle_lantern", "glow_lantern", "candles"]
const FIREFLIES_FROM := 70

const AURAS := preload("res://scripts/plant_auras.gd")
var score := 0
var parts := {"variety": 0.0, "tidy": 0.0, "ambience": 0.0, "magic": 0.0}

var _tick := 0.0
var _layer: CanvasLayer
var _chip: Button
var _flies: Array = []


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 2.0
	var scene := get_tree().current_scene
	if scene == null or scene.find_child("RoomBuilder", true, false) == null:
		_hide_chip()
		return
	_compute()
	# Never in a photo (PhotoStudio).
	var studio := get_node_or_null("/root/PhotoStudio")
	if studio and studio.active:
		_hide_chip()
		return
	_show_chip()
	_update_fireflies()


func _compute() -> void:
	var plants := []
	var species := {}
	var magic := 0
	var lights := 0
	var messy := 0
	var aura := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		if not (node is Node3D) or not node.is_inside_tree():
			continue
		var id := str(Catalog.by_scene(node.scene_file_path).get("id", ""))
		if Catalog.is_plant(node):
			plants.append(node)
			species[id] = true
			var state := RoomState.plant(node)
			if int(state.get("dead_leaves", 0)) > 0 or float(state.get("pests", 0.0)) > 0.2 or float(state.get("water", 1.0)) < 0.2 \
					or float(state.get("soil", 1.0)) < 0.3:
				messy += 1
			if Synergy.MAGIC.has(id):
				magic += 1
			# Artisan pots and fairy humus give the plant a magic aura.
			aura += PotWorkshop.aura(state)
			if Spells.active(node) != "":
				magic += 1
		else:
			if MAGIC_DECOR.has(id):
				magic += 1
			if str(node.get("action")) in LIGHT_ACTIONS:
				lights += 1
	# The fixtures: garlands over the windows, the lanterns on the sills.
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false)
	if builder:
		for child in builder.get_children():
			if String(child.name).begins_with("Ambience_"):
				lights += 1
	parts.variety = minf(species.size(), 12.0) / 12.0 * 35.0
	parts.tidy = 0.0 if plants.is_empty() else (1.0 - float(messy) / plants.size()) * 25.0
	var music := get_node_or_null("/root/Soundscape")
	var playing: bool = music != null and music.mood != "silence"
	parts.ambience = (10.0 if playing else 4.0) + minf(lights, 4.0) / 4.0 * 10.0
	parts.magic = minf(magic + aura * 0.5, 6.0) / 6.0 * 20.0
	# Souvenir photos pinned on the cork board add a personal touch.
	var studio := get_node_or_null("/root/PhotoStudio")
	parts.ambience = minf(parts.ambience + (minf(studio.pinned_count(), 5.0) if studio else 0.0), 25.0)
	# Living vine trellises in full growth add their charm (up to +10).
	var vines := 0.0
	for trellis in get_tree().get_nodes_in_group("vine_trellis"):
		vines += float(trellis.get("growth"))
	# The hanging canopy over the customers' heads (CanopyHanger): up to +8.
	var canopy := minf(get_tree().get_nodes_in_group("canopy").size() * 2.0, 8.0)
	score = clampi(roundi(parts.variety + parts.tidy + parts.ambience + parts.magic + minf(vines * 4.0, 10.0) + canopy + AURAS.harmony_bonus()), 0, 100)


## Tips: up to +30 % in a very cosy shop.
func tip_factor() -> float:
	return 1.0 + clampf((score - 40) / 60.0, 0.0, 1.0) * 0.3


## How often a second of patience is spared (0: never, 4: one in four).
func patience_skip() -> int:
	if score >= 75:
		return 4
	if score >= 55:
		return 8
	return 0


func level_name() -> String:
	if score >= 80:
		return tr("Enchanteresse")
	if score >= 60:
		return tr("Chaleureuse")
	if score >= 40:
		return tr("Agréable")
	return tr("À égayer")


# ------------------------------------------------------------------ chip --

func _hide_chip() -> void:
	if _chip and is_instance_valid(_chip):
		_chip.visible = false


## The chip lives in the HUD's top column (HudLayout's "HudTopStack"), so
## it never overlaps the clock, the VIP timer or the event banner.
func _show_chip() -> void:
	if _chip == null or not is_instance_valid(_chip):
		_chip = Button.new()
		_chip.focus_mode = Control.FOCUS_NONE
		_chip.add_theme_font_size_override("font_size", 14)
		_chip.pressed.connect(_explain)
		_chip.add_to_group("hud_top_stack")
		_chip.set_meta("hud_order", 5)
		var stack := get_tree().get_first_node_in_group("hud_top_container")
		if stack:
			stack.add_child(_chip)
		else:
			if _layer == null:
				_layer = CanvasLayer.new()
				add_child(_layer)
			_layer.add_child(_chip)
	# Phase 7: shown in the HUD's top-left pill instead, when it exists.
	_chip.visible = get_tree().get_first_node_in_group("hud_harmony_pill") == null
	_chip.text = "✦ %s : %d · %s" % [tr("Harmonie & Charme"), score, level_name()]
	var color := Color(0.95, 0.75, 0.35) if score >= 70 else (Color(0.55, 0.8, 0.5) if score >= 45 else Color(0.8, 0.6, 0.55))
	_chip.add_theme_color_override("font_color", color)
	_chip.tooltip_text = _breakdown()


func _breakdown() -> String:
	return "%s %d/35 · %s %d/25 · %s %d/20 · %s %d/20\n%s +%d %%" % [
		tr("Variété"), roundi(parts.variety), tr("Propreté"), roundi(parts.tidy), tr("Ambiance"), roundi(parts.ambience),
		tr("Magie"), roundi(parts.magic), tr("Pourboires"), roundi((tip_factor() - 1.0) * 100.0)]


func _explain() -> void:
	var scene := get_tree().current_scene
	var ui := scene.find_child("EconomyUI", true, false) if scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message(_breakdown())


# ------------------------------------------------------------ fireflies --

## From 70 on: fireflies round the three happiest plants (kept while
## they stay among the three, so they never flicker).
func _update_fireflies() -> void:
	var keep := []
	if score >= FIREFLIES_FROM:
		keep = _finest(3)
	for fly in _flies.duplicate():
		if not is_instance_valid(fly) or not keep.has(fly.get_parent()):
			if is_instance_valid(fly):
				fly.queue_free()
			_flies.erase(fly)
	for plant in keep:
		if not plant.has_node("HarmonyFireflies"):
			var flies := _make_flies()
			plant.add_child(flies)
			_flies.append(flies)


func _finest(count: int) -> Array:
	var manager: Node = null
	for node in get_tree().current_scene.find_children("*", "Node", true, false):
		if node.has_method("happiness") and node.has_method("prune"):
			manager = node
			break
	var ranked := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node) and node.is_inside_tree():
			ranked.append([manager.happiness(node) if manager else 0.5, node])
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for entry in ranked.slice(0, count):
		out.append(entry[1])
	return out


static var _fly_material: StandardMaterial3D


func _make_flies() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "HarmonyFireflies"
	p.amount = 6
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.position = Vector3(0, 0.7, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.1
	p.orbit_velocity_min = 0.05
	p.orbit_velocity_max = 0.15
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.5, 0.4))
	curve.add_point(Vector2(0.7, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	if _fly_material == null:
		_fly_material = StandardMaterial3D.new()
		_fly_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fly_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_fly_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fly_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_fly_material.albedo_color = Color(0.85, 1.0, 0.55)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_fly_material.albedo_texture = t
	quad.material = _fly_material
	p.mesh = quad
	return p

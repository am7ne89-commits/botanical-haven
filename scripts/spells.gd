class_name Spells
## The charms cast on the shop's plants (the Enchantment Altar, EnchantAltar;
## and the older Grimoire lectern, SpellLectern). Each one draws a glowing
## rune circle under the pot, threads of energy rising round the plant and
## makes it float a few centimetres while it lasts (SpellFx):
##   bloom     Charme de Floraison Instantanée  gold & pink: glowing flowers
##             open at once and the plant grows three times faster (1 day)
##   aura      Aura Bioluminescente   cyan & emerald: the leaves glow, bright
##             at night, and fascinated VIP clients come more often (2 days)
##   serenity  Charme de Sérénité     soft violet: a mist of stars round the
##             plant keeps every customer close by patient (2 days)
## Older ones (the lectern): grow (one stage at once), crystal (bloom).
## Saved in the plant's stats ("spell", "spell_day"); apply() puts a charm
## back on when the plant is loaded (PlantManager._apply_stage_look).

const FX := preload("res://scripts/objects/spell_fx.gd")

const SPELLS := {
	"bloom": {"name": "Charme de Floraison Instantanée", "price": 70, "days": 1, "income": 0.2, "growth": 3.0,
		"color": Color(1.0, 0.8, 0.35), "color2": Color(1.0, 0.55, 0.78)},
	"aura": {"name": "Aura Bioluminescente", "price": 60, "days": 2, "income": 0.15, "growth": 1.0,
		"color": Color(0.35, 0.95, 1.0), "color2": Color(0.3, 1.0, 0.6)},
	"serenity": {"name": "Charme de Sérénité", "price": 50, "days": 2, "income": 0.1, "growth": 1.0,
		"color": Color(0.75, 0.6, 1.0), "color2": Color(0.92, 0.85, 1.0)},
	"grow": {"name": "Croissance Rapide", "price": 40, "days": 0, "income": 0.0, "growth": 1.0, "color": Color(0.55, 1.0, 0.55), "color2": Color(0.8, 1.0, 0.6)},
	"crystal": {"name": "Floraison Cristalline", "price": 90, "days": 2, "income": 0.25, "growth": 1.0,
		"color": Color(0.85, 0.7, 1.0), "color2": Color(0.7, 0.9, 1.0)},
}
## The altar's three charms, in order.
const ALTAR := ["bloom", "aura", "serenity"]
const CALM_REACH := 3.0


static func _today(tree: SceneTree) -> int:
	var calendar := tree.get_first_node_in_group("event_manager")
	return int(calendar.get("day")) if calendar else 0


## The charm still working on a plant ("" when none or worn off).
static func active(plant: Node) -> String:
	if plant == null or not is_instance_valid(plant) or not plant.has_meta("plant_state") or not plant.is_inside_tree():
		return ""
	var state := RoomState.plant(plant)
	var id := str(state.get("spell", ""))
	if id == "" or not SPELLS.has(id):
		return ""
	if _today(plant.get_tree()) > int(state.get("spell_day", 0)) + int(SPELLS[id].days):
		return ""
	return id


static func income_bonus(plant: Node) -> float:
	var id := active(plant)
	return float(SPELLS[id].income) if id != "" else 0.0


## Growth speed of a charmed plant (PlantManager).
static func growth_factor(plant: Node) -> float:
	var id := active(plant)
	return float(SPELLS[id].growth) if id != "" else 1.0


## The plants carrying a charm right now.
static func charmed(tree: SceneTree, id: String) -> Array:
	var out := []
	for node in tree.get_nodes_in_group("draggable"):
		if node is Node3D and active(node) == id:
			out.append(node)
	return out


## A customer standing near a plant under the Charm of Serenity.
static func calms(tree: SceneTree, at: Vector3) -> bool:
	for plant in charmed(tree, "serenity"):
		if Vector2((plant as Node3D).global_position.x - at.x, (plant as Node3D).global_position.z - at.z).length() <= CALM_REACH:
			return true
	return false


## Casts a charm (the price is paid by the caller).
static func cast(plant: Node3D, id: String) -> void:
	var tree := plant.get_tree()
	# A ring of rising rune sparkles where the charm lands (Phase 5).
	preload("res://scripts/atmosphere_particles.gd").charm_burst(plant)
	var state := RoomState.plant(plant)
	var manager := tree.get_first_node_in_group("plant_manager")
	var target := int(state.stage)
	if id == "grow":
		target = mini(3, int(state.stage) + 1)
	elif id == "crystal" or id == "bloom":
		target = 3
	if int(state.stage) < target:
		state.stage = target
		state.growth = 0.0
		if manager:
			manager._apply_stage_look(plant, true)
			manager.plant_grew.emit(plant, int(state.stage))
	if id == "bloom" and not bool(state.get("rare_bloom", false)) and manager:
		state.rare_bloom = true
		CareEvents.show_bloom(manager, plant, true)
	if int(SPELLS[id].days) > 0:
		state.spell = id
		state.spell_day = _today(tree)
	apply(plant)
	var fx := plant.get_node_or_null("SpellFx")
	if fx:
		fx.cast_burst()
	else:
		FX.burst(plant, SPELLS[id].color, SPELLS[id].color2)
	Sfx.play("chime", -2.0, 1.6)
	tree.root.get_node("/root/EventBus").plant_cared.emit(plant, "enchant")


## Puts the charm's effects on the plant (or takes them off).
static func apply(plant: Node3D) -> void:
	var id := active(plant)
	var fx := plant.get_node_or_null("SpellFx")
	if id == "":
		if fx:
			fx.end()
		return
	if fx == null or fx.get("spell") != id:
		if fx:
			fx.end()
		fx = FX.new()
		fx.name = "SpellFx"
		fx.spell = id
		plant.add_child(fx)

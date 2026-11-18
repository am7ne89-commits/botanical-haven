class_name CareEvents
## Plant Care Events: the small, believable happenings of daily care
## (worked out by PlantManager, once a second per plant):
##   yellowed leaves  the dead leaves cut off with the secateurs go to the
##                    compost (an ingredient: Brewing)
##   tired soil       a grown plant slowly uses up its soil ("soil" 1 -> 0);
##                    below 30 % it grows half as fast until enriched with
##                    compost (or fertilizer)
##   rare bloom       a plant kept in great shape may open a rare golden
##                    flower all by itself: +25 % income; the secateurs pick
##                    it for two golden petals

const SOIL_SECONDS := 1500.0
const TIRED := 0.3
## A rare bloom is likely within this many seconds of perfect care.
const BLOOM_SECONDS := 900.0
## The flower itself, modelled in Blender (tools/blender_urban_jungle.py).
const BLOOM_MODEL := "res://assets/models/props/rare_bloom.glb"


static func tick(manager: Node, plant: Node3D, state: Dictionary, dt: float) -> void:
	if int(state.get("stage", 0)) >= 2:
		var before := float(state.get("soil", 1.0))
		state.soil = maxf(0.0, before - dt / SOIL_SECONDS)
		if before >= TIRED and float(state.soil) < TIRED:
			manager._say(plant, TranslationServer.translate("Terreau épuisé : enrichis-le avec du compost"))
	if not bool(state.get("rare_bloom", false)) and int(state.get("stage", 0)) >= 2 and float(state.get("soil", 1.0)) >= 0.5 \
			and manager.happiness(plant) >= 0.85 and randf() < dt / BLOOM_SECONDS * (2.0 if str(state.get("substrate", "")) == "fairy" else 1.0):
		state.rare_bloom = true
		show_bloom(manager, plant, true)
		Sfx.play("chime", -8.0, 1.2)
		var ui := manager.get_tree().current_scene.find_child("EconomyUI", true, false)
		if ui and ui.has_method("show_message"):
			ui.show_message(TranslationServer.translate("Une fleur rare est apparue toute seule sur votre %s, si bien entretenue !") %
				TranslationServer.translate(str(Catalog.by_scene(plant.scene_file_path).get("name", ""))))


## The Brewing autoload (reached by path: this is a static helper).
static func _brewing() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("/root/Brewing")


static func growth_factor(state: Dictionary) -> float:
	return 0.5 if float(state.get("soil", 1.0)) < TIRED else 1.0


static func income_factor(state: Dictionary) -> float:
	return 1.25 if bool(state.get("rare_bloom", false)) else 1.0


## Secateurs: yellowed leaves become compost; a rare bloom gives petals.
## Returns true when it picked a rare bloom.
static func on_prune(manager: Node, plant: Node3D, state: Dictionary, leaves: int) -> bool:
	if leaves > 0:
		_brewing().add("compost", leaves)
		manager._say(plant, TranslationServer.translate("Feuilles jaunies au compost : +%d") % leaves)
	if bool(state.get("rare_bloom", false)) and leaves == 0:
		state.rare_bloom = false
		show_bloom(manager, plant, false)
		_brewing().add("golden_petal", 2)
		manager._say(plant, TranslationServer.translate("Fleur rare cueillie : +2 pétales dorés"))
		return true
	return false


## Enriching tired soil: compost first (from the infusion corner's stock).
static func enrich(state: Dictionary) -> bool:
	if int(_brewing().stock.get("compost", 0)) <= 0:
		return false
	_brewing().stock.compost = int(_brewing().stock.compost) - 1
	state.soil = 1.0
	return true


static func advice(state: Dictionary) -> Array:
	var out := []
	if float(state.get("soil", 1.0)) < TIRED:
		out.append(TranslationServer.translate("terreau épuisé : enrichis-le (compost ou engrais)"))
	if bool(state.get("rare_bloom", false)):
		out.append(TranslationServer.translate("fleur rare ! (+25 % de revenu, le sécateur la cueille)"))
	return out


## The rare golden flower on top of the plant.
static func show_bloom(manager: Node, plant: Node3D, on: bool) -> void:
	var old := plant.get_node_or_null("RareBloom")
	if old:
		old.queue_free()
	if not on:
		return
	var bloom := Node3D.new()
	bloom.name = "RareBloom"
	bloom.position = Vector3(0.08, manager._top_of(plant) - 0.02, 0.08)
	if ResourceLoader.exists(BLOOM_MODEL):
		bloom.add_child((load(BLOOM_MODEL) as PackedScene).instantiate())
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.45)
	light.light_energy = 0.4
	light.omni_range = 0.9
	light.shadow_enabled = false
	light.position.y = 0.07
	bloom.add_child(light)
	plant.add_child(bloom)
	bloom.scale = Vector3.ONE * 0.05
	plant.create_tween().set_trans(Tween.TRANS_BACK).tween_property(bloom, "scale", Vector3.ONE * 1.6, 0.6)

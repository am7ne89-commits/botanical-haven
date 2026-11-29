extends Node3D
## PlantManager: the life of every plant, simulated once a second.
##
## Stats (kept on each plant by RoomState):
##   water        0..1  drops over time; at 0 the plant suffers fast
##   humidity     0..1  air moisture around the leaves; misting and rain raise
##                      it, neighbouring plants keep it up, it dries slowly
##   dust         0..1  builds up on the leaves and blocks light; misting
##                      washes some off, the cloth wipes it all
##   pests        0..1  mites settle on dusty plants in dry air and spread to
##                      neighbours; they sap health until wiped off
##   dead_leaves  0..3  appear on weak plants (and now and then on any plant);
##                      prune them with the secateurs
##   health       0..1  drifts towards how well all needs are met
##   stage        0..3  Bébé -> Croissance -> Adulte -> Floraison
##   growth       0..1  progress to the next stage, only while healthy
##
## Magical flora is cultivated: once it blooms (Floraison), the secateurs
## harvest it into workbench extracts (it then grows again from a sprout);
## fertilizer may mutate it into an "astral" plant (golden aura, a double
## harvest). The day's event can speed growth up (growth_rate).
##
## Each species wants a certain light (sun, half-shade or shade) and some like
## humid air. Healthy, grown plants earn more; a thirsty or sick plant stops
## earning. Icons above a plant show what it needs. Tools: watering can,
## secateurs (pruning), mister, cloth (dust and pests). Every care action,
## growth step and infestation is also announced on the EventBus.

signal coin_collected(amount: int)
signal plant_grew(plant: Node3D, stage: int)

const COIN_SCRIPT := preload("res://scripts/objects/coin.gd")
const STAGE_SCALE := [0.62, 0.82, 1.0, 1.0]
const STAGE_INCOME := [0.4, 0.75, 1.0, 1.5]
const MAX_PESTS_PER_PLANT := 30  # Hard cap on aphid meshes per plant.


## Magical flora: the extract each one gives at harvest.
const HARVEST := {"crystal_mushroom": "mushroom", "neon_flytrap": "neon", "volatile_herb": "herb", "moon_flower": "dew"}
const ASTRAL_NAMES := {"crystal_mushroom": "Champignons Cristallins astraux", "neon_flytrap": "Dionée néon astrale",
	"volatile_herb": "Herbes Volatiles astrales", "moon_flower": "Fleur de Lune astrale"}
## Chance that a dose of fertilizer mutates magical flora into its astral form.
const MUTATION_CHANCE := 0.15
const LIGHT_NAMES := {"sun": "plein soleil", "half": "mi-ombre", "shade": "ombre"}

@export var controller: Node3D
@export var room_builder: Node3D
@export var economy: Node
@export var weather: Node
@export var drop_icon: Texture2D
@export var dust_icon: Texture2D
@export var dead_leaf_icon: Texture2D
@export var light_icon: Texture2D
@export var pest_icon: Texture2D
@export var coin_sound: AudioStream
@export var snip_sound: AudioStream
@export var mist_sound: AudioStream
@export var wipe_sound: AudioStream
## Seconds between two payouts of a healthy plant.
@export var production_interval := 10.0
## Seconds for a full plant to become thirsty.
@export var water_duration := 180.0
@export var thirsty_level := 0.25
## Seconds of good care for one growth stage.
@export var stage_duration := 150.0
## Grow lights help plants within this distance.
@export var grow_light_range := 2.6

var _tick := 0.0
## Set by the day's event (EventManager): heatwaves dry soil faster, pest
## outbreaks make infestations more likely.
var water_rate := 1.0
var pest_rate := 1.0
## Spring Pollen Festival: plants grow this much faster.
var growth_rate := 1.0
## Storm: the balcony floods; plants standing on its floor get soggy roots.
var flood := false
## Frost: at night, plants on the balcony and patio suffer from the cold
## unless a grow light keeps them warm.
var frost := false
var _coins := {}
var _coin_root: Node3D
var _player: AudioStreamPlayer
var _tool_player: AudioStreamPlayer
## Temporary income multiplier (petting the cat) and when it ends (msec).
var _boost := 1.0
var _boost_until := 0


func _ready() -> void:
	add_to_group("plant_manager")
	plant_grew.connect(EventBus.plant_grew.emit)
	_coin_root = Node3D.new()
	_coin_root.name = "Coins"
	add_child(_coin_root)
	_player = AudioStreamPlayer.new()
	_player.stream = coin_sound
	_player.volume_db = -6.0 + GameSettings.effects_db()
	add_child(_player)
	_tool_player = AudioStreamPlayer.new()
	_tool_player.volume_db = -4.0 + GameSettings.effects_db()
	add_child(_tool_player)
	if controller:
		controller.plant_watered.connect(water)
		if controller.has_signal("plant_tool_used"):
			controller.plant_tool_used.connect(_on_tool_used)
		controller.object_dropped.connect(_on_dropped)


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	var step := _tick
	_tick = 0.0
	for plant in plants():
		_simulate(plant, step)


func plants() -> Array:
	var result := []
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and Catalog.is_plant(node):
			result.append(node)
	return result


## From the plant's "needs" in data/items.json. Light: "sun" (needs a bright
## spot), "half" (bright, no harsh sun needed), "shade" (avoids strong
## light). humid: likes moist air.
func needs_of(plant: Node) -> Dictionary:
	if plant.has_method("needs"):
		return plant.needs()
	return Catalog.by_scene(plant.scene_file_path).get("needs", {"light": "half", "humid": false})


# ------------------------------------------------------------- care tools ----

func water(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	state.water = 1.0
	plant.set_meta("water", 1.0)
	# The star plants respond to care: a good watering nudges them on
	# (once a minute), and a new stage plays its metamorphosis.
	if GrowthStages.is_staged(plant) and int(state.stage) < 3 and float(state.health) > 0.5 \
			and Time.get_ticks_msec() > int(plant.get_meta("_nudge_until", 0)):
		plant.set_meta("_nudge_until", Time.get_ticks_msec() + 60000)
		state.growth = float(state.growth) + 0.35
		if float(state.growth) >= 1.0:
			state.growth = 0.0
			state.stage = int(state.stage) + 1
			_apply_stage_look(plant, true)
			plant_grew.emit(plant, int(state.stage))
	_update_icons(plant)
	_droplets(plant)
	Sfx.play("water", -6.0)
	EventBus.plant_cared.emit(plant, "water")


## A sparkle of water droplets falling on the plant.
func _droplets(plant: Node3D) -> void:
	var drops := GPUParticles3D.new()
	drops.amount = 16
	drops.lifetime = 0.8
	drops.one_shot = true
	drops.explosiveness = 0.7
	drops.position = Vector3(0, _top_of(plant) + 0.25, 0)
	drops.visibility_aabb = AABB(Vector3(-1, -2, -1), Vector3(2, 3, 2))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.18
	process.direction = Vector3.DOWN
	process.spread = 20.0
	process.initial_velocity_min = 0.2
	process.initial_velocity_max = 0.6
	process.gravity = Vector3(0, -4.0, 0)
	drops.process_material = process
	var drop := SphereMesh.new()
	drop.radius = 0.018
	drop.height = 0.04
	drop.radial_segments = 6
	drop.rings = 3
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.55, 0.8, 1.0)
	blue.emission_enabled = true
	blue.emission = Color(0.5, 0.8, 1.0)
	blue.emission_energy_multiplier = 1.4
	drop.material = blue
	drops.draw_pass_1 = drop
	plant.add_child(drops)
	drops.emitting = true
	get_tree().create_timer(1.5).timeout.connect(drops.queue_free)


## The catalogue id of a plant node ("" if none).
func _plant_id(plant: Node) -> String:
	return str(Catalog.by_scene(plant.scene_file_path).get("id", ""))


## Harvest of blooming magical flora: two extracts (four if astral) into the
## workbench, a few sparkles, and the plant starts again from a sprout.
func harvest(plant: Node3D) -> bool:
	var id := _plant_id(plant)
	var state := RoomState.plant(plant)
	if not HARVEST.has(id) or int(state.stage) < 3:
		return false
	var customers := get_tree().get_first_node_in_group("counter_customers")
	if customers == null:
		return false
	var extract: String = HARVEST[id]
	var amount := 4 if bool(state.get("astral", false)) else 2
	customers.extracts[extract] = int(customers.extracts.get(extract, 0)) + amount
	state.stage = 1
	state.growth = 0.0
	_apply_stage_look(plant, true)
	_say(plant, tr("Récolte : %d × %s") % [amount, tr(str(customers.EXTRACTS[extract].name))])
	_play(snip_sound)
	Sfx.play("clink", -6.0)
	_shine(plant)
	EventBus.plant_cared.emit(plant, "harvest")
	return true


## Astral mutation (fertilizer on magical flora): a golden aura and a double
## harvest, kept in the save with the plant's stats.
func _try_mutation(plant: Node3D) -> void:
	var id := _plant_id(plant)
	var state := RoomState.plant(plant)
	if not HARVEST.has(id) or bool(state.get("astral", false)) or randf() > MUTATION_CHANCE:
		return
	state["astral"] = true
	_astral_aura(plant)
	Sfx.play("chord", -4.0)
	_say(plant, tr("Mutation ! %s") % tr(str(ASTRAL_NAMES[id])))
	var manager := get_tree().get_first_node_in_group("event_manager")
	if manager and manager.has_method("note_discovery"):
		manager.note_discovery(tr("Mutation astrale : %s") % tr(str(ASTRAL_NAMES[id])))


func _astral_aura(plant: Node3D) -> void:
	if plant.has_node("AstralAura"):
		return
	var aura := MagicSparkles.make(Vector3(0.5, 0.6, 0.5), Vector3(0, 0.5, 0), 12)
	aura.name = "AstralAura"
	plant.add_child(aura)
	ModelLibrary.tint_model(plant, Color(1.0, 0.85, 0.5), 0.9, false)
	var light := OmniLight3D.new()
	light.name = "AstralLight"
	light.light_color = Color(1.0, 0.8, 0.45)
	light.light_energy = 0.5
	light.omni_range = 1.4
	light.position.y = 0.6
	plant.add_child(light)


## Secateurs: removes the dead leaves (a small health boost).
func prune(plant: Node3D) -> void:
	# The trimmings go to the craft table instead of the bin (CraftTable).
	var craft := get_tree().get_first_node_in_group("craft_table")
	if craft:
		craft.collect_from(plant, int(RoomState.plant(plant).get("dead_leaves", 0)))
	# Blooming magical flora: the secateurs harvest it.
	if harvest(plant):
		# A golden petal for the infusion corner, too (Brewing).
		Brewing.harvest_from(plant)
		return
	var state := RoomState.plant(plant)
	if int(state.dead_leaves) == 0:
		# A rare bloom is picked for its petals (CareEvents).
		if CareEvents.on_prune(self, plant, state, 0):
			_play(snip_sound)
			return
		# A healthy plant gives an ingredient for the infusion corner.
		if Brewing.harvest_from(plant) == "":
			_say(plant, "Rien à tailler")
		else:
			_play(snip_sound)
		return
	state.health = minf(1.0, float(state.health) + 0.05 * int(state.dead_leaves))
	# Feature 5: trimming an overgrown plant also gives a fresh cutting for
	# the alembic / infusion corner (Brewing).
	var cutting := Brewing.harvest_from(plant)
	if cutting != "":
		_say(plant, "Bouture fraîche récoltée")
	# The yellowed leaves go to the compost (CareEvents).
	CareEvents.on_prune(self, plant, state, int(state.dead_leaves))
	state.dead_leaves = 0
	var leaves := plant.get_node_or_null("DeadLeaves")
	if leaves:
		for leaf in leaves.get_children():
			var tween := leaf.create_tween().set_parallel()
			tween.tween_property(leaf, "position:y", leaf.position.y - 0.25, 0.4)
			tween.tween_property(leaf, "scale", Vector3.ONE * 0.01, 0.4)
			tween.chain().tween_callback(leaf.queue_free)
	_play(snip_sound)
	_update_icons(plant)
	_shine(plant)
	EventBus.plant_cared.emit(plant, "prune")


## Mister: humid air for the leaves and a little less dust.
func mist(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	state.humidity = minf(1.0, float(state.humidity) + 0.5)
	state.dust = maxf(0.0, float(state.dust) - 0.35)
	_mist_effect(plant)
	_play(mist_sound)
	# The Herbal Mist cleanses Shadow-Spores (ShadowOutbreak).
	get_tree().call_group("shadow_outbreak", "purify", plant)
	_update_icons(plant)
	EventBus.plant_cared.emit(plant, "mist")


## Cloth: wipes the leaves clean of dust and brushes most pests off.
func wipe(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	var pests := float(state.get("pests", 0.0))
	if float(state.dust) < 0.05 and pests <= 0.0:
		_say(plant, "Déjà toute propre")
		return
	state.dust = 0.0
	state.pests = maxf(0.0, pests - 0.6) if pests > 0.0 else 0.0
	if float(state.pests) < 0.05:
		state.pests = 0.0
	_show_pests(plant)
	_say(plant, "Feuilles propres !" if float(state.pests) <= 0.0 else "Encore quelques parasites…")
	_shine(plant)
	_play(wipe_sound if wipe_sound else mist_sound)
	_update_icons(plant)
	EventBus.plant_cared.emit(plant, "wipe")


func _on_tool_used(plant: Node3D, tool: String) -> void:
	match tool:
		"prune":
			prune(plant)
		"mist":
			mist(plant)
		"wipe":
			wipe(plant)
		"spray":
			spray(plant)
		"fertilize":
			fertilize(plant)


## A plant that just came out of the shop is a baby.
func _on_dropped(object: Node) -> void:
	if Catalog.is_plant(object) and object.has_meta("fresh_from_shop"):
		object.remove_meta("fresh_from_shop")
		RoomState.mark_new(object)
		_apply_stage_look(object, false)


# ---------------------------------------------------------------- queries ----

func water_of(plant: Node) -> float:
	return float(RoomState.plant(plant).water)


## Raw light reaching the plant: 0.4 far from windows, 1.0 next to one or
## under a grow light, a bit less when it rains, much less at night.
func light_of(plant: Node3D) -> float:
	var light: float = room_builder.window_light_at(plant.global_position) if room_builder else 1.0
	for lamp in get_tree().get_nodes_in_group("grow_light"):
		if lamp is Node3D and bool(lamp.get("on")) and lamp.global_position.distance_to(plant.global_position) <= grow_light_range:
			return 1.0
	if weather:
		light *= [1.0, 0.85, 0.75, 0.8, 0.85][clampi(int(weather.mode), 0, 4)]
	return light


## 0..1: how well the light suits this species (dust dims it).
func light_score(plant: Node3D) -> float:
	# The weather through the glass (Seasons): golden sun brighter, rain dimmer.
	var light := light_of(plant) * (1.0 - float(RoomState.plant(plant).dust) * 0.5) * Seasons.light_factor()
	match needs_of(plant).light:
		"sun":
			return clampf((light - 0.45) / 0.35, 0.0, 1.0)
		"shade":
			return clampf((0.95 - light) / 0.35, 0.0, 1.0)
	# Half-shade: happy in the middle, a bit unhappy at the extremes.
	return clampf(1.0 - absf(light - 0.75) / 0.35, 0.0, 1.0)


## 0..1: how happy the plant is right now: healthy, watered, in the light
## it likes, clean leaves and moist enough air.
func happiness(plant: Node3D) -> float:
	var state := RoomState.plant(plant)
	var watered := clampf(float(state.water) / maxf(thirsty_level, 0.01), 0.0, 1.0)
	var leaves := 1.0 if int(state.dead_leaves) == 0 else 0.5
	var score := float(state.health) * 0.3 + light_score(plant) * 0.25 + watered * 0.2 \
		+ humidity_score(plant) * 0.1 + (1.0 - float(state.dust)) * 0.1 + leaves * 0.05
	return score * (1.0 - float(state.get("pests", 0.0)) * 0.5)


func humidity_score(plant: Node3D) -> float:
	if not needs_of(plant).humid:
		return 1.0
	return clampf(float(RoomState.plant(plant).humidity) / 0.5, 0.0, 1.0)


const AURAS := preload("res://scripts/plant_auras.gd")
const LIVING := preload("res://scripts/living_plants.gd")
const LINKS := preload("res://scripts/energy_links.gd")


## Dollars per production cycle right now (0 when thirsty or sick).
func income_of(plant: Node3D) -> int:
	var state := RoomState.plant(plant)
	if float(state.water) < thirsty_level or float(state.health) < 0.3:
		return 0
	var item := Catalog.by_scene(plant.scene_file_path)
	# Hybrids earn three times their parents' average.
	var base: float = plant.base_income() if plant.has_method("base_income") else float(item.get("income", 5))
	var boost := _boost if Time.get_ticks_msec() < _boost_until else 1.0
	# Freshly cleaned or pruned leaves shine: +15 % for two minutes.
	if Time.get_ticks_msec() < int(plant.get_meta("_shine_until", 0)):
		boost *= 1.15
	var stage_bonus: float = STAGE_INCOME[clampi(int(state.stage), 0, 3)]
	# Repotted and pruned at the care station: worth more for good.
	boost *= 1.0 + float(state.get("value_bonus", 0.0))
	boost *= Synergy.factor(plant, "income")
	# In its ideal light, a plant of better quality.
	if plant.get_meta("_ideal_light", false):
		boost *= Exposure.IDEAL_INCOME
	boost *= CareEvents.income_factor(state)
	# Its pot and charm from the pot workshop (PotWorkshop).
	boost *= 1.0 + PotWorkshop.bonus(state) + SoilMixes.value(state)
	boost *= 1.0 + Spells.income_bonus(plant)
	# A blooming Sun-Amber Bonsai nearby (PlantAuras): +25 %.
	boost *= AURAS.sun_factor(plant)
	# Linked to a complementary plant on its table (EnergyLinks): +30 %.
	boost *= LINKS.value_factor(plant)
	return maxi(1, roundi(base * (0.5 + 0.5 * float(state.health)) * stage_bonus * boost))


## Starts (or extends) an income bonus. Returns true if none was running.
func add_boost(multiplier: float, seconds: float) -> bool:
	var fresh := Time.get_ticks_msec() >= _boost_until
	_boost = multiplier
	_boost_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	return fresh


## Everything the status panel shows about one plant.
func describe(plant: Node3D) -> Dictionary:
	var item := Catalog.by_scene(plant.scene_file_path)
	var state := RoomState.plant(plant)
	var needs := needs_of(plant)
	var advice := []
	if float(state.water) < thirsty_level:
		advice.append("a soif")
	if light_score(plant) < 0.5:
		advice.append("trop sombre" if needs.light == "sun" or (needs.light == "half" and light_of(plant) < 0.75) else "trop de soleil")
	if humidity_score(plant) < 0.5:
		advice.append("air trop sec, brumise-la")
	if float(state.dust) > 0.5:
		advice.append("feuilles poussiéreuses")
	if int(state.dead_leaves) > 0:
		advice.append(tr("%d feuille(s) morte(s) à tailler") % int(state.dead_leaves))
	if float(state.get("pests", 0.0)) > 0.0:
		advice.append("pucerons ! sors le spray bio")
	advice.append_array(CareEvents.advice(state))
	if bool(state.get("expert", false)):
		advice.append(tr("✦ Soin Expert : substrat idéal (+30 % de valeur)"))
	return {
		"name": plant.display_name() if plant.has_method("display_name") else item.get("name", plant.name),
		"rarity": item.get("rarity", ""),
		"water": float(state.water),
		"light": light_of(plant),
		"light_need": LIGHT_NAMES[needs.light],
		"humid": needs.humid,
		"humidity": float(state.humidity),
		"dust": float(state.dust),
		"pests": float(state.get("pests", 0.0)),
		"dead_leaves": int(state.dead_leaves),
		"health": float(state.health),
		"stage": int(state.stage),
		"stage_name": RoomState.STAGE_NAMES[clampi(int(state.stage), 0, 3)],
		"growth": float(state.growth),
		"income": income_of(plant),
		"thirsty": float(state.water) < thirsty_level,
		"advice": advice,
	}


# -------------------------------------------------------------- simulation ----

func _simulate(plant: Node3D, dt: float) -> void:
	var state := RoomState.plant(plant)
	if not plant.has_meta("growth_scale"):
		_apply_stage_look(plant, false)
	var raining: bool = weather != null and int(weather.mode) == 1
	# Water and air.
	# The anti-wilt dew (Brewing): plants drink half as fast.
	state.water = maxf(0.0, float(state.water) - dt * water_rate / water_duration * (0.5 if Brewing.active("anti_wilt") else 1.0) * Seasons.water_factor() * AURAS.water_factor(plant))
	var neighbours := _neighbours(plant)
	var misted := _misted(plant)
	# Plant synergies (Synergy): worked out here, once a second.
	var links := Synergy.bonuses(plant, plant.global_position, plants())
	# Sunlight Grid: standing in the exposure its species likes.
	plant.set_meta("_ideal_light", Exposure.ideal(get_tree(), Catalog.by_scene(plant.scene_file_path), plant.global_position))
	if links != plant.get_meta("_synergy", []):
		plant.set_meta("_synergy", links)
		Synergy.show_motes(plant, links.has("enchanted"))
	var air_target := 0.25 + minf(neighbours, 3) * 0.1 + (0.25 if raining else 0.0) + Synergy.humidity(plant)
	if misted:
		air_target = 0.95
	_show_dew(plant, misted)
	_weather_hazards(plant, state, dt)
	CareEvents.tick(self, plant, state, dt)
	# The balcony on a cold evening or in the rain, awning folded (Balcony).
	var exposure := Balcony.exposure_damage()
	if exposure > 0.0:
		state.health = maxf(0.0, float(state.health) - exposure * dt)
	_rain_watering(plant, state, raining, dt)
	state.humidity = move_toward(float(state.humidity), air_target, dt / 90.0)
	state.dust = minf(1.0, float(state.dust) + dt / 420.0)
	_simulate_pests(plant, state, dt)
	# Health drifts towards how well every need is met.
	var water_score := 0.0 if float(state.water) <= 0.0 else clampf(float(state.water) / 0.35, 0.0, 1.0)
	var target := (water_score * 1.4 + light_score(plant) + humidity_score(plant) * 0.8 + (1.0 - float(state.dust) * 0.6) * 0.5) / 3.7
	target -= int(state.dead_leaves) * 0.06
	target -= float(state.get("pests", 0.0)) * 0.5
	var speed := 1.0 / (40.0 if float(state.water) <= 0.0 else 70.0)
	var before := float(state.health)
	state.health = clampf(float(state.health) + (target - float(state.health)) * dt * speed * 3.0, 0.0, 1.0)
	if Brewing.active("anti_wilt"):
		state.health = maxf(float(state.health), minf(before, 0.7))
	# Dead leaves: often on weak plants, rarely on healthy ones.
	var chance := dt / (60.0 if float(state.health) < 0.5 else 400.0)
	if int(state.dead_leaves) < 3 and randf() < chance:
		state.dead_leaves = int(state.dead_leaves) + 1
		_add_dead_leaf(plant)
	# Growth while healthy.
	if float(state.health) > 0.6 and int(state.stage) < 3:
		# Moist air from a humidifier makes plants grow 60 % faster.
		state.growth = float(state.growth) + dt / stage_duration * (float(state.health) - 0.4) / 0.6 * (1.6 if misted else 1.0) * growth_rate * _weather_growth(plant) * Synergy.factor(plant, "growth") * (Exposure.IDEAL_GROWTH if plant.get_meta("_ideal_light", false) else 1.0) * Brewing.growth_factor() * CareEvents.growth_factor(state) * SoilMixes.growth_factor(plant, state) * Soundscape.growth_factor() * Balcony.growth_factor(plant) * PlantSong.growth_factor(plant, state) * Spells.growth_factor(plant) * AURAS.sun_factor(plant) * LIVING.growth_factor(plant)
		if float(state.growth) >= 1.0:
			state.growth = 0.0
			state.stage = int(state.stage) + 1
			_apply_stage_look(plant, true)
			plant_grew.emit(plant, int(state.stage))
			_say(plant, "%s !" % RoomState.STAGE_NAMES[int(state.stage)])
	plant.set_meta("water", float(state.water))
	_update_icons(plant)
	# Income.
	if income_of(plant) <= 0:
		return
	var timer := float(plant.get_meta("_production", 0.0)) + dt
	if timer >= production_interval:
		timer -= production_interval
		_pay(plant, income_of(plant))
	plant.set_meta("_production", timer)


## Mites settle on dusty leaves in dry air, or crawl over from an infested
## neighbour; once there they multiply.
func _simulate_pests(plant: Node3D, state: Dictionary, dt: float) -> void:
	var pests := float(state.get("pests", 0.0))
	if pests > 0.0:
		state.pests = minf(1.0, pests + dt / 240.0)
		if int(state.pests * 4.0) != int(pests * 4.0):
			_show_pests(plant)
		return
	var chance := 0.0
	if float(state.dust) > 0.5 and float(state.humidity) < 0.35:
		chance += dt / 300.0
	for other in plants():
		if other != plant and float(RoomState.plant(other).get("pests", 0.0)) > 0.3 \
				and other.global_position.distance_to(plant.global_position) < 1.6:
			chance += dt / 200.0
	if Time.get_ticks_msec() < int(plant.get_meta("_protected_until", 0)):
		return
	if randf() < chance * pest_rate:
		state.pests = 0.05
		_show_pests(plant)
		_say(plant, "Des parasites !")
		EventBus.plant_pests_appeared.emit(plant)


## Starts an infestation on a plant (pest outbreak event).
func infest(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	if float(state.get("pests", 0.0)) <= 0.0:
		state.pests = 0.15
		_show_pests(plant)
		_update_icons(plant)
		EventBus.plant_pests_appeared.emit(plant)


## Little dark mites on the leaves, more of them as the infestation grows.
func _show_pests(plant: Node3D) -> void:
	var holder := plant.get_node_or_null("Pests") as Node3D
	var wanted := mini(MAX_PESTS_PER_PLANT, ceili(float(RoomState.plant(plant).get("pests", 0.0)) * 10.0))
	if wanted <= 0:
		if holder:
			holder.queue_free()
		return
	if holder == null:
		holder = Node3D.new()
		holder.name = "Pests"
		plant.add_child(holder)
	var mesh := SphereMesh.new()
	mesh.radius = 0.016
	mesh.height = 0.024
	var material := StandardMaterial3D.new()
	# Aphids: pale green, a little translucent-looking.
	material.albedo_color = Color(0.55, 0.78, 0.3)
	material.roughness = 0.35
	mesh.material = material
	var top := _top_of(plant)
	while holder.get_child_count() < wanted:
		var mite := MeshInstance3D.new()
		mite.mesh = mesh
		var angle := randf() * TAU
		var radius := randf_range(0.08, 0.22)
		mite.position = Vector3(cos(angle) * radius, randf_range(top * 0.45, top * 0.9), sin(angle) * radius)
		mite.scale = Vector3(1.0, 0.8, 1.4)
		holder.add_child(mite)
		# They crawl a little, back and forth.
		var crawl := mite.create_tween().set_loops()
		crawl.tween_property(mite, "position:y", mite.position.y + 0.02, randf_range(0.8, 1.4))
		crawl.tween_property(mite, "position:y", mite.position.y, randf_range(0.8, 1.4))
	while holder.get_child_count() > wanted:
		var last := holder.get_child(holder.get_child_count() - 1)
		holder.remove_child(last)
		last.queue_free()


## Fertilizer: one dose revives a wilting plant (health back up, dead
## leaves gone) and pushes its growth on by half a stage.
func fertilize(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	# Tired soil takes compost first (CareEvents); then the fertilizer.
	var composted := float(state.get("soil", 1.0)) < 0.8 and CareEvents.enrich(state)
	if composted:
		_say(plant, "Terreau enrichi au compost")
	elif economy and economy.has_method("use_fertilizer") and not economy.use_fertilizer():
		return
	state.soil = 1.0
	var wilting := float(state.health) < 0.5
	state.health = minf(1.0, maxf(float(state.health) + 0.3, 0.7))
	state.water = maxf(float(state.water), 0.4)
	if int(state.dead_leaves) > 0:
		state.dead_leaves = 0
		var leaves := plant.get_node_or_null("DeadLeaves")
		if leaves:
			leaves.queue_free()
	if int(state.stage) < 3:
		state.growth = float(state.growth) + 0.5
		if float(state.growth) >= 1.0:
			state.growth = 0.0
			state.stage = int(state.stage) + 1
			_apply_stage_look(plant, true)
			plant_grew.emit(plant, int(state.stage))
	_say(plant, "Ravivée par l'engrais !" if wilting else "Engrais : la repousse s'accélère")
	_try_mutation(plant)
	_play(mist_sound)
	_update_icons(plant)
	_shine(plant)
	EventBus.plant_cared.emit(plant, "fertilize")
	var left: int = economy.fertilizer if economy and not economy.sandbox else -1
	if left >= 0:
		_say(plant, tr("Engrais restant : %d") % left)


## "Éclat": a burst of glints over freshly cleaned leaves and a short
## income bonus (see income_of).
func _shine(plant: Node3D) -> void:
	plant.set_meta("_shine_until", Time.get_ticks_msec() + 120000)
	var glints := GPUParticles3D.new()
	glints.amount = 24
	glints.lifetime = 1.2
	glints.one_shot = true
	glints.explosiveness = 0.6
	glints.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.5, 2))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.3
	process.direction = Vector3.UP
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.4
	process.gravity = Vector3.ZERO
	var twinkle := Curve.new()
	twinkle.add_point(Vector2(0, 0))
	twinkle.add_point(Vector2(0.3, 1))
	twinkle.add_point(Vector2(1, 0))
	var twinkle_texture := CurveTexture.new()
	twinkle_texture.curve = twinkle
	process.scale_curve = twinkle_texture
	glints.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var sparkle := StandardMaterial3D.new()
	sparkle.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sparkle.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sparkle.albedo_color = Color(1, 0.97, 0.8)
	sparkle.emission_enabled = true
	sparkle.emission = Color(1, 0.92, 0.6)
	sparkle.emission_energy_multiplier = 3.0
	quad.material = sparkle
	glints.draw_pass_1 = quad
	glints.position = Vector3(0, _top_of(plant) * 0.7, 0)
	plant.add_child(glints)
	glints.emitting = true
	get_tree().create_timer(2.0).timeout.connect(glints.queue_free)
	_say(plant, "✨ Éclat : +15 % de pièces")


## Soft rain and morning mist fill the air with moisture: plants that like
## humid air (Calathéa, ferns, Monstera...) grow faster (x1.5 in the rain,
## x1.25 in the mist); the others don't mind.
func _weather_growth(plant: Node3D) -> float:
	if weather == null:
		return 1.0
	var mode := int(weather.mode)
	if mode != 1 and mode != 3:
		return 1.0
	if not bool(Catalog.by_scene(plant.scene_file_path).get("needs", {}).get("humid", false)):
		return 1.0
	return 1.5 if mode == 1 else 1.25


## When it rains, plants out in the open (balcony, patio) and those right
## by a window drink the rain: their soil fills up on its own.
func _rain_watering(plant: Node3D, state: Dictionary, raining: bool, dt: float) -> void:
	if not raining or room_builder == null:
		return
	var outdoors: bool = room_builder.zone_type in ["rooftop", "patio"]
	var by_window: bool = room_builder.window_light_at(plant.global_position) >= 0.85
	if not (outdoors or by_window):
		return
	if float(state.water) < 0.95 and not plant.has_meta("_rain_fed"):
		plant.set_meta("_rain_fed", true)
		_say(plant, "Arrosée par la pluie")
	state.water = minf(1.0, float(state.water) + dt / 25.0)


## Storm floods and night frost, outdoors only (balcony and patio).
func _weather_hazards(plant: Node3D, state: Dictionary, dt: float) -> void:
	var zone: String = room_builder.zone_type if room_builder else "loft"
	if flood and zone == "rooftop" and plant.global_position.y < 0.1:
		state.water = 1.0
		state.health = maxf(0.0, float(state.health) - dt / 240.0)
		if not plant.has_meta("_flood_warned"):
			plant.set_meta("_flood_warned", true)
			_say(plant, "Racines noyées ! Surélève-moi")
	var night: bool = weather != null and int(weather.mode) == 2
	if frost and night and zone in ["rooftop", "patio"] and not _near_grow_light(plant):
		state.health = maxf(0.0, float(state.health) - dt / 200.0)
		if not plant.has_meta("_frost_warned"):
			plant.set_meta("_frost_warned", true)
			_say(plant, "❄ J'ai froid !")


func _near_grow_light(plant: Node3D) -> bool:
	for lamp in get_tree().get_nodes_in_group("grow_light"):
		if lamp is Node3D and bool(lamp.get("on")) and lamp.global_position.distance_to(plant.global_position) <= grow_light_range:
			return true
	return false


## Bio spray: clears every aphid, and a couple of ladybugs fly off to keep
## watch. The plant can't be infested again for a while.
func spray(plant: Node3D) -> void:
	var state := RoomState.plant(plant)
	if float(state.get("pests", 0.0)) <= 0.0:
		_say(plant, "Pas de pucerons ici")
		return
	state.pests = 0.0
	plant.set_meta("_protected_until", Time.get_ticks_msec() + 120000)
	_show_pests(plant)
	_ladybugs(plant)
	_say(plant, "Pucerons partis !")
	_play(mist_sound)
	_update_icons(plant)
	EventBus.plant_cared.emit(plant, "spray")


func _ladybugs(plant: Node3D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.12, 0.1)
	red.roughness = 0.3
	var shell := SphereMesh.new()
	shell.radius = 0.03
	shell.height = 0.04
	shell.material = red
	var top := _top_of(plant)
	for i in 2:
		var bug := MeshInstance3D.new()
		bug.mesh = shell
		plant.add_child(bug)
		bug.position = Vector3(randf_range(-0.15, 0.15), top * 0.7, randf_range(-0.15, 0.15))
		var tween := bug.create_tween()
		tween.tween_interval(0.6 + i * 0.3)
		tween.tween_property(bug, "position", bug.position + Vector3(randf_range(-1, 1), 1.4, randf_range(-1, 1)), 1.6)
		tween.tween_callback(bug.queue_free)


## Within the mist of a switched-on humidifier.
func _misted(plant: Node3D) -> bool:
	for device in get_tree().get_nodes_in_group("humidifier"):
		if device.has_method("mists") and device.mists(plant.global_position):
			return true
	return false


## Tiny glints of dew on the leaves of a misted plant.
func _show_dew(plant: Node3D, on: bool) -> void:
	var dew := plant.get_node_or_null("Dew") as GPUParticles3D
	if not on:
		if dew:
			dew.queue_free()
		return
	if dew:
		return
	dew = GPUParticles3D.new()
	dew.name = "Dew"
	dew.amount = 14
	dew.lifetime = 1.6
	dew.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.5, 2))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.3
	process.gravity = Vector3.ZERO
	process.initial_velocity_max = 0.0
	var twinkle := Curve.new()
	twinkle.add_point(Vector2(0, 0))
	twinkle.add_point(Vector2(0.5, 1))
	twinkle.add_point(Vector2(1, 0))
	var twinkle_texture := CurveTexture.new()
	twinkle_texture.curve = twinkle
	process.scale_curve = twinkle_texture
	dew.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var glint := StandardMaterial3D.new()
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glint.albedo_color = Color(0.9, 0.97, 1.0)
	glint.emission_enabled = true
	glint.emission = Color(0.8, 0.95, 1.0)
	glint.emission_energy_multiplier = 2.5
	quad.material = glint
	dew.draw_pass_1 = quad
	dew.position = Vector3(0, _top_of(plant) * 0.6, 0)
	plant.add_child(dew)


func _neighbours(plant: Node3D) -> int:
	var count := 0
	for other in plants():
		if other != plant and other.global_position.distance_to(plant.global_position) < 1.2:
			count += 1
	return count


## Size by growth stage, and flowers when blooming.
func _apply_stage_look(plant: Node3D, animate: bool) -> void:
	var stage := clampi(int(RoomState.plant(plant).stage), 0, 3)
	var scale_factor: float = STAGE_SCALE[stage]
	# The star plants change model with their stage (GrowthStages).
	var staged := GrowthStages.apply(plant, stage, animate)
	if staged:
		scale_factor = GrowthStages.STAGE_SCALE[stage]
	plant.set_meta("growth_scale", scale_factor)
	if animate:
		var tween := plant.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(plant, "scale", Vector3.ONE * scale_factor * 1.12, 0.25)
		tween.tween_property(plant, "scale", Vector3.ONE * scale_factor, 0.3)
	else:
		plant.scale = Vector3.ONE * scale_factor
	if bool(RoomState.plant(plant).get("astral", false)):
		_astral_aura(plant)
	if bool(RoomState.plant(plant).get("rare_bloom", false)) and not plant.has_node("RareBloom"):
		CareEvents.show_bloom(self, plant, true)
	# A charm of the Grimoire of Enchantments still working (Spells).
	Spells.apply(plant)
	# Enchanted plants (magic kinds, rare blooms, charmed ones) always carry a
	# few fine magic sparkles round their leaves.
	if Synergy.is_magic(Catalog.by_scene(plant.scene_file_path)) or bool(RoomState.plant(plant).get("rare_bloom", false)) or Spells.active(plant) != "":
		MagicSparkles.decorate_plant(plant)
	var blooms := plant.get_node_or_null("Blooms")
	if stage == 3 and blooms == null and not staged:
		_add_blooms(plant)
	elif stage < 3 and blooms:
		blooms.queue_free()


func _add_blooms(plant: Node3D) -> void:
	var blooms := Node3D.new()
	blooms.name = "Blooms"
	plant.add_child(blooms)
	var top := _top_of(plant)
	var colors := [Color(1.0, 0.72, 0.82), Color(1.0, 0.95, 0.7), Color(0.95, 0.8, 1.0)]
	var material := StandardMaterial3D.new()
	material.albedo_color = colors[randi() % colors.size()]
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 0.15
	var heart := StandardMaterial3D.new()
	heart.albedo_color = Color(1.0, 0.85, 0.35)
	for i in 5:
		var a := i / 5.0 * TAU + randf() * 0.5
		var r := randf_range(0.08, 0.2)
		var flower := MeshInstance3D.new()
		var petals := SphereMesh.new()
		petals.radius = 0.045
		petals.height = 0.05
		petals.material = material
		flower.mesh = petals
		blooms.add_child(flower)
		flower.position = Vector3(cos(a) * r, top - randf_range(0.05, 0.2), sin(a) * r)
		var center := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.015
		dot.height = 0.03
		dot.material = heart
		center.mesh = dot
		flower.add_child(center)
		center.position.y = 0.02


func _add_dead_leaf(plant: Node3D) -> void:
	var leaves := plant.get_node_or_null("DeadLeaves")
	if leaves == null:
		leaves = Node3D.new()
		leaves.name = "DeadLeaves"
		plant.add_child(leaves)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.42, 0.22)
	material.roughness = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.material = material
	var leaf := MeshInstance3D.new()
	leaf.mesh = mesh
	leaves.add_child(leaf)
	var a := randf() * TAU
	leaf.position = Vector3(cos(a) * 0.17, _top_of(plant) * 0.55, sin(a) * 0.17)
	leaf.scale = Vector3(1.0, 0.18, 1.6)
	leaf.rotation = Vector3(randf() * 0.8, a, randf() * 0.5)


func _mist_effect(plant: Node3D) -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25
	process.direction = Vector3(0, -0.3, 0)
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.25
	process.gravity = Vector3(0, -0.2, 0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(0.9, 0.97, 1.0, 0.5)
	var droplet := SphereMesh.new()
	droplet.radius = 0.012
	droplet.height = 0.024
	droplet.radial_segments = 6
	droplet.rings = 3
	droplet.material = material
	var fog := GPUParticles3D.new()
	fog.process_material = process
	fog.draw_pass_1 = droplet
	fog.amount = 60
	fog.lifetime = 1.2
	fog.one_shot = true
	fog.explosiveness = 0.7
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plant.add_child(fog)
	fog.position = Vector3(0, _top_of(plant) * 0.8, 0)
	fog.emitting = true
	get_tree().create_timer(2.0).timeout.connect(fog.queue_free)


# ------------------------------------------------------------------ coins ----

## Removes every coin waiting to be collected (when leaving a zone).
func clear_coins() -> void:
	for coin in _coin_root.get_children():
		coin.queue_free()
	_coins.clear()


func collect(coin: Node3D) -> void:
	var amount: int = coin.value
	for key in _coins.keys():
		if _coins[key] == coin:
			_coins.erase(key)
	if economy:
		economy.add_money(amount)
	coin_collected.emit(amount)
	if coin_sound:
		_player.pitch_scale = randf_range(0.95, 1.1)
		_player.play()
	coin.set_process(false)
	coin.collision_layer = 0
	var tween := coin.create_tween().set_parallel()
	tween.tween_property(coin, "position:y", coin.position.y + 0.5, 0.35)
	tween.tween_property(coin, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(coin.queue_free)


func _pay(plant: Node3D, amount: int) -> void:
	var id := plant.get_instance_id()
	var existing = _coins.get(id)
	if is_instance_valid(existing):
		existing.add_value(amount)
		return
	var coin := StaticBody3D.new()
	coin.set_script(COIN_SCRIPT)
	coin.setup(amount, self, plant.global_position + Vector3(0, _top_of(plant) * float(plant.get_meta("growth_scale", 1.0)) + 0.25, 0))
	_coin_root.add_child(coin)
	_coins[id] = coin


# ------------------------------------------------------------------ icons ----

## Height of the top of the plant above its origin, from its collision box.
func _top_of(plant: Node3D) -> float:
	var shape := plant.get_node_or_null("Collision") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return shape.position.y + (shape.shape as BoxShape3D).size.y * 0.5
	return 0.8


## Feature 5: dry soil you can see. Under the thirsty level the soil of the
## pot turns pale and cracked-looking (an overlay on the meshes and
## materials called "Soil"), and gets its colour back once watered.
static var _dry_soil: StandardMaterial3D


func _soil_look(plant: Node3D, dry: bool) -> void:
	if bool(plant.get_meta("_dry_soil", false)) == dry:
		return
	plant.set_meta("_dry_soil", dry)
	if _dry_soil == null:
		_dry_soil = StandardMaterial3D.new()
		_dry_soil.albedo_color = Color(0.86, 0.74, 0.55, 0.55)
		_dry_soil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dry_soil.roughness = 1.0
	for mesh in plant.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		var soil := String(instance.name).contains("Soil")
		if not soil and instance.mesh:
			for i in instance.mesh.get_surface_count():
				var material := instance.mesh.surface_get_material(i)
				if material and material.resource_name.contains("Soil"):
					soil = true
					break
		if soil:
			instance.material_overlay = _dry_soil if dry else null


## A small row of icons above the plant for whatever it needs right now.
func _update_icons(plant: Node3D) -> void:
	if plant.scale.x < 0.05:
		return
	var state := RoomState.plant(plant)
	_soil_look(plant, float(state.water) < thirsty_level)
	var wanted := []
	if float(state.water) < thirsty_level and drop_icon:
		wanted.append(drop_icon)
	if light_score(plant) < 0.4 and light_icon:
		wanted.append(light_icon)
	if float(state.dust) > 0.6 and dust_icon:
		wanted.append(dust_icon)
	if int(state.dead_leaves) > 0 and dead_leaf_icon:
		wanted.append(dead_leaf_icon)
	if float(state.get("pests", 0.0)) > 0.0 and pest_icon:
		wanted.append(pest_icon)
	var row := plant.get_node_or_null("NeedIcons") as Node3D
	if row == null:
		if wanted.is_empty():
			return
		row = Node3D.new()
		row.name = "NeedIcons"
		plant.add_child(row)
	var growth_scale := float(plant.get_meta("growth_scale", 1.0))
	row.position = Vector3(0, _top_of(plant) + 0.22 / growth_scale, 0)
	row.scale = Vector3.ONE / growth_scale
	var signature := str(wanted.map(func(t): return t.resource_path))
	if row.get_meta("signature", "") == signature:
		return
	row.set_meta("signature", signature)
	for child in row.get_children():
		child.queue_free()
	for i in wanted.size():
		var icon := Sprite3D.new()
		icon.texture = wanted[i]
		icon.pixel_size = 0.004
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.no_depth_test = true
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row.add_child(icon)
		icon.position = Vector3((i - (wanted.size() - 1) * 0.5) * 0.3, 0, 0)
		var tween := icon.create_tween().set_loops()
		tween.tween_property(icon, "modulate:a", 0.6, 0.7)
		tween.tween_property(icon, "modulate:a", 1.0, 0.7)


func _say(plant: Node3D, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 14
	label.modulate = Color(0.3, 0.45, 0.28)
	label.outline_modulate = Color(1, 0.99, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	label.global_position = plant.global_position + Vector3(0, _top_of(plant) + 0.4, 0)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 0.5, 1.6)
	tween.tween_property(label, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	_tool_player.stream = stream
	_tool_player.pitch_scale = randf_range(0.95, 1.05)
	_tool_player.play()

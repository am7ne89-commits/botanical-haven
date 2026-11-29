extends Control
## EventManager: the calendar and the day's event.
##
## A working day runs from 8:00 to 20:00 on the clock (Weather). Clients
## come to the office until 18:00; delivered projects are paid in the
## evening. At 20:00 (or with "Finir la journée") the day's summary shows the
## deliveries, the payouts, the reviews and any contract that ran out of
## time; then the next day starts at 8:00 with a new event drawn from
## data/events.json:
##   water_rate  plants dry faster (heatwave)
##   fee_bonus   extra on today's deliveries (plant fair)
##   pest_rate / infest   more pests, and some plants infested at once
##   vip         a VIP client comes to the office
##   weather     forces an ambience for the day
##   flood       storm: the balcony floods (plants on its floor suffer)
##   frost       night frost on the balcony and patio
##   growth_rate plants grow faster (Spring Pollen Festival)
##   night_creatures / shadow_bonus   Blood Moon: nocturnal creatures, and
##               shadow potions (invisibility, consistency) pay more
##   rush        Wizard Tournament: wizards and familiars back-to-back
##   window      the stained glass glows in this colour all day
##   dew         Sun-Shower Morning: dew sparkles on every plant's leaves
##   lantern_boost  Starlight Night Market: the lanterns glow brighter
##   collectors  nocturnal collectors: walk-in shoppers seek luminous plants
##   sap_rate    the Mother Tree's sap comes back faster (NatureMagic)
##   inspection  Botanist Guild Inspection: a judge grades plant health,
##               cleanliness and harmony around midday; 70+ earns a
##               reputation star and a rare seed (Crystal Rose)
## Every 7th day ends with the weekly botanical contest: a judge visits the
## room you're in, scores it, and awards a 3D trophy and prize money.

const OPEN_HOUR := 8.0
const LAST_CLIENT_HOUR := 18.0
const CLOSE_HOUR := 20.0
## Each season lasts a week: spring, summer, autumn, winter, then again.
const SEASON_NAMES := ["Printemps", "Été", "Automne", "Hiver"]
const SEASON_DAYS := 7

@export var weather: Node
@export var economy: Node
@export var plant_care: Node
@export var visitors: Node
@export var room_save: Node

var day := 1
var event := {}
## Deliveries waiting for the evening: [{"contract", "outcome"}].
var ledger: Array = []
## Contest trophies won: [{"tier", "week", "score", "zone"}].
var trophies: Array = []

var _vip_pending := false
var _loaded := false
var _ending := false
var _summary: PanelContainer
var _summary_title: Label
var _summary_text: Label
## The evening Gazette: today's rare discoveries, the gold and the healed
## creatures counted from the morning, and tomorrow's event (drawn in the
## evening so the forecast comes true).
var discoveries: Array = []
var _day_money := -1
var _day_served := -1
var _tomorrow := {}
var _stat_gold: Label
var _stat_healed: Label
var _stat_finds: Label
var _finds_text: Label
var _forecast: Label
var _banner: PanelContainer
var _banner_label: Label
var _banner_tween: Tween


func _ready() -> void:
	add_to_group("event_manager")
	add_to_group("calendar")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	# The save (if any) is read during the scene's start; begin after it.
	_begin.call_deferred()


func _begin() -> void:
	if not _loaded:
		_pick_event()
	_apply_event(not _loaded)
	EventBus.season_changed.emit(season())


func get_state() -> Dictionary:
	return {"day": day, "season": season(), "season_name": season_name(), "event": event.get("id", "calm"), "ledger": ledger.duplicate(true), "vip_pending": _vip_pending,
		"trophies": trophies.duplicate(true), "discoveries": discoveries.duplicate(), "day_money": _day_money,
		"day_served": _day_served, "tomorrow": str(_tomorrow.get("id", ""))}


func set_state(state: Dictionary) -> void:
	day = int(state.get("day", 1))
	ledger = state.get("ledger", []) if state.get("ledger") is Array else []
	_vip_pending = bool(state.get("vip_pending", false))
	trophies = state.get("trophies", []) if state.get("trophies") is Array else []
	event = _event_by_id(str(state.get("event", "calm")))
	discoveries = state.get("discoveries", []).duplicate() if state.get("discoveries") is Array else []
	_day_money = int(state.get("day_money", -1))
	_day_served = int(state.get("day_served", -1))
	_tomorrow = _event_by_id(str(state.tomorrow)) if str(state.get("tomorrow", "")) != "" else {}
	_loaded = true


## Clients still come to the office.
func is_open() -> bool:
	if weather == null or not weather.day_cycle:
		return not _ending
	return not _ending and weather.clock >= OPEN_HOUR and weather.clock < LAST_CLIENT_HOUR


func wants_vip() -> bool:
	return _vip_pending


func vip_arrived() -> void:
	_vip_pending = false


## A rare discovery for tonight's Gazette (a new recipe, an astral
## mutation, a legendary visitor...).
func note_discovery(text: String) -> void:
	if not discoveries.has(text):
		discoveries.append(text)
		if discoveries.size() > 8:
			discoveries.remove_at(0)


func _customers() -> Node:
	return get_tree().get_first_node_in_group("counter_customers")


## Counts start again in the morning.
func _start_counts() -> void:
	_day_money = int(economy.money) if economy else 0
	var customers := _customers()
	_day_served = int(customers.served) if customers else 0


func record_delivery(contract: Dictionary, outcome: Dictionary) -> void:
	ledger.append({"contract": contract, "outcome": outcome})


func _process(_delta: float) -> void:
	# The clock reaching closing time ends the day.
	if weather and weather.day_cycle and not _ending and weather.clock >= CLOSE_HOUR:
		end_day()


## Pays the day's deliveries, drops overdue contracts and shows the summary.
func end_day() -> void:
	if _ending:
		return
	_ending = true
	var money := 0
	var reputation := 0
	var lines := []
	for entry in ledger:
		var contract: Dictionary = entry.contract
		var outcome: Dictionary = entry.outcome
		money += int(outcome.money)
		reputation += int(outcome.reputation)
		lines.append("%s  %s · %s : %s, %d $, %+d ★" % [
			"★".repeat(int(outcome.stars)) + "☆".repeat(5 - int(outcome.stars)), contract.person.get("name", "?"),
			_zone_name(contract.room), OrderManager.percent(float(outcome.accuracy)), int(outcome.money), int(outcome.reputation)])
	var failed := []
	if visitors:
		for contract in visitors.contracts.duplicate():
			if int(contract.get("due_day", day)) <= day:
				# Due today and not delivered: the client gives up.
				failed.append(contract)
				visitors.fail(contract)
	var contest := _judge_contest() if day % 7 == 0 else {}
	var summary := {"day": day, "deliveries": ledger.duplicate(true), "money": money, "reputation": reputation, "failed": failed}
	ledger.clear()
	EventBus.day_ended.emit(day, summary)
	var text := []
	# The field-journal ledger of the day (Phase 7, DayLedger).
	var day_ledger := get_node_or_null("/root/DayLedger")
	if day_ledger:
		text.append(tr("— Registre du jour —"))
		text.append_array(day_ledger.lines(economy))
		text.append("")
		text.append(tr("— Projets de décoration —"))
	if lines.is_empty():
		text.append("Aucun projet livré aujourd'hui.")
	text.append_array(lines)
	for contract in failed:
		text.append(tr("✗ %s · %s : délai dépassé, contrat perdu (-2 ★)") % [contract.person.get("name", "?"), _zone_name(contract.room)])
	text.append(tr("\nProjets du jour : %d $  ·  %+d ★ de réputation (déjà encaissés)") % [money, reputation])
	if not contest.is_empty():
		text.append(tr("\n🏆 Concours botanique de la semaine %d : %d / 100 · %s · +%d $") % [
			contest.week, contest.score, {"gold": "trophée d'or", "silver": "trophée d'argent", "bronze": "trophée de bronze"}.get(contest.tier, "mention"), contest.prize])
	elif day % 7 != 0:
		text.append(tr("Prochain concours botanique : fin du jour %d.") % (day + 7 - day % 7))
	# The Arcane Gazette.
	var gold := money
	if economy and _day_money >= 0:
		gold = int(economy.money) - _day_money
	var customers := _customers()
	var cured := int(customers.served) - _day_served if customers and _day_served >= 0 else 0
	_tomorrow = _roll_event()
	_summary_title.text = tr("Carnet de terrain · Jour %d · %s") % [day, tr(season_name())]
	_stat_gold.text = "%+d $" % gold
	_stat_healed.text = str(maxi(cured, 0))
	_stat_finds.text = str(discoveries.size())
	_finds_text.text = "\n".join(discoveries.map(func(d): return "✦ " + str(d))) if not discoveries.is_empty() \
		else tr("Rien d'extraordinaire aujourd'hui… mais les chaudrons restent chauds.")
	_forecast.text = "%s\n%s" % [tr(str(_tomorrow.get("name", ""))), tr(str(_tomorrow.get("text", "")))]
	_summary_text.text = "\n".join(text)
	_summary.visible = true
	_summary.reset_size()
	Sfx.play("parchment")
	if room_save:
		room_save.save_layout()


## 0 spring, 1 summer, 2 autumn, 3 winter.
func season() -> int:
	return int((day - 1) / SEASON_DAYS) % 4


func season_name() -> String:
	return SEASON_NAMES[season()]


func start_next_day() -> void:
	_summary.visible = false
	var before := season()
	day += 1
	if season() != before:
		EventBus.season_changed.emit(season())
	_ending = false
	discoveries.clear()
	if _tomorrow.is_empty():
		_pick_event()
	else:
		event = _tomorrow
		_vip_pending = bool(event.get("vip", false))
	_tomorrow = {}
	if weather:
		weather.set_clock(OPEN_HOUR)
	_apply_event(true)
	if room_save:
		room_save.save_layout()


func _pick_event() -> void:
	event = _roll_event()
	_vip_pending = bool(event.get("vip", false))


## A day's event, drawn by weight.
func _roll_event() -> Dictionary:
	var events := GameData.events()
	var total := 0.0
	for entry in events:
		total += float(entry.get("weight", 1))
	var roll := randf() * total
	var chosen: Dictionary = events[0] if not events.is_empty() else {"id": "calm", "name": "Journée calme", "text": ""}
	for entry in events:
		roll -= float(entry.get("weight", 1))
		if roll <= 0.0:
			chosen = entry
			break
	return chosen


func _event_by_id(id: String) -> Dictionary:
	for entry in GameData.events():
		if entry.id == id:
			return entry
	return {"id": "calm", "name": "Journée calme", "text": ""}


## Turns the event's effects on (and the previous day's off). fresh: the
## day is just starting (an outbreak infests plants only then).
func _apply_event(fresh: bool) -> void:
	if plant_care:
		plant_care.water_rate = float(event.get("water_rate", 1.0))
		plant_care.pest_rate = float(event.get("pest_rate", 1.0))
		plant_care.flood = bool(event.get("flood", false))
		plant_care.frost = bool(event.get("frost", false))
		if "growth_rate" in plant_care:
			plant_care.growth_rate = float(event.get("growth_rate", 1.0))
		var infest := int(event.get("infest", 0))
		if infest > 0 and fresh:
			var plants: Array = plant_care.plants()
			plants.shuffle()
			for i in mini(infest, plants.size()):
				plant_care.infest(plants[i])
	if weather and event.has("weather"):
		weather.set_mode(int(event.weather))
	# Gameplay expansion events.
	if plant_care and bool(event.get("dew", false)) and fresh and plant_care.has_method("_show_dew"):
		for plant in plant_care.plants():
			plant_care._show_dew(plant, true)
	_boost_lanterns(float(event.get("lantern_boost", 1.0)))
	_golden_rain(str(event.get("id", "")) == "sun_shower")
	if bool(event.get("inspection", false)) and fresh:
		get_tree().create_timer(40.0).timeout.connect(_guild_inspection)
	# The stained glass takes the day's colour (white: as usual).
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) if get_tree().current_scene else null
	if builder and builder.has_method("set_event_tint"):
		var tint: Array = event.get("window", [1.0, 1.0, 1.0])
		builder.set_event_tint(Color(float(tint[0]), float(tint[1]), float(tint[2])))
	if fresh or _day_money < 0:
		_start_counts.call_deferred()
	EventBus.day_started.emit(day, event)
	_show_banner(tr("Jour %d") % day + " · " + tr(str(event.get("name", ""))), tr(str(event.get("text", ""))))


## Sun-Shower Morning: light golden rain streaks just under the glass roof
## (one GPUParticles3D, 36 translucent particles, no shadow); removed on
## any other day.
func _golden_rain(on: bool) -> void:
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) as Node3D if get_tree().current_scene else null
	if builder == null:
		return
	var rain := builder.get_node_or_null("GoldenRain") as GPUParticles3D
	if not on:
		if rain:
			rain.queue_free()
		return
	if rain:
		return
	var width := float(builder.get("width"))
	var depth := float(builder.get("depth"))
	var top := 4.4 if width >= 24.0 else 3.4
	rain = GPUParticles3D.new()
	rain.name = "GoldenRain"
	rain.amount = 36
	rain.lifetime = 0.6
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(width * 0.45, 0.1, depth * 0.45)
	process.direction = Vector3(0.15, -1, 0)
	process.spread = 4.0
	process.initial_velocity_min = 2.2
	process.initial_velocity_max = 2.8
	process.gravity = Vector3(0, -1.5, 0)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	rain.process_material = process
	var streak := QuadMesh.new()
	streak.size = Vector2(0.012, 0.32)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 0.82, 0.4, 0.35)
	material.disable_receive_shadows = true
	streak.material = material
	rain.draw_pass_1 = streak
	rain.visibility_aabb = AABB(Vector3(-width * 0.5 - 1.0, -2.5, -depth * 0.5 - 1.0), Vector3(width + 2.0, 3.0, depth + 2.0))
	builder.add_child(rain)
	rain.position = Vector3(float(builder.get("x_min")) + width * 0.5, top, float(builder.get("z_min")) + depth * 0.5)


## Starlight Night Market: every lantern light of the room a little brighter
## (back to normal on other days).
func _boost_lanterns(factor: float) -> void:
	var builder := get_tree().current_scene.find_child("RoomBuilder", true, false) if get_tree().current_scene else null
	if builder == null:
		return
	for light in builder.find_children("*", "OmniLight3D", true, false):
		var base := float(light.get_meta("_base_energy", light.light_energy))
		light.set_meta("_base_energy", base)
		light.light_energy = base * factor


## The Guild judge's visit: plant health, cleanliness and harmony, out of 100.
func _guild_inspection() -> void:
	if not is_inside_tree() or not bool(event.get("inspection", false)):
		return
	var health := 0.0
	var plants: Array = plant_care.plants() if plant_care else []
	for plant in plants:
		health += float(RoomState.plant(plant).get("health", 1.0))
	health = health / maxf(plants.size(), 1.0) if not plants.is_empty() else 0.5
	var maintenance := get_tree().get_first_node_in_group("maintenance")
	var clean := float(maintenance.cleanliness()) / 100.0 if maintenance and maintenance.has_method("cleanliness") else 0.8
	var harmony_node := get_node_or_null("/root/Harmony")
	var harmony := float(harmony_node.score) / 100.0 if harmony_node else 0.5
	var score := roundi((health * 0.4 + clean * 0.3 + harmony * 0.3) * 100.0)
	var text := ""
	if score >= 70 and economy:
		var to_next := int(economy.points_to_next_star())
		economy.add_reputation(maxi(to_next, 2))
		economy.stock["crystal_rose"] = economy.stock_of("crystal_rose") + 1
		economy.stock_changed.emit()
		text = tr("Inspection de la Guilde : %d / 100. Le juge décerne une étoile de réputation et une graine rare (Rose de cristal) !") % score
		Sfx.play("chord", -3.0)
	else:
		if economy:
			economy.add_reputation(1)
		text = tr("Inspection de la Guilde : %d / 100 (santé %d %%, propreté %d %%, harmonie %d %%). Encore un effort : 70 pour l'étoile.") % [
			score, roundi(health * 100.0), roundi(clean * 100.0), roundi(harmony * 100.0)]
	note_discovery(text)
	_show_banner(tr("Inspection de la Guilde"), text)


func day_label() -> String:
	var clock: String = weather.clock_text() if weather and weather.day_cycle else ""
	return tr("Jour %d") % day + "%s · %s · %s" % [("  " + clock) if clock else "", tr(season_name()), tr(str(event.get("name", "")))]


func _zone_name(zone_id: String) -> String:
	return room_save.zone_name(zone_id) if room_save else zone_id


# ------------------------------------------------------------------- UI ----

func _show_banner(title: String, text: String) -> void:
	_banner_label.text = title + ("\n" + text if text else "")
	_banner.visible = true
	_banner.modulate.a = 0.0
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.4)
	_banner_tween.tween_interval(5.0)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)
	_banner_tween.tween_callback(func(): _banner.visible = false)


func _build() -> void:
	_banner = PanelContainer.new()
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.custom_minimum_size = Vector2(520, 0)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 140)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.add_to_group("hud_top_stack")
	_banner.set_meta("hud_order", 30)
	add_child(_banner)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.add_theme_font_size_override("font_size", 18)
	_banner_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	_banner.add_child(_banner_label)

	_build_gazette()


## The Arcane Gazette: a parchment newspaper for the end of the day.
func _build_gazette() -> void:
	var ink := Color(0.24, 0.17, 0.1)
	var faded := Color(0.45, 0.34, 0.22)
	_summary = PanelContainer.new()
	_summary.visible = false
	_summary.custom_minimum_size = Vector2(780, 0)
	_summary.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_summary.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_summary.grow_vertical = Control.GROW_DIRECTION_BOTH
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.95, 0.9, 0.77)
	paper.set_corner_radius_all(6)
	paper.set_content_margin_all(22)
	paper.border_color = Color(0.55, 0.4, 0.24)
	paper.set_border_width_all(3)
	paper.shadow_color = Color(0, 0, 0, 0.4)
	paper.shadow_size = 16
	_summary.add_theme_stylebox_override("panel", paper)
	add_child(_summary)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_summary.add_child(column)
	var masthead := Label.new()
	masthead.text = tr("LA GAZETTE ARCANIQUE")
	masthead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	masthead.add_theme_font_size_override("font_size", 34)
	masthead.add_theme_color_override("font_color", ink)
	column.add_child(masthead)
	_summary_title = Label.new()
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title.add_theme_font_size_override("font_size", 14)
	_summary_title.add_theme_color_override("font_color", faded)
	column.add_child(_summary_title)
	column.add_child(_rule(ink))
	# Three figures of the day.
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override("separation", 10)
	column.add_child(figures)
	_stat_gold = _figure(figures, tr("Or gagné aujourd'hui"), Color(0.62, 0.45, 0.08))
	_stat_healed = _figure(figures, tr("Créatures soignées"), Color(0.6, 0.2, 0.3))
	_stat_finds = _figure(figures, tr("Découvertes rares"), Color(0.25, 0.4, 0.6))
	column.add_child(_rule(faded))
	# Two columns: the shop's chronicle, the rare discoveries.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	column.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(_heading(tr("Chronique de la boutique"), ink))
	_summary_text = _body(left, ink)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(_heading(tr("Trouvailles et prodiges"), ink))
	_finds_text = _body(right, ink)
	column.add_child(_rule(faded))
	column.add_child(_heading(tr("Prévisions magiques pour demain"), ink))
	_forecast = _body(column, Color(0.3, 0.25, 0.45))
	var next := Button.new()
	next.text = tr("Tourner la page : commencer la journée suivante")
	next.focus_mode = Control.FOCUS_NONE
	next.custom_minimum_size = Vector2(0, 44)
	next.pressed.connect(start_next_day)
	column.add_child(next)


func _rule(color: Color) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 2)
	return line


func _heading(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	return label


func _body(parent: Control, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(340, 0)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


## A boxed figure (big number over its caption); returns the number label.
func _figure(parent: Control, caption: String, color: Color) -> Label:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.97, 0.88)
	style.border_color = Color(0.6, 0.47, 0.3)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", style)
	parent.add_child(box)
	var inner := VBoxContainer.new()
	box.add_child(inner)
	var number := Label.new()
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 28)
	number.add_theme_color_override("font_color", color)
	inner.add_child(number)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.45, 0.34, 0.22))
	inner.add_child(label)
	return number


# --------------------------------------------------------------- contest ----

## The weekly contest: the judge scores the room you're in on its plants'
## happiness, variety, size and decor. 80+ gold, 60+ silver, 40+ bronze.
func _judge_contest() -> Dictionary:
	var care := plant_care
	var plants := 0
	var mood := 0.0
	var kinds := {}
	var decor := 0
	for node in get_tree().get_nodes_in_group("draggable"):
		var item := Catalog.by_scene(node.scene_file_path)
		if item.is_empty():
			continue
		if item.category == "plant":
			plants += 1
			kinds[item.id] = true
			if care:
				mood += care.happiness(node)
		else:
			decor += 1
	var score := 0.0
	if plants > 0:
		score += 45.0 * (mood / plants)
	score += minf(plants, 12) / 12.0 * 25.0
	score += minf(kinds.size(), 6) / 6.0 * 15.0
	score += minf(decor, 6) / 6.0 * 15.0
	var total := roundi(score)
	var week := day / 7
	var tier := "gold" if total >= 80 else ("silver" if total >= 60 else ("bronze" if total >= 40 else ""))
	var prize: int = {"gold": 500, "silver": 250, "bronze": 120}.get(tier, 30)
	var result := {"week": week, "score": total, "tier": tier, "prize": prize, "zone": room_save.current_zone if room_save else ""}
	if economy:
		economy.add_money(prize)
		economy.add_reputation({"gold": 3, "silver": 2, "bronze": 1}.get(tier, 0))
	if tier != "":
		trophies.append(result.duplicate())
		_award_trophy(result)
	_judge_visit(result)
	EventBus.contest_judged.emit(result)
	return result


## The trophy goes on display in the office (placed now if you're there,
## otherwise it's waiting when you come back).
func _award_trophy(result: Dictionary) -> void:
	if room_save == null:
		return
	var entry := {"scene": "res://scenes/decor/trophy.tscn",
		"position": [-1.0 + (trophies.size() - 1) * 0.4, 0.0, -2.6], "state": {"tier": result.tier, "week": result.week, "score": result.score}}
	if room_save.current_zone == "office":
		var trophy := (load(entry.scene) as PackedScene).instantiate() as Node3D
		room_save.furniture_parent.add_child(trophy)
		RoomState.restore(trophy, entry)
	else:
		var office: Dictionary = room_save.zones.get("office", room_save._default_zone("office"))
		office.objects = office.get("objects", []) + [entry]
		room_save.zones["office"] = office


## The judge walks in, looks around and gives the verdict.
func _judge_visit(result: Dictionary) -> void:
	if visitors == null or visitors.room_builder == null:
		return
	# One character at a time: if someone is already in the room, the
	# verdict shows in the evening summary only.
	if visitors._active_visitors() >= visitors.MAX_ACTIVE_VISITORS:
		return
	var judge := StaticBody3D.new()
	judge.set_script(preload("res://scripts/visitor.gd"))
	judge.room_builder = visitors.room_builder
	var builder: Node3D = visitors.room_builder
	var spot := Vector3(builder.x_min + builder.width * 0.5, 0, builder.z_min + builder.depth * 0.6)
	judge.setup({"name": "Juge Hortense", "shirt": Color(0.3, 0.32, 0.45), "hair": Color(0.85, 0.85, 0.82),
		"skin": Color(0.93, 0.8, 0.7), "trousers": Color(0.22, 0.22, 0.26), "eyes": Color(0.3, 0.4, 0.3), "hair_style": "bun", "static": true},
		spot)
	visitors.add_child(judge)
	var verdict: String = {"gold": "Magnifique ! Trophée d'or.", "silver": "Très réussi : trophée d'argent.",
		"bronze": "Joli travail : trophée de bronze."}.get(result.tier, "Encore un effort pour la semaine prochaine…")
	judge.set_expression("smile" if result.tier in ["gold", "silver"] else ("thinking" if result.tier == "bronze" else "sad"))
	judge.say("%d / 100\n%s" % [result.score, verdict], 6.0)
	get_tree().create_timer(7.0).timeout.connect(judge.queue_free)

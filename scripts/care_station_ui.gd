extends Control
## The care station's panel: the plant on the work top, what it is worth,
## and two cares that raise its value for good (it earns more coins):
##   Rempoter   a new glazed pot (next finish in the line), +25 % value,
##              health back up; costs REPOT_PRICE.
##   Tailler    dead leaves and dust off, a little health, +10 % value.
## And the pot workshop (PotWorkshop): a new pot (raw terracotta, hand-painted
## ceramic, woven rattan, enchanted floating glass, and the regulars' gifts)
## and a hanging charm (brass bell, quartz, runic ribbon), each worth more.
## Value is capped at MAX_BONUS and saved in the plant's stats ("value_bonus").

const REPOT_PRICE := 25
const MAX_BONUS := 0.6
const POT_LINE := ["Céramique blanche", "Terracotta", "Bois sombre", "Doré"]

@export var economy: Node
@export var economy_ui: Control
@export var plant_care: Node
@export var controller: Node3D

var _station: Node3D
var _plant: Node3D
var _panel: PanelContainer
var _info: Label
var _repot: Button
var _prune: Button
var _workshop: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	EventBus.interaction.connect(_on_interaction)


func _on_interaction(object: Node3D, action: String) -> void:
	if action != "care_station":
		return
	_station = object
	_plant = object.plant_on_top()
	if _plant == null:
		economy_ui.show_message(tr("Pose une plante sur l'établi, puis clique dessus.") if object.get("artisan") == true else tr("Pose une plante sur la station de soin, puis clique dessus."))
		return
	_refresh()
	_panel.visible = true


func _refresh() -> void:
	if not is_instance_valid(_plant):
		_panel.visible = false
		return
	var item := Catalog.by_scene(_plant.scene_file_path)
	var bonus := float(RoomState.plant(_plant).get("value_bonus", 0.0))
	var income: int = plant_care.income_of(_plant) if plant_care else 0
	_info.text = "%s\n%s : +%d %%  ·  %s : %d $" % [
		_plant.display_name() if _plant.has_method("display_name") else tr(str(item.get("name", ""))),
		tr("Valeur"), roundi(bonus * 100.0), tr("Revenu"), income]
	var full := bonus >= MAX_BONUS - 0.001
	_repot.disabled = full
	_prune.disabled = full
	_repot.text = tr("Rempoter (pot neuf) · %d $") % REPOT_PRICE
	_prune.text = tr("Tailler et nettoyer · gratuit")
	_refresh_workshop()


## The pot workshop: one button per pot style and per charm.
func _refresh_workshop() -> void:
	for child in _workshop.get_children():
		child.queue_free()
	var state := RoomState.plant(_plant)
	var gifts := Regulars.gifts(get_tree().get_first_node_in_group("counter_customers"))
	# Custom soil mixes (SoilMixes): the right one earns the expert badge.
	var item := Catalog.by_scene(_plant.scene_file_path)
	var badge := "  ·  ✦ " + tr("Soin Expert") if bool(state.get("expert", false)) else ""
	_workshop.add_child(_heading(tr("Substrat de rempotage") + badge))
	var mixes := HFlowContainer.new()
	for id in SoilMixes.MIXES:
		var text := "%s · %d $" % [SoilMixes.label(id), int(SoilMixes.MIXES[id].price)]
		mixes.add_child(_choice(text, str(state.get("substrate", "")) == id, _set_mix.bind(id)))
	_workshop.add_child(mixes)
	var hint := Label.new()
	hint.text = tr("Idéal pour cette plante : %s") % SoilMixes.label(SoilMixes.ideal(item))
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.5, 0.42, 0.34))
	_workshop.add_child(hint)
	_workshop.add_child(_heading(tr("Atelier des pots") + "  ·  " + tr("valeur") + " +%d %%" % roundi((PotWorkshop.bonus(state) + SoilMixes.value(state)) * 100.0)))
	var pots := HFlowContainer.new()
	var artisan: bool = is_instance_valid(_station) and _station.get("artisan") == true
	if artisan:
		var aura := PotWorkshop.aura(state)
		_workshop.add_child(_heading(tr("Pots artisanaux") + ("  ·  ✧ " + tr("aura magique") + " %d" % aura if aura > 0 else "")))
	for id in PotWorkshop.available(PotWorkshop.POTS, gifts, artisan):
		var spec: Dictionary = PotWorkshop.POTS[id]
		var text := PotWorkshop.label(PotWorkshop.POTS, id) + (" · %d $" % int(spec.price) if int(spec.price) > 0 else " ★")
		pots.add_child(_choice(text, str(state.get("pot_style", "")) == id, _set_pot.bind(id)))
	_workshop.add_child(pots)
	_workshop.add_child(_heading(tr("Charme suspendu")))
	var charms := HFlowContainer.new()
	for id in PotWorkshop.available(PotWorkshop.CHARMS, gifts):
		var spec: Dictionary = PotWorkshop.CHARMS[id]
		var text := PotWorkshop.label(PotWorkshop.CHARMS, id) + (" · %d $" % int(spec.price) if int(spec.price) > 0 else " ★")
		charms.add_child(_choice(text, str(state.get("charm", "")) == id, _set_charm.bind(id)))
	_workshop.add_child(charms)


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	return label


func _choice(text: String, chosen: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = ("✓ " if chosen else "") + text
	button.disabled = chosen
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


func _set_mix(id: String) -> void:
	var price := int(SoilMixes.MIXES[id].price)
	if not is_instance_valid(_plant) or (economy and not economy.spend(price, tr("Pas assez d'argent pour ce substrat"))):
		return
	var right := SoilMixes.repot(_plant, id)
	if right:
		Sfx.play("chime", -8.0, 1.3)
		_customised(tr("Rempotée en %s : badge « Soin Expert » !") % SoilMixes.label(id))
	else:
		_customised(tr("Rempotée en %s (pas idéal pour cette plante)") % SoilMixes.label(id))


func _set_pot(id: String) -> void:
	var price := int(PotWorkshop.POTS[id].price)
	if not is_instance_valid(_plant) or (price > 0 and economy and not economy.spend(price, tr("Pas assez d'argent pour ce pot"))):
		return
	RoomState.plant(_plant).pot_style = id
	PotWorkshop.apply(_plant)
	_customised(tr("Nouveau pot : %s") % PotWorkshop.label(PotWorkshop.POTS, id))


func _set_charm(id: String) -> void:
	var price := int(PotWorkshop.CHARMS[id].price)
	if not is_instance_valid(_plant) or (price > 0 and economy and not economy.spend(price, tr("Pas assez d'argent pour ce charme"))):
		return
	RoomState.plant(_plant).charm = id
	PotWorkshop.apply(_plant)
	_customised(tr("Charme accroché : %s") % PotWorkshop.label(PotWorkshop.CHARMS, id))


func _customised(what: String) -> void:
	Sfx.play("sparkle", -6.0, 1.2)
	var base := float(_plant.get_meta("growth_scale", 1.0))
	var pop := _plant.create_tween().set_trans(Tween.TRANS_BACK)
	pop.tween_property(_plant, "scale", Vector3.ONE * 1.1 * base, 0.12)
	pop.tween_property(_plant, "scale", Vector3.ONE * base, 0.2)
	var stats := RoomState.plant(_plant)
	economy_ui.show_message("%s · %s +%d %%" % [what, tr("valeur"), roundi((PotWorkshop.bonus(stats) + SoilMixes.value(stats)) * 100.0)])
	EventBus.plant_cared.emit(_plant, "repot")
	if controller:
		controller.layout_changed.emit()
	_refresh()


func _repot_plant() -> void:
	if not is_instance_valid(_plant) or (economy and not economy.spend(REPOT_PRICE, tr("Pas assez d'argent pour rempoter"))):
		return
	var finish := str(_plant.get_meta("pot_finish", ""))
	var at := -1
	for i in POT_LINE.size():
		if Tint.STYLES[POT_LINE[i]].finish == finish:
			at = i
	var next: String = POT_LINE[(at + 1) % POT_LINE.size()]
	Tint.apply_style(_plant, next)
	var state := RoomState.plant(_plant)
	state.health = minf(1.0, float(state.health) + 0.25)
	_raise(0.25, tr("Rempotée : %s") % tr(next))


func _prune_plant() -> void:
	if not is_instance_valid(_plant):
		return
	var state := RoomState.plant(_plant)
	if int(state.dead_leaves) > 0 and plant_care:
		plant_care.prune(_plant)
	state.dead_leaves = 0
	state.dust = 0.0
	state.health = minf(1.0, float(state.health) + 0.1)
	_raise(0.1, tr("Taillée et nettoyée"))


func _raise(amount: float, what: String) -> void:
	var state := RoomState.plant(_plant)
	var bonus := minf(MAX_BONUS, float(state.get("value_bonus", 0.0)) + amount)
	state.value_bonus = bonus
	var base := float(_plant.get_meta("growth_scale", 1.0))
	var pop := _plant.create_tween().set_trans(Tween.TRANS_BACK)
	pop.tween_property(_plant, "scale", Vector3.ONE * 1.1 * base, 0.12)
	pop.tween_property(_plant, "scale", Vector3.ONE * base, 0.2)
	economy_ui.show_message("%s · %s +%d %%" % [what, tr("valeur"), roundi(bonus * 100.0)])
	EventBus.plant_cared.emit(_plant, "repot")
	if controller:
		controller.layout_changed.emit()
	_refresh()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Atelier de rempotage"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	_info = Label.new()
	_info.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_info)
	_repot = Button.new()
	_repot.focus_mode = Control.FOCUS_NONE
	_repot.custom_minimum_size = Vector2(0, 36)
	_repot.pressed.connect(_repot_plant)
	column.add_child(_repot)
	_prune = Button.new()
	_prune.focus_mode = Control.FOCUS_NONE
	_prune.custom_minimum_size = Vector2(0, 36)
	_prune.pressed.connect(_prune_plant)
	column.add_child(_prune)
	column.add_child(HSeparator.new())
	_workshop = VBoxContainer.new()
	_workshop.add_theme_constant_override("separation", 6)
	column.add_child(_workshop)

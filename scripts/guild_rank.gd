extends Node
## The Wizarding Guild rank of the shop, from its reputation (healing
## creatures, VIP patients, Owl Post contracts...):
##   Apprenti -> Alchimiste -> Maître herboriste -> Grand Archimage
## Each rank gives a daily gold bonus every morning, opens the shop's
## higher tiers (at least as many catalogue stars as the rank) and, from
## Alchimiste on, extra rare extracts delivered to the workbench each morning.
## A "Guilde" button in the top bar shows the ranks and the progress.
## Created by economy_ui; the rank follows the reputation (saved by the
## economy), nothing else to save.

const RANKS := [
	{"name": "Herboriste novice", "reputation": 0, "daily": 0, "rare": 0},
	{"name": "Apothicaire de la ville", "reputation": 12, "daily": 40, "rare": 2},
	{"name": "Maître guérisseur de créatures", "reputation": 30, "daily": 100, "rare": 3},
	{"name": "Grand Archimage", "reputation": 60, "daily": 220, "rare": 4},
]

var economy: Node
var economy_ui: Control
var _button: Button
var _layer: CanvasLayer
var _rank := -1


static func rank_for(reputation: int) -> int:
	var rank := 0
	for i in RANKS.size():
		if reputation >= int(RANKS[i].reputation):
			rank = i
	return rank


static func rank_name(rank: int) -> String:
	return TranslationServer.translate(str(RANKS[clampi(rank, 0, RANKS.size() - 1)].name))


func _ready() -> void:
	add_to_group("guild_rank")
	if economy:
		economy.reputation_changed.connect(func(_r): _check())
	EventBus.day_started.connect(_on_day_started)
	_rank = current()
	_apply_tier.call_deferred()


func current() -> int:
	return rank_for(int(economy.reputation)) if economy else 0


func add_button(bar: Control) -> void:
	_button = Button.new()
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(0, 34)
	_button.pressed.connect(toggle)
	bar.add_child(_button)
	_refresh_button()
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(_code: String): _refresh_button())


func _refresh_button() -> void:
	if _button:
		_button.text = tr("Guilde : %s") % rank_name(current())


func _check() -> void:
	var rank := current()
	if rank > _rank:
		_rank = rank
		Sfx.play("chord", -2.0)
		Sfx.play("chime", -4.0)
		_message(tr("La Guilde des Sorciers te nomme %s ! Bonus quotidien : %d $.") % [rank_name(rank), int(RANKS[rank].daily)])
		_apply_tier()
	_rank = rank
	_refresh_button()


## The rank opens the shop's higher tiers: at least rank + 1 catalogue stars.
func _apply_tier() -> void:
	if economy == null:
		return
	var stars := current() + 1
	if int(economy.best_stars) < stars:
		economy.best_stars = stars
		if economy.has_signal("stars_increased"):
			economy.stars_increased.emit(stars)


func _on_day_started(_day: int, _event: Dictionary) -> void:
	var bonus := int(RANKS[current()].daily)
	if bonus > 0 and economy:
		economy.add_money(bonus)
		_message(tr("Bonus de la Guilde (%s) : +%d $") % [rank_name(current()), bonus])


func _message(text: String) -> void:
	if economy_ui and economy_ui.has_method("show_message"):
		economy_ui.show_message(text)


func toggle() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
		_layer = null
		return
	Sfx.play("parchment")
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.91, 0.78)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	style.border_color = Color(0.6, 0.42, 0.2)
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = tr("Guilde des Sorciers")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.42, 0.22, 0.1))
	box.add_child(title)
	var reputation := int(economy.reputation) if economy else 0
	var rank := current()
	var info := Label.new()
	var next_text := tr("Rang maximal atteint.")
	if rank < RANKS.size() - 1:
		next_text = tr("Prochain rang : %s à %d points (encore %d).") % [rank_name(rank + 1), int(RANKS[rank + 1].reputation),
			int(RANKS[rank + 1].reputation) - reputation]
	info.text = tr("Réputation : %d points · Rang : %s") % [reputation, rank_name(rank)] + "\n" + next_text + "\n" + \
		tr("Soigne des créatures (surtout les VIP) et honore les contrats du hibou postal pour monter en grade.")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(560, 0)
	info.add_theme_color_override("font_color", Color(0.35, 0.25, 0.15))
	box.add_child(info)
	for i in RANKS.size():
		var row := Label.new()
		var perks := [tr("Bonus quotidien : %d $") % int(RANKS[i].daily), tr("Boutique : %d★") % (i + 1)]
		if int(RANKS[i].rare) > 0:
			perks.append(tr("Fournisseur : +%d extrait(s) rare(s) chaque matin") % (int(RANKS[i].rare) / 2))
		row.text = "%s %s (%d) · %s" % ["★" if i <= rank else "☆", rank_name(i), int(RANKS[i].reputation), " · ".join(perks)]
		row.add_theme_color_override("font_color", Color(0.25, 0.45, 0.25) if i <= rank else Color(0.5, 0.42, 0.35))
		box.add_child(row)
	var close := Button.new()
	close.text = tr("Fermer")
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle)
	box.add_child(close)
	panel.reset_size()
	var screen := get_viewport().get_visible_rect().size
	panel.position = (screen - panel.get_combined_minimum_size()) * 0.5

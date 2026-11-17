class_name Campaign
extends Control
## The Urban Jungle campaign: five chapters, each a small room that belongs
## to someone who needs plants in their life. A chapter's room starts grey
## and washed out; it gets its colours back as its plants get happy. Meet
## the goals and its owner comes back to tell you how their life changed,
## pays you and opens the next chapter.
##
## Each chapter is a zone of its own in RoomSave ("ch_..."), so its layout
## is kept and saved like the loft's. The chapters (owner, room, goals,
## story) are in data/chapters.json: add an entry there for a new chapter.

signal progress_changed

## A plant counts as happy from this score (see PlantManager.happiness).
const HAPPY_LEVEL := 0.7
## Colour saturation of a chapter room from lifeless to fully alive.
const GREY_SATURATION := 0.08

@export var room_save: Node
@export var economy: Node
@export var weather: Node
@export var style: Node
@export var dialogue: Control
@export var economy_ui: Control
@export var environment: WorldEnvironment
@export var complete_sound: AudioStream

## Chapters whose owner has finished telling their story.
var completed: Array = []
## Chapters whose introduction has been told.
var introduced: Array = []
## How alive the current chapter room looks, 0..1.
var vitality := 1.0

var _base_saturation := 1.0
var _shown_saturation := 1.0
var _timer := 0.0
var _hud: PanelContainer
var _hud_title: Label
var _hud_bar: ProgressBar
var _hud_goals: Label
var _panel: PanelContainer
var _cards: VBoxContainer
var _campaign_button: Button
var _player: AudioStreamPlayer
var _telling := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if environment and environment.environment:
		_base_saturation = environment.environment.adjustment_saturation
		_shown_saturation = _base_saturation
	_player = AudioStreamPlayer.new()
	_player.stream = complete_sound
	add_child(_player)
	_build_hud()
	_build_panel()
	if room_save:
		room_save.zone_changed.connect(_on_zone_changed)
	_add_top_bar_button.call_deferred()
	# RoomSave may load the saved zone after this runs: read it once all is ready.
	_sync_zone.call_deferred()


# ------------------------------------------------------------------ data ----

static func chapter(id: String) -> Dictionary:
	for entry in GameData.chapters():
		if entry.id == id:
			return entry
	return {}


static func is_chapter(id: String) -> bool:
	return not chapter(id).is_empty()


## A chapter opens once the one before it is finished.
func is_available(id: String) -> bool:
	for i in GameData.chapters().size():
		if GameData.chapters()[i].id == id:
			return i == 0 or completed.has(GameData.chapters()[i - 1].id)
	return false


func current_chapter() -> Dictionary:
	return chapter(room_save.current_zone) if room_save else {}


## What a chapter room looks like the first time.
static func start_zone(id: String) -> Dictionary:
	return chapter(id).get("zone", {}).duplicate(true)


func get_state() -> Dictionary:
	return {"completed": completed.duplicate(), "introduced": introduced.duplicate()}


func set_state(state: Dictionary) -> void:
	completed = state.get("completed", []) if state.get("completed") is Array else []
	introduced = state.get("introduced", []) if state.get("introduced") is Array else []
	progress_changed.emit()


func evaluate(entry: Dictionary) -> Dictionary:
	return OrderManager.evaluate({"checks": entry.goals}, get_tree(), weather, style)


# -------------------------------------------------------------- playing ----

func _sync_zone() -> void:
	if room_save:
		_on_zone_changed(room_save.current_zone)


func _on_zone_changed(zone_id: String) -> void:
	var entry := chapter(zone_id)
	_hud.visible = not entry.is_empty()
	if entry.is_empty():
		vitality = 1.0
		return
	_hud_title.text = tr("Chapitre %d · %s") % [entry.number, entry.title]
	_refresh()
	if not introduced.has(entry.id):
		introduced.append(entry.id)
		EventBus.chapter_started.emit(entry.id)
		# After the fade-in, and after the other zone listeners have closed
		# any dialogue left from the previous room.
		_telling = true
		get_tree().create_timer(0.8).timeout.connect(_tell.bind(entry.person, entry.intro, "C'est parti !", Callable()))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		_refresh()
	# The room's colour follows how alive it is.
	var target := _base_saturation
	if not current_chapter().is_empty():
		target = lerpf(GREY_SATURATION, _base_saturation, vitality)
	_shown_saturation = lerpf(_shown_saturation, target, clampf(delta * 1.5, 0.0, 1.0))
	if environment and environment.environment:
		environment.environment.adjustment_saturation = _shown_saturation


func _refresh() -> void:
	var entry := current_chapter()
	if entry.is_empty():
		return
	var result := evaluate(entry)
	if completed.has(entry.id):
		vitality = 1.0
	else:
		# Half the goals, half how happy the plants there are.
		var care := get_tree().get_first_node_in_group("plant_manager")
		var mood := 0.0
		var count := 0
		if care:
			for plant in care.plants():
				mood += care.happiness(plant)
				count += 1
		vitality = clampf(0.6 * result.accuracy + 0.4 * (mood / maxf(count, 1.0)), 0.0, 1.0)
	_hud_bar.value = vitality * 100.0
	var lines := []
	for line in result.lines:
		lines.append(("✓ " if line.done else "○ ") + line.label)
	if completed.has(entry.id):
		lines.append("Chapitre terminé !")
	_hud_goals.text = "\n".join(lines)
	if result.accuracy >= 0.999 and not completed.has(entry.id) and not _telling \
			and not (dialogue and dialogue.is_open()):
		_complete(entry)


func _complete(entry: Dictionary) -> void:
	completed.append(entry.id)
	EventBus.chapter_completed.emit(entry.id)
	if _player.stream:
		_player.volume_db = GameSettings.effects_db()
		_player.play()
	# A burst of colour, then the owner comes back.
	_shown_saturation = _base_saturation * 1.5
	_tell(entry.person, entry.outro, "Merci !", _reward.bind(entry))
	progress_changed.emit()
	if room_save:
		room_save.save_layout()


func _reward(entry: Dictionary) -> void:
	if economy:
		economy.add_money(int(entry.money))
		economy.add_reputation(int(entry.reputation))
	var next := ""
	for i in GameData.chapters().size():
		if GameData.chapters()[i].id == entry.id and i + 1 < GameData.chapters().size():
			next = GameData.chapters()[i + 1].title
	if economy_ui:
		if next.is_empty():
			economy_ui.show_message(tr("Campagne terminée ! +%d $, +%d ★") % [entry.money, entry.reputation])
		else:
			economy_ui.show_message(tr("+%d $, +%d ★  ·  Nouveau chapitre : %s") % [entry.money, entry.reputation, next])
	_refresh_panel()
	_refresh_button()


## Tells a story line by line in the dialogue box.
func _tell(person: Dictionary, lines: Array, last_label: String, then: Callable, index := 0) -> void:
	if dialogue == null or index >= lines.size():
		_telling = false
		if then.is_valid():
			then.call()
		return
	_telling = true
	var last := index == lines.size() - 1
	var next := _tell.bind(person, lines, last_label, then, index + 1)
	dialogue.say(person, lines[index], [[last_label if last else "Suivant", next]])


# ------------------------------------------------------------------- UI ----

func _add_top_bar_button() -> void:
	if economy_ui == null or economy_ui.get("top_bar") == null:
		return
	_campaign_button = Button.new()
	_campaign_button.focus_mode = Control.FOCUS_NONE
	_campaign_button.custom_minimum_size = Vector2(96, 34)
	_campaign_button.pressed.connect(toggle_panel)
	economy_ui.top_bar.add_child(_campaign_button)
	economy_ui.top_bar.move_child(_campaign_button, 1)
	_refresh_button()


func _refresh_button() -> void:
	if _campaign_button == null:
		return
	var waiting := false
	for entry in GameData.chapters():
		if is_available(entry.id) and not completed.has(entry.id) and not introduced.has(entry.id):
			waiting = true
	_campaign_button.text = "Campagne •" if waiting else "Campagne"
	_campaign_button.tooltip_text = tr("%d / %d chapitres terminés") % [completed.size(), GameData.chapters().size()]


func toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_refresh_panel()


func _build_hud() -> void:
	_hud = PanelContainer.new()
	_hud.visible = false
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.custom_minimum_size = Vector2(320, 0)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_hud.offset_top = 112
	_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_hud)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_hud.add_child(column)
	_hud_title = Label.new()
	_hud_title.add_theme_font_size_override("font_size", 17)
	_hud_title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	column.add_child(_hud_title)
	var caption := Label.new()
	caption.text = "Vie de la pièce"
	caption.add_theme_font_size_override("font_size", 13)
	caption.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	column.add_child(caption)
	_hud_bar = ProgressBar.new()
	_hud_bar.custom_minimum_size = Vector2(0, 12)
	_hud_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.7, 0.4)
	fill.set_corner_radius_all(6)
	_hud_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.6, 0.6, 0.58, 0.35)
	back.set_corner_radius_all(6)
	_hud_bar.add_theme_stylebox_override("background", back)
	column.add_child(_hud_bar)
	_hud_goals = Label.new()
	_hud_goals.add_theme_font_size_override("font_size", 14)
	_hud_goals.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_hud_goals)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.custom_minimum_size = Vector2(760, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Campagne : redonne vie au quartier"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _panel.visible = false)
	header.add_child(close)
	column.add_child(header)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 8)
	column.add_child(_cards)


func _refresh_panel() -> void:
	for child in _cards.get_children():
		child.queue_free()
	for entry in GameData.chapters():
		_cards.add_child(_make_card(entry))
	if room_save and is_chapter(room_save.current_zone):
		var back := Button.new()
		back.text = "Retourner à mon loft"
		back.focus_mode = Control.FOCUS_NONE
		back.custom_minimum_size = Vector2(0, 40)
		back.pressed.connect(_go.bind("loft"))
		_cards.add_child(back)


func _make_card(entry: Dictionary) -> Control:
	var card := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var badge := Label.new()
	badge.text = "✓" if completed.has(entry.id) else str(entry.number)
	badge.custom_minimum_size = Vector2(36, 0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 26)
	badge.add_theme_color_override("font_color", Color(0.4, 0.62, 0.36) if completed.has(entry.id) else Color(0.6, 0.5, 0.38))
	row.add_child(badge)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = entry.title
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	text.add_child(name_label)
	var summary := Label.new()
	summary.text = entry.summary if is_available(entry.id) else "Termine le chapitre précédent pour rencontrer cette personne."
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size = Vector2(480, 0)
	summary.add_theme_font_size_override("font_size", 14)
	summary.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	text.add_child(summary)
	row.add_child(text)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(130, 40)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if room_save and room_save.current_zone == entry.id:
		button.text = "Tu es ici"
		button.disabled = true
	elif not is_available(entry.id):
		button.text = "Verrouillé"
		button.disabled = true
	else:
		button.text = "Revisiter" if completed.has(entry.id) else "Jouer"
		button.pressed.connect(_go.bind(entry.id))
	row.add_child(button)
	if not is_available(entry.id):
		card.modulate.a = 0.6
	return card


func _go(zone_id: String) -> void:
	_panel.visible = false
	if economy_ui and economy_ui.has_method("_travel"):
		economy_ui._travel(zone_id)
	elif room_save:
		room_save.switch_zone(zone_id)
	_refresh_button.call_deferred()

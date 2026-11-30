extends Control
## Top-left economy bar (money, Market, Carte, room extension), the
## selected plant's care panel, short messages, the Market window listing
## every item by rarity, and the map to travel between (and unlock) zones.

@export var economy: Node
@export var room_builder: Node3D
@export var plant_care: Node3D
@export var controller: Node3D
@export var coin_icon: Texture2D
## Knows the zones and switches between them.
@export var room_save: Node
## Played while travelling between zones.
@export var footsteps_sound: AudioStream

const TABS := [
	["Communes", Catalog.COMMON],
	["Rares", Catalog.RARE],
	["Exotiques", Catalog.EXOTIC],
	["Mobilier", Catalog.FURNITURE],
	["Structures", Catalog.STRUCTURE],
]

var _money_label: Label
var _extend_button: Button
var _status_panel: PanelContainer
var _status_label: Label
var _water_bar: ProgressBar
var _toast: Label
var _toast_tween: Tween
var _market: PanelContainer
var _market_grid: GridContainer
var _market_rarity := Catalog.COMMON
var _status_timer := 0.0
var _shown_money := 0.0
var _zone_label: Label
var _map: PanelContainer
var _map_cards: HBoxContainer
var _fade: ColorRect
var _mode_button: Button
var _reputation_label: Label
## Phase 7: the harmony in the top-left pill.
var _harmony_pill: Button
var _steps_player: AudioStreamPlayer
## The row of buttons at the top left; other panels can add their own. It
## wraps into a second row before reaching the zone buttons (HudLayout).
var top_bar: HFlowContainer
## The Tools drawer (top right): the secondary buttons of the top bar
## (campaign, sound, familiar, guild, decorate, free view, inspector...) are
## moved into it, so the bar keeps only the essentials (map, grimoire,
## market, money).
const ESSENTIAL := ["Carte", "Grimoire", "Marché"]
var _map_button: Button
var _tools_panel: PanelContainer
var _tools_box: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_status_panel()
	_build_toast()
	var layout := preload("res://scripts/hud_layout.gd").new()
	layout.name = "HudLayout"
	layout.top_bar = top_bar
	add_child(layout)
	# Wizarding soundscape and the "Son" button (AudioManager).
	var audio := preload("res://scripts/audio_manager.gd").new()
	audio.name = "AudioManager"
	audio.economy_ui = self
	audio.room_save = room_save
	audio.room_builder = room_builder
	add_child(audio)
	# The Enchanted Owl Post (urgent Guild contracts).
	var owl := preload("res://scripts/owl_post.gd").new()
	owl.name = "OwlPost"
	owl.economy = economy
	owl.economy_ui = self
	add_child(owl)
	# A new language: rebuild the texts made from pieces ("Tu es ici : ...").
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(_code: String): _refresh_map.call_deferred())
	# The wand: golden sparkles on clicks.
	var wand := preload("res://scripts/wand_sparkle.gd").new()
	wand.name = "WandSparkle"
	add_child(wand)
	_build_grimoire.call_deferred()
	# Arriving from the intro: the HUD fades in and the candles light up.
	if bool(GameSettings.get_value("intro_arrival", false)):
		GameSettings.set_value("intro_arrival", false)
		_arrival.call_deferred()
	_build_market()
	_build_map()
	_shown_money = economy.money
	economy.money_changed.connect(_on_money_changed)
	economy.purchase_refused.connect(show_message)
	economy.stock_changed.connect(_refresh_market)
	economy.mode_changed.connect(_on_mode_changed)
	EventBus.plant_pests_appeared.connect(_on_pests_appeared)
	economy.reputation_changed.connect(func(_r: int): _refresh_stars())
	economy.stars_increased.connect(_on_stars_increased)
	_refresh_stars()
	room_builder.room_changed.connect(_refresh_extension)
	_on_mode_changed(economy.sandbox)
	if room_save:
		room_save.zone_changed.connect(func(_z): _refresh_map())
		room_save.zones_unlocked_changed.connect(_refresh_map)
	_refresh_map()


func _process(delta: float) -> void:
	# The counter rolls towards the real amount.
	if absf(_shown_money - economy.money) > 0.5:
		_shown_money = lerpf(_shown_money, economy.money, clampf(delta * 8.0, 0.0, 1.0))
		_refresh_money()
	_status_timer -= delta
	if _status_timer <= 0.0:
		_status_timer = 0.3
		_refresh_status()


func show_message(text: String) -> void:
	_toast.text = text
	# Top-centre under the HUD bar (HudLayout), at most TOAST_WIDTH wide:
	# a long message wraps onto more lines instead of running off.
	_toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast.custom_minimum_size = Vector2.ZERO
	_toast.reset_size()
	if _toast.get_combined_minimum_size().x > TOAST_WIDTH:
		_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast.custom_minimum_size = Vector2(TOAST_WIDTH, 0)
		_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, 75)
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _on_money_changed(amount: int, delta: int) -> void:
	if delta == 0:
		_shown_money = amount
		_refresh_money()
		return
	# A little "+5 $" / "-120 $" floating up from the counter.
	var pop := Label.new()
	pop.text = ("+%d $" if delta > 0 else "%d $") % delta
	pop.add_theme_font_size_override("font_size", 22)
	pop.add_theme_color_override("font_color", Color(0.3, 0.55, 0.3) if delta > 0 else Color(0.75, 0.35, 0.3))
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pop)
	pop.position = _money_label.global_position + Vector2(_money_label.size.x + 8, 0)
	var tween := pop.create_tween().set_parallel()
	tween.tween_property(pop, "position:y", pop.position.y - 30, 0.9)
	tween.tween_property(pop, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(pop.queue_free)


func _refresh_harmony() -> void:
	var harmony := get_node_or_null("/root/Harmony")
	if _harmony_pill and harmony:
		_harmony_pill.text = tr("Harmonie %d %%") % int(harmony.score)


func _refresh_money() -> void:
	_money_label.text = "%d $" % roundi(_shown_money)
	_money_label.modulate.a = 0.5 if economy.sandbox else 1.0


func _on_mode_changed(sandbox: bool) -> void:
	_mode_button.text = "Mode : Sandbox Créatif" if sandbox else "Mode : Histoire"
	_refresh_money()
	_refresh_extension()
	_refresh_market()


func _toggle_mode() -> void:
	economy.set_sandbox(not economy.sandbox)
	show_message("Mode Sandbox Créatif : tout est gratuit" if economy.sandbox else "Mode Histoire : clients, commandes et revenus")


func _refresh_extension() -> void:
	var area := roundi(room_builder.area())
	if room_builder.can_extend():
		var price := "gratuit" if economy.sandbox else "%d $" % room_builder.extension_price()
		_extend_button.text = tr("%d m²  ·  Agrandir +1 m : %s") % [area, price]
		_extend_button.disabled = false
	else:
		_extend_button.text = "%d m²  ·  taille maximale" % area
		_extend_button.disabled = true


func _on_extend_pressed() -> void:
	var price: int = room_builder.extension_price()
	if economy.spend(price, tr("Il faut %d $ pour agrandir la pièce") % price):
		room_builder.extend()
		show_message(tr("La pièce s'agrandit : %d m²") % roundi(room_builder.area()))
		if controller:
			controller.layout_changed.emit()


func _refresh_status() -> void:
	var plant = controller.selected if controller else null
	if not is_instance_valid(plant) or not Catalog.is_plant(plant):
		_status_panel.visible = false
		return
	var info: Dictionary = plant_care.describe(plant)
	_status_panel.visible = true
	_water_bar.value = info.water * 100.0
	var earning := "a soif, arrose-la !" if info.thirsty else "+%d $ / %d s" % [info.income, roundi(plant_care.production_interval)]
	var lines := ["%s (%s)  ·  %s, croissance %d %%" % [info.name, info.rarity, info.get("stage_name", ""), roundi(float(info.get("growth", 0.0)) * 100.0)],
		tr("Eau %d %%  ·  Lumière %d %%  ·  Santé %d %%") % [roundi(info.water * 100.0), roundi(info.light * 100.0), roundi(float(info.get("health", 1.0)) * 100.0)]]
	if info.has("light_need"):
		lines.append(tr("Aime : %s%s") % [info.light_need, ", air humide" if info.humid else ""])
	var advice: Array = info.get("advice", [])
	lines.append(earning if advice.is_empty() else "⚠ " + ", ".join(advice))
	_status_label.text = "\n".join(lines)


func _build_top_bar() -> void:
	var bar := HFlowContainer.new()
	top_bar = bar
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 6)
	bar.position = Vector2(16, 14)
	bar.add_to_group("hud_top_band")
	add_child(bar)

	var wallet := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = coin_icon
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	_money_label = Label.new()
	_money_label.custom_minimum_size = Vector2(70, 0)
	_money_label.add_theme_font_size_override("font_size", 18)
	_money_label.add_theme_color_override("font_color", Color(0.45, 0.32, 0.12))
	row.add_child(_money_label)
	_reputation_label = Label.new()
	_reputation_label.add_theme_font_size_override("font_size", 14)
	_reputation_label.add_theme_color_override("font_color", Color(0.75, 0.55, 0.15))
	_reputation_label.tooltip_text = "Réputation, gagnée en livrant les commandes des visiteurs"
	_reputation_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_reputation_label)
	# Phase 7: the Mother Tree's harmony in the same pill (click: the details).
	_harmony_pill = Button.new()
	_harmony_pill.flat = true
	_harmony_pill.focus_mode = Control.FOCUS_NONE
	_harmony_pill.add_theme_font_size_override("font_size", 14)
	_harmony_pill.add_theme_color_override("font_color", Color("#3E6B48"))
	_harmony_pill.tooltip_text = tr("Harmonie de l'Arbre-Mère (clic : le détail)")
	_harmony_pill.add_to_group("hud_harmony_pill")
	_harmony_pill.pressed.connect(func():
		var harmony := get_node_or_null("/root/Harmony")
		if harmony and harmony.has_method("_explain"):
			harmony._explain())
	row.add_child(_harmony_pill)
	wallet.add_child(row)
	bar.add_child(wallet)
	var pill_timer := Timer.new()
	pill_timer.wait_time = 1.0
	pill_timer.autostart = true
	pill_timer.timeout.connect(_refresh_harmony)
	add_child(pill_timer)

	var map_button := Button.new()
	map_button.text = tr("Carte")
	map_button.focus_mode = Control.FOCUS_NONE
	map_button.custom_minimum_size = Vector2(76, 34)
	map_button.pressed.connect(_toggle_map)
	bar.add_child(map_button)
	_map_button = map_button
	_setup_tools.call_deferred()

	_mode_button = Button.new()
	_mode_button.focus_mode = Control.FOCUS_NONE
	_mode_button.custom_minimum_size = Vector2(0, 34)
	_mode_button.tooltip_text = "Sandbox Créatif : tout est gratuit. Histoire : clients, commandes, prix et revenus."
	_mode_button.pressed.connect(_toggle_mode)
	bar.add_child(_mode_button)

	var market := Button.new()
	market.text = "Marché"
	market.focus_mode = Control.FOCUS_NONE
	market.custom_minimum_size = Vector2(84, 34)
	market.pressed.connect(_toggle_market)
	bar.add_child(market)

	_extend_button = Button.new()
	_extend_button.focus_mode = Control.FOCUS_NONE
	_extend_button.custom_minimum_size = Vector2(0, 34)
	_extend_button.pressed.connect(_on_extend_pressed)
	bar.add_child(_extend_button)



func _build_status_panel() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.visible = false
	_status_panel.position = Vector2(16, 78)
	_status_panel.add_to_group("hud_left_stack")
	_status_panel.set_meta("hud_order", 1)
	_status_panel.custom_minimum_size = Vector2(260, 0)
	var column := VBoxContainer.new()
	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(_status_label)
	_water_bar = ProgressBar.new()
	_water_bar.show_percentage = false
	_water_bar.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.7, 0.9)
	fill.set_corner_radius_all(5)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.85, 0.82, 0.76)
	back.set_corner_radius_all(5)
	_water_bar.add_theme_stylebox_override("fill", fill)
	_water_bar.add_theme_stylebox_override("background", back)
	column.add_child(_water_bar)
	_status_panel.add_child(column)
	add_child(_status_panel)


const TOAST_WIDTH := 640.0


func _build_toast() -> void:
	_toast = Label.new()
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.36, 0.25, 0.17, 0.92)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10)
	_toast.add_theme_stylebox_override("normal", style)
	_toast.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_to_group("hud_top_stack")
	_toast.set_meta("hud_order", 40)
	_toast.set_meta("hud_fade", true)
	add_child(_toast)


func _build_market() -> void:
	_market = PanelContainer.new()
	_market.visible = false
	_market.z_index = 20
	_market.custom_minimum_size = Vector2(760, 480)
	_market.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_market.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_market.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_market)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_market.add_child(column)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Market"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _market.visible = false)
	header.add_child(close)
	column.add_child(header)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for tab_info in TABS:
		var tab := Button.new()
		tab.text = tab_info[0]
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = tab_info[1] == _market_rarity
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_select_rarity.bind(tab_info[1]))
		tabs.add_child(tab)
	column.add_child(tabs)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_market_grid = GridContainer.new()
	_market_grid.columns = 4
	_market_grid.add_theme_constant_override("h_separation", 10)
	_market_grid.add_theme_constant_override("v_separation", 10)
	_market_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_market_grid)
	column.add_child(scroll)
	_refresh_market()


## After the intro's door: the HUD fades in, then the floating candles
## light up one by one.
func _arrival() -> void:
	# The intro's door opens onto the front office.
	if room_save and room_save.current_zone != "office" and room_save.is_unlocked("office"):
		room_save.switch_zone("office")
		await get_tree().process_frame
		await get_tree().process_frame
	modulate.a = 0.0
	var candles := []
	for node in get_tree().current_scene.find_children("FloatingCandle*", "Node3D", true, false):
		node.scale = Vector3.ONE * 0.01
		candles.append(node)
	var tween := create_tween()
	tween.tween_interval(0.6)
	for i in candles.size():
		var candle: Node3D = candles[i]
		tween.tween_property(candle, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if i % 3 == 0:
			tween.tween_callback(Sfx.play.bind("sparkle", -16.0, 1.4))
	tween.tween_property(self, "modulate:a", 1.0, 1.2)


## The Enchanted Grimoire and its button in the top bar.
func _build_grimoire() -> void:
	var grimoire := preload("res://scripts/grimoire_ui.gd").new()
	grimoire.name = "Grimoire"
	grimoire.customers = get_tree().get_first_node_in_group("counter_customers")
	add_child(grimoire)
	var button := Button.new()
	button.text = tr("Grimoire")
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(grimoire.toggle)
	top_bar.add_child(button)
	# The familiar's adoption card and its button.
	var familiar_ui := preload("res://scripts/familiar_ui.gd").new()
	familiar_ui.name = "FamiliarUI"
	add_child(familiar_ui)
	var familiar_button := Button.new()
	familiar_button.text = tr("Familier")
	familiar_button.focus_mode = Control.FOCUS_NONE
	familiar_button.custom_minimum_size = Vector2(0, 34)
	familiar_button.pressed.connect(familiar_ui.toggle)
	top_bar.add_child(familiar_button)
	# The Wizarding Guild rank.
	var guild := preload("res://scripts/guild_rank.gd").new()
	guild.name = "GuildRank"
	guild.economy = economy
	guild.economy_ui = self
	add_child(guild)
	guild.add_button(top_bar)
	# Decorate / Rearrange mode.
	# The modal-window manager (badges hidden, 3D clicks blocked behind).
	var ui_manager := preload("res://scripts/ui_manager.gd").new()
	ui_manager.name = "UIManager"
	add_child(ui_manager)
	var decorate := preload("res://scripts/decorate_mode.gd").new()
	decorate.name = "DecorateMode"
	decorate.controller = controller
	add_child(decorate)
	decorate.add_button(top_bar)


func _setup_tools() -> void:
	_tools_panel = PanelContainer.new()
	_tools_panel.name = "ToolsDrawer"
	_tools_panel.visible = false
	_tools_panel.z_index = 40
	add_child(_tools_panel)
	_tools_box = VBoxContainer.new()
	_tools_box.add_theme_constant_override("separation", 6)
	_tools_box.custom_minimum_size = Vector2(190, 0)
	_tools_panel.add_child(_tools_box)
	top_bar.child_entered_tree.connect(func(_node: Node): _sort_tools.call_deferred())
	_sort_tools()
	get_tree().create_timer(0.8).timeout.connect(_sort_tools)
	get_tree().create_timer(2.5).timeout.connect(_sort_tools)


func _is_essential(button: Button) -> bool:
	if button == _map_button:
		return true
	var i18n := get_node_or_null("/root/I18n")
	var source: String = i18n.source_of(button.text) if i18n else ""
	for name in ESSENTIAL:
		if button.text == name or button.text == tr(name) or source == name:
			return true
	return false


## Moves the secondary buttons of the top bar into the drawer (they keep
## their signals and texts; the drawer closes after a choice).
func _sort_tools() -> void:
	if _tools_box == null or top_bar == null:
		return
	for child in top_bar.get_children():
		if child is Button and not _is_essential(child):
			child.reparent(_tools_box, false)
			child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			child.alignment = HORIZONTAL_ALIGNMENT_LEFT
			child.pressed.connect(func(): _tools_panel.visible = false)


## Opens or closes the drawer under its button (top right).
func toggle_tools(anchor: Control) -> void:
	if _tools_panel == null:
		return
	_sort_tools()
	_tools_panel.visible = not _tools_panel.visible
	if _tools_panel.visible:
		Sfx.play("parchment", -10.0)
		_tools_panel.reset_size()
		var rect := anchor.get_global_rect()
		var width := maxf(_tools_panel.size.x, 190.0)
		_tools_panel.global_position = Vector2(clampf(rect.end.x - width, 8.0, get_viewport_rect().size.x - width - 8.0), rect.end.y + 6.0)


func _toggle_map() -> void:
	_market.visible = false
	# One map: the shop complex (main room, nursery, sunny balcony) and the
	# clients' homes for deliveries.
	_map.visible = not _map.visible
	if _map.visible:
		Sfx.play("parchment")
		# Fits the screen; the zone cards scroll sideways when they don't.
		var screen := get_viewport().get_visible_rect().size
		_map.custom_minimum_size.x = minf(1000.0, screen.x - 40.0)
		_map.reset_size()
		_map.position = (screen - _map.size) * 0.5


func _arrive(zone_id: String) -> void:
	room_save.switch_zone(zone_id)
	show_message(tr("Bienvenue : %s") % room_save.zone_name(zone_id))


## One shop: the "Marché" button opens the catalogue drawer (PlantMenu),
## where everything is bought and placed, unlocked star by star.
func _toggle_market() -> void:
	_map.visible = false
	_market.visible = false
	var drawer := get_tree().get_first_node_in_group("hud_drawer")
	if drawer and drawer.has_method("toggle"):
		drawer.toggle()


## Map: one card per zone with Aller / Débloquer.
func _build_map() -> void:
	_map = PanelContainer.new()
	_map.visible = false
	# Drawn over the floating HUD (VIP tag, messages).
	_map.z_index = 20
	_map.custom_minimum_size = Vector2(1000, 0)
	_map.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_map.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_map.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_map)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_map.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = tr("Carte de Botanical Haven")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.3, 0.42, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): _map.visible = false)
	header.add_child(close)
	column.add_child(header)
	var cards_scroll := ScrollContainer.new()
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.custom_minimum_size = Vector2(0, 190)
	column.add_child(cards_scroll)
	_map_cards = HBoxContainer.new()
	_map_cards.add_theme_constant_override("separation", 12)
	cards_scroll.add_child(_map_cards)

	_zone_label = Label.new()
	_zone_label.add_theme_font_size_override("font_size", 15)
	_zone_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	_zone_label.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.9))
	_zone_label.add_theme_constant_override("outline_size", 6)
	_zone_label.position = Vector2(20, 66)
	_zone_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_label.add_to_group("hud_left_stack")
	_zone_label.set_meta("hud_order", 0)
	add_child(_zone_label)

	_fade = ColorRect.new()
	_fade.color = Color(0.98, 0.95, 0.89, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func _refresh_map() -> void:
	if _map_cards == null or room_save == null:
		return
	_zone_label.text = tr("Tu es ici : %s") % tr(room_save.zone_name(room_save.current_zone))
	_status_panel.position.y = 92
	for child in _map_cards.get_children():
		child.queue_free()
	# The shop complex: the main room, the nursery and the sunny balcony,
	# and the clients' homes (open while a delivery contract runs).
	for zone_id in room_save.zone_order:
		if str(room_save.zone_info(zone_id).get("role", "")) in ["office", "nursery", "balcony"]:
			_map_cards.add_child(_make_zone_card(zone_id))
	_map_cards.add_child(_make_place_card("sites", tr("Chantiers clients"), tr("Livrer et installer les plantes chez les clients")))


## A card for a place that is not a room of the shop (the job sites).
func _make_place_card(place: String, title: String, text: String) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(150, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(name_label)
	var description := Label.new()
	description.text = text
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(200, 60)
	description.add_theme_font_size_override("font_size", 14)
	description.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	column.add_child(description)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = tr("Y aller")
	button.pressed.connect(_on_map_zone_clicked.bind(place))
	column.add_child(button)
	return card


func _make_zone_card(zone_id: String) -> Control:
	var info: Dictionary = room_save.zone_info(zone_id)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(150, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var name_label := Label.new()
	name_label.text = info.name
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(name_label)
	var description := Label.new()
	description.text = info.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(200, 60)
	description.add_theme_font_size_override("font_size", 14)
	description.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	column.add_child(description)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	if zone_id == room_save.current_zone:
		button.text = "Tu es ici"
		button.disabled = true
	elif room_save.is_unlocked(zone_id):
		button.text = "Y aller"
		button.pressed.connect(_travel.bind(zone_id))
	elif info.get("role", "") == "client":
		# Client rooms open when a contract is signed at the office.
		button.text = "Contrat requis"
		button.disabled = true
	else:
		button.text = tr("Débloquer · %d $") % info.price
		button.pressed.connect(_unlock.bind(zone_id))
	column.add_child(button)
	return card


## The Elite Wizard's sanctum, in the front office: travel there if needed,
## then the camera glides to his counter.
func go_to_sanctum() -> void:
	var office := "office"
	if room_save.current_zone != office:
		_travel(office)
		await get_tree().create_timer(0.9).timeout
	var station: Node3D = null
	for node in get_tree().get_nodes_in_group("draggable"):
		if node is Node3D and node.scene_file_path.ends_with("wizard_station.tscn"):
			station = node
	var camera := get_viewport().get_camera_3d()
	if station and camera and camera.has_method("focus_on"):
		camera.focus_on("sanctum", station.global_position, 6.0)
		show_message(tr("Tu es ici : %s") % tr("Sanctuaire du Sorcier Élite"))
	else:
		show_message(tr("Pose le Comptoir du Sorcier Élite (Structures) pour ouvrir son sanctuaire."))


## A miniature of the 3D map was clicked: go there, or say why not.
func _on_map_zone_clicked(zone_id: String) -> void:
	match zone_id:
		"sites":
			var zones := get_tree().current_scene.find_child("ZoneManager", true, false) if get_tree().current_scene else null
			if zones and zones.has_method("_go_site"):
				_map.visible = false
				zones._go_site()
		"sanctum":
			_map.visible = false
			go_to_sanctum()
		_:
			if zone_id == room_save.current_zone:
				show_message(tr("Tu es déjà ici : %s") % tr(room_save.zone_name(zone_id)))
			elif room_save.is_unlocked(zone_id):
				_travel(zone_id)
			else:
				show_message(tr("%s est fermé : débloque-le avec sa carte ci-dessous.") % tr(room_save.zone_name(zone_id)))


func _unlock(zone_id: String) -> void:
	if room_save.unlock_zone(zone_id):
		show_message(tr("%s débloqué !") % room_save.zone_name(zone_id))
		_refresh_map()


## Fade out, swap the zone, fade back in.
func _travel(zone_id: String) -> void:
	_map.visible = false
	if footsteps_sound:
		if _steps_player == null:
			_steps_player = AudioStreamPlayer.new()
			add_child(_steps_player)
		_steps_player.stream = footsteps_sound
		_steps_player.volume_db = -4.0 + GameSettings.effects_db()
		_steps_player.play()
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.35)
	tween.tween_callback(_arrive.bind(zone_id))
	tween.tween_interval(0.15)
	tween.tween_property(_fade, "color:a", 0.0, 0.45)


func _select_rarity(rarity: String) -> void:
	_market_rarity = rarity
	_refresh_market()


func _refresh_market() -> void:
	if _market_grid == null:
		return
	for child in _market_grid.get_children():
		child.queue_free()
	for item in Catalog.items():
		if item.get("hidden", false):
			continue
		if item.rarity != _market_rarity:
			continue
		_market_grid.add_child(_make_card(item))


func _make_card(item: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(170, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var icon := TextureRect.new()
	icon.texture = load(item.icon)
	icon.custom_minimum_size = Vector2(0, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(icon)
	var name_label := Label.new()
	name_label.text = tr(item.name)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_color_override("font_color", Color(0.36, 0.25, 0.17))
	column.add_child(name_label)
	var rarity := Label.new()
	var details: String = item.rarity
	if item.has("income"):
		details += " · +%d $ / 10 s" % item.income
	rarity.text = details
	rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity.add_theme_font_size_override("font_size", 13)
	rarity.add_theme_color_override("font_color", Catalog.RARITY_COLORS.get(item.rarity, Color.GRAY))
	column.add_child(rarity)
	var owned := Label.new()
	owned.text = tr("En stock : %d") % economy.stock_of(item.id)
	owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	owned.add_theme_font_size_override("font_size", 13)
	owned.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	column.add_child(owned)
	var buy := Button.new()
	buy.text = "Prendre · gratuit" if economy.sandbox else tr("Acheter · %d $") % item.price
	buy.focus_mode = Control.FOCUS_NONE
	buy.pressed.connect(_on_buy.bind(item.id))
	column.add_child(buy)
	return card


func _on_buy(id: String) -> void:
	if economy.buy(id):
		show_message(tr("%s ajouté à ton inventaire") % Catalog.get_item(id).name)


func _on_pests_appeared(plant: Node3D) -> void:
	show_message("Des pucerons sur : %s. Sors le spray bio !" % Catalog.by_scene(plant.scene_file_path).get("name", "une plante"))


## The shop's rating, 1 to 5 stars, with the points in the tooltip.
func _refresh_stars() -> void:
	var stars: int = economy.stars()
	_reputation_label.text = "★".repeat(stars) + "☆".repeat(5 - stars)
	var next: int = economy.points_to_next_star()
	_reputation_label.tooltip_text = tr("Réputation de la jardinerie : %d★ (%d points)%s") % [
		stars, economy.reputation, tr("\nEncore %d points pour l'étoile suivante") % next if next > 0 else ""]


func _on_stars_increased(stars: int) -> void:
	var unlocked := []
	for item in Catalog.items():
		if int(item.get("min_stars", 1)) == stars:
			unlocked.append(item.name)
	show_message(tr("Jardinerie %d★ !%s") % [stars, (" Débloqué : " + ", ".join(unlocked)) if not unlocked.is_empty() else ""])

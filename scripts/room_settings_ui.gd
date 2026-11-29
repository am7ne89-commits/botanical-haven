extends VBoxContainer
## Discreet settings drawer behind a gear button (top right), so the room
## gets almost the whole screen. The drawer holds, by section:
##   Pièce    : room extension, game mode, achievements (moved here from the
##              top bar), photo-friendly "maquette" effect
##   Style    : floor, wallpaper, wall colour, string-light colour
##   Ambiance : weather and dynamic weather
##   Menu principal (also Esc)

## Back to the start: the shop's live cinematic title screen (LiveTitle).
const MAIN_MENU := "res://scenes/main.tscn"
const GEAR_ICON := preload("res://assets/icons/gear.svg")

@export var style: Node
@export var weather: Node
## Saved before leaving for the main menu.
@export var room_save: Node
@export var controller: Node3D
## Full-screen tilt-shift overlay switched by the "Effet maquette" button.
@export var diorama_overlay: CanvasItem
## Buttons from the top bar that move into the drawer.
@export var economy_ui: Control
@export var achievements: Node

var _gear: Button
var _text_button: Button
var _outline_button: Button
var _camera_button: Button
var _edge_button: Button
var _drawer: PanelContainer
var _room_section: VBoxContainer
var _floor_button: Button
var _wallpaper_button: Button
var _wall_button: Button
var _garland_button: Button
var _diorama_button: Button
var _weather_button: Button
var _auto_button: Button
var _cycle_button: Button
var _quality_button: Button
var _language_button: Button
var _ambient_button: Button


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_BEGIN
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_END
	add_child(header)
	_gear = Button.new()
	_gear.icon = GEAR_ICON
	_gear.expand_icon = true
	_gear.toggle_mode = true
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.custom_minimum_size = Vector2(40, 40)
	_gear.add_to_group("hud_top_band")
	_gear.tooltip_text = "Paramètres : pièce, style, météo, ambiance, audio"
	_gear.toggled.connect(_set_open)
	header.add_child(_gear)

	_drawer = PanelContainer.new()
	_drawer.visible = false
	add_child(_drawer)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_drawer.add_child(rows)

	_room_section = _section(rows, "Pièce")
	_diorama_button = _make_button("")
	_diorama_button.pressed.connect(_toggle_diorama)
	_room_section.add_child(_diorama_button)
	# Basse / Moyenne / Haute: lighter rendering for laptops.
	_quality_button = _make_button("")
	_quality_button.pressed.connect(_cycle_quality)
	_room_section.add_child(_quality_button)

	var style_section := _section(rows, "Style")
	_floor_button = _make_button("")
	_floor_button.pressed.connect(func(): style.cycle_floor())
	_wallpaper_button = _make_button("")
	_wallpaper_button.pressed.connect(func(): style.cycle_wallpaper())
	_wall_button = _make_button("")
	_wall_button.pressed.connect(func(): style.cycle_walls())
	_garland_button = _make_button("")
	_garland_button.pressed.connect(func(): weather.cycle_garland_color())
	for button in [_floor_button, _wallpaper_button, _wall_button, _garland_button]:
		style_section.add_child(button)

	var ambience_section := _section(rows, "Ambiance")
	_weather_button = _make_button("")
	_weather_button.pressed.connect(func(): weather.cycle())
	_auto_button = _make_button("")
	_auto_button.pressed.connect(func(): weather.set_auto(not weather.auto_weather))
	_cycle_button = _make_button("")
	_cycle_button.pressed.connect(func(): weather.set_day_cycle(not weather.day_cycle))
	ambience_section.add_child(_weather_button)
	ambience_section.add_child(_auto_button)
	ambience_section.add_child(_cycle_button)

	# Français / English / العربية / Español
	_language_button = _make_button("")
	_language_button.pressed.connect(_cycle_language)
	_room_section.add_child(_language_button)
	var audio_section := _section(rows, "Audio")
	audio_section.add_child(_volume_slider("Volume général", "master_volume", float(GameSettings.get_value("master_volume", 1.0))))
	audio_section.add_child(_volume_slider("Musique", "music_volume", GameSettings.music_volume()))
	audio_section.add_child(_volume_slider("Effets sonores", "effects_volume", GameSettings.effects_volume()))
	_ambient_button = _make_button("")
	_ambient_button.pressed.connect(_toggle_ambient)
	audio_section.add_child(_ambient_button)

	# Accessibility (Accessibility autoload): large text, outlines, camera.
	var a11y := get_node_or_null("/root/Accessibility")
	if a11y:
		var access_section := _section(rows, "Accessibilité")
		_text_button = _make_button("")
		_text_button.pressed.connect(Callable(a11y, "cycle_text_scale"))
		_outline_button = _make_button("")
		_outline_button.pressed.connect(Callable(a11y, "toggle_outlines"))
		_camera_button = _make_button("")
		_camera_button.pressed.connect(Callable(a11y, "cycle_camera_speed"))
		_edge_button = _make_button("")
		_edge_button.pressed.connect(Callable(a11y, "toggle_edge_pan"))
		for button in [_text_button, _outline_button, _camera_button, _edge_button]:
			access_section.add_child(button)
		var keys := Label.new()
		keys.text = tr("Clavier : Tab = station suivante · Espace / Entrée = utiliser · 1-4 = sorts · Q/E = tourner")
		keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		keys.custom_minimum_size = Vector2(220, 0)
		keys.add_theme_font_size_override("font_size", 12)
		access_section.add_child(keys)
		a11y.connect("changed", _refresh_access)
		_refresh_access()

	var menu_button := _make_button("Retour à la devanture")
	menu_button.pressed.connect(go_to_main_menu)
	rows.add_child(menu_button)

	style.changed.connect(_refresh)
	weather.changed.connect(_refresh)
	_refresh()
	_adopt_top_bar_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if controller and controller.watering_mode:
			return
		get_viewport().set_input_as_handled()
		if _gear.button_pressed:
			_gear.button_pressed = false
		else:
			go_to_main_menu()


func go_to_main_menu() -> void:
	if room_save:
		room_save.save_layout()
	# The live title shows again (it shows once per launch otherwise).
	preload("res://scripts/live_title.gd").shown = false
	Engine.remove_meta("came_from_intro")
	get_tree().change_scene_to_file(MAIN_MENU)


func _set_open(open: bool) -> void:
	if open:
		_drawer.visible = true
		_drawer.modulate.a = 0.0
		create_tween().tween_property(_drawer, "modulate:a", 1.0, 0.18)
	else:
		var tween := create_tween()
		tween.tween_property(_drawer, "modulate:a", 0.0, 0.12)
		tween.tween_callback(func(): _drawer.visible = false)


## The extension, mode and achievements buttons leave the top bar for the
## drawer, once they exist (they are built by other nodes).
func _adopt_top_bar_buttons() -> void:
	for i in 3:
		await get_tree().process_frame
	var buttons := []
	if economy_ui:
		for key in ["_extend_button", "_mode_button"]:
			var button = economy_ui.get(key)
			if button is Button:
				buttons.append(button)
	if achievements and achievements.get("_button") is Button:
		buttons.append(achievements._button)
	for button in buttons:
		button.get_parent().remove_child(button)
		button.custom_minimum_size = Vector2(0, 38)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_room_section.add_child(button)
		_room_section.move_child(button, _room_section.get_child_count() - 2)


func _refresh() -> void:
	_floor_button.text = tr("Sol : %s") % tr(style.floor_name())
	_wallpaper_button.text = tr("Murs : %s") % tr(style.wallpaper_name())
	_wall_button.text = tr("Couleur des murs : %s") % tr(style.wall_name())
	_garland_button.text = tr("Guirlande : %s") % tr(weather.garland_color_name())
	_diorama_button.text = tr("Effet maquette : %s") % tr("oui" if GameSettings.diorama_effect() else "non")
	_language_button.text = tr("Langue : %s") % I18n.language_name()
	if _ambient_button:
		_ambient_button.text = tr("Sons d'ambiance : %s") % tr("oui" if weather.ambient_sounds() else "non")
	if diorama_overlay:
		diorama_overlay.visible = GameSettings.diorama_effect() and GraphicsQuality.level() != "low"
	_quality_button.text = tr("Qualité graphique : %s") % tr(GraphicsQuality.NAMES[GraphicsQuality.level()])
	_weather_button.text = tr("Météo : %s") % tr(weather.mode_name())
	_auto_button.text = tr("Météo dynamique : %s") % tr("oui" if weather.auto_weather else "non")
	_cycle_button.text = tr("Cycle jour/nuit : %s") % ((tr("oui") + " · %s" % weather.clock_text()) if weather.day_cycle else tr("non"))


func _refresh_access() -> void:
	var a11y := get_node_or_null("/root/Accessibility")
	if a11y == null or _text_button == null:
		return
	_text_button.text = tr("Taille du texte : %d %%") % roundi(a11y.text_scale() * 100.0)
	_outline_button.text = tr("Contours des stations : %s") % (tr("toujours visibles") if a11y.outlines_on() else tr("au survol"))
	_camera_button.text = tr("Vitesse de la caméra : %s") % (str(a11y.camera_speed()) + "×")
	_edge_button.text = tr("Défilement aux bords : %s") % (tr("oui") if a11y.edge_pan() else tr("non"))


func _toggle_ambient() -> void:
	weather.set_ambient_sounds(not weather.ambient_sounds())
	_refresh()


func _cycle_language() -> void:
	I18n.cycle()
	_refresh()


func _cycle_quality() -> void:
	var quality := get_tree().get_first_node_in_group("graphics_quality")
	if quality:
		quality.cycle()
	_refresh()


func _toggle_diorama() -> void:
	GameSettings.set_value("diorama_effect", not GameSettings.diorama_effect())
	_refresh()


func _section(parent: Container, title: String) -> VBoxContainer:
	var label := Label.new()
	label.text = tr(title).to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35, 0.8))
	parent.add_child(label)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	return box


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 38)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return button


## A labelled volume slider; changes apply at once and are saved.
func _volume_slider(title: String, key: String, value: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(120, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(140, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_volume.bind(key))
	row.add_child(slider)
	return row


func _on_volume(value: float, key: String) -> void:
	GameSettings.set_value(key, value)
	get_tree().call_group("audio_volume", "refresh_volumes")
	# The overall volume is the Master bus (AudioManager).
	AudioManager.apply_saved()
	# Kept in save_game.json too.
	_save_now()


func _save_now() -> void:
	var save := get_tree().get_first_node_in_group("room_save")
	if save:
		save.save_layout()

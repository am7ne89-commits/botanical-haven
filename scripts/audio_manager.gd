extends Node
class_name AudioManager
## The wizarding soundscape (all audio original, made by
## tools/generate_wizard_audio.py):
##   - in the shop, the background music becomes the celesta and harp loop,
##     with a cozy fireplace crackling in the closed rooms;
##   - the Wizards' Market and the Enchanted Forest play their own loops
##     (AudioManager.play_scene_music, called by those scenes);
##   - a "Son" button in the top bar opens a little panel: mute, and the
##     overall volume. Kept in the settings (GameSettings), for every scene.
## Cozy acoustic overhaul (tools/generate_cozy_audio.py, default_bus_layout.tres):
##   - the shop plays the felt-piano / music-box loop in F Lydian, its softer
##     starlight version after dark (crossfaded);
##   - every music player goes to the "Music" bus (soft reverb, warm
##     low-pass at 2,200 Hz), every other sound to "SFX";
##   - buttons answer with a soft wooden tap on hover and a parchment rustle
##     when pressed.
## Created by economy_ui.

## Urban-jungle lo-fi (tools/generate_urban_jungle_music.py).
const SHOP_MUSIC := "res://assets/audio/music_urban_jungle_day.wav"
const SHOP_NIGHT_MUSIC := "res://assets/audio/music_urban_jungle_night.wav"
## Streams that count as music (the rest goes to the SFX bus).
const MUSIC_WORDS := ["music", "lofi", "lute", "celesta", "chimes_loop"]
const FIREPLACE := "res://assets/audio/fireplace_loop.wav"

var economy_ui: Control
var room_save: Node
var room_builder: Node
var _fire: AudioStreamPlayer
var _panel: PanelContainer
var _mute: CheckButton
var _slider: HSlider


func _ready() -> void:
	apply_saved()
	get_tree().node_added.connect(func(node): _route.call_deferred(node))
	for node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		_route(node)
	var watch := Timer.new()
	watch.wait_time = 12.0
	watch.autostart = true
	watch.timeout.connect(_day_or_night)
	add_child(watch)
	_swap_shop_music.call_deferred()
	_fire = _loop_player(load(FIREPLACE), -20.0)
	add_child(_fire)
	if room_builder and room_builder.has_signal("room_changed"):
		room_builder.room_changed.connect(_update_fire)
	_update_fire.call_deferred()
	_add_button.call_deferred()


## The saved overall volume and mute, on the master bus (any scene).
static func apply_saved() -> void:
	var bus := AudioServer.get_bus_index("Master")
	var volume := float(GameSettings.get_value("master_volume", 1.0))
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))
	AudioServer.set_bus_mute(bus, bool(GameSettings.get_value("muted", false)))


## Music to the "Music" bus, other sounds to "SFX"; buttons get their foley.
func _route(node) -> void:
	if not is_instance_valid(node):
		return
	if node is BaseButton:
		if not node.has_meta("_foley"):
			node.set_meta("_foley", true)
			node.mouse_entered.connect(func(): Sfx.play("tap", -22.0))
			node.pressed.connect(func(): Sfx.play("rustle", -14.0))
		return
	if not (node is AudioStreamPlayer or node is AudioStreamPlayer3D):
		return
	if node.bus != &"Master":
		return
	var path := str(node.stream.resource_path) if node.stream else ""
	var is_music := false
	for word in MUSIC_WORDS:
		is_music = is_music or path.contains(word)
	var bus := "Music" if is_music else "SFX"
	if AudioServer.get_bus_index(bus) >= 0:
		node.bus = bus


## The shop's felt-piano loop: its starlight version at night (crossfade).
func _day_or_night() -> void:
	var weather := get_tree().get_first_node_in_group("weather")
	var night: bool = weather != null and (int(weather.get("mode")) == 2 or (weather.has_method("is_night_time") and weather.is_night_time()))
	var wanted := SHOP_NIGHT_MUSIC if night else SHOP_MUSIC
	for node in get_tree().get_nodes_in_group("audio_volume"):
		var player = node.get("_music_player")
		if player is AudioStreamPlayer and player.stream and player.stream.resource_path in [SHOP_MUSIC, SHOP_NIGHT_MUSIC] \
				and player.stream.resource_path != wanted and ResourceLoader.exists(wanted):
			var base: float = player.volume_db
			var fade := create_tween()
			fade.tween_property(player, "volume_db", base - 24.0, 2.0)
			fade.tween_callback(func():
				player.stream = load(wanted)
				player.play())
			fade.tween_property(player, "volume_db", base, 2.5)
			return


## A looping music player for a scene of its own (market, forest).
static func play_scene_music(parent: Node, path: String, volume_db := -10.0) -> AudioStreamPlayer:
	apply_saved()
	if not ResourceLoader.exists(path):
		return null
	var player := _loop_player(load(path), volume_db + GameSettings.music_db())
	if AudioServer.get_bus_index("Music") >= 0:
		player.bus = &"Music"
	parent.add_child(player)
	player.volume_db = -40.0
	player.play()
	parent.create_tween().tween_property(player, "volume_db", volume_db + GameSettings.music_db(), 2.5)
	return player


static func _loop_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.finished.connect(player.play)
	return player


## The shop's music player (ambience.gd) gets the celesta loop.
func _swap_shop_music() -> void:
	if not ResourceLoader.exists(SHOP_MUSIC):
		return
	for node in get_tree().get_nodes_in_group("audio_volume"):
		var player = node.get("_music_player")
		if player is AudioStreamPlayer:
			player.stream = load(SHOP_MUSIC)
			player.play()
			return


## The fire crackles in the closed rooms only.
func _update_fire() -> void:
	var closed: bool = room_builder != null and str(room_builder.get("zone_type")) in ["loft", "greenhouse"]
	if closed and not _fire.playing:
		_fire.volume_db = -20.0 + GameSettings.effects_db()
		_fire.play()
	elif not closed and _fire.playing:
		_fire.stop()


# ------------------------------------------------------------------- HUD --

func _add_button() -> void:
	if economy_ui == null or economy_ui.get("top_bar") == null:
		return
	var button := Button.new()
	button.text = tr("Son")
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(func():
		_panel.visible = not _panel.visible
		if _panel.visible:
			_panel.global_position = button.global_position + Vector2(0, button.size.y + 6))
	economy_ui.top_bar.add_child(button)
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.z_index = 30
	_panel.custom_minimum_size = Vector2(240, 0)
	economy_ui.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_mute = CheckButton.new()
	_mute.text = tr("Muet")
	_mute.focus_mode = Control.FOCUS_NONE
	_mute.button_pressed = bool(GameSettings.get_value("muted", false))
	_mute.toggled.connect(func(on: bool):
		GameSettings.set_value("muted", on)
		apply_saved())
	box.add_child(_mute)
	var label := Label.new()
	label.text = tr("Volume général")
	box.add_child(label)
	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 1.0
	_slider.step = 0.05
	_slider.value = float(GameSettings.get_value("master_volume", 1.0))
	_slider.custom_minimum_size = Vector2(200, 24)
	_slider.value_changed.connect(func(value: float):
		GameSettings.set_value("master_volume", value)
		apply_saved())
	box.add_child(_slider)

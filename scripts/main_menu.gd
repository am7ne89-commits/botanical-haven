extends Control
## Start screen: title, soft music, drifting leaves, and the buttons
## Continuer / Nouvelle Pièce / Options / Quitter.

const GAME_SCENE := "res://scenes/main.tscn"

@export var music: AudioStream
@export var leaf_icons: Array[Texture2D] = []

@onready var _continue: Button = %ContinueButton
@onready var _new_room: Button = %NewRoomButton
@onready var _options: Button = %OptionsButton
@onready var _quit: Button = %QuitButton
@onready var _options_panel: Control = %OptionsPanel
@onready var _confirm_panel: Control = %ConfirmPanel
@onready var _music_slider: HSlider = %MusicSlider
@onready var _effects_slider: HSlider = %EffectsSlider
@onready var _fullscreen: CheckButton = %FullscreenCheck
@onready var _leaves: Control = %Leaves

var _player: AudioStreamPlayer
var _leaf_nodes: Array[TextureRect] = []
var _time := 0.0


func _ready() -> void:
	GameSettings.apply_window_mode()
	_continue.disabled = not GameSettings.has_save()
	_continue.pressed.connect(_start_game)
	_new_room.pressed.connect(_on_new_room)
	_options.pressed.connect(func(): _options_panel.visible = not _options_panel.visible)
	_quit.pressed.connect(func(): get_tree().quit())
	%ModeButton.pressed.connect(_toggle_mode)
	_refresh_mode()
	%ConfirmYes.pressed.connect(_start_fresh)
	%ConfirmNo.pressed.connect(func(): _confirm_panel.visible = false)
	%OptionsClose.pressed.connect(func(): _options_panel.visible = false)

	_music_slider.value = GameSettings.music_volume()
	_effects_slider.value = GameSettings.effects_volume()
	_fullscreen.button_pressed = GameSettings.is_fullscreen()
	_music_slider.value_changed.connect(_on_music_changed)
	_effects_slider.value_changed.connect(func(v: float): GameSettings.set_value("effects_volume", v))
	_fullscreen.toggled.connect(_on_fullscreen_toggled)

	_player = AudioStreamPlayer.new()
	_player.stream = music
	_player.volume_db = -40.0
	_player.finished.connect(_player.play)
	add_child(_player)
	if music:
		_player.play()
		create_tween().tween_property(_player, "volume_db", _music_db(), 2.5)

	_spawn_leaves()
	(_continue if not _continue.disabled else _new_room).grab_focus()


func _process(delta: float) -> void:
	_time += delta
	var area := size
	for i in _leaf_nodes.size():
		var leaf := _leaf_nodes[i]
		var speed := 18.0 + (i % 5) * 6.0
		leaf.position.y += speed * delta
		leaf.position.x += sin(_time * 0.6 + i) * 12.0 * delta
		leaf.rotation = sin(_time * 0.8 + i * 1.3) * 0.5
		if leaf.position.y > area.y + 40.0:
			leaf.position = Vector2(randf() * area.x, -60.0)


func _toggle_mode() -> void:
	GameSettings.set_value("game_mode", "sandbox" if GameSettings.game_mode() == "story" else "story")
	_refresh_mode()


func _refresh_mode() -> void:
	var sandbox := GameSettings.game_mode() == "sandbox"
	%ModeButton.text = "Mode : Sandbox Créatif" if sandbox else "Mode : Histoire / Clients"
	%ModeHint.text = "Tout est gratuit, construis librement." if sandbox else "Des visiteurs passent avec des commandes à réaliser."


func _on_new_room() -> void:
	# Starting over erases the saved room, so ask first if there is one.
	if GameSettings.has_save():
		_confirm_panel.visible = true
	else:
		_start_game()


func _start_fresh() -> void:
	GameSettings.delete_save()
	_start_game()


func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_music_changed(value: float) -> void:
	GameSettings.set_value("music_volume", value)
	_player.volume_db = _music_db()


func _on_fullscreen_toggled(on: bool) -> void:
	GameSettings.set_value("fullscreen", on)
	GameSettings.apply_window_mode()


func _music_db() -> float:
	return -12.0 + GameSettings.music_db()


func _spawn_leaves() -> void:
	if leaf_icons.is_empty():
		return
	for i in 14:
		var leaf := TextureRect.new()
		leaf.texture = leaf_icons[i % leaf_icons.size()]
		leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var s := 28.0 + (i % 4) * 10.0
		leaf.size = Vector2(s, s)
		leaf.pivot_offset = leaf.size * 0.5
		leaf.modulate = Color(1, 1, 1, 0.35 + (i % 3) * 0.12)
		leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		leaf.position = Vector2(randf() * 1152.0, randf() * 648.0)
		_leaves.add_child(leaf)
		_leaf_nodes.append(leaf)

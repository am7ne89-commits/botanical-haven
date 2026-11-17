extends Node
## Background lofi music and soft sound effects for room editing.
## All audio is synthesized by tools/generate_audio.py.

@export var controller: Node3D
@export var music: AudioStream
@export var pick_sound: AudioStream
@export var place_sound: AudioStream
@export var move_sound: AudioStream
@export var rotate_sound: AudioStream
@export var remove_sound: AudioStream
## Switching a lamp, screen or the string lights, or changing a painting.
@export var toggle_sound: AudioStream
@export_range(-40.0, 6.0) var music_volume_db := -12.0
@export_range(-40.0, 6.0) var effects_volume_db := -6.0

var _base_music_db := 0.0
var _base_effects_db := 0.0
var _music_player: AudioStreamPlayer
var _effect_players: Array[AudioStreamPlayer] = []
var _next_effect := 0


func _ready() -> void:
	# Player options (main menu, or the Audio section of the ⚙ drawer).
	add_to_group("audio_volume")
	_base_music_db = music_volume_db
	_base_effects_db = effects_volume_db
	music_volume_db += GameSettings.music_db()
	effects_volume_db += GameSettings.effects_db()
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = music
	_music_player.volume_db = -40.0
	_music_player.finished.connect(_music_player.play)
	add_child(_music_player)
	if music:
		_music_player.play()
		# Gentle fade-in rather than starting at full volume.
		create_tween().tween_property(_music_player, "volume_db", music_volume_db, 3.0)

	# A few players so quick successive sounds don't cut each other off.
	for i in 4:
		var player := AudioStreamPlayer.new()
		player.volume_db = effects_volume_db
		add_child(player)
		_effect_players.append(player)

	if controller:
		controller.object_picked.connect(func(_o): _play(pick_sound))
		controller.object_dropped.connect(func(_o): _play(place_sound))
		controller.target_moved.connect(func(_o): _play(move_sound, -8.0))
		controller.object_rotated.connect(func(_o): _play(rotate_sound))
		controller.object_removed.connect(func(_o): _play(remove_sound))
		controller.object_interacted.connect(func(_o): _play(toggle_sound))


func _play(stream: AudioStream, extra_db := 0.0) -> void:
	if stream == null:
		return
	var player := _effect_players[_next_effect]
	_next_effect = (_next_effect + 1) % _effect_players.size()
	player.stream = stream
	player.volume_db = effects_volume_db + extra_db
	# Small pitch variation keeps repeated sounds from feeling mechanical.
	player.pitch_scale = randf_range(0.94, 1.06)
	player.play()


## The volume sliders moved: apply the new music and effects levels.
func refresh_volumes() -> void:
	music_volume_db = _base_music_db + GameSettings.music_db()
	effects_volume_db = _base_effects_db + GameSettings.effects_db()
	_music_player.volume_db = music_volume_db

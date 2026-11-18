extends Node
## Soundscape (autoload): the Cozy Soundscape of the vintage gramophone
## (record_player, model_prop action "gramophone"). A click on it changes
## the shop's music, and each mood nudges the shop a little:
##   rainy_morning    Matin Pluvieux        lofi + soft rain: plants grow x1.1
##   sunny_afternoon  Après-midi Ensoleillé celesta and harp: tips +10 %
##   starry_evening   Veillée Étoilée       chimes: customers wait patiently
##                                          (1 second in 5 spared)
##   silence          Silence               nothing
## Saved in the save file ("soundscape").

const MOODS := ["sunny_afternoon", "rainy_morning", "starry_evening", "silence"]
const INFO := {
	"sunny_afternoon": {"name": "Après-midi Ensoleillé", "music": "res://assets/audio/music_celesta_loop.wav", "layer": "",
		"text": "Les clients se montrent plus généreux : +10 % de pourboires."},
	"rainy_morning": {"name": "Matin Pluvieux", "music": "res://assets/audio/lofi_loop.wav", "layer": "res://assets/audio/rain_loop.wav",
		"text": "Une ambiance douce et humide : les plantes poussent 10 % plus vite."},
	"starry_evening": {"name": "Veillée Étoilée", "music": "res://assets/audio/forest_chimes_loop.wav", "layer": "res://assets/audio/crickets_loop.wav",
		"text": "Une veillée apaisante : les clients patientent plus longtemps."},
	"silence": {"name": "Silence", "music": "", "layer": "", "text": "Le gramophone se repose."},
}

var mood := "sunny_afternoon"
var _layer_player: AudioStreamPlayer
var _applied := ""
var _tick := 0.0


func get_state() -> Dictionary:
	return {"mood": mood}


func set_state(state: Dictionary) -> void:
	var saved := str(state.get("mood", mood))
	if INFO.has(saved):
		mood = saved
	_applied = ""


func label(id := "") -> String:
	return tr(str(INFO.get(id if id != "" else mood, {}).get("name", "")))


func growth_factor() -> float:
	return 1.1 if mood == "rainy_morning" else 1.0


func tip_factor() -> float:
	return 1.1 if mood == "sunny_afternoon" else 1.0


func patience_skip() -> int:
	return 5 if mood == "starry_evening" else 0


## The gramophone was clicked: the next mood.
func next_mood() -> void:
	mood = MOODS[(MOODS.find(mood) + 1) % MOODS.size()]
	_apply()
	var ui := get_tree().current_scene.find_child("EconomyUI", true, false) if get_tree().current_scene else null
	if ui and ui.has_method("show_message"):
		ui.show_message("♪ %s : %s" % [label(), tr(str(INFO[mood].text))])
	var controller := get_tree().get_first_node_in_group("drag_controller")
	if controller:
		controller.layout_changed.emit()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 2.0
	# Keep the shop's music in tune with the mood (rooms and scenes reload
	# their own music: put the mood's back when it changed).
	var player := _music_player()
	if player == null:
		return
	var wanted := str(INFO[mood].music)
	var current := player.stream.resource_path if player.stream else ""
	if (wanted == "" and player.playing) or (wanted != "" and current != wanted) or _applied == "":
		_apply()


func _music_player() -> AudioStreamPlayer:
	var scene := get_tree().current_scene
	if scene == null or scene.find_child("RoomBuilder", true, false) == null:
		return null
	for node in get_tree().get_nodes_in_group("audio_volume"):
		var player = node.get("_music_player")
		if player is AudioStreamPlayer:
			return player
	return null


func _apply() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.find_child("RoomBuilder", true, false) == null:
		return
	_applied = mood + str(scene)
	var info: Dictionary = INFO[mood]
	for node in get_tree().get_nodes_in_group("audio_volume"):
		var player = node.get("_music_player")
		if player is AudioStreamPlayer:
			if str(info.music) == "":
				player.stop()
			elif ResourceLoader.exists(str(info.music)):
				player.stream = load(str(info.music))
				player.play()
			break
	if _layer_player == null:
		_layer_player = AudioStreamPlayer.new()
		_layer_player.bus = "Master"
		_layer_player.finished.connect(_layer_player.play)
		add_child(_layer_player)
	if str(info.layer) != "" and ResourceLoader.exists(str(info.layer)):
		_layer_player.stream = load(str(info.layer))
		_layer_player.volume_db = -22.0 + GameSettings.effects_db()
		_layer_player.play()
	else:
		_layer_player.stop()

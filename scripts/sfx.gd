class_name Sfx
## A light sound-effect player for the UI and small events: a pool of four
## AudioStreamPlayers on the scene tree's root, at the effects volume.
##   Sfx.play("bell")       a creature walks in (enchanted brass bell)
##   Sfx.play("sparkle")    a crystal shimmer (diagnosis, magic)
##   Sfx.play("clink")      glass vials clinking
##   Sfx.play("chord")      a triumphant magical chord (potion succeeded)
##   Sfx.play("glug")       a potion is brewed (procedural bubbling)
##   Sfx.play("coin")       gold coins
##   Sfx.play("parchment")  a contract's parchment unrolls (procedural)
##   Sfx.play("chime")      a happy chime (a healed creature, a new star)
## Tactile foley (tools/generate_cozy_audio.py): "tap" (UI hover, wood),
## "rustle" (UI click, parchment), "water", "snip", "register" (drawer and
## brass coins), "harp_lydian" (spells, hybridization), "truck", "crate".
## On the "SFX" bus (default_bus_layout.tres); every play is pitched
## 0.94-1.06 at random so nothing repeats exactly.
## Any id can be pointed at another file in SOUNDS; a missing file is
## simply silent.

const SOUNDS := {
	"bell": "res://assets/audio/door_chime.wav",
	"glug": "res://assets/audio/potion_glug.wav",
	"coin": "res://assets/audio/coin.wav",
	"register": "res://assets/audio/register_ding.wav",
	"tap": "res://assets/audio/foley_tap.wav",
	"rustle": "res://assets/audio/foley_rustle.wav",
	"water": "res://assets/audio/foley_water.wav",
	"snip": "res://assets/audio/snip.wav",
	"harp_lydian": "res://assets/audio/foley_harp.wav",
	"truck": "res://assets/audio/foley_truck.wav",
	"crate": "res://assets/audio/foley_crate.wav",
	"parchment": "res://assets/audio/parchment.wav",
	"chime": "res://assets/audio/achievement.wav",
	"sparkle": "res://assets/audio/magic_sparkle.wav",
	"harp": "res://assets/audio/harp_bloom.wav",
	"crystal_bell": "res://assets/audio/crystal_bell.wav",
	"bamboo_flute": "res://assets/audio/bamboo_flute.wav",
	"harp_pluck": "res://assets/audio/harp_pluck.wav",
	"clink": "res://assets/audio/vial_clink.wav",
	"chord": "res://assets/audio/success_chord.wav",
	"hoot": "res://assets/audio/owl_hoot.wav",
	"purr": "res://assets/audio/purr.wav",
}
const POOL := 6

static var _players: Array = []
static var _next := 0
static var _streams := {}


static func play(id: String, volume_db := 0.0, pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not SOUNDS.has(id):
		return
	if not _streams.has(id):
		_streams[id] = load(SOUNDS[id]) if ResourceLoader.exists(SOUNDS[id]) else null
	var stream: AudioStream = _streams[id]
	if stream == null:
		return
	_players = _players.filter(func(p): return is_instance_valid(p))
	if _players.size() < POOL:
		var player := AudioStreamPlayer.new()
		player.name = "Sfx%d" % _players.size()
		player.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		tree.root.add_child.call_deferred(player)
		_players.append(player)
	var player: AudioStreamPlayer = _players[_next % _players.size()]
	_next += 1
	player.stream = stream
	player.volume_db = volume_db + GameSettings.effects_db()
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	if player.is_inside_tree():
		player.play()
	else:
		player.play.call_deferred()

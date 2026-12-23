class_name SoundBox
extends Node
## Joue les sons du jeu. La simulation annonce un événement (signal cue),
## cette boîte choisit et joue le son correspondant.

const SOUNDS: Dictionary = {
	&"arrival": preload("res://assets/sounds/arrival.wav"),
	&"bell": preload("res://assets/sounds/bell.wav"),
	&"coin": preload("res://assets/sounds/coin.wav"),
	&"alert": preload("res://assets/sounds/alert.wav"),
	&"done": preload("res://assets/sounds/done.wav"),
	&"plate": preload("res://assets/sounds/plate.wav"),
	&"clean": preload("res://assets/sounds/clean.wav"),
	&"fixed": preload("res://assets/sounds/fixed.wav"),
	&"lost": preload("res://assets/sounds/lost.wav"),
	&"evening": preload("res://assets/sounds/evening.wav"),
	&"buy": preload("res://assets/sounds/buy.wav"),
	&"click": preload("res://assets/sounds/click.wav"),
	&"error": preload("res://assets/sounds/error.wav"),
}
const SETTINGS: String = "user://settings.cfg"
## Le même son ne repart pas avant ce délai : à ×4, tout s'enchaîne vite.
const REPEAT_MS: int = 120

var enabled: bool = true
## Dernier son joué, pour les tests.
var last: StringName = &""
var _players: Dictionary = {}
var _played_at: Dictionary = {}


func _ready() -> void:
	for sound: StringName in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = SOUNDS[sound]
		player.volume_db = 0.0
		add_child(player)
		_players[sound] = player
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		enabled = config.get_value("audio", "enabled", true)


func play(sound: StringName) -> void:
	var now := Time.get_ticks_msec()
	if not enabled or now - int(_played_at.get(sound, -REPEAT_MS)) < REPEAT_MS:
		return
	_played_at[sound] = now
	last = sound
	(_players[sound] as AudioStreamPlayer).play()


func toggle() -> void:
	enabled = not enabled
	if not enabled:
		for player: AudioStreamPlayer in _players.values():
			player.stop()
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("audio", "enabled", enabled)
	config.save(SETTINGS)

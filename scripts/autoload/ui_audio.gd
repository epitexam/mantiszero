extends Node

# Autoload "UIAudio" : retours sonores d'interface sur le bus "UI".
# Aucun asset audio n'est fourni pour l'instant : chaque méthode est un stub
# silencieux qui jouera automatiquement les fichiers déposés dans
# assets/audio/ui/ (mêmes noms que les méthodes).

const UI_BUS := &"UI"
const SFX_DIR := "res://assets/audio/ui/"
const VOICES := 4

var focus_tick: AudioStream
var confirm_clack: AudioStream
var back_thud: AudioStream
var slider_detent: AudioStream
var error_buzz: AudioStream

var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_tick = _load_stream("ui_focus_tick")
	confirm_clack = _load_stream("ui_confirm_clack")
	back_thud = _load_stream("ui_back_thud")
	slider_detent = _load_stream("ui_slider_detent")
	error_buzz = _load_stream("ui_error_buzz")
	for index in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = UI_BUS
		add_child(player)
		_players.append(player)


func play_focus_tick() -> void:
	_play(focus_tick)


func play_confirm_clack() -> void:
	_play(confirm_clack)


func play_back_thud() -> void:
	_play(back_thud)


func play_slider_detent() -> void:
	_play(slider_detent)


func play_error_buzz() -> void:
	_play(error_buzz)


func _load_stream(file_name: String) -> AudioStream:
	var path := SFX_DIR + file_name + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _play(stream: AudioStream) -> void:
	if stream == null or _players.is_empty():
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.play()

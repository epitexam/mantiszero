extends Node

# Autoload "UIAudio" : retours sonores d'interface sur le bus "UI".
# Les OGG du projet remplacent les sons courts générés au démarrage.

const UI_BUS := &"UI"
const SFX_DIR := "res://assets/audio/ui/"
const VOICES := 4
const TICK_INTERVAL_USEC := 25000
const FOCUS_JITTER := 0.02
const DETENT_JITTER := 0.01

var focus_tick: AudioStream
var confirm_clack: AudioStream
var back_thud: AudioStream
var slider_detent: AudioStream
var error_buzz: AudioStream
var pause_clunk: AudioStream
var toast_blip: AudioStream

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_tick_usec := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	focus_tick = _load_stream("ui_focus_tick", 760.0)
	confirm_clack = _load_stream("ui_confirm_clack", 550.0)
	back_thud = _load_stream("ui_back_thud", 300.0)
	slider_detent = _load_stream("ui_slider_detent", 920.0)
	error_buzz = _load_stream("ui_error_buzz", 155.0)
	pause_clunk = _load_stream("ui_pause_clunk", 220.0)
	toast_blip = _load_stream("ui_toast_blip", 900.0)
	for index in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = UI_BUS
		add_child(player)
		_players.append(player)


func play_focus_tick() -> void:
	var now := Time.get_ticks_usec()
	if now - _last_tick_usec < TICK_INTERVAL_USEC:
		return
	_last_tick_usec = now
	_play(focus_tick, FOCUS_JITTER)


func play_confirm_clack() -> void:
	_play(confirm_clack)


func play_back_thud() -> void:
	_play(back_thud)


func play_slider_detent() -> void:
	_play(slider_detent, DETENT_JITTER)


func play_error_buzz() -> void:
	_play(error_buzz)


func play_pause_clunk() -> void:
	_play(pause_clunk)


func play_toast_blip() -> void:
	_play(toast_blip)


func _load_stream(file_name: String, frequency: float) -> AudioStream:
	var path := SFX_DIR + file_name + ".ogg"
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	var click := AudioStreamWAV.new()
	click.mix_rate = 22050
	click.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	var count := roundi(click.mix_rate * (0.08 if frequency < 500 else 0.04))
	if samples.resize(count * 2) != OK:
		return null
	for i in count:
		var t := float(i) / click.mix_rate
		var envelope := minf(t * 500, 1.0) * pow(1.0 - float(i) / count, 3.0)
		samples.encode_s16(i * 2, roundi(3200.0 * envelope * sin(TAU * frequency * t)))
	click.data = samples
	return click


func _play(stream: AudioStream, pitch_jitter := 0.0) -> void:
	if stream == null or _players.is_empty():
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	if DisplayServer.get_name() != "headless":
		player.play()

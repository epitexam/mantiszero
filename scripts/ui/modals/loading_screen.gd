class_name LoadingScreen
extends Control

# Écran de chargement inter-scènes : barre segmentée 10 blocs et chargement
# threadé via ResourceLoader (doc Godot 4.8, Background loading).

signal load_completed(scene: PackedScene)
signal load_failed(message: String)

const SEGMENTS := 10

@onready var _code: Label = %Code
@onready var _title: Label = %Title
@onready var _segments: HBoxContainer = %Segments
@onready var _tip: Label = %Tip

var _path := ""
var _bars: Array[Panel] = []


func _ready() -> void:
	for index in SEGMENTS:
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(0, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.theme_type_variation = &"MeterSegment"
		_segments.add_child(bar)
		_bars.append(bar)
	_tip.text = tr("A perfect parry cancels knockback and refills one dash charge.")
	set_process(false)


func start(path: String, title: String, code := "N05 // SECTOR") -> void:
	_path = path
	_title.text = title
	_code.text = code
	visible = true
	var error := ResourceLoader.load_threaded_request(path)
	if error != OK:
		load_failed.emit("LOAD FAILED: %s" % path)
		return
	_set_progress(0.0)
	set_process(true)


func _process(_delta: float) -> void:
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				_set_progress(float(progress[0]))
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
			load_completed.emit(scene)
		_:
			set_process(false)
			load_failed.emit("LOAD FAILED: %s" % _path)


func _set_progress(value: float) -> void:
	var filled := ceili(clampf(value, 0.0, 1.0) * _bars.size())
	for index in _bars.size():
		_bars[index].theme_type_variation = (
			&"MeterSegmentActive" if index < filled else &"MeterSegment")

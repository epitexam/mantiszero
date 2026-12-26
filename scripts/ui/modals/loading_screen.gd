class_name LoadingScreen
extends Control

# Écran de chargement inter-scènes : barre segmentée 10 blocs et chargement différé.

signal load_completed(scene: PackedScene)
signal load_failed(message: String)

const Signals := preload("res://scripts/components/signal_link.gd")

const SEGMENTS := 10

@onready var _code: Label = %Code
@onready var _title: Label = %Title
@onready var _segments: HBoxContainer = %Segments
@onready var _tip: Label = %Tip

var _path := ""
var _loader := Callable()
var _bars: Array[Panel] = []


func _ready() -> void:
	var _ui_host := UiLayout.mount_surface(self)
	for index in SEGMENTS:
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(0, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.theme_type_variation = &"MeterSegment"
		_segments.add_child(bar)
		_bars.append(bar)
	_tip.text = tr("Dodge just before impact to slow down time.")
	set_process(false)


func start(path: String, title: String, code := "N05 // SECTOR",
		cached: PackedScene = null, loader := Callable()) -> void:
	_path = path
	_loader = loader
	_title.text = title
	_code.text = code
	visible = true
	_set_progress(0.0)
	Signals.attach(get_tree().process_frame, _load_scene.bind(cached), CONNECT_ONE_SHOT)


func _load_scene(cached: PackedScene) -> void:
	# Godot 4.8 peut échouer au premier chargement threadé des scripts de scène.
	# Laisser afficher la modale avant le chargement sur le thread principal.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var scene: PackedScene = cached
	if scene == null:
		if _loader.is_valid():
			var loaded: Variant = _loader.call(_path)
			if loaded is PackedScene:
				scene = loaded
		else:
			scene = load(_path) as PackedScene
	if scene == null:
		load_failed.emit("LOAD FAILED: %s" % _path)
		return
	_set_progress(1.0)
	# Séparer le premier chargement de l'instanciation et afficher les barres.
	if not cached:
		await get_tree().process_frame
	if is_inside_tree():
		load_completed.emit(scene)


func _set_progress(value: float) -> void:
	var filled := ceili(clampf(value, 0.0, 1.0) * _bars.size())
	for index in _bars.size():
		_bars[index].theme_type_variation = (
			&"MeterSegmentActive" if index < filled else &"MeterSegment")

class_name LoadingScreen
extends Control

# Écran de chargement inter-scènes : barre segmentée 10 blocs et chargement différé.

signal load_completed(scene: PackedScene)
signal load_failed(message: String)

const Signals := preload("res://scripts/components/signal_link.gd")

const SEGMENTS := 10

@onready var _safe_margin: MarginContainer = $SafeMargin
@onready var _scroll: ScrollContainer = $SafeMargin/Center/Scroll
@onready var _box: VBoxContainer = $SafeMargin/Center/Scroll/Box
@onready var _code: Label = %Code
@onready var _title: Label = %Title
@onready var _segments: HBoxContainer = %Segments
@onready var _tip: Label = %Tip

var _path := ""
var _loader := Callable()
var _bars: Array[Panel] = []
var _layout_queued := false


func _ready() -> void:
	var host := UiLayout.mount_surface(self)
	for index in SEGMENTS:
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(0, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.theme_type_variation = &"MeterSegment"
		_segments.add_child(bar)
		_bars.append(bar)
	_tip.text = tr("Dodge just before impact to slow down time.")
	Signals.attach(host.layout_changed, _on_ui_layout_changed)
	Signals.attach(_code.minimum_size_changed, _queue_layout)
	Signals.attach(_title.minimum_size_changed, _queue_layout)
	Signals.attach(_tip.minimum_size_changed, _queue_layout)
	Signals.attach(_box.minimum_size_changed, _queue_layout)
	set_process(false)
	_queue_layout()


func start(path: String, title: String, code := "N05 // SECTOR",
		cached: PackedScene = null, loader := Callable()) -> void:
	_path = path
	_loader = loader
	_title.text = title
	_code.text = code
	visible = true
	_set_progress(0.0)
	if is_node_ready():
		_fit_content()
	_queue_layout()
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


func _on_ui_layout_changed(_size: Vector2, _level: StringName,
		_scale: float) -> void:
	_queue_layout()


func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	_fit_content.call_deferred()


func _fit_content() -> void:
	_layout_queued = false
	if not is_node_ready() or not is_inside_tree():
		return
	var tree := get_tree()
	var level := UiLayout.level(tree)
	var available := UiLayout.content_size(tree)
	UiLayout.set_margins(_safe_margin, int(UiLayout.page_margin(tree)))
	var separation := 24 if level == UiLayout.LEVEL_REGULAR else (
		16 if level == UiLayout.LEVEL_COMPACT else 10)
	_box.add_theme_constant_override(&"separation", separation)
	_title.add_theme_font_size_override(&"font_size",
		40 if level == UiLayout.LEVEL_REGULAR else (
			32 if level == UiLayout.LEVEL_COMPACT else 28))
	_scroll.custom_minimum_size.x = minf(640.0, available.x)
	var height := minf(_box.get_combined_minimum_size().y, available.y)
	if not is_equal_approx(_scroll.custom_minimum_size.y, height):
		_scroll.custom_minimum_size.y = height

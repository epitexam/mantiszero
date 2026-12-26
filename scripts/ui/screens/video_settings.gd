extends MenuScreen

# N04 - Paramètres vidéo : résolution, mode d'affichage, limite FPS,
# échelle UI et synchronisation verticale.

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1280, 1024),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const FPS_OPTIONS: Array[int] = [30, 60, 120, 0]
const UI_SCALES: Array[float] = [0.85, 1.0, 1.15, 1.25, 1.5, 2.0]

@onready var _header: MenuHeader = %Header
@onready var _scroll: ScrollContainer = %Scroll
@onready var _body_margin: MarginContainer = $Frame/SafeMargin/Center/Panel/Content/Scroll/BodyMargin
@onready var _resolution: OptionCycler = %Resolution
@onready var _display_mode: SegmentedGroup = %DisplayMode
@onready var _fps_limit: SegmentedGroup = %FpsLimit
@onready var _ui_scale: SegmentedGroup = %UiScale
@onready var _vsync: ToggleRow = %VSync
@onready var _action_bar: MenuActionBar = %ActionBar

var _rows: Array[BoxContainer] = []


func _ready() -> void:
	screen_id = &"N04"
	screen_title = "VIDEO"
	_resolution.accessibility_name = tr("RESOLUTION")
	_display_mode.accessibility_name = tr("DISPLAY MODE")
	_fps_limit.accessibility_name = tr("FPS LIMIT")
	_ui_scale.accessibility_name = tr("UI SCALE")
	Signals.attach(_header.back_pressed, _on_back)
	_resolution.options = _resolution_labels()
	Signals.attach(_resolution.option_changed, _on_resolution_changed)
	Signals.attach(_display_mode.option_selected, SettingsManager.set_window_mode)
	Signals.attach(_fps_limit.option_selected, _on_fps_changed)
	Signals.attach(_ui_scale.option_selected, _on_ui_scale_changed)
	Signals.attach(_vsync.toggled, SettingsManager.set_vsync)
	Signals.attach(_action_bar.secondary_pressed, _on_reset)
	Signals.attach(_action_bar.primary_pressed, _on_apply)
	Signals.attach(SettingsManager.settings_changed, _on_settings_changed)
	register_rows([
		MenuRow.for_composite(_resolution),
		MenuRow.for_composite(_display_mode),
		MenuRow.for_composite(_fps_limit),
		MenuRow.for_composite(_ui_scale),
		MenuRow.for_composite(_vsync),
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	], _header.back_button())
	for control: Control in [_resolution, _display_mode, _fps_limit, _ui_scale]:
		var row := control.get_parent() as BoxContainer
		if row != null:
			_rows.append(row)
	setup_scroll_follow(_scroll)
	_refresh()
	_apply_layout.call_deferred(UiLayout.level(get_tree()))


func _apply_layout(level: StringName) -> void:
	if not is_node_ready():
		return
	var size := UiLayout.logical_size(get_tree())
	UiLayout.set_margins(_body_margin, int(UiLayout.padding_for_size(size)))
	var compact := level != UiLayout.LEVEL_REGULAR
	var separation := 6 if level == UiLayout.LEVEL_TIGHT else (8 if compact else 10)
	for row in _rows:
		UiLayout.configure_box(row, compact, separation)


func _resolution_labels() -> PackedStringArray:
	var labels: Array[String] = []
	for resolution: Vector2i in RESOLUTIONS:
		labels.append("%d × %d" % [resolution.x, resolution.y])
	return PackedStringArray(labels)


func _refresh() -> void:
	var resolution_index := RESOLUTIONS.find(SettingsManager.resolution)
	_resolution.select(0 if resolution_index < 0 else resolution_index, false)
	_display_mode.select(SettingsManager.window_mode, false)
	var fps_index := FPS_OPTIONS.find(SettingsManager.fps_limit)
	_fps_limit.select(0 if fps_index < 0 else fps_index, false)
	var scale_index := 0
	for index in UI_SCALES.size():
		if absf(UI_SCALES[index] - SettingsManager.ui_scale) < 0.03:
			scale_index = index
	_ui_scale.select(scale_index, false)
	_vsync.set_on(SettingsManager.vsync, false)


func _on_settings_changed(_section: StringName) -> void:
	_refresh()


func _on_resolution_changed(index: int) -> void:
	if index >= 0 and index < RESOLUTIONS.size():
		SettingsManager.set_resolution(RESOLUTIONS[index])


func _on_fps_changed(index: int) -> void:
	if index >= 0 and index < FPS_OPTIONS.size():
		SettingsManager.set_fps_limit(FPS_OPTIONS[index])


func _on_ui_scale_changed(index: int) -> void:
	if index >= 0 and index < UI_SCALES.size():
		SettingsManager.set_ui_scale(UI_SCALES[index])


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_reset() -> void:
	request_action(MenuActions.SETTINGS_RESET)


func _on_apply() -> void:
	request_action(MenuActions.SETTINGS_APPLY)

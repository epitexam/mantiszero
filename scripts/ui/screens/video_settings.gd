extends MenuScreen

# N04 - Paramètres vidéo : résolution, mode d'affichage, limite FPS,
# échelle UI et synchronisation verticale.
# Contenu sous MenuFrame : résolution via _frame.content().

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1280, 1024),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const FPS_OPTIONS: Array[int] = [30, 60, 120, 0]
const UI_SCALES: Array[float] = [0.85, 1.0, 1.15, 1.25]

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _scroll: ScrollContainer = _frame.content().get_node("Scroll") as ScrollContainer
@onready var _resolution: OptionCycler = _frame.content().get_node("Scroll/BodyMargin/Body/OutputRows/ResolutionRow/Resolution") as OptionCycler
@onready var _display_mode: SegmentedGroup = _frame.content().get_node("Scroll/BodyMargin/Body/OutputRows/DisplayModeRow/DisplayMode") as SegmentedGroup
@onready var _fps_limit: SegmentedGroup = _frame.content().get_node("Scroll/BodyMargin/Body/OutputRows/FpsRow/FpsLimit") as SegmentedGroup
@onready var _ui_scale: SegmentedGroup = _frame.content().get_node("Scroll/BodyMargin/Body/QualityRows/UiScaleRow/UiScale") as SegmentedGroup
@onready var _vsync: ToggleRow = _frame.content().get_node("Scroll/BodyMargin/Body/SignalRows/VSync") as ToggleRow
@onready var _action_bar: MenuActionBar = _frame.content().get_node("ActionBar") as MenuActionBar


func _ready() -> void:
	screen_id = &"N04"
	screen_title = "VIDEO"
	_header.back_pressed.connect(_on_back)
	_resolution.options = _resolution_labels()
	_resolution.option_changed.connect(_on_resolution_changed)
	_display_mode.option_selected.connect(SettingsManager.set_window_mode)
	_fps_limit.option_selected.connect(_on_fps_changed)
	_ui_scale.option_selected.connect(_on_ui_scale_changed)
	_vsync.toggled.connect(SettingsManager.set_vsync)
	_action_bar.secondary_pressed.connect(_on_reset)
	_action_bar.primary_pressed.connect(_on_apply)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	register_rows([
		MenuRow.for_composite(_resolution),
		MenuRow.for_composite(_display_mode),
		MenuRow.for_composite(_fps_limit),
		MenuRow.for_composite(_ui_scale),
		MenuRow.for_composite(_vsync),
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	])
	setup_scroll_follow(_scroll)
	_refresh()


func _resolution_labels() -> PackedStringArray:
	var labels := PackedStringArray()
	for size in RESOLUTIONS:
		labels.append("%d × %d" % [size.x, size.y])
	return labels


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

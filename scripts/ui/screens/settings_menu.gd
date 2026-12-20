extends MenuScreen

# N03 - Paramètres généraux. Les réglages s'appliquent immédiatement,
# la persistance se fait via APPLY (action traitée par l'UIRouter).
# Contenu sous MenuFrame : résolution via _frame.content().

@onready var _frame: MenuFrame = $Frame
@onready var _header: MenuHeader = _frame.content().get_node("Header") as MenuHeader
@onready var _scroll: ScrollContainer = _frame.content().get_node("Scroll") as ScrollContainer
@onready var _master: BrutalMeter = _frame.content().get_node("Scroll/BodyMargin/Body/AudioRows/MasterRow/MasterMeter") as BrutalMeter
@onready var _music: BrutalMeter = _frame.content().get_node("Scroll/BodyMargin/Body/AudioRows/MusicRow/MusicMeter") as BrutalMeter
@onready var _sfx: BrutalMeter = _frame.content().get_node("Scroll/BodyMargin/Body/AudioRows/SfxRow/SfxMeter") as BrutalMeter
@onready var _camera: BrutalMeter = _frame.content().get_node("Scroll/BodyMargin/Body/GameRows/CameraRow/CameraMeter") as BrutalMeter
@onready var _language: OptionCycler = _frame.content().get_node("Scroll/BodyMargin/Body/GameRows/LanguageRow/Language") as OptionCycler
@onready var _fullscreen: ToggleRow = _frame.content().get_node("Scroll/BodyMargin/Body/DisplayRows/Fullscreen") as ToggleRow
@onready var _vsync: ToggleRow = _frame.content().get_node("Scroll/BodyMargin/Body/DisplayRows/VSync") as ToggleRow
@onready var _show_fps: ToggleRow = _frame.content().get_node("Scroll/BodyMargin/Body/DisplayRows/ShowFps") as ToggleRow
@onready var _show_damage: ToggleRow = _frame.content().get_node("Scroll/BodyMargin/Body/GameRows/ShowDamage") as ToggleRow
@onready var _video_button: MenuRowButton = _frame.content().get_node("Scroll/BodyMargin/Body/NavRows/VideoButton") as MenuRowButton
@onready var _controls_button: MenuRowButton = _frame.content().get_node("Scroll/BodyMargin/Body/NavRows/ControlsButton") as MenuRowButton
@onready var _menu_controls_button: MenuRowButton = _frame.content().get_node("Scroll/BodyMargin/Body/NavRows/MenuControlsButton") as MenuRowButton
@onready var _action_bar: MenuActionBar = _frame.content().get_node("ActionBar") as MenuActionBar


func _ready() -> void:
	screen_id = &"N03"
	screen_title = "SETTINGS"
	_header.back_pressed.connect(_on_back)
	_master.value_changed.connect(_on_master_changed)
	_music.value_changed.connect(_on_music_changed)
	_sfx.value_changed.connect(_on_sfx_changed)
	_camera.value_changed.connect(SettingsManager.set_camera_impact)
	_language.options = PackedStringArray(["ENGLISH", "FRANÇAIS"])
	_language.option_changed.connect(_on_language_changed)
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	_vsync.toggled.connect(SettingsManager.set_vsync)
	_show_fps.toggled.connect(SettingsManager.set_show_fps)
	_show_damage.toggled.connect(SettingsManager.set_show_damage)
	_video_button.pressed.connect(_on_video_pressed)
	_controls_button.pressed.connect(_on_controls_pressed)
	_menu_controls_button.pressed.connect(_on_menu_controls_pressed)
	_action_bar.secondary_pressed.connect(_on_reset)
	_action_bar.primary_pressed.connect(_on_apply)
	SettingsManager.settings_changed.connect(_on_settings_changed)
	register_rows([
		MenuRow.for_composite(_master),
		MenuRow.for_composite(_music),
		MenuRow.for_composite(_sfx),
		MenuRow.for_composite(_fullscreen),
		MenuRow.for_composite(_vsync),
		MenuRow.for_composite(_show_fps),
		MenuRow.for_composite(_camera),
		MenuRow.for_composite(_language),
		MenuRow.for_composite(_show_damage),
		MenuRow.for_button(_video_button),
		MenuRow.for_button(_controls_button),
		MenuRow.for_button(_menu_controls_button),
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	])
	setup_scroll_follow(_scroll)
	_refresh()


func focus_first() -> void:
	_master.grab_focus()


func _refresh() -> void:
	_master.set_value(roundi(SettingsManager.master_volume * 10.0), false)
	_music.set_value(roundi(SettingsManager.music_volume * 10.0), false)
	_sfx.set_value(roundi(SettingsManager.sfx_volume * 10.0), false)
	_camera.set_value(SettingsManager.camera_impact, false)
	_language.select(1 if SettingsManager.language == "fr" else 0, false)
	_fullscreen.set_on(SettingsManager.window_mode == SettingsManager.WINDOW_MODE_FULLSCREEN, false)
	_vsync.set_on(SettingsManager.vsync, false)
	_show_fps.set_on(SettingsManager.show_fps, false)
	_show_damage.set_on(SettingsManager.show_damage, false)


func _on_settings_changed(_section: StringName) -> void:
	_refresh()


func _on_master_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"Master", value / 10.0)


func _on_music_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"Music", value / 10.0)


func _on_sfx_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"SFX", value / 10.0)


func _on_fullscreen_toggled(on: bool) -> void:
	SettingsManager.set_window_mode(
		SettingsManager.WINDOW_MODE_FULLSCREEN if on else SettingsManager.WINDOW_MODE_WINDOWED)


func _on_language_changed(index: int) -> void:
	SettingsManager.set_language("fr" if index == 1 else "en")


func _on_back() -> void:
	request_action(MenuActions.BACK)


func _on_video_pressed() -> void:
	request_action(MenuActions.VIDEO)


func _on_controls_pressed() -> void:
	request_action(MenuActions.KEYBINDS)


func _on_menu_controls_pressed() -> void:
	request_action(MenuActions.MENU_CONTROLS)


func _on_reset() -> void:
	request_action(MenuActions.SETTINGS_RESET)


func _on_apply() -> void:
	request_action(MenuActions.SETTINGS_APPLY)

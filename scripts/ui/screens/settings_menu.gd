extends MenuScreen

# N03 - Paramètres généraux. Les réglages sont appliqués et enregistrés
# immédiatement ; RESET demande confirmation avant de rétablir les défauts.

const UI_SCALES: Array[float] = [1.0, 1.15, 1.25, 1.5, 2.0]

@onready var _header: MenuHeader = %Header
@onready var _scroll: ScrollContainer = %Scroll
@onready var _body_margin: MarginContainer = $Frame/SafeMargin/Center/Panel/Content/Scroll/BodyMargin
@onready var _master: BrutalMeter = %MasterMeter
@onready var _music: BrutalMeter = %MusicMeter
@onready var _sfx: BrutalMeter = %SfxMeter
@onready var _camera: BrutalMeter = %CameraMeter
@onready var _language: OptionCycler = %Language
@onready var _ui_scale: SegmentedGroup = %UiScale
@onready var _show_fps: ToggleRow = %ShowFps
@onready var _reduced_motion: ToggleRow = %ReducedMotion
@onready var _show_damage: ToggleRow = %ShowDamage
@onready var _menu_looping: ToggleRow = %MenuLooping
@onready var _flash_effects: ToggleRow = %FlashEffects
@onready var _video_button: MenuRowButton = %VideoButton
@onready var _controls_button: MenuRowButton = %ControlsButton
@onready var _menu_controls_button: MenuRowButton = %MenuControlsButton
@onready var _action_bar: MenuActionBar = %ActionBar

var _rows: Array[BoxContainer] = []


func _ready() -> void:
	screen_id = &"N03"
	screen_title = "SETTINGS"
	_master.accessibility_name = tr("MASTER VOLUME")
	_music.accessibility_name = tr("MUSIC VOLUME")
	_sfx.accessibility_name = tr("SFX VOLUME")
	_camera.accessibility_name = tr("CAMERA IMPACT")
	_language.accessibility_name = tr("LANGUAGE")
	_ui_scale.accessibility_name = tr("UI SCALE")
	Signals.attach(_header.back_pressed, _on_back)
	Signals.attach(_master.value_changed, _on_master_changed)
	Signals.attach(_music.value_changed, _on_music_changed)
	Signals.attach(_sfx.value_changed, _on_sfx_changed)
	Signals.attach(_camera.value_changed, SettingsManager.set_camera_impact)
	_language.options = PackedStringArray(["ENGLISH", "FRANÇAIS"])
	Signals.attach(_language.option_changed, _on_language_changed)
	Signals.attach(_ui_scale.option_selected, _on_ui_scale_changed)
	Signals.attach(_show_fps.toggled, SettingsManager.set_show_fps)
	Signals.attach(_reduced_motion.toggled, SettingsManager.set_reduced_motion)
	Signals.attach(_show_damage.toggled, SettingsManager.set_show_damage)
	Signals.attach(_menu_looping.toggled, _on_focus_loops_toggled)
	Signals.attach(_flash_effects.toggled, SettingsManager.set_flash_effects)
	Signals.attach(_video_button.pressed, _on_video_pressed)
	Signals.attach(_controls_button.pressed, _on_controls_pressed)
	Signals.attach(_menu_controls_button.pressed, _on_menu_controls_pressed)
	Signals.attach(_action_bar.secondary_pressed, _on_reset)
	Signals.attach(_action_bar.primary_pressed, _on_back)
	Signals.attach(SettingsManager.settings_changed, _on_settings_changed)
	register_rows([
		MenuRow.for_composite(_master),
		MenuRow.for_composite(_music),
		MenuRow.for_composite(_sfx),
		MenuRow.for_composite(_language),
		MenuRow.for_composite(_ui_scale),
		MenuRow.for_composite(_camera),
		MenuRow.for_composite(_show_fps),
		MenuRow.for_composite(_reduced_motion),
		MenuRow.for_composite(_flash_effects),
		MenuRow.for_composite(_show_damage),
		MenuRow.for_composite(_menu_looping),
		MenuRow.for_button(_video_button),
		MenuRow.for_button(_controls_button),
		MenuRow.for_button(_menu_controls_button),
		MenuRow.for_button(_action_bar.secondary_button()),
		MenuRow.for_button(_action_bar.primary_button()),
	], _header.back_button())
	for control: Control in [_master, _music, _sfx, _language, _ui_scale, _camera]:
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
	var separation := 6 if level == UiLayout.LEVEL_TIGHT else (8 if compact else 16)
	for row in _rows:
		UiLayout.configure_box(row, compact, separation)


func focus_first() -> void:
	_master.grab_focus()


func _refresh() -> void:
	_master.set_value(roundi(SettingsManager.master_volume * 10.0), false)
	_music.set_value(roundi(SettingsManager.music_volume * 10.0), false)
	_sfx.set_value(roundi(SettingsManager.sfx_volume * 10.0), false)
	_camera.set_value(SettingsManager.camera_impact, false)
	_language.select(1 if SettingsManager.language == "fr" else 0, false)
	var scale_index := 0
	var best_delta := INF
	for index in UI_SCALES.size():
		var delta := absf(UI_SCALES[index] - SettingsManager.ui_scale)
		if delta < best_delta:
			best_delta = delta
			scale_index = index
	_ui_scale.select(scale_index, false)
	_show_fps.set_on(SettingsManager.show_fps, false)
	_reduced_motion.set_on(SettingsManager.reduced_motion, false)
	_show_damage.set_on(SettingsManager.show_damage, false)
	_menu_looping.set_on(SettingsManager.focus_loops, false)
	_flash_effects.set_on(SettingsManager.flash_effects, false)


func _on_settings_changed(_section: StringName) -> void:
	_refresh()


func _on_master_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"Master", value / 10.0)


func _on_music_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"Music", value / 10.0)


func _on_sfx_changed(value: int) -> void:
	SettingsManager.set_audio_volume(&"SFX", value / 10.0)


func _on_language_changed(index: int) -> void:
	SettingsManager.set_language("fr" if index == 1 else "en")


func _on_ui_scale_changed(index: int) -> void:
	if index >= 0 and index < UI_SCALES.size():
		SettingsManager.set_ui_scale(UI_SCALES[index])


func _on_focus_loops_toggled(enabled: bool) -> void:
	SettingsManager.set_focus_loops(enabled)
	refresh_rows()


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

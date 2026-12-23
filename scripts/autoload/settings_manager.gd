extends Node

# Autoload "SettingsManager" : réglages persistants (user://settings.cfg) et
# application aux sous-systèmes (buses audio, affichage, accessibilité, inputs).
# L'InputMap modifié à l'exécution n'est jamais sauvegardé par le moteur
# (doc Godot 4.8, Using InputEvent) : ce manager persiste donc explicitement
# les overrides d'entrées dans la section [input] du ConfigFile.

signal settings_changed(section: StringName)

const SETTINGS_PATH := "user://settings.cfg"

const WINDOW_MODE_WINDOWED := 0
const WINDOW_MODE_BORDERLESS := 1
const WINDOW_MODE_FULLSCREEN := 2

var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 0.8
var ui_volume := 0.8
var window_mode := WINDOW_MODE_WINDOWED
var resolution := Vector2i(1280, 720)
var vsync := true
var fps_limit := 60
var ui_scale := 1.0
var camera_impact := 3
var reduced_motion := false
var flash_effects := true
var focus_loops := true
var show_fps := false
var show_damage := true
var language := "en"

var _defaults: Dictionary[StringName, Array] = {}
var _config := ConfigFile.new()
var _needs_save := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_input_overrides()
	_apply_all()
	if _needs_save:
		_needs_save = save_settings() != OK
		if _needs_save:
			push_warning("Impossible d’enregistrer la migration des paramètres")


# --- Chargement / sauvegarde ---

func load_settings(path := SETTINGS_PATH) -> void:
	_config = ConfigFile.new()
	if _config.load(path) != OK:
		_config.clear()

	master_volume = clampf(_number("audio", "master", 1.0), 0.0, 1.0)
	music_volume = clampf(_number("audio", "music", 0.8), 0.0, 1.0)
	sfx_volume = clampf(_number("audio", "sfx", 0.8), 0.0, 1.0)
	ui_volume = clampf(_number("audio", "ui", 0.8), 0.0, 1.0)

	window_mode = clampi(int(_number("video", "window_mode", 0)), 0, 2)
	var stored_resolution: Variant = _config.get_value("video", "resolution", Vector2i(1280, 720))
	resolution = Vector2i(1280, 720)
	if stored_resolution is Vector2i and stored_resolution.x >= 640 and stored_resolution.y >= 360:
		resolution = stored_resolution
	vsync = _toggle("video", "vsync", true)
	fps_limit = clampi(int(_number("video", "fps_limit", 60)), 0, 360)
	ui_scale = clampf(_number("video", "ui_scale", 1.0), 0.85, 2.0)

	camera_impact = clampi(int(_number("game", "camera_impact", 3)), 0, 4)
	reduced_motion = _toggle("accessibility", "reduced_motion", false)
	flash_effects = _toggle("accessibility", "flash_effects", true)
	focus_loops = _toggle("accessibility", "focus_loops", true)
	show_fps = _toggle("accessibility", "show_fps", false)
	show_damage = _toggle("accessibility", "show_damage", true)
	language = str(_config.get_value("game", "language", "en"))
	if language not in ["en", "fr"]:
		language = "en"

	# Migration de l'ancien schéma [display] vers [video].
	if not _config.has_section_key("video", "window_mode") and _config.has_section_key("display", "fullscreen"):
		var legacy_fullscreen: Variant = _config.get_value("display", "fullscreen", null)
		if legacy_fullscreen is bool:
			window_mode = (
				WINDOW_MODE_FULLSCREEN if legacy_fullscreen
				else WINDOW_MODE_WINDOWED)
	if not _config.has_section_key("video", "vsync") and _config.has_section_key("display", "vsync"):
		var legacy_vsync: Variant = _config.get_value("display", "vsync", null)
		if legacy_vsync is bool:
			vsync = legacy_vsync
	# L'ancien schéma est réécrit au prochain boot dans le nouveau format.
	_needs_save = _config.has_section("display")


func _number(section: String, key: String, fallback: float) -> float:
	var value: Variant = _config.get_value(section, key, fallback)
	if value is int or value is float:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


func _toggle(section: String, key: String, fallback: bool) -> bool:
	var value: Variant = _config.get_value(section, key, fallback)
	return value if value is bool else fallback


func save_settings(path := SETTINGS_PATH) -> Error:
	_store_all()
	return _config.save(path)


func _store_all() -> void:
	if _config.has_section("display"):
		_config.erase_section("display")
	_config.set_value("audio", "master", master_volume)
	_config.set_value("audio", "music", music_volume)
	_config.set_value("audio", "sfx", sfx_volume)
	_config.set_value("audio", "ui", ui_volume)
	_config.set_value("video", "window_mode", window_mode)
	_config.set_value("video", "resolution", resolution)
	_config.set_value("video", "vsync", vsync)
	_config.set_value("video", "fps_limit", fps_limit)
	_config.set_value("video", "ui_scale", ui_scale)
	_config.set_value("game", "camera_impact", camera_impact)
	_config.set_value("game", "language", language)
	_config.set_value("accessibility", "reduced_motion", reduced_motion)
	_config.set_value("accessibility", "flash_effects", flash_effects)
	_config.set_value("accessibility", "focus_loops", focus_loops)
	_config.set_value("accessibility", "show_fps", show_fps)
	_config.set_value("accessibility", "show_damage", show_damage)


func reset_to_defaults() -> void:
	master_volume = 1.0
	music_volume = 0.8
	sfx_volume = 0.8
	ui_volume = 0.8
	window_mode = WINDOW_MODE_WINDOWED
	resolution = Vector2i(1280, 720)
	vsync = true
	fps_limit = 60
	ui_scale = 1.0
	camera_impact = 3
	reduced_motion = false
	flash_effects = true
	focus_loops = true
	show_fps = false
	show_damage = true
	language = "en"
	_apply_all()
	settings_changed.emit(&"all")


# --- Mutateurs typés ---

func set_audio_volume(bus_name: StringName, value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match bus_name:
		&"Master": master_volume = clamped
		&"Music": music_volume = clamped
		&"SFX": sfx_volume = clamped
		&"UI": ui_volume = clamped
		_: return
	_changed(&"audio")


func set_window_mode(mode: int) -> void:
	window_mode = clampi(mode, 0, 2)
	_changed(&"video")


func set_resolution(size: Vector2i) -> void:
	resolution = size
	_changed(&"video")


func set_vsync(enabled: bool) -> void:
	vsync = enabled
	_changed(&"video")


func set_fps_limit(limit: int) -> void:
	fps_limit = clampi(limit, 0, 360)
	_changed(&"video")


func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.85, 2.0)
	_changed(&"video")


func set_camera_impact(value: int) -> void:
	camera_impact = clampi(value, 0, 4)
	_changed(&"game")


func set_language(code: String) -> void:
	language = code if code in ["en", "fr"] else "en"
	TranslationServer.set_locale(language)
	_changed(&"game")


func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	_changed(&"accessibility")


func set_flash_effects(enabled: bool) -> void:
	flash_effects = enabled
	_changed(&"accessibility")


func set_focus_loops(enabled: bool) -> void:
	focus_loops = enabled
	_changed(&"accessibility")


func set_show_damage(enabled: bool) -> void:
	show_damage = enabled
	_changed(&"accessibility")


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	_changed(&"accessibility")


func _changed(section: StringName) -> void:
	match section:
		&"audio":
			_apply_audio()
		&"video":
			_apply_video()
	settings_changed.emit(section)


# --- Application ---

func _apply_all() -> void:
	TranslationServer.set_locale(language)
	_apply_audio()
	_apply_video()


func _apply_audio() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"UI", ui_volume)


func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, value <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))


func _apply_video() -> void:
	match window_mode:
		WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		WINDOW_MODE_BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	if DisplayServer.get_name() != "headless":
		get_window().size = resolution
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_limit
	get_tree().root.content_scale_factor = ui_scale


# --- Inputs ---

func apply_input_overrides() -> void:
	InputMap.load_from_project_settings()
	MenuInput.ensure_defaults()
	for action: StringName in InputBindingRegistry.REMAPPABLE_ACTIONS:
		_defaults[action] = InputMap.action_get_events(action)
		if not _config.has_section_key("input", action):
			continue
		var stored: Variant = _config.get_value("input", action)
		if not stored is Array:
			continue
		var events: Array[InputEvent] = []
		for event: Variant in stored:
			if not _valid_event(event):
				events.clear()
				break
			events.append(event)
		if not events.is_empty():
			InputBindingRegistry.apply_events(action, events)
	MenuInput.ensure_defaults()


func _valid_event(event: Variant) -> bool:
	if event is InputEventKey:
		return event.keycode != 0 or event.physical_keycode != 0
	if event is InputEventJoypadButton:
		return event.button_index >= 0 and event.button_index < JOY_BUTTON_MAX
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return motion.axis >= 0 and motion.axis < JOY_AXIS_MAX and absf(motion.axis_value) > 0.0
	return event is InputEventMouseButton and event.button_index > 0


func reset_bindings(actions: Array[StringName]) -> void:
	for action in actions:
		if _defaults.has(action):
			InputBindingRegistry.apply_events(action, _defaults[action])


func save_input_overrides(actions: Array[StringName] = InputBindingRegistry.REMAPPABLE_ACTIONS, path := SETTINGS_PATH) -> Error:
	var previous := _config
	var next := ConfigFile.new()
	if next.parse(previous.encode_to_text()) != OK:
		return ERR_INVALID_DATA
	for action: StringName in actions:
		if action in InputBindingRegistry.REMAPPABLE_ACTIONS:
			next.set_value("input", action, InputMap.action_get_events(action))
	_config = next
	var result := save_settings(path)
	if result != OK:
		_config = previous
	else:
		settings_changed.emit(&"input")
	return result

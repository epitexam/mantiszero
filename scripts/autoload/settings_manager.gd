extends Node

# Autoload "SettingsManager" : façade des réglages persistants (user://settings.cfg).
# Le schéma (SettingsSchema), la persistance atomique (SettingsStore) et
# l'application aux sous-systèmes (SettingsApplier) sont séparés.
# L'InputMap modifié à l'exécution n'est jamais sauvegardé par le moteur
# (doc Godot 4.8, Using InputEvent) : ce manager persiste donc explicitement
# les overrides d'entrées dans la section [input] du ConfigFile.

signal settings_changed(section: StringName)

const SETTINGS_PATH := "user://settings.cfg"

const WINDOW_MODE_WINDOWED := SettingsSchema.WINDOW_MODE_WINDOWED
const WINDOW_MODE_BORDERLESS := SettingsSchema.WINDOW_MODE_BORDERLESS
const WINDOW_MODE_FULLSCREEN := SettingsSchema.WINDOW_MODE_FULLSCREEN

var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 0.8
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
	var store := SettingsStore.new()
	store.load_file(path)
	_config = store.config
	_needs_save = store.migrated
	_apply_values(SettingsSchema.read(_config))


func _apply_values(values: Dictionary[StringName, Variant]) -> void:
	master_volume = _to_float(values[&"master_volume"])
	music_volume = _to_float(values[&"music_volume"])
	sfx_volume = _to_float(values[&"sfx_volume"])
	window_mode = _to_int(values[&"window_mode"])
	resolution = _to_vector(values[&"resolution"])
	vsync = _to_bool(values[&"vsync"])
	fps_limit = _to_int(values[&"fps_limit"])
	ui_scale = _to_float(values[&"ui_scale"])
	camera_impact = _to_int(values[&"camera_impact"])
	reduced_motion = _to_bool(values[&"reduced_motion"])
	flash_effects = _to_bool(values[&"flash_effects"])
	focus_loops = _to_bool(values[&"focus_loops"])
	show_fps = _to_bool(values[&"show_fps"])
	show_damage = _to_bool(values[&"show_damage"])
	language = str(values[&"language"])


func _to_float(value: Variant) -> float:
	if value is float:
		var number: float = value
		return number
	if value is int:
		var whole: int = value
		return float(whole)
	return 0.0


func _to_int(value: Variant) -> int:
	if value is int:
		var whole: int = value
		return whole
	if value is float:
		var number: float = value
		return int(number)
	return 0


func _to_bool(value: Variant) -> bool:
	if value is bool:
		var flag: bool = value
		return flag
	return false


func _to_vector(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	return SettingsSchema.RESOLUTION_DEFAULT


func save_settings(path := SETTINGS_PATH) -> Error:
	_store_all()
	return SettingsStore.write(path, _config)


func _store_all() -> void:
	if _config.has_section("display"):
		_config.erase_section("display")
	for entry: Dictionary in SettingsSchema.DEFINITIONS:
		var section := str(entry["section"])
		var key := str(entry["key"])
		var field := StringName(str(entry["field"]))
		var value: Variant = get(field)
		_config.set_value(section, key, value)


func reset_to_defaults() -> void:
	_apply_values(SettingsSchema.defaults())
	_apply_all()
	_persist()
	settings_changed.emit(&"all")


# --- Mutateurs typés ---

func set_audio_volume(bus_name: StringName, value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match bus_name:
		&"Master": master_volume = clamped
		&"Music": music_volume = clamped
		&"SFX": sfx_volume = clamped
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
	ui_scale = clampf(value, SettingsSchema.UI_SCALE_MIN, SettingsSchema.UI_SCALE_MAX)
	_changed(&"video")


func set_camera_impact(value: int) -> void:
	camera_impact = clampi(value, 0, 4)
	_changed(&"game")


func set_language(code: String) -> void:
	language = code if code in SettingsSchema.LANGUAGES else SettingsSchema.LANGUAGE_DEFAULT
	SettingsApplier.apply_locale(language)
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
	_persist()
	settings_changed.emit(section)


func _persist() -> void:
	var error := save_settings()
	if error != OK:
		push_warning("Impossible d’enregistrer les paramètres : %s" % error_string(error))


# --- Application ---

func _apply_all() -> void:
	SettingsApplier.apply_locale(language)
	_apply_audio()
	_apply_video()


func _apply_audio() -> void:
	SettingsApplier.apply_audio(master_volume, music_volume, sfx_volume)


func _apply_video() -> void:
	SettingsApplier.apply_video(self, window_mode, resolution, vsync, fps_limit, ui_scale)


# --- Inputs ---

func apply_input_overrides() -> void:
	SettingsApplier.apply_input_overrides(_config, _defaults)


func reset_bindings(actions: Array[StringName]) -> void:
	SettingsApplier.reset_bindings(actions, _defaults)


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

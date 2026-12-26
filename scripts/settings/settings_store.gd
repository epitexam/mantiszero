class_name SettingsStore
extends RefCounted

# Lecture, migration [display] -> [video] et écriture atomique avec secours
# .bak des réglages.

var config := ConfigFile.new()
var migrated := false


func load_file(path: String) -> void:
	config = ConfigFile.new()
	migrated = false
	if not _looks_valid(path) or config.load(path) != OK:
		config.clear()
		return
	if config.has_section("display"):
		_migrate_legacy()
		migrated = true
	_migrate_ui_scale()


# Rejette un fichier tronqué ou mal formé avant ConfigFile.load, qui
# journaliserait une erreur moteur sur une entrée utilisateur corrompue.
static func _looks_valid(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return false
	var depth := 0
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";") or line.begins_with("#"):
			continue
		var is_section := line.begins_with("[") and line.ends_with("]")
		if line.begins_with("[") and not is_section:
			return false
		if depth == 0 and not is_section:
			if not line.contains("=") or line.ends_with("="):
				return false
		depth += line.count("[") - line.count("]")
		depth += line.count("(") - line.count(")")
		depth += line.count("{") - line.count("}")
		if depth < 0:
			return false
	return depth == 0


func _migrate_ui_scale() -> void:
	if not config.has_section_key("video", "ui_scale"):
		return
	var raw: Variant = config.get_value("video", "ui_scale", null)
	var value := 0.0
	if raw is float:
		var number: float = raw
		value = number
	elif raw is int:
		var whole: int = raw
		value = float(whole)
	else:
		return
	if value < SettingsSchema.UI_SCALE_MIN:
		config.set_value("video", "ui_scale", SettingsSchema.UI_SCALE_MIN)
		migrated = true


func _migrate_legacy() -> void:
	if not config.has_section_key("video", "window_mode") \
			and config.has_section_key("display", "fullscreen"):
		var fullscreen: Variant = config.get_value("display", "fullscreen", null)
		if fullscreen is bool:
			config.set_value("video", "window_mode",
				SettingsSchema.WINDOW_MODE_FULLSCREEN if fullscreen
				else SettingsSchema.WINDOW_MODE_WINDOWED)
	if not config.has_section_key("video", "vsync") \
			and config.has_section_key("display", "vsync"):
		var legacy_vsync: Variant = config.get_value("display", "vsync", null)
		if legacy_vsync is bool:
			config.set_value("video", "vsync", legacy_vsync)
	config.erase_section("display")


static func write(path: String, data: ConfigFile) -> Error:
	var temp := path + ".tmp"
	var error := data.save(temp)
	if error != OK:
		_discard(temp)
		return error
	var check := ConfigFile.new()
	if check.load(temp) != OK:
		_discard(temp)
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path):
		var backup := path + ".bak"
		var pending_backup := backup + ".tmp"
		if DirAccess.copy_absolute(path, pending_backup) != OK:
			_discard(temp)
			return ERR_FILE_CANT_WRITE
		if DirAccess.rename_absolute(pending_backup, backup) != OK:
			_discard(temp)
			_discard(pending_backup)
			return ERR_FILE_CANT_WRITE
	if DirAccess.rename_absolute(temp, path) != OK:
		_discard(temp)
		return ERR_FILE_CANT_WRITE
	return OK


static func _discard(path: String) -> void:
	if FileAccess.file_exists(path):
		var _removed := DirAccess.remove_absolute(path)

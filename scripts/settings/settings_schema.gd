class_name SettingsSchema
extends RefCounted

# Schéma unique des réglages : section, clé, champ public du manager, type,
# valeur par défaut et bornes. Seule source des valeurs par défaut.

const WINDOW_MODE_WINDOWED := 0
const WINDOW_MODE_BORDERLESS := 1
const WINDOW_MODE_FULLSCREEN := 2

const RESOLUTION_DEFAULT := Vector2i(1280, 720)
const RESOLUTION_MIN := Vector2i(640, 360)
const UI_SCALE_MIN := 1.0
const UI_SCALE_MAX := 2.0
const LANGUAGE_DEFAULT := "en"
const LANGUAGES: Array[String] = ["en", "fr"]

const DEFINITIONS: Array[Dictionary] = [
	{"section": "audio", "key": "master", "field": &"master_volume",
		"type": &"float", "default": 1.0, "min": 0.0, "max": 1.0},
	{"section": "audio", "key": "music", "field": &"music_volume",
		"type": &"float", "default": 0.8, "min": 0.0, "max": 1.0},
	{"section": "audio", "key": "sfx", "field": &"sfx_volume",
		"type": &"float", "default": 0.8, "min": 0.0, "max": 1.0},
	{"section": "video", "key": "window_mode", "field": &"window_mode",
		"type": &"int", "default": 0, "min": 0, "max": 2},
	{"section": "video", "key": "resolution", "field": &"resolution",
		"type": &"resolution", "default": RESOLUTION_DEFAULT},
	{"section": "video", "key": "vsync", "field": &"vsync",
		"type": &"bool", "default": true},
	{"section": "video", "key": "fps_limit", "field": &"fps_limit",
		"type": &"int", "default": 60, "min": 0, "max": 360},
	{"section": "video", "key": "ui_scale", "field": &"ui_scale",
		"type": &"float", "default": 1.0, "min": UI_SCALE_MIN, "max": UI_SCALE_MAX},
	{"section": "game", "key": "camera_impact", "field": &"camera_impact",
		"type": &"int", "default": 3, "min": 0, "max": 4},
	{"section": "game", "key": "language", "field": &"language",
		"type": &"choice", "default": LANGUAGE_DEFAULT, "choices": LANGUAGES},
	{"section": "accessibility", "key": "reduced_motion", "field": &"reduced_motion",
		"type": &"bool", "default": false},
	{"section": "accessibility", "key": "flash_effects", "field": &"flash_effects",
		"type": &"bool", "default": true},
	{"section": "accessibility", "key": "focus_loops", "field": &"focus_loops",
		"type": &"bool", "default": true},
	{"section": "accessibility", "key": "show_fps", "field": &"show_fps",
		"type": &"bool", "default": false},
	{"section": "accessibility", "key": "show_damage", "field": &"show_damage",
		"type": &"bool", "default": true},
]


static func defaults() -> Dictionary[StringName, Variant]:
	var values: Dictionary[StringName, Variant] = {}
	for entry: Dictionary in DEFINITIONS:
		var field := StringName(str(entry["field"]))
		values[field] = entry["default"]
	return values


static func read(config: ConfigFile) -> Dictionary[StringName, Variant]:
	var values: Dictionary[StringName, Variant] = {}
	for entry: Dictionary in DEFINITIONS:
		var section := str(entry["section"])
		var key := str(entry["key"])
		var field := StringName(str(entry["field"]))
		var raw: Variant = config.get_value(section, key, entry["default"])
		values[field] = _sanitize(entry, raw)
	return values


static func _sanitize(entry: Dictionary, raw: Variant) -> Variant:
	var kind := StringName(str(entry["type"]))
	match kind:
		&"float":
			var fallback := _number(entry["default"], 0.0)
			var number := _number(raw, fallback)
			var minimum := _number(entry["min"], 0.0)
			var maximum := _number(entry["max"], 1.0)
			return clampf(number, minimum, maximum)
		&"int":
			var fallback := _number(entry["default"], 0.0)
			var number := _number(raw, fallback)
			var minimum := int(_number(entry["min"], 0.0))
			var maximum := int(_number(entry["max"], 0.0))
			return clampi(int(number), minimum, maximum)
		&"bool":
			return raw if raw is bool else entry["default"]
		&"resolution":
			if raw is Vector2i:
				var size: Vector2i = raw
				if size.x >= RESOLUTION_MIN.x and size.y >= RESOLUTION_MIN.y:
					return size
			return entry["default"]
		&"choice":
			var text := str(raw)
			var choices: Array = entry["choices"]
			return text if text in choices else entry["default"]
	return entry["default"]


static func _number(raw: Variant, fallback: float) -> float:
	if raw is float:
		var number: float = raw
		return number if is_finite(number) else fallback
	if raw is int:
		var whole: int = raw
		var number := float(whole)
		return number if is_finite(number) else fallback
	return fallback

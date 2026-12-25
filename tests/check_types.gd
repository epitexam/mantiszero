extends SceneTree

# Compiler aussi les outils d'éditeur, les bancs et les chemins de test
# qui ne sont pas exécutés par la suite de gameplay.
const REQUIRED := [
	"untyped_declaration", "inference_on_variant", "unsafe_call_argument",
	"unsafe_cast", "unsafe_method_access", "unsafe_property_access",
	"unsafe_void_return", "missing_await", "return_value_discarded",
]

var _count := 0


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	if not ProjectSettings.get_setting("debug/gdscript/warnings/enable"):
		push_error("Les avertissements GDScript sont désactivés")
		quit(1)
		return
	var config := FileAccess.get_file_as_string("res://project.godot")
	if config.is_empty():
		push_error("project.godot illisible")
		quit(1)
		return
	for category: String in REQUIRED:
		var path := "debug/gdscript/warnings/" + category
		if ProjectSettings.get_setting(path) != 2:
			push_error("Le contrôle strict est désactivé pour " + category)
			quit(1)
			return
		if not _has_explicit_warning(config, category):
			push_error("Le contrôle strict doit être écrit explicitement pour " + category)
			quit(1)
			return
	if not _load_scripts("res://") or _count == 0:
		quit(1)
		return
	print("TYPAGE OK ", _count, " scripts")
	quit()


func _has_explicit_warning(config: String, category: String) -> bool:
	var expected := "gdscript/warnings/" + category + "=2"
	for raw_line: String in config.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("#") or line.begins_with(";"):
			continue
		if line.replace(" ", "") == expected:
			return true
	return false


func _load_scripts(directory: String) -> bool:
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() != "gd":
			continue
		var path := directory.path_join(file)
		var script := load(path) as GDScript
		if not script or (not script.is_abstract() and not script.can_instantiate()):
			push_error("Échec de compilation de " + path)
			return false
		_count += 1
	for folder in DirAccess.get_directories_at(directory):
		if folder.begins_with(".") or folder == "build":
			continue
		if not _load_scripts(directory.path_join(folder)):
			return false
	return true

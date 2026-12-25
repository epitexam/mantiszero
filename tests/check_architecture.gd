extends SceneTree

# Garde-fous statiques d'architecture, exécutés sans scène de jeu.

const SCRIPTS_ROOT := "res://scripts"
const PAUSE_WRITER := "res://scripts/autoload/pause_coordinator.gd"
const INPUT_WRITER := "res://scripts/ui/input_binding_registry.gd"
const LEVELS_ROOT := "res://scripts/levels/"
const DEBUG_MODULES_ROOT := "res://scripts/debug/"
const DEBUG_UI_ROOT := "res://scripts/ui/debug/"
const UI_ROUTER := "res://scripts/autoload/ui_router.gd"
const ROUTER_MAX_LINES := 150

var _failures := 0
var _files: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_collect_scripts(SCRIPTS_ROOT, _files)
	_files.sort()
	var pause_pattern := RegEx.new()
	var _pause_compiled := pause_pattern.compile("\\.paused\\s*=[^=]")
	var input_pattern := RegEx.new()
	var _input_compiled := input_pattern.compile(
		"InputMap\\.(?:load_from_project_settings|add_action|erase_action|action_add_event|"
		+ "action_erase_events|action_erase_event|action_set_deadzone)\\s*\\(")
	var coupling_pattern := RegEx.new()
	var _coupling_compiled := coupling_pattern.compile("\\b(?:UIRouter|Debug)\\b")
	var call_pattern := RegEx.new()
	var _call_compiled := call_pattern.compile(
		"\\b(?:confirm|toast|confirm_requested\\.emit|toast_requested\\.emit)\\s*\\(")
	var router_coupling_pattern := RegEx.new()
	var _router_coupling_compiled := router_coupling_pattern.compile("\\bUIRouter\\b")
	var static_debug_pattern := RegEx.new()
	var _static_debug_compiled := static_debug_pattern.compile(
		"\\b(?:preload|load)\\s*\\(\\s*[\"']res://(?:scripts|scenes)/ui/debug/")
	for path: String in _files:
		var text := FileAccess.get_file_as_string(path)
		_check_lines(path, text, pause_pattern, PAUSE_WRITER, "écriture de SceneTree.paused")
		_check_lines(path, text, input_pattern, INPUT_WRITER, "mutation directe d'InputMap")
		if path.begins_with(LEVELS_ROOT):
			_check_lines(path, text, coupling_pattern, "", "appel UIRouter/Debug depuis les niveaux")
		if path.begins_with(DEBUG_MODULES_ROOT):
			_check_lines(path, text, router_coupling_pattern, "", "appel direct UIRouter depuis le debug")
		if not path.begins_with(DEBUG_UI_ROOT):
			_check_lines(path, text, static_debug_pattern, "", "référence statique à l'UI debug hors debug")
		if path == UI_ROUTER:
			var lines := text.count("\n") + (0 if text.ends_with("\n") else 1)
			if lines > ROUTER_MAX_LINES:
				_fail("%s : %d lignes > %d (façade attendue)" % [path, lines, ROUTER_MAX_LINES])
		_check_untranslated_calls(path, text, call_pattern)
	if _failures == 0:
		print("ARCHITECTURE OK")
		quit(0)
	else:
		print("ARCHITECTURE FAIL ", _failures)
		quit(1)


func _check_lines(path: String, text: String, pattern: RegEx, allowed: String,
		label: String) -> void:
	if path == allowed:
		return
	var line_number := 0
	for line: String in text.split("\n"):
		line_number += 1
		var code := _strip_comment(line)
		if pattern.search(code) != null:
			_fail("%s:%d : %s : %s" % [path, line_number, label, code.strip_edges()])


func _check_untranslated_calls(path: String, text: String, pattern: RegEx) -> void:
	for entry in pattern.search_all(text):
		var open := text.find("(", entry.get_start())
		if open < 0:
			continue
		var close := _matching_paren(text, open)
		if close < 0:
			continue
		var call_text := text.substr(open, close - open + 1)
		var index := 0
		while index < call_text.length():
			var character := call_text[index]
			if character == "\"" or character == "'":
				var end := _string_end(call_text, index)
				if end < 0:
					break
				if not _preceded_by_tr(call_text, index):
					var line := text.substr(0, entry.get_start()).count("\n") + 1
					_fail("%s:%d : chaîne de confirmation non tr() : %s" % [
						path, line, call_text.substr(index, end - index + 1)])
				index = end + 1
				continue
			if character == "#":
				var newline := call_text.find("\n", index)
				if newline < 0:
					break
				index = newline + 1
				continue
			index += 1


func _matching_paren(text: String, open: int) -> int:
	var depth := 0
	var index := open
	while index < text.length():
		var character := text[index]
		if character == "\"" or character == "'":
			var end := _string_end(text, index)
			if end < 0:
				return -1
			index = end + 1
			continue
		if character == "#":
			var newline := text.find("\n", index)
			if newline < 0:
				return -1
			index = newline + 1
			continue
		if character == "(":
			depth += 1
		elif character == ")":
			depth -= 1
			if depth == 0:
				return index
		index += 1
	return -1


func _string_end(text: String, start: int) -> int:
	var quote := text[start]
	var index := start + 1
	while index < text.length():
		var character := text[index]
		if character == "\\":
			index += 2
			continue
		if character == quote:
			return index
		index += 1
	return -1


func _preceded_by_tr(call_text: String, quote_index: int) -> bool:
	var cursor := quote_index - 1
	while cursor >= 0 and call_text[cursor] in [" ", "\t", "\n", "\r"]:
		cursor -= 1
	if cursor < 2 or call_text[cursor] != "(" or call_text[cursor - 1] != "r" or call_text[cursor - 2] != "t":
		return false
	if cursor >= 3:
		var before := call_text[cursor - 3]
		if before == "_" or (before >= "a" and before <= "z") \
				or (before >= "A" and before <= "Z") or (before >= "0" and before <= "9"):
			return false
	return true


func _strip_comment(line: String) -> String:
	var quote := ""
	var index := 0
	while index < line.length():
		var character := line[index]
		if quote.is_empty():
			if character == "\"" or character == "'":
				quote = character
			elif character == "#":
				return line.substr(0, index)
		elif character == "\\":
			index += 1
		elif character == quote:
			quote = ""
		index += 1
	return line


func _collect_scripts(directory: String, files: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(directory):
		if file.get_extension() == "gd":
			files.append(directory.path_join(file))
	for folder: String in DirAccess.get_directories_at(directory):
		if folder.begins_with(".") or folder == "build":
			continue
		_collect_scripts(directory.path_join(folder), files)


func _fail(message: String) -> void:
	_failures += 1
	print("FAIL ", message)

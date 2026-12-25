extends SceneTree

# Lancé hors du projet, avec --main-pack et le moteur de développement.
func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var tools := OS.get_cmdline_user_args().has("tools")
	var debug := root.get_node("Debug")
	for path: String in [
		"res://scenes/ui/debug/debug_overlay.tscn",
		"res://scripts/ui/debug/frame_history.gd",
		"res://scripts/ui/debug/performance_history.gd",
	]:
		if ResourceLoader.exists(path) != tools:
			push_error("Profil de debug incohérent pour " + path)
			quit(1)
			return
	for path: String in [
		"res://tests/run_tests.gd", "res://tests/suites/run_tests.gd", "res://theme/build_theme.gd",
		"res://addons/data_validator/plugin.gd", "res://scripts/data/data_validator.gd",
	]:
		if ResourceLoader.exists(path):
			push_error("Ressource de développement embarquée " + path)
			quit(1)
			return
	if change_scene_to_file("res://scenes/levels/sandbox.tscn") != OK:
		quit(1)
		return
	await scene_changed
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F3
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	var overlay := debug.get_node_or_null("DebugOverlay") as Control
	if (overlay != null and overlay.visible) != tools:
		push_error("Disponibilité de F3 incorrecte")
		quit(1)
		return
	print("PACK OK tools=", tools)
	quit()

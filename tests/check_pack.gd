extends SceneTree

# Lancé hors du projet, avec --main-pack et le moteur de développement.
func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var tools := OS.get_cmdline_user_args().has("tools")
	var debug := root.get_node("Debug")
	if debug.is_available() != tools or ResourceLoader.exists(debug.OVERLAY_PATH) != tools:
		push_error("Profil de debug incohérent")
		quit(1)
		return
	for path in ["res://tests/run_tests.gd", "res://theme/build_theme.gd"]:
		if ResourceLoader.exists(path):
			push_error("Ressource de développement embarquée " + path)
			quit(1)
			return
	change_scene_to_file("res://scenes/levels/sandbox.tscn")
	await scene_changed
	debug.toggle()
	await process_frame
	if debug.is_open() != tools:
		push_error("Disponibilité de F3 incorrecte")
		quit(1)
		return
	print("PACK OK tools=", tools)
	quit()

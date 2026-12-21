extends SceneTree

# À lancer dans un processus neuf pour éviter le cache des scènes du bac à sable.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1)
		return
	await scene_changed
	var title := current_scene.find_child("Title") as Label
	var start_button := current_scene.find_child("Start") as Button
	if not title or not start_button or title.get_theme_font("font").resource_path != "res://assets/fonts/unbounded_black.tres":
		push_error("Écran titre ou police Unbounded manquante")
		quit(1)
		return
	start_button.pressed.emit()
	await process_frame
	var layer := root.get_node("UIRouter/MenuLayer")
	var menu := layer.get_child(0) as Control if layer.get_child_count() else null
	var fonts := {
		"BodyMD": "space_grotesk_bold.tres",
		"DisplayLG": "unbounded_extra_bold.tres",
		"DebugHeader": "SpaceMono-Bold.ttf",
	}
	for variation in fonts:
		if not menu or menu.get_theme_font("font", variation).resource_path != "res://assets/fonts/" + fonts[variation]:
			push_error("Police du menu manquante pour " + variation)
			quit(1)
			return
	print("PASS Écran titre, menu et polices")
	root.get_node("UIRouter").show_loading("res://scenes/levels/level.tscn")
	for tick in 240:
		await physics_frame
		if not current_scene or not current_scene.get("current_room") or current_scene.get("_transitioning"):
			continue
		var player := current_scene.get_node("Player") as CharacterBody2D
		if not player.is_on_floor():
			continue
		var start := player.position.x
		Input.action_press("move_right")
		for step in 15:
			await physics_frame
		Input.action_release("move_right")
		if player.position.x > start + 10 and player.is_on_floor():
			print("PASS Chargement, sol et déplacement")
			quit()
			return
		break
	push_error("Échec du démarrage du niveau ou du déplacement")
	quit(1)

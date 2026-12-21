extends SceneTree

# À lancer dans un processus neuf pour éviter le cache des scènes du bac à sable.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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

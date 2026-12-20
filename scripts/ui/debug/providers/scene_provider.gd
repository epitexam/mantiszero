class_name SceneProvider
extends DebugProvider

# Contexte de scène : arbre courant, pause, salle et populations de groupes.

func get_id() -> StringName:
	return &"scene"


func get_title() -> String:
	return "SCENE"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return rows
	var scene_name := "—"
	if tree.current_scene != null:
		scene_name = String(tree.current_scene.name)
	rows.append(DebugRow.make("TOP SCENE", scene_name))
	rows.append(DebugRow.make("PAUSED", str(tree.paused)))
	rows.append(DebugRow.make("LEVEL / ROOM",
		"%s / %s" % [GameState.level_id, str(GameState.room_cell)]))
	rows.append(DebugRow.make("ENEMIES", str(tree.get_nodes_in_group(&"enemy").size())))
	rows.append(DebugRow.make("PLAYERS", str(tree.get_nodes_in_group(&"player").size())))
	return rows

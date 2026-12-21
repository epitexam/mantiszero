class_name DebugProvider
extends RefCounted

# Contrat des fournisseurs de données du panneau N08.
# Chaque provider est indépendant du panneau : il lit l'état du jeu par les
# groupes / autoloads et retourne des lignes prêtes à afficher.

func get_id() -> StringName:
	return &"provider"


func get_title() -> String:
	return "PROVIDER"


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	return rows

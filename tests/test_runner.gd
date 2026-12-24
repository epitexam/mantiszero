extends SceneTree

# --script compile le point d'entrée avant l'enregistrement des autoloads.
# Charger la suite au premier tour de boucle lui donne les mêmes types qu'en jeu.
func launch(path: String) -> void:
	_start.call_deferred(path)


func _start(path: String) -> void:
	var suite := load(path) as GDScript
	if not suite or not suite.can_instantiate():
		push_error("Suite de tests indisponible %s" % path)
		quit(1)
		return
	var test: Node = suite.new()
	root.add_child(test)

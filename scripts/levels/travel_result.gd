class_name TravelResult
extends RefCounted

# Résultat typé d'un voyage de salle. `fatal` indique qu'aucune salle
# précédente n'est disponible pour rester dans le monde courant.

var ok := false
var fatal := false
var message := ""

func _init(ok_value: bool, fatal_value: bool, message_value: String) -> void:
	ok = ok_value
	fatal = fatal_value
	message = message_value


static func success() -> TravelResult:
	return TravelResult.new(true, false, "")


static func failure(fatal_value := false, message_value := "") -> TravelResult:
	return TravelResult.new(false, fatal_value, message_value)

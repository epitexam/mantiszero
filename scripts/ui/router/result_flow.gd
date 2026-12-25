extends RefCounted

# Flux de fin de partie (N09/N10) : garde unique contre les fins multiples,
# diffère l'affichage d'un tick pour inclure le coup fatal, puis clôt l'état.

signal show_requested(id: StringName)

var _ending := false


func is_ending() -> bool:
	return _ending


func finish(id: StringName, showing_result: bool, loading: bool) -> bool:
	if _ending or showing_result or loading:
		return false
	_ending = true
	_defer_show.call_deferred(id)
	return true


func _defer_show(id: StringName) -> void:
	show_requested.emit(id)


func prepare_result() -> void:
	TimeDirector.reset_effects()
	EventBus.result_opened.emit()


func complete_result() -> void:
	_ending = false

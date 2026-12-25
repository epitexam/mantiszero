extends Node

# Autoload "PauseCoordinator" : point unique d'écriture de SceneTree.paused.
# Chaque système demande la pause avec une raison propre. La pause externe,
# déjà active avant la première demande, est préservée puis restaurée.

signal paused_changed(paused: bool)
signal reason_acquired(reason: StringName)

const MENU := &"menu"
const RESULT := &"result"
const DEBUG := &"debug"
const MODAL := &"modal"
const SYSTEM := &"system"

var _reasons: Array[StringName] = []
var _suspended: Array[StringName] = []
var _base_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func acquire(reason: StringName) -> void:
	if _reasons.has(reason):
		return
	if _reasons.is_empty():
		_base_paused = get_tree().paused
	_reasons.append(reason)
	_suspended.erase(reason)
	_apply()
	reason_acquired.emit(reason)


func release(reason: StringName) -> void:
	if not _reasons.has(reason):
		return
	_reasons.erase(reason)
	_suspended.erase(reason)
	_apply()
	if _reasons.is_empty():
		_base_paused = false


# Libère temporairement un tick sans abandonner la propriété de la pause.
func suspend(reason: StringName) -> void:
	if _reasons.has(reason) and not _suspended.has(reason):
		_suspended.append(reason)
		_apply()


func resume(reason: StringName) -> void:
	if _suspended.has(reason):
		_suspended.erase(reason)
		_apply()


func is_held(reason: StringName) -> bool:
	return _reasons.has(reason)


func _apply() -> void:
	var target := _base_paused
	if not target:
		for reason: StringName in _reasons:
			if not _suspended.has(reason):
				target = true
				break
	if get_tree().paused == target:
		return
	get_tree().paused = target
	paused_changed.emit(target)

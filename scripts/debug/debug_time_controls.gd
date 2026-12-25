extends RefCounted

# Contrôles temporels du debug : pause propriétaire via PauseCoordinator et
# pas-à-pas d'un tick physique.

var _owns_pause := false
var _step_pending := false
var _stepping := false


func owns_pause() -> bool:
	return _owns_pause


func is_stepping() -> bool:
	return _stepping


func acquire_debug() -> bool:
	if _owns_pause:
		return false
	_owns_pause = true
	PauseCoordinator.acquire(PauseCoordinator.DEBUG)
	return true


func release_pause() -> bool:
	if not _owns_pause:
		return false
	_step_pending = false
	_stepping = false
	_owns_pause = false
	PauseCoordinator.release(PauseCoordinator.DEBUG)
	return true


func step_once(recording: bool, blocked: bool) -> void:
	if recording and _owns_pause and not _stepping and not blocked:
		_step_pending = true


# Retourne vrai lorsque la trace doit être rafraîchie (fin d'un tick libéré).
func begin_tick(blocked: bool) -> bool:
	if not _owns_pause:
		return false
	if _stepping:
		_stepping = false
		PauseCoordinator.resume(PauseCoordinator.DEBUG)
		return true
	if _step_pending:
		_step_pending = false
		if not blocked:
			_stepping = true
			PauseCoordinator.suspend(PauseCoordinator.DEBUG)
	return false

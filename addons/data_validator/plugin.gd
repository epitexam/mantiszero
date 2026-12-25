@tool
extends EditorPlugin

const VALIDATOR_PATH := "res://scripts/data/data_validator.gd"

var _queued := false


func _enter_tree() -> void:
	# Attendre la fin du premier scan : les classes globales et scripts doivent
	# être à jour avant de charger les ressources à valider.
	var filesystem: EditorFileSystem = EditorInterface.get_resource_filesystem()
	if filesystem != null and not filesystem.filesystem_changed.is_connected(_queue_validation):
		filesystem.filesystem_changed.connect(_queue_validation)


func _exit_tree() -> void:
	var filesystem: EditorFileSystem = EditorInterface.get_resource_filesystem()
	if filesystem != null and filesystem.filesystem_changed.is_connected(_queue_validation):
		filesystem.filesystem_changed.disconnect(_queue_validation)


func _queue_validation() -> void:
	if _queued:
		return
	_queued = true
	_validate.call_deferred()


func _validate() -> void:
	_queued = false
	var validator := load(VALIDATOR_PATH) as GDScript
	if validator == null:
		return
	var result: Variant = validator.call("validate_all")
	if not result is Array:
		return
	var errors: Array = result
	for error: Variant in errors:
		push_error("Validation des données : " + str(error))

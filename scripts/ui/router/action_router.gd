extends RefCounted

# Table de dispatch des actions d'écran vers les méthodes du routeur.
# Deux formes : handler sans payload ou handler qui reçoit le payload brut.

var _handlers: Dictionary[StringName, Callable] = {}
var _payload_handlers: Dictionary[StringName, Callable] = {}


func bind(action: StringName, handler: Callable) -> void:
	if not handler.is_valid():
		push_error("ActionRouter : handler invalide pour %s" % action)
		return
	_handlers[action] = handler


func bind_payload(action: StringName, handler: Callable) -> void:
	if not handler.is_valid():
		push_error("ActionRouter : handler invalide pour %s" % action)
		return
	_payload_handlers[action] = handler


func dispatch(action: StringName, payload: Variant) -> bool:
	if _payload_handlers.has(action):
		var payload_handler: Callable = _payload_handlers[action]
		payload_handler.call(payload)
		return true
	if _handlers.has(action):
		var handler: Callable = _handlers[action]
		handler.call()
		return true
	push_warning("UIRouter : action inconnue %s" % action)
	return false

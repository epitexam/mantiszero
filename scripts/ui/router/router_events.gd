extends RefCounted

# Abonnements EventBus du routeur : fins de partie, échecs de voyage et
# déconnexion manette. Les décisions de navigation restent dans les flux.

signal finish_requested(id: StringName)

const Signals := preload("res://scripts/components/signal_link.gd")
const PauseFlow := preload("res://scripts/ui/router/pause_flow.gd")
const ResultFlow := preload("res://scripts/ui/router/result_flow.gd")
const TransitionGate := preload("res://scripts/ui/router/transition_gate.gd")

var _menu: MenuStack
var _modals: UIModals
var _pause: PauseFlow
var _results: ResultFlow
var _transition: TransitionGate


func setup(menu: MenuStack, modals: UIModals, pause: PauseFlow,
		results: ResultFlow, transition: TransitionGate) -> void:
	_menu = menu
	_modals = modals
	_pause = pause
	_results = results
	_transition = transition
	Signals.attach(EventBus.controller_disconnected, _on_controller_disconnected)
	Signals.attach(EventBus.player_died, _on_player_died)
	Signals.attach(EventBus.mission_completed, _on_mission_completed)
	Signals.attach(EventBus.travel_failed, _on_travel_failed)


func _on_player_died() -> void:
	finish_requested.emit(&"N09")


func _on_mission_completed(_stats: Dictionary[StringName, int]) -> void:
	finish_requested.emit(&"N10")


func _on_travel_failed(message: String, fatal: bool) -> void:
	_modals.toast(message)
	if fatal:
		_transition.return_to_title()


func _on_controller_disconnected() -> void:
	if _menu.is_empty() and not _modals.is_blocking() and not _results.is_ending():
		_pause.acquire()
		_modals.confirm(tr("CONTROLLER DISCONNECTED"),
				tr("Reconnect the controller or continue with keyboard."),
				_pause.release, _pause.release)
	else:
		_modals.toast(tr("CONTROLLER DISCONNECTED"))

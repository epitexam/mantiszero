class_name StateMachine
extends Node

# Machine à états générique : chaque enfant de type State est un état possible.
# Réutilisable pour le joueur, les ennemis, les boss et le flow du jeu.

@export var initial_state_name: StringName = &"idle"

var current_state: State
var states: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		if child is State:
			states[String(child.name).to_snake_case().to_lower()] = child
			child.actor = owner
			child.state_machine = self
	current_state = states.get(String(initial_state_name).to_lower())
	if current_state == null and not states.is_empty():
		current_state = states.values()[0]
	if current_state:
		current_state.enter()


func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	var next: State = states.get(String(state_name).to_snake_case().to_lower())
	if next == null:
		push_warning("StateMachine : état inconnu '%s'" % state_name)
		return
	if next == current_state:
		return
	if current_state:
		current_state.exit()
	current_state = next
	current_state.enter(msg)

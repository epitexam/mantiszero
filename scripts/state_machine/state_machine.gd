class_name StateMachine
extends Node

# Machine à états générique : chaque enfant de type State est un état possible.
# Réutilisable pour le joueur, les ennemis, les boss et le flow du jeu.
# Les clés sont normalisées en snake_case ("WallSlide" -> "wall_slide").

@export var initial_state_name: StringName = &"idle"

var current_state: State
var states: Dictionary[StringName, State] = {}


func _ready() -> void:
	for child in get_children():
		var state := child as State
		if state:
			states[_key(state.name)] = state
			state.actor = owner as Node2D
			state.state_machine = self
	current_state = states.get(_key(initial_state_name))
	if current_state == null and not states.is_empty():
		current_state = states.values()[0]
	if current_state:
		current_state.enter()


func _key(state_name: StringName) -> StringName:
	return StringName(String(state_name).to_snake_case().to_lower())


func is_state(state_name: StringName) -> bool:
	return current_state != null and _key(current_state.name) == _key(state_name)


func _process(delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	if current_state:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	if current_state:
		current_state.physics_update(delta)


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	var next: State = states.get(_key(state_name))
	if next == null:
		push_warning("StateMachine : état inconnu '%s'" % state_name)
		return
	if next == current_state:
		return
	if current_state:
		current_state.exit()
	current_state = next
	current_state.enter(msg)

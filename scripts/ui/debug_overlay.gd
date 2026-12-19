extends CanvasLayer

# Overlay de debug : état courant, vitesse, sol, buffer et coyote time.
# F3 pour l'afficher / le masquer.

@onready var label: Label = $Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.state_machine == null:
		return
	var state_name := "?"
	if player.state_machine.current_state:
		state_name = String(player.state_machine.current_state.name)
	label.text = "État : %s\nVitesse : (%.0f, %.0f)\nSol : %s\nBuffer : %.2f  Coyote : %.2f\n[F3] overlay" % [
		state_name,
		player.velocity.x,
		player.velocity.y,
		player.is_on_floor(),
		player.jump_buffer_timer,
		player.coyote_timer,
	]

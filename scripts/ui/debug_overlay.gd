extends CanvasLayer

# Overlay de debug :
# - état du joueur, vitesse, sol, buffer, coyote, zoom caméra
# - boutons de profils caméra (touches 1-4)
# F3 pour afficher / masquer.

@export var camera_profiles: Array = []

@onready var label: Label = $Label
@onready var profile_list: VBoxContainer = $CameraPanel/ProfileList

var _camera: PlayerCamera


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = get_tree().get_first_node_in_group("player_camera") as PlayerCamera
	_build_profile_buttons()


func _build_profile_buttons() -> void:
	for i in camera_profiles.size():
		var profile := camera_profiles[i] as CameraProfile
		if profile == null:
			continue
		var button := Button.new()
		button.text = "%d - %s" % [i + 1, profile.display_name]
		button.pressed.connect(_apply_profile.bind(i))
		profile_list.add_child(button)


func _apply_profile(index: int) -> void:
	if _camera == null or index < 0 or index >= camera_profiles.size():
		return
	_camera.apply_profile(camera_profiles[index] as CameraProfile)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		visible = not visible
		return
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.physical_keycode - KEY_1
		if index >= 0 and index < camera_profiles.size():
			_apply_profile(index)


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.state_machine == null:
		return
	var state_name := "?"
	if player.state_machine.current_state:
		state_name = String(player.state_machine.current_state.name)
	var zoom_text := "-"
	if _camera:
		zoom_text = "%.2f" % _camera.zoom.x
	label.text = "État : %s\nVitesse : (%.0f, %.0f)\nSol : %s\nBuffer : %.2f  Coyote : %.2f\nZoom : %s\n[F3] overlay" % [
		state_name,
		player.velocity.x,
		player.velocity.y,
		player.is_on_floor(),
		player.jump_buffer_timer,
		player.coyote_timer,
		zoom_text,
	]

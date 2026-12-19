extends CanvasLayer

# Overlay de debug :
# - état, vitesse, sol, buffer, coyote, i-frames, cooldowns, combo
# - boutons de profils caméra (touches 1-5)
# F3 pour afficher / masquer.

@export var camera_profiles: Array[CameraProfile] = []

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
	if event.is_action_pressed(&"debug_toggle"):
		visible = not visible
		return
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F5:
			GameState.save_to()
			return
		if event.physical_keycode == KEY_F9:
			if GameState.load_from():
				var world := get_tree().current_scene
				if world and world.has_method("travel_to"):
					world.travel_to(GameState.level_id, GameState.room_cell)
			return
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
	var combo_text := player.combo.attack.display_name if player.combo.attack else "-"
	label.text = "État : %s\nVitesse : (%.0f, %.0f)\nSol : %s\nBuffer : %s\nCoyote : %.2f  i-frames : %.2f\nMur : côté %d  coyote %.2f  lock %.2f\nFacing : %d\nAir : %d sauts  %d dashes\nSaut : pic %.0f px  dist %.0f px\nDash CD : %.2f  Dodge CD : %.2f\nCombo : %s\nZoom : %s  Timescale : %.2f\n[F3] overlay" % [
		state_name,
		player.velocity.x,
		player.velocity.y,
		player.is_on_floor(),
		player.input_buffer.debug_text(),
		player.coyote_timer,
		player.invulnerability.get_remaining(),
		player.wall_dir,
		player.wall_coyote_timer,
		player.wall_lock_timer,
		player.facing.direction,
		player.air_jumps_left,
		player.air_dashes_left,
		player.jump_peak,
		player.jump_distance,
		player.dash_cooldown_timer,
		player.dodge_cooldown_timer,
		combo_text,
		zoom_text,
		Engine.time_scale,
	]

extends CanvasLayer

# Overlay de debug :
# - état, vitesse, sol, buffer, coyote, i-frames, cooldowns, combo, timescale
# - boutons de profils caméra (touches 1-7)
# - F5 sauvegarde, F9 charge et voyage vers la sauvegarde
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
		_handle_key(event as InputEventKey)


func _handle_key(event: InputEventKey) -> void:
	match event.physical_keycode:
		KEY_F5:
			GameState.save_to()
		KEY_F9:
			if GameState.load_from():
				var world := get_tree().current_scene
				if world and world.has_method("travel_to"):
					world.travel_to(GameState.level_id, GameState.room_cell)
		_:
			var index: int = event.physical_keycode - KEY_1
			if index >= 0 and index < camera_profiles.size():
				_apply_profile(index)


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.state_machine == null:
		return
	label.text = _build_text(player)


func _build_text(player: Player) -> String:
	var lines := PackedStringArray([
		"État : %s" % _state_name(player),
		"Vitesse : (%.0f, %.0f)" % [player.velocity.x, player.velocity.y],
		"Sol : %s" % player.is_on_floor(),
		"Buffer : %s" % player.input_buffer.debug_text(),
		"Coyote : %.2f  i-frames : %.2f" % [
			player.coyote_timer, player.invulnerability.get_remaining()],
		"Mur : côté %d  coyote %.2f  lock %.2f" % [
			player.wall_dir, player.wall_coyote_timer, player.wall_lock_timer],
		"Facing : %d" % player.facing.direction,
		"Air : %d sauts  %d dashes" % [player.air_jumps_left, player.air_dashes_left],
		"Saut : pic %.0f px  dist %.0f px" % [player.jump_peak, player.jump_distance],
		"Dash CD : %.2f  Dodge CD : %.2f" % [
			player.dash_cooldown_timer, player.dodge_cooldown_timer],
		"Combo : %s" % (player.combo.attack.display_name if player.combo.attack else "-"),
		"Zoom : %s  Timescale : %.2f" % [_zoom_text(), Engine.time_scale],
		"[F3] overlay",
	])
	return "\n".join(lines)


func _state_name(player: Player) -> String:
	if player.state_machine.current_state:
		return String(player.state_machine.current_state.name)
	return "?"


func _zoom_text() -> String:
	if _camera == null:
		return "-"
	return "%.2f" % _camera.zoom.x

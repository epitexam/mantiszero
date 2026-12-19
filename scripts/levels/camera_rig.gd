class_name CameraRig
extends RefCounted

# Applique les bornes et le profil caméra d'une salle à la caméra du joueur.
# Partagé entre la sandbox et le WorldManager.


static func apply(room: Room, camera: PlayerCamera, limit_smoothed := true) -> void:
	if room == null or camera == null:
		return
	var bounds := room.camera_bounds
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	camera.limit_smoothed = limit_smoothed
	if room.camera_profile:
		camera.apply_profile(room.camera_profile, 0.0)
	else:
		camera.restore_default(0.0)
	camera.reset_smoothing()

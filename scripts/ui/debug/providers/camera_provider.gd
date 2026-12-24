class_name CameraProvider
extends DebugProvider

# Caméra du joueur : zoom courant et application des profils de data/camera/.

const CAMERA_DIR := "res://data/camera/"

var _profiles: Array[CameraProfile] = []


func _init() -> void:
	_load_profiles()


func get_id() -> StringName:
	return &"camera"


func get_title() -> String:
	return "CAMERA"


func get_profiles() -> Array[CameraProfile]:
	return _profiles


func apply(index: int) -> void:
	var camera := _get_camera()
	if camera == null or index < 0 or index >= _profiles.size():
		return
	camera.apply_profile(_profiles[index])


func collect() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	var camera := _get_camera()
	if camera == null:
		rows.append(DebugRow.make("CAMERA", "NOT FOUND", DebugRow.Tone.ERROR))
		return rows
	rows.append(DebugRow.make("ZOOM", "%.2f" % camera.zoom.x))
	rows.append(DebugRow.make("LOOK AHEAD", "%.0f" % camera.look_ahead))
	rows.append(DebugRow.make("PROFILES", str(_profiles.size())))
	return rows


func _get_camera() -> PlayerCamera:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group(GameGroups.PLAYER_CAMERA) as PlayerCamera


func _load_profiles() -> void:
	var dir := DirAccess.open(CAMERA_DIR)
	if dir == null:
		return
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if not file_name.ends_with(".tres"):
			continue
		var profile := load(CAMERA_DIR + file_name) as CameraProfile
		if profile != null:
			_profiles.append(profile)

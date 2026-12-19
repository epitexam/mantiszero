extends Node2D

# Version minimale du LevelManager : applique les bornes et le profil caméra
# de la salle courante. Sera étendu pour charger les salles via un Dictionary.
#
# Les références sont résolues par chemin (@onready) plutôt que par export de
# nœud : les exports de nœuds stockés en NodePath ne se résolvent pas de façon
# fiable à l'instanciation (voir l'historique du projet).

@export var limit_smoothed := true

@onready var room: Room = $Room
@onready var player: Player = $Player
@onready var player_camera: PlayerCamera = $Player/Camera2D

var _spawn_point := Vector2.ZERO


func _ready() -> void:
	get_window().min_size = Vector2i(640, 360)
	_spawn_point = player.global_position
	apply_room(room)


func _physics_process(_delta: float) -> void:
	# Réapparition si le joueur tombe hors de la salle (fossé de test).
	if player.global_position.y > room.camera_bounds.end.y + 200.0:
		player.global_position = _spawn_point
		player.velocity = Vector2.ZERO


func apply_room(new_room: Room) -> void:
	room = new_room
	if room == null or player_camera == null:
		return
	var bounds := room.camera_bounds
	player_camera.limit_left = int(bounds.position.x)
	player_camera.limit_top = int(bounds.position.y)
	player_camera.limit_right = int(bounds.end.x)
	player_camera.limit_bottom = int(bounds.end.y)
	player_camera.limit_smoothed = limit_smoothed
	if room.camera_profile:
		player_camera.apply_profile(room.camera_profile, 0.0)
	player_camera.reset_smoothing()

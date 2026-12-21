extends Node2D

# Sandbox de test : applique bornes et profil caméra de sa salle unique,
# et réapparaît au spawn si le joueur tombe hors de la salle.

@export var limit_smoothed := true

@onready var room: Room = $Room
@onready var player: Player = $Player
@onready var player_camera: PlayerCamera = $Player/Camera2D

var _spawn_point := Vector2.ZERO


func _ready() -> void:
	get_window().min_size = Vector2i(640, 360)
	get_window().grab_focus()
	_spawn_point = player.global_position
	CameraRig.apply(room, player_camera, limit_smoothed)


func _physics_process(_delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
	if player.global_position.y > room.camera_bounds.end.y + 200.0:
		player.global_position = _spawn_point
		player.reset_physics_interpolation()
		player.velocity = Vector2.ZERO

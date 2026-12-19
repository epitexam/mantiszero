extends Node2D

# WorldManager : orchestre plusieurs niveaux (LevelData) et charge une salle
# à la fois depuis leur grille Dictionary[Vector2i, PackedScene].
# Le joueur est persistant, les salles jetables, l'état vit dans GameState.

@export var levels: Dictionary = {}      # id (String) -> LevelData
@export var start_level := "level_01"
@export var fade_duration := 0.15

@onready var room_container: Node2D = $RoomContainer
@onready var player: Player = $Player
@onready var player_camera: PlayerCamera = $Player/Camera2D
@onready var fade_rect: ColorRect = $UI/FadeRect

var current_level: LevelData
var current_cell := Vector2i.ZERO
var current_room: Room

var _transitioning := false
var _last_spawn := Vector2.ZERO


func _ready() -> void:
	get_window().min_size = Vector2i(640, 360)
	fade_rect.modulate.a = 1.0
	var level := levels.get(start_level) as LevelData
	await travel_to(start_level, level.start_cell if level else Vector2i.ZERO)


func _physics_process(_delta: float) -> void:
	# Sécurité : si le joueur tombe hors de la salle, retour au dernier spawn.
	if _transitioning or not is_instance_valid(current_room):
		return
	if player.global_position.y > current_room.camera_bounds.end.y + 300.0:
		player.global_position = _last_spawn
		player.velocity = Vector2.ZERO


func _offset_for(direction: RoomExit.Direction) -> Vector2i:
	match direction:
		RoomExit.Direction.LEFT: return Vector2i.LEFT
		RoomExit.Direction.RIGHT: return Vector2i.RIGHT
		RoomExit.Direction.TOP: return Vector2i.UP
		RoomExit.Direction.BOTTOM: return Vector2i.DOWN
	return Vector2i.ZERO


func _opposite(direction: RoomExit.Direction) -> RoomExit.Direction:
	match direction:
		RoomExit.Direction.LEFT: return RoomExit.Direction.RIGHT
		RoomExit.Direction.RIGHT: return RoomExit.Direction.LEFT
		RoomExit.Direction.TOP: return RoomExit.Direction.BOTTOM
		RoomExit.Direction.BOTTOM: return RoomExit.Direction.TOP
	return direction


func _on_exit_requested(exit: RoomExit) -> void:
	if _transitioning or exit == null:
		return
	if exit.target_level != "":
		travel_to(exit.target_level, exit.target_cell, _opposite(exit.direction))
		return
	var target := current_cell + _offset_for(exit.direction)
	if current_level and current_level.rooms.has(target):
		travel_to(GameState.level_id, target, _opposite(exit.direction))


# Change de niveau et/ou de salle avec fondu. arrival_side = côté d'arrivée
# dans la salle cible (-1 = point de départ de la salle).
func travel_to(level_id: String, cell: Vector2i, arrival_side := -1) -> void:
	if _transitioning:
		return
	_transitioning = true
	_set_player_locked(true)
	await _fade(1.0)

	if is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null

	var level := levels.get(level_id) as LevelData
	if level == null or not level.rooms.has(cell):
		push_error("WorldManager : salle introuvable %s %s" % [level_id, cell])
		_transitioning = false
		_set_player_locked(false)
		await _fade(0.0)
		return

	current_level = level
	GameState.level_id = level_id
	GameState.room_cell = cell
	_load_room(cell, arrival_side)

	await get_tree().process_frame
	_set_player_locked(false)
	await _fade(0.0)
	_transitioning = false


func _load_room(cell: Vector2i, arrival_side: int) -> void:
	var scene := current_level.rooms[cell] as PackedScene
	var room := scene.instantiate() as Room
	room.cell = cell
	room_container.add_child(room)
	current_room = room
	current_cell = cell
	room.exit_requested.connect(_on_exit_requested)

	var spawn: Marker2D = (
		room.get_start_marker() if arrival_side == -1
		else room.get_entry(arrival_side))
	_last_spawn = spawn.global_position if spawn else room.global_position
	player.global_position = _last_spawn
	player.velocity = Vector2.ZERO
	# Le Facing est horizontal : on ne l'oriente que pour les arrivées latérales.
	if arrival_side == RoomExit.Direction.LEFT or arrival_side == RoomExit.Direction.RIGHT:
		player.facing.set_direction(-arrival_side)

	_apply_camera(room)


func _apply_camera(room: Room) -> void:
	var bounds := room.camera_bounds
	player_camera.limit_left = int(bounds.position.x)
	player_camera.limit_top = int(bounds.position.y)
	player_camera.limit_right = int(bounds.end.x)
	player_camera.limit_bottom = int(bounds.end.y)
	player_camera.limit_smoothed = true
	if room.camera_profile:
		player_camera.apply_profile(room.camera_profile, 0.0)
	else:
		player_camera.restore_default(0.0)
	player_camera.reset_smoothing()


func _set_player_locked(locked: bool) -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT


func _fade(target_alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", target_alpha, fade_duration)
	await tween.finished

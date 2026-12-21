extends Node2D

# WorldManager : orchestre plusieurs niveaux (LevelData) et charge une salle
# à la fois depuis leur grille Dictionary[Vector2i, PackedScene].
# Le joueur est persistant, les salles jetables, l'état vit dans GameState.

const MAX_CACHED_ROOMS := 5

@export var catalog: LevelCatalog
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
var _room_cache: Dictionary[String, PackedScene] = {}
var _cache_order: Array[String] = []
var _loading: Dictionary[String, bool] = {}


func _ready() -> void:
	get_window().min_size = Vector2i(640, 360)
	get_window().grab_focus()
	fade_rect.visible = true
	fade_rect.modulate.a = 1.0
	var level_id := start_level
	var cell := Vector2i.ZERO
	var level := _catalog_level(level_id)
	if level != null:
		cell = level.start_cell
	if not GameState.pending_travel.is_empty():
		level_id = str(GameState.pending_travel.get("level_id", level_id))
		var stored: Variant = GameState.pending_travel.get("cell", cell)
		if stored is Vector2i:
			cell = stored
		GameState.pending_travel.clear()
	await travel_to(level_id, cell)


func _catalog_level(level_id: String) -> LevelData:
	if catalog == null:
		return null
	return catalog.get_level(level_id)


func _physics_process(_delta: float) -> void:
	if TimeDirector.hitstop_active:
		return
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
# dans la salle cible (NONE = point de départ de la salle).
func can_restore(level_id: String, cell: Vector2i) -> bool:
	var level := _catalog_level(level_id)
	return not _transitioning and level != null and level.rooms.has(cell) and ResourceLoader.exists(level.rooms[cell])


func travel_to(level_id: String, cell: Vector2i,
		arrival_side: RoomExit.Direction = RoomExit.Direction.NONE) -> void:
	if _transitioning:
		return
	_transitioning = true
	_set_player_locked(true)
	await _fade(1.0)
	_unload_room()

	if not await _switch_level(level_id, cell):
		push_error("WorldManager : salle introuvable %s %s" % [level_id, cell])
		_transitioning = false
		_set_player_locked(false)
		await _fade(0.0)
		return

	_spawn_player(arrival_side)
	CameraRig.apply(current_room, player_camera)
	_prefetch_neighbors()

	await get_tree().process_frame
	_set_player_locked(false)
	await _fade(0.0)
	_transitioning = false


func _unload_room() -> void:
	if is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null


func _switch_level(level_id: String, cell: Vector2i) -> bool:
	var level := _catalog_level(level_id)
	if level == null or not level.rooms.has(cell):
		return false

	var path: String = level.rooms[cell]
	var scene := await _scene_for(path)
	if scene == null:
		return false

	current_level = level
	GameState.level_id = level_id
	GameState.room_cell = cell
	current_cell = cell

	var room := scene.instantiate() as Room
	room.cell = cell
	room_container.add_child(room)
	current_room = room
	room.exit_requested.connect(_on_exit_requested)
	return true


# Charge une scène de salle à la demande (threadé, via la doc Background loading).
# Si elle est dans le cache LRU, retour immédiat. Si un autre appelant charge
# déjà ce chemin, on attend qu'il soit en cache au lieu de consommer deux fois
# la même requête (load_threaded_get ne peut être appelé qu'une fois).
func _scene_for(path: String) -> PackedScene:
	while _loading.has(path):
		await get_tree().process_frame
	if _room_cache.has(path):
		_touch_cache(path)
		return _room_cache[path]

	_loading[path] = true
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		_loading.erase(path)
		return _load_sync(path)

	while true:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.erase(path)
			push_warning("WorldManager : échec du chargement de %s" % path)
			return _load_sync(path)
		await get_tree().process_frame

	_loading.erase(path)
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	_cache_put(path, scene)
	return scene


func _load_sync(path: String) -> PackedScene:
	var scene := load(path) as PackedScene
	if scene:
		_cache_put(path, scene)
	return scene


func _cache_put(path: String, scene: PackedScene) -> void:
	if scene == null:
		return
	_room_cache[path] = scene
	_touch_cache(path)
	while _cache_order.size() > MAX_CACHED_ROOMS:
		var evicted: String = _cache_order.pop_front()
		_room_cache.erase(evicted)


func _touch_cache(path: String) -> void:
	_cache_order.erase(path)
	_cache_order.append(path)


# Précharge en tâche de fond les salles voisines de la salle courante.
func _prefetch_neighbors() -> void:
	if current_level == null or not is_instance_valid(current_room):
		return
	for exit in current_room.get_exits():
		var path := ""
		if exit.target_level != "":
			var target_level := _catalog_level(exit.target_level)
			if target_level and target_level.rooms.has(exit.target_cell):
				path = target_level.rooms[exit.target_cell]
		else:
			var cell := current_cell + _offset_for(exit.direction)
			if current_level.rooms.has(cell):
				path = current_level.rooms[cell]
		if path != "" and not _room_cache.has(path) and not _loading.has(path):
			_scene_for(path)  # coroutine lancée en arrière-plan, pas attendue


func _spawn_player(arrival_side: RoomExit.Direction) -> void:
	var spawn: Marker2D = (
		current_room.get_start_marker() if arrival_side == RoomExit.Direction.NONE
		else current_room.get_entry(arrival_side))
	if spawn == null:
		push_warning("WorldManager : entrée manquante côté %d en %s" % [arrival_side, current_cell])
		spawn = current_room.get_start_marker()
	_last_spawn = spawn.global_position if spawn else current_room.global_position + Vector2(640, 360)
	player.global_position = _last_spawn
	player.velocity = Vector2.ZERO
	# Le Facing est horizontal : on ne l'oriente que pour les arrivées latérales.
	if arrival_side == RoomExit.Direction.LEFT or arrival_side == RoomExit.Direction.RIGHT:
		player.facing.set_direction(-arrival_side)


func _set_player_locked(locked: bool) -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT


func _fade(target_alpha: float) -> void:
	if target_alpha > 0.0:
		fade_rect.visible = true
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", target_alpha, fade_duration)
	await tween.finished
	if not is_inside_tree():
		return
	if target_alpha <= 0.0:
		fade_rect.visible = false

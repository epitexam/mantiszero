extends Node2D

const Signals := preload("res://scripts/components/signal_link.gd")

# WorldManager : orchestre plusieurs niveaux (LevelData) et charge une salle
# à la fois depuis leur grille Dictionary[Vector2i, String].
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

var _campaign := false
var _transitioning := false
var _last_spawn := Vector2.ZERO
var _room_cache: Dictionary[String, PackedScene] = {}
var _cache_order: Array[String] = []
var _prefetch: Array[String] = []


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
	var request := GameState.pending_travel
	GameState.pending_travel = {}
	_campaign = not request.is_empty()
	if _campaign:
		level_id = request[TravelRequest.LEVEL_ID]
		cell = request[TravelRequest.CELL]
	var side: RoomExit.Direction = request.get(TravelRequest.SIDE, RoomExit.Direction.NONE)
	var _loaded := await travel_to(level_id, cell, side, request)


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
	GameState.active_seconds += 1.0 / Engine.physics_ticks_per_second
	if player.global_position.y > current_room.camera_bounds.end.y + 300.0:
		player.global_position = _last_spawn
		player.reset_physics_interpolation()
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
	if exit.finishes_sector and _campaign:
		EventBus.mission_completed.emit(GameState.run_stats)
		return
	var level_id := exit.target_level
	var target := exit.target_cell
	if level_id.is_empty():
		level_id = GameState.level_id
		target = current_cell + _offset_for(exit.direction)
		if not current_level or not current_level.rooms.has(target):
			return
	var _loaded := await travel_to(level_id, target, _opposite(exit.direction))


func can_restore(level_id: String, cell: Vector2i) -> bool:
	return not _transitioning and catalog != null and catalog.can_restore(level_id, cell)


# Gère aussi le retour à l’écran précédent en cas d’échec.
# Les appelants qui enchaînent une action peuvent vérifier le résultat.
func travel_to(level_id: String, cell: Vector2i,
		arrival_side: RoomExit.Direction = RoomExit.Direction.NONE, request: Dictionary = {}) -> bool:
	if _transitioning:
		return false
	_prefetch.clear()
	set_process(false)
	_transitioning = true
	_set_player_locked(true)
	await _fade(1.0)

	if not _switch_level(level_id, cell, request):
		UIRouter.toast(tr("LOAD FAILED"))
		if not is_instance_valid(current_room):
			# Un premier chargement défaillant ne doit jamais relâcher le joueur.
			UIRouter.return_to_title()
			return false
		await _fade(0.0)
		_transitioning = false
		_set_player_locked(false)
		return false

	_spawn_player(arrival_side)
	var persist := _campaign and not TravelRequest.is_snapshot(request)
	if not GameState.begin_room(player.health.current, arrival_side, persist):
		UIRouter.toast(tr("SAVE FAILED"))
	CameraRig.apply(current_room, player_camera)
	_prefetch_neighbors()

	await get_tree().process_frame
	_set_player_locked(false)
	await _fade(0.0)
	_transitioning = false
	return true


func _unload_room() -> void:
	if is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null


func _switch_level(level_id: String, cell: Vector2i, request: Dictionary) -> bool:
	var level := _catalog_level(level_id)
	if level == null or not level.rooms.has(cell):
		return false

	var path: String = level.rooms[cell]
	var room := LevelCatalog.instantiate_room(_scene_for(path))
	if room == null:
		return false

	# Un transfert de salle conserve la scène principale et son joueur.
	if is_instance_valid(current_room):
		TimeDirector.reset_effects()
		player.reset_room_combat()
	_unload_room()
	if TravelRequest.is_snapshot(request):
		GameState.restore(request)
		var hp: int = request[TravelRequest.HP]
		player.health.current = mini(player.health.max_health, hp)
	elif request.get(TravelRequest.MODE) == TravelRequest.MODE_NEW:
		GameState.reset()
	elif request.get(TravelRequest.MODE) == TravelRequest.MODE_REPLAY:
		for key: String in GameState.flags.keys():
			if key.begins_with(level_id + "/"):
				var _removed := GameState.flags.erase(key)
		GameState.reset_attempt()
	elif level_id != GameState.level_id or request.get(TravelRequest.MODE) == TravelRequest.MODE_NEXT:
		GameState.reset_attempt()
	current_level = level
	GameState.level_id = level_id
	GameState.room_cell = cell
	current_cell = cell

	room.cell = cell
	room_container.add_child(room)
	current_room = room
	Signals.attach(room.exit_requested, _on_exit_requested)
	return true


# Comme pour le niveau, charger les scripts sur le thread principal sous le fondu.
func _scene_for(path: String) -> PackedScene:
	if _room_cache.has(path):
		_touch_cache(path)
		return _room_cache[path]
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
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
		var _removed := _room_cache.erase(evicted)


func _touch_cache(path: String) -> void:
	_cache_order.erase(path)
	_cache_order.append(path)


# Répartir les chargements voisins sur plusieurs images pendant le fondu.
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
		if not path.is_empty() and not _room_cache.has(path) and not _prefetch.has(path):
			_prefetch.append(path)
	set_process(not _prefetch.is_empty())


func _process(_delta: float) -> void:
	if not _prefetch.is_empty():
		var path: String = _prefetch.pop_front()
		if not _scene_for(path):
			push_warning("Préchargement impossible %s" % path)
	if _prefetch.is_empty():
		set_process(false)


func _spawn_player(arrival_side: RoomExit.Direction) -> void:
	var spawn: Marker2D = (
		current_room.get_start_marker() if arrival_side == RoomExit.Direction.NONE
		else current_room.get_entry(arrival_side))
	if spawn == null:
		push_warning("WorldManager : entrée manquante côté %d en %s" % [arrival_side, current_cell])
		spawn = current_room.get_start_marker()
	_last_spawn = spawn.global_position if spawn else current_room.global_position + Vector2(640, 360)
	player.global_position = _last_spawn
	player.reset_physics_interpolation()
	player.velocity = Vector2.ZERO
	# Le Facing est horizontal : on ne l'oriente que pour les arrivées latérales.
	if arrival_side == RoomExit.Direction.LEFT or arrival_side == RoomExit.Direction.RIGHT:
		player.facing.set_direction(1 if arrival_side == RoomExit.Direction.LEFT else -1)


func _set_player_locked(locked: bool) -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT


func _fade(target_alpha: float) -> void:
	if target_alpha > 0.0:
		fade_rect.visible = true
	var tween := create_tween().set_ignore_time_scale(true)
	var _fade_rect := tween.tween_property(fade_rect, "modulate:a", target_alpha, fade_duration)
	await tween.finished
	if not is_inside_tree():
		return
	if target_alpha <= 0.0:
		fade_rect.visible = false

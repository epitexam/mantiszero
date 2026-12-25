extends Node2D

const Signals := preload("res://scripts/components/signal_link.gd")

# WorldManager : orchestre plusieurs niveaux (LevelData) et charge une salle
# à la fois depuis leur grille Dictionary[Vector2i, String].
# Le joueur est persistant, les salles jetables, l'état vit dans GameState.
# Les transitions sont préparées avant toute mutation et libèrent toujours
# le verrou de transition, le fondu et le joueur en cas d'échec.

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
var _room_cache := RoomCache.new()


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
	GameState.advance_active_time(1.0 / Engine.physics_ticks_per_second)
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
	var result := await _perform_travel(level_id, cell, arrival_side, request)
	return result.ok


func _perform_travel(level_id: String, cell: Vector2i,
		arrival_side: RoomExit.Direction, request: Dictionary) -> TravelResult:
	if _transitioning:
		return TravelResult.failure()
	_room_cache.clear_prefetch()
	set_process(false)
	_transitioning = true
	_set_player_locked(true)
	await _fade(1.0)

	var had_room := is_instance_valid(current_room)
	if not _switch_level(level_id, cell, request):
		await _fail_travel(had_room)
		return TravelResult.failure(not had_room, tr("LOAD FAILED"))

	_last_spawn = RoomSpawner.spawn(player, current_room, arrival_side, current_cell)
	var persist := _campaign and not TravelRequest.is_snapshot(request)
	if not GameState.begin_room(player.health.current, arrival_side, persist):
		EventBus.travel_failed.emit(tr("SAVE FAILED"), false)
	CameraRig.apply(current_room, player_camera)
	_prefetch_neighbors()

	await get_tree().process_frame
	_set_player_locked(false)
	await _fade(0.0)
	_transitioning = false
	return TravelResult.success()


func _fail_travel(had_room: bool) -> void:
	if had_room:
		await _fade(0.0)
	else:
		fade_rect.visible = false
		fade_rect.modulate.a = 0.0
	_transitioning = false
	_set_player_locked(false)
	EventBus.travel_failed.emit(tr("LOAD FAILED"), not had_room)


func _unload_room() -> void:
	if is_instance_valid(current_room):
		current_room.queue_free()
		current_room = null


func _switch_level(level_id: String, cell: Vector2i, request: Dictionary) -> bool:
	var level := _catalog_level(level_id)
	if level == null or not level.rooms.has(cell):
		return false
	var path: String = level.rooms[cell]
	if not GameState.validate_travel(request):
		return false
	var room := LevelCatalog.instantiate_room(_room_cache.room_scene(path))
	if room == null:
		return false
	if not GameState.apply_travel(level_id, cell, request):
		return false

	# Un transfert de salle conserve la scène principale et son joueur.
	if is_instance_valid(current_room):
		TimeDirector.reset_effects()
		player.reset_room_combat()
	_unload_room()
	if TravelRequest.is_snapshot(request):
		var hp: int = request[TravelRequest.HP]
		player.health.current = mini(player.health.max_health, hp)
	current_level = level
	current_cell = cell

	room.cell = cell
	room_container.add_child(room)
	current_room = room
	Signals.attach(room.exit_requested, _on_exit_requested)
	return true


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
		_room_cache.queue_prefetch(path)
	set_process(_room_cache.has_pending())


func _process(_delta: float) -> void:
	if _room_cache.has_pending():
		var failed := _room_cache.prefetch_step()
		if not failed.is_empty():
			push_warning("Préchargement impossible %s" % failed)
	if not _room_cache.has_pending():
		set_process(false)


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

class_name RoomSpawner
extends RefCounted

# Résolution et application du point d'apparition du joueur dans une salle.


static func spawn(player: Player, room: Room,
		arrival_side: RoomExit.Direction, cell: Vector2i) -> Vector2:
	var marker := resolve(room, arrival_side, cell)
	var target := marker.global_position if marker else room.global_position + Vector2(640, 360)
	player.global_position = target
	player.reset_physics_interpolation()
	player.velocity = Vector2.ZERO
	# Le Facing est horizontal : on ne l'oriente que pour les arrivées latérales.
	if arrival_side == RoomExit.Direction.LEFT or arrival_side == RoomExit.Direction.RIGHT:
		player.facing.set_direction(1 if arrival_side == RoomExit.Direction.LEFT else -1)
	return target


static func resolve(room: Room, arrival_side: RoomExit.Direction, cell: Vector2i) -> Marker2D:
	var marker: Marker2D = (
		room.get_start_marker() if arrival_side == RoomExit.Direction.NONE
		else room.get_entry(arrival_side))
	if marker == null:
		push_warning("WorldManager : entrée manquante côté %d en %s" % [arrival_side, cell])
		marker = room.get_start_marker()
	return marker

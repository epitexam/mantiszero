extends TestCase

const Sandbox := preload("res://scripts/levels/sandbox.gd")
const Panels := preload("res://scripts/ui/debug/entity_panels.gd")
const RoomSpawner := preload("res://scripts/levels/room_spawner.gd")

# Passe à 10 ticks physiques par seconde pour révéler les hypothèses de pas
# fixe dans le déplacement, les téléportations et la prévision du guide.
# Le réglage moteur est restauré avant de quitter.

const TARGET_HZ := 10

var _previous_hz := 60


func _ready() -> void:
	_run.call_deferred()


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _previous_hz


func _run() -> void:
	_previous_hz = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = TARGET_HZ
	await tree.physics_frame
	check("10 TPS : cadence appliquée", Engine.physics_ticks_per_second == TARGET_HZ)
	var scene := (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate() as Sandbox
	tree.root.add_child(scene)
	var player := scene.get_node("Player") as Player
	var grunt := scene.get_node("Grunt") as Grunt
	var room := scene.get_node("Room") as Room
	var spawn_point := player.global_position
	grunt.attack_period = 999
	grunt.chase_speed = 0
	player.position = Vector2(180, 656)
	await ticks(4)
	await _probe_movement(player)
	await _probe_teleport(player, room, spawn_point)
	await _probe_guide(player, grunt)
	Debug.toggle()
	scene.queue_free()
	await ticks(2)
	Engine.physics_ticks_per_second = _previous_hz
	check("10 TPS : réglage restauré", Engine.physics_ticks_per_second == _previous_hz)
	print("LOW TPS ", failures)
	tree.quit(1 if failures else 0)


func _probe_movement(player: Player) -> void:
	var xs: Array[float] = [player.position.x]
	Input.action_press("move_right")
	for i in 5:
		await tree.physics_frame
		xs.append(player.position.x)
	Input.action_release("move_right")
	var deltas: Array[float] = []
	for i in range(1, xs.size()):
		deltas.append(xs[i] - xs[i - 1])
	check("10 TPS : déplacement initial accéléré",
			deltas[0] > 0.0 and deltas[0] < deltas[1])
	check("10 TPS : vitesse de course constante par tick",
			absf(deltas[-1] - 28.0) < 0.1 and absf(deltas[-2] - 28.0) < 0.1)
	check("10 TPS : joueur au sol pendant la course", player.is_on_floor())
	await ticks(3)


func _probe_teleport(player: Player, room: Room, spawn_point: Vector2) -> void:
	var destination := Vector2(180, 656)
	player.global_position = destination
	player.reset_physics_interpolation()
	check("10 TPS : téléportation directe exacte",
			player.global_position.is_equal_approx(destination))
	var entries := Node2D.new()
	entries.name = "Entries"
	var entry := Marker2D.new()
	entry.name = "Entry_Right"
	entry.position = Vector2(400, 656)
	entries.add_child(entry)
	room.add_child(entries)
	var target := RoomSpawner.spawn(player, room, RoomExit.Direction.RIGHT, Vector2i.ZERO)
	check("10 TPS : spawn réinitialise position, vitesse et regard",
			player.global_position.is_equal_approx(target)
			and target.is_equal_approx(entry.global_position)
			and player.velocity.is_zero_approx()
			and player.facing.direction == -1)
	entries.queue_free()
	player.global_position = Vector2(300, 656)
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	await ticks(3)
	player.global_position = Vector2(300, room.camera_bounds.end.y + 250.0)
	await tree.physics_frame
	check("10 TPS : chute hors salle replacée au spawn",
			player.global_position.distance_to(spawn_point) < 0.5)
	player.position = Vector2(300, 656)
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	await ticks(4)


func _probe_guide(player: Player, grunt: Grunt) -> void:
	Debug.set_mode(Debug.Mode.FIELD)
	Debug.toggle()
	var panels := Debug.overlay().get_node("EntityPanels") as Panels
	player.position = Vector2(300, 656)
	grunt.position = Vector2(336, 656)
	grunt.velocity = Vector2.ZERO
	player.velocity = Vector2.ZERO
	await ticks(4)
	var id := grunt.get_instance_id()
	grunt._set_phase(grunt.Phase.WINDUP)
	await tree.physics_frame
	if not panels.guides.has(id):
		check("10 TPS : guide présent", false)
		return
	var guide: Panels.Guide = panels.guides[id]
	var delay := guide.impact_ticks
	check("10 TPS : prévision dimensionnée pour 10 TPS",
			guide.cue == Panels.Guide.Cue.WAIT and delay > 1
			and guide.perfect_ticks == 1 and guide.impacts.size() == 1)
	if delay <= 1:
		return
	await ticks(delay - 2)
	guide = panels.guides[id]
	check("10 TPS : pas de contact avant le tick annoncé",
			guide.impact_ticks == 2 and not grunt.hitbox.has_contact(player, 0))
	await tree.physics_frame
	guide = panels.guides[id]
	var hp_before := player.health.current
	check("10 TPS : cue NOW sur le dernier tick",
			guide.cue == Panels.Guide.Cue.NOW and guide.impact_ticks == 1
			and guide.perfect_ticks == 1
			and not grunt.hitbox.has_contact(player, 0))
	await tree.physics_frame
	check("10 TPS : contact au tick annoncé",
			grunt.hitbox.has_contact(player, 0) and player.health.current < hp_before)

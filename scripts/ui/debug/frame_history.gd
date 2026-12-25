extends "res://scripts/autoload/trace_contracts.gd".Frames

# Un instantané par tick de simulation. Ne jamais conserver les nœuds de la salle.
const Attack := preload("res://scripts/player/states/attack.gd")
const ACTIONS := [&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"dash", &"dodge", &"attack", &"heavy", &"guard"]

var _head := 0
var _frames: Array[Dictionary] = []
var _events: Array[String] = []
var _consumed: Array[String] = []
var _held: Array[String] = []


func _init() -> void:
	if _frames.resize(CAPACITY) != OK:
		push_error("Allocation impossible pour l’historique des commandes")


func clear() -> void:
	count = 0
	_head = 0
	offset = 0
	_held.clear()
	_events.clear()
	_consumed.clear()


func at(age: int) -> Dictionary:
	if age < 0 or age >= count:
		return {}
	return _frames[posmod(_head - 1 - age, CAPACITY)]


func newly_held(action: StringName) -> bool:
	return Input.is_action_pressed(action) and not _held.has(action)


func consumed(action: StringName) -> void:
	_consumed.append(action)


func contact(source: Combatant, target: Combatant, frame: HitboxFrame, outcome: String) -> void:
	var group := "G%d" % frame.hit_group if frame != null else "-"
	var origin := String(source.name) if is_instance_valid(source) else "?"
	_events.append("%s > %s  %s  %s" % [origin, target.name, group, outcome])


func capture(player: Player) -> void:
	var held: Array[String] = []
	var edges: Array[String] = []
	for action: StringName in ACTIONS:
		var down := Input.is_action_pressed(action)
		if down:
			held.append(action)
		# Une transition maintenue peut précéder le signal just_released d'un tick.
		var was_down := _held.has(action)
		var tap := not down and not was_down and Input.is_action_just_pressed(action)
		if tap or (down and not was_down):
			edges.append("+" + action)
		if tap or (not down and was_down):
			edges.append("-" + action)
	_held = held
	var snapshot := {
		"tick": Engine.get_physics_frames(), "scale": Engine.time_scale, "hitstop": TimeDirector.hitstop_active,
		"held": " ".join(held), "edges": " ".join(edges),
		"used": " ".join(_consumed), "events": PackedStringArray(_events),
		"active": false, "cancels": "", "state": "-", "attack": "-", "buffer": "-", "windows": "-", "target": "-",
	}
	if player != null and player.is_node_ready():
		var state := player.state_machine.current_state
		var attack := state as Attack
		snapshot.combat = {
			"style": player.flow.rank(), "tension": player.flow.tension,
			"guard": player.flow.guard, "air_left": player.flow.air_left,
			"confirm_ms": roundi(player.flow.confirm_left * 1000),
			"parry_ms": roundi(player.flow.parry_left * 1000),
		}
		snapshot.state = "%s  HP %d" % [String(state.name) if state else "?", player.health.current]
		snapshot.buffer = player.input_buffer.debug_text()
		snapshot.attack = player.attack_hitbox.debug_window()
		snapshot.active = player.attack_hitbox.is_active()
		if attack:
			snapshot.cancels = attack.debug_cancels()
			if snapshot.attack == "-":
				snapshot.attack = attack.debug_move() + " RECOVERY"
		snapshot.windows = "%d / %d ms" % [roundi(player.invulnerability.get_remaining() * 1000),
				roundi(player.invulnerability.perfect_remaining() * 1000)]
		var nearest: Enemy = null
		var distance := INF
		for node in player.get_tree().get_nodes_in_group(GameGroups.ENEMY):
			var enemy := node as Enemy
			if not enemy or not enemy.is_node_ready() or enemy.is_queued_for_deletion():
				continue
			var d := player.global_position.distance_squared_to(enemy.global_position)
			if d < distance:
				distance = d
				nearest = enemy
		if nearest:
			var phase: String = nearest.debug_phase()
			snapshot.target = "%s  HP %d  %s" % [nearest.name, nearest.health.current, phase]
	_frames[_head] = snapshot
	_head = (_head + 1) % CAPACITY
	count = mini(count + 1, CAPACITY)
	offset = 0
	_events.clear()
	_consumed.clear()

extends RefCounted

const GruntScript := preload("res://scripts/enemies/grunt.gd")
const DodgeProjection := preload("res://scripts/ui/debug/dodge_projection.gd")
const MAX_SECONDS := 5

enum Cue { NONE, WAIT, NOW, BLOCKED, OUT_OF_RANGE, FROZEN, DODGING, SAME_TICK, LATER, APPROACH }


class Impact:
	var tick: int
	var group: int
	var time: float

	func _init(at_tick: int, hit_group: int, active_time: float) -> void:
		tick = at_tick
		group = hit_group
		time = active_time


var cue := Cue.NONE
var simultaneous := 1
var impact_ticks := -1
var perfect_ticks := 0
var impacts: Array[Impact] = []
var impact_time := 0.0
var wind_time := 0.0


func read(grunt: GruntScript, path: DodgeProjection, dodge: DodgeProjection) -> void:
	if not grunt.attack_data or not grunt.can_process() or not grunt.is_physics_processing():
		return
	if not grunt.is_attacking() or (not grunt.is_winding_up() and not grunt.hitbox.playing):
		return
	var player := path.player
	var hz := Engine.physics_ticks_per_second
	var protection := minf(player.movement.perfect_window, player.movement.dodge_iframes)
	perfect_ticks = ceili((protection - 0.000001) * hz)
	wind_time = grunt.windup_time
	# Une esquive déjà en cours perd un tick avant le prochain scan.
	var remaining := player.invulnerability.perfect_remaining() - 1.0 / hz
	impacts = _forecast(grunt, path, hz * MAX_SECONDS, remaining)
	if impact_ticks < 0:
		return
	if not impacts.is_empty():
		_select(impacts)
	if TimeDirector.hitstop_active:
		cue = Cue.FROZEN
	elif impacts.is_empty():
		cue = Cue.OUT_OF_RANGE
	elif player.can_perfect_dodge():
		cue = Cue.DODGING
	elif perfect_ticks <= 0 or player.dodge_cooldown_timer > float(impact_ticks) / hz:
		cue = Cue.BLOCKED
	elif impact_ticks > perfect_ticks:
		cue = Cue.WAIT
	elif not player.can_dodge_next_tick():
		cue = Cue.BLOCKED
	else:
		# L'appui peut modifier le côté visé, arrêter la chute ou traverser
		# la cible. Ne donner le feu vert que si cette branche touche aussi.
		var confirmed := _forecast(grunt, dodge, perfect_ticks, protection)
		if confirmed.is_empty():
			cue = Cue.APPROACH
		else:
			_select(confirmed)
			cue = Cue.NOW


func _select(contacts: Array[Impact]) -> void:
	impact_ticks = contacts[0].tick
	impact_time = contacts[0].time
	simultaneous = 0
	for contact in contacts:
		if contact.tick != impact_ticks:
			break
		simultaneous += 1


func _forecast(grunt: GruntScript, path: DodgeProjection, horizon: int, perfect_left: float) -> Array[Impact]:
	var contacts: Array[Impact] = []
	var box := grunt.hitbox
	var winding := grunt.is_winding_up()
	var pending: Array[HitboxFrame] = []
	var groups: Dictionary[int, bool] = {}
	for segment in grunt.attack_data.hitbox_frames:
		if segment and segment.rect.has_area() and segment.frame_end >= segment.frame_start:
			if winding or not box.has_contact(path.player, segment.hit_group):
				pending.append(segment)
				groups[segment.hit_group] = true
	if pending.is_empty():
		return contacts
	var body := DodgeProjection.Body.new(grunt)
	var machine := path.player.state_machine
	var player_first := machine.process_physics_priority < grunt.process_physics_priority
	if machine.process_physics_priority == grunt.process_physics_priority:
		player_first = grunt.is_greater_than(machine)
	var pose := box.global_transform
	var probe := path.probe
	var timer := grunt.phase_time
	var frame := 0.0 if winding else box.elapsed_frames
	var last := -1 if winding else box.last_frame
	var slow := TimeDirector.slow_ticks_remaining()
	var hz := Engine.physics_ticks_per_second
	for tick in range(1, horizon + 1):
		var dt := (TimeDirector.bullet_factor if tick <= slow else 1.0) / hz
		timer += dt
		if not winding and timer >= grunt.active_time:
			break
		var previous := pose
		if winding and not grunt.facing.locked:
			var target_x := path.at(tick if player_first else tick - 1).x
			if (target_x - body.position.x) * pose.x.x < 0:
				pose.x = -pose.x
		var before := body.position
		body.speed = grunt.coasting_velocity(body.speed, dt)
		body.advance(dt)
		pose.origin += body.position - before
		if winding:
			if timer >= grunt.windup_time:
				wind_time = timer
				timer = 0.0
				winding = false
			# play() commence à scanner F0 au tick suivant.
			continue

		var index := floori(frame + 0.00001)
		var first := mini(index, last + 1)
		var position := path.at(tick)
		var travel := position - path.at(tick - 1)
		var origin := path.dodge_origin if (tick - 1.0) / hz + 0.000001 < perfect_left else Vector2.INF
		for segment in pending:
			if not groups.has(segment.hit_group) or not segment.overlaps_scan(first, index):
				continue
			# Conserver l'heure du premier volume même s'il est hors de portée.
			if impact_ticks < 0:
				impact_ticks = tick
				impact_time = timer
			probe.prepare(segment, pose, previous, last, box.sweep_limit)
			if box.would_touch_at(probe, path.player.hurtbox, position, travel, origin):
				contacts.append(Impact.new(tick, segment.hit_group, timer))
				groups.erase(segment.hit_group)
		last = index
		frame += (1.0 / hz if box.real_time else dt) * 60.0
		if groups.is_empty():
			break
	return contacts

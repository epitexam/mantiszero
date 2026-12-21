extends RefCounted

# Prévision au prochain tick d'entrée, à positions constantes. Le joueur
# conserve ses cinq ticks réels même si la préparation du Grunt ralentit.
enum Cue { NONE, WAIT, NOW, BLOCKED, OUT_OF_RANGE, FROZEN, DODGING }

var cue := Cue.NONE
var impact_ticks := -1
var perfect_ticks := 0
var first_frame := 0


func read(grunt: Grunt, player: Player) -> void:
	if not player or not grunt.attack_data or grunt._phase not in [Grunt.Phase.WINDUP, Grunt.Phase.ACTIVE]:
		return
	first_frame = -1
	for segment in grunt.attack_data.hitbox_frames:
		if segment and segment.rect.has_area() and segment.frame_end >= segment.frame_start:
			first_frame = segment.frame_start if first_frame < 0 else mini(first_frame, segment.frame_start)
	if first_frame < 0:
		return
	impact_ticks = _until_impact(grunt)
	if impact_ticks <= 0:
		return
	var protection := minf(player.movement.perfect_window, player.movement.dodge_iframes)
	perfect_ticks = ceili(protection * Engine.physics_ticks_per_second - 0.00001)
	if TimeDirector.hitstop_active:
		cue = Cue.FROZEN
	elif player.can_perfect_dodge():
		cue = Cue.DODGING
	elif not _in_reach(grunt, player):
		cue = Cue.OUT_OF_RANGE
	elif impact_ticks > perfect_ticks:
		cue = Cue.WAIT
	elif not can_start(player):
		cue = Cue.BLOCKED
	else:
		cue = Cue.NOW


func _until_impact(grunt: Grunt) -> int:
	# play() active le traitement de la hitbox pour le tick suivant.
	# Reproduire les additions du Grunt évite un décalage d'un tick aux
	# bornes flottantes. La première frame scannée par Hitbox est F0.
	var winding := grunt.is_winding_up()
	if not winding and (not grunt.hitbox._playing or grunt.hitbox._last_index >= first_frame):
		return -1
	var timer := grunt._timer
	var frame := 0.0 if winding else grunt.hitbox._elapsed_frames
	var slow := TimeDirector.slow_ticks_remaining()
	var hz := Engine.physics_ticks_per_second
	for tick in range(1, hz * 5 + 1):
		var dt := (TimeDirector.bullet_factor if tick <= slow else 1.0) / hz
		timer += dt
		if winding:
			if timer >= grunt.windup_time:
				timer = 0.0
				winding = false
		elif timer >= grunt.active_time:
			break
		elif floori(frame + 0.00001) >= first_frame:
			return tick
		else:
			frame += dt * 60.0
	return -1


func _in_reach(grunt: Grunt, player: Player) -> bool:
	var hurt := player.get_node("Hurtbox") as Hurtbox
	if not hurt.monitorable or hurt.collider.disabled or not (hurt.collision_layer & grunt.hitbox.collision_mask_bits):
		return false
	var body := hurt.collider.global_transform * hurt.collider.shape.get_rect()
	for segment in grunt.attack_data.hitbox_frames:
		if segment and segment.frame_start == first_frame and segment.frame_end >= first_frame:
			var strike := grunt.hitbox.global_transform * segment.rect
			if strike.intersects(body, true):
				return Combat.clear_path(grunt, grunt.global_position, player.global_position)
	return false


static func can_start(player: Player) -> bool:
	if not player.can_process() or player.dodge_cooldown_timer > 1.0 / Engine.physics_ticks_per_second:
		return false
	if not player.is_on_floor() and player.air_dodges_left == 0:
		return false
	var state := player.state_machine.current_state
	match state.name:
		&"Attack":
			var next: float = state._elapsed + 1.0 / Engine.physics_ticks_per_second
			return state.allows_dodge(floori(next * 60.0 + 0.00001))
		&"WallJump":
			return player.wall_lock_timer <= 1.0 / Engine.physics_ticks_per_second
		&"Crouch":
			return player.can_stand()
		&"Idle", &"Run", &"Guard", &"Jump", &"DoubleJump", &"Fall", &"Dash", &"AirDash":
			return true
	return false

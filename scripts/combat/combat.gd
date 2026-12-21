extends Node

# Autoload "Combat" : résolution centralisée des hits.
# Invulnérabilité (perfect dodge), dégâts, hitstop, événements.
# C'est la seule source de vérité pour ce qui arrive quand un hit touche.


func resolve(result: HitResult) -> void:
	if result == null or result.defender == null:
		return
	var defender := result.defender

	# Les i-frames filtrent ici, pas en désactivant la hurtbox.
	# La fenêtre perfect survit un peu aux i-frames (near-miss) : un hit qui
	# arrive pendant cette grâce compte comme esquive parfaite et est ignoré.
	if defender.can_perfect_dodge():
		if Debug.recording:
			Debug.history.contact(result.attacker, defender, result.hit_frame, "PERFECT")
		defender.notify_dodged_hit(result)
		return
	if defender.is_invulnerable():
		if Debug.recording:
			Debug.history.contact(result.attacker, defender, result.hit_frame, "I-FRAMES")
		return

	defender.take_hit(result)
	if Debug.recording:
		Debug.history.contact(result.attacker, defender, result.hit_frame, "HIT %d" % result.damage_dealt)
	if defender.is_in_group(&"player") and result.hit_frame != null:
		GameState.record_stat(&"damage_taken", result.hit_frame.damage)
	EventBus.hit_resolved.emit(result)

	if result.hit_frame and result.hit_frame.hitstop > 0.0:
		TimeDirector.freeze(result.hit_frame.hitstop)

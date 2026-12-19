extends Node

# Autoload "Combat" : résolution centralisée des hits.
# Invulnérabilité (perfect dodge), dégâts, hitstop, événements.
# C'est la seule source de vérité pour ce qui arrive quand un hit touche.


func resolve(result: HitResult) -> void:
	if result == null or result.defender == null:
		return
	var defender := result.defender

	# Les i-frames filtrent ici, pas en désactivant la hurtbox.
	if defender.is_invulnerable():
		# Seule la fenêtre perfect du dodge déclenche la récompense :
		# les i-frames post-hit ne comptent pas.
		if defender.can_perfect_dodge():
			defender.notify_dodged_hit(result)
		return

	defender.take_hit(result)

	if result.hit_frame and result.hit_frame.hitstop > 0.0:
		TimeDirector.freeze(result.hit_frame.hitstop)

	EventBus.hit_landed.emit(result)

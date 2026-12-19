extends Node

# Autoload "Combat" : résolution centralisée des hits.
# Invulnérabilité (perfect dodge), dégâts, hitstop, événements.
# C'est la seule source de vérité pour ce qui arrive quand un hit touche.


func resolve(result: HitResult) -> void:
	if result == null or result.defender == null:
		return
	var defender := result.defender

	# Les i-frames filtrent ici, pas en désactivant la hurtbox.
	if defender.has_method("is_invulnerable") and defender.is_invulnerable():
		# Seule la fenêtre perfect du dodge déclenche la récompense :
		# les i-frames post-hit ne comptent pas.
		if (defender.has_method("can_perfect_dodge") and defender.can_perfect_dodge()
				and defender.has_method("notify_dodged_hit")):
			defender.notify_dodged_hit(result)
		return

	if defender.has_method("take_hit"):
		defender.take_hit(result)

	if result.hit_frame and result.hit_frame.hitstop > 0.0:
		TimeDirector.freeze(result.hit_frame.hitstop)

	EventBus.hit_landed.emit(result)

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
		if defender.has_method("notify_dodged_hit"):
			defender.notify_dodged_hit(result)
		return

	if defender.has_method("take_hit"):
		defender.take_hit(result)

	if result.attack_data and result.attack_data.hitstop > 0.0:
		Hitstop.freeze(result.attack_data.hitstop)

	EventBus.hit_landed.emit(result)

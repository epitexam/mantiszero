extends Node

# Autoload "Combat" : résolution centralisée des hits.
# Invulnérabilité (perfect dodge), dégâts, hitstop, événements.
# C'est la seule source de vérité pour ce qui arrive quand un hit touche.


func resolve(result: HitResult) -> void:
	if result == null or result.defender == null:
		return
	var defender := result.defender

	# Les i-frames filtrent ici, pas en désactivant la hurtbox.
	# Tester le perfect avant la protection ordinaire. Le premier contact
	# consomme la récompense sans supprimer les i-frames restantes.
	if defender.can_perfect_dodge():
		if Debug.recording:
			Debug.history.contact(result.attacker, defender, result.hit_frame, "NEAR MISS" if result.near_miss else "PERFECT")
		defender.notify_dodged_hit(result)
		return
	if result.near_miss:
		return
	if defender.is_invulnerable():
		if Debug.recording:
			Debug.history.contact(result.attacker, defender, result.hit_frame, "I-FRAMES")
		return

	var defense := defender.defend(result)
	if not defense.is_empty():
		if Debug.recording:
			Debug.history.contact(result.attacker, defender, result.hit_frame, defense)
		if defense != "BREAK":
			return
	defender.take_hit(result)
	if result.attacker is Player and result.damage_dealt > 0:
		var player := result.attacker as Player
		player.flow.confirm(player, result)
	if Debug.recording:
		Debug.history.contact(result.attacker, defender, result.hit_frame, "HIT %d" % result.damage_dealt)
	if defender.is_in_group(GameGroups.PLAYER) and result.hit_frame != null:
		GameState.record_stat(&"damage_taken", result.hit_frame.damage)
	EventBus.hit_resolved.emit(result)

	if result.hit_frame and result.hit_frame.hitstop > 0.0:
		TimeDirector.freeze_on_contact(result.hit_frame.hitstop)


# Les origines des combattants sont aux pieds. Viser le torse pour éviter le sol.
func clear_path(source: Node2D, start: Vector2, end: Vector2) -> bool:
	var torso := Vector2(0, -32)
	var ray := PhysicsRayQueryParameters2D.create(start + torso, end + torso, 1)
	ray.hit_from_inside = true
	var space := source.get_world_2d().direct_space_state
	var ignored: Array[RID] = []
	while true:
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			return true
		var collider: Object = hit.collider
		var body := collider as CollisionObject2D
		if not body:
			return false
		var index: int = hit.shape
		var shape := body.shape_owner_get_owner(body.shape_find_owner(index)) as CollisionShape2D
		if not shape or not shape.one_way_collision:
			return false
		ignored.append(hit.rid)
		ray.exclude = ignored
	return false

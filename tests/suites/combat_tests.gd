extends "res://tests/suites/movement_tests.gd"


func _test_combat_routes() -> void:
	var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var p: Player = scene.get_node("Player")
	var enemy: Grunt = scene.get_node("Grunt")
	enemy.set_physics_process(false)
	enemy.health.max_health = 500
	enemy.health.current = 500
	enemy.position = p.position + Vector2(36, 0)
	await _wait(5)
	await _tap("attack", 1, 1)
	await _tap("heavy", 1)
	await _wait_until(func() -> bool: return p.combo.attack == p.first_attack.heavy_followup, 15)
	_check("Route légère-lourde et confirmation", p.combo.attack == p.first_attack.heavy_followup and p.flow.tension == 12)
	await _wait(34)
	_check("Style : deux coups distincts", p.flow.rank() != "D" and p.flow.tension == 24)
	enemy.position = p.position + Vector2(38, 0)
	await _tap("heavy", 1, 2)
	_check("Lourde neutre", p.combo.attack == p.flow.HEAVY)
	await _wait(40)

	enemy.position = p.position + Vector2(34, 0)
	p.facing.set_direction(1)
	await _tap("guard", 2)
	var strike := HitResult.new(p)
	strike.hit_frame = HitboxFrame.new()
	strike.direction = -1
	strike.attacker = enemy
	var hp: int = p.health.current
	Combat.resolve(strike)
	_check("Parade parfaite : contre armé", p.flow.counter_left > 0 and p.health.current == hp)
	await _tap("attack", 1, 12)
	_check("Contre confirmé", p.combo.attack == p.flow.COUNTER and p.flow.counter_left == 0 and p.flow.confirm_left > 0)
	await _wait(30)
	Input.action_press("guard")
	await _wait(10)
	Combat.resolve(strike)
	_check("Garde tenue : absorption frontale", p.health.current == hp and p.flow.guard == 76)
	strike.hit_frame.guard_damage = 100
	Combat.resolve(strike)
	Input.action_release("guard")
	_check("Garde brisée : dégâts et sortie", p.health.current < hp and not p.flow.guarding)
	await _wait(45)

	enemy.position = p.position + Vector2(40, 0)
	enemy.facing.set_direction(-1)
	enemy.call("_set_phase", enemy.Phase.GUARD)
	var blow := HitResult.new(enemy)
	blow.hit_frame = HitboxFrame.new()
	blow.hit_frame.hitstop = 0
	blow.direction = 1
	var before: int = enemy.health.current
	Combat.resolve(blow)
	_check("Grunt : garde frontale", enemy.health.current == before)
	blow.hit_frame.guard_damage = 110
	Combat.resolve(blow)
	_check("Grunt : brise-garde", enemy.health.current < before and enemy.debug_phase() == "STAGGER")

	enemy.health.current = 40
	p.flow.tension = 59
	_check("Exécution : tension insuffisante", p.flow.target_for_finish(p) == null)
	p.flow.tension = 60
	Input.action_press("move_down")
	await _tap("heavy", 2)
	Input.action_release("move_down")
	await _wait(14)
	_check("Exécution : cible éliminée, coût unique", not is_instance_valid(enemy) and p.flow.tension == 0)
	await _wait(35)
	var dummy: Enemy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	scene.add_child(dummy)
	dummy.position = p.position + Vector2(36, 0)
	Input.action_press("move_up")
	await _tap("heavy", 2)
	Input.action_release("move_up")
	await _wait_until(func() -> bool: return p.flow.confirm_left > 0, 15)
	_check("Launcher : cible projetée", p.combo.attack == p.flow.LAUNCH and dummy.velocity.y < 0)
	await _tap("jump", 7, 2)
	_check("Launcher : saut annulant la récupération", not p.is_on_floor() and p.velocity.y < 0)
	await _tap("attack", 1, 7)
	_check("Aérien : première volée", p.combo.attack == p.flow.AIR and p.flow.air_left == 2)
	await _tap("attack", 1, 9)
	_check("Aérien : deuxième volée", p.combo.attack == p.flow.AIR.next_attack)
	await _tap("heavy", 1, 10)
	_check("Aérien : pilon et projection", p.combo.attack == p.flow.SLAM and dummy.velocity.y > 0)
	await _wait(35)
	_check("Aérien : recharge au sol", p.is_on_floor() and p.flow.air_left == 3)
	# Même coup répété : moins de style, pas de double récompense par groupe.
	var flow := CombatFlow.new()
	var hit := HitResult.new(dummy)
	hit.damage_dealt = 3
	p.combo.register(p.first_attack)
	flow.begin_move(p.first_attack)
	flow.confirm(p, hit)
	flow.confirm(p, hit)
	_check("Style : score unique par attaque", flow.style == 24 and flow.tension == 12)
	flow.begin_move(p.first_attack)
	flow.confirm(p, hit)
	_check("Style : répétition dévalorisée", flow.style == 30 and flow.tension == 16)
	flow.tick(p, 2.0)
	_check("Style : perte après inactivité", flow.style < 30)

	# Hors de portée, la touche lourde reste en attente avant la fenêtre normale.
	dummy.position = Vector2(700, 656)
	await _tap("attack", 1, 1)
	await _tap("heavy", 1, 4)
	_check("Cancel : pas de confirmation dans le vide", p.flow.confirm_left == 0 and p.combo.attack == p.first_attack)
	await _wait(5)
	_check("Cancel : branche normale après le délai", p.combo.attack == p.first_attack.heavy_followup)
	await _wait(30)

	dummy.position = p.position + Vector2(45, 0)
	dummy.health.current = 12
	p.flow.tension = 90
	Input.action_press("jump")
	await _wait(5)
	Input.action_release("jump")
	Input.action_press("move_down")
	await _tap("heavy", 2)
	Input.action_release("move_down")
	_check("Exécution : variante aérienne", p.combo.attack == p.flow.AIR_FINISH)
	await _wait(15)
	_check("Exécution aérienne : coût et élimination", p.flow.tension == 30 and not is_instance_valid(dummy))
	scene.queue_free()
	await _wait(2)


func _test_dodge_exits() -> void:
	for mode: String in ["run", "brake", "guard", "held", "early", "late", "attack"]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		p.position.x = 250
		await _wait(4)
		if mode in ["run", "brake"]:
			Input.action_press("move_right")
		if mode == "held":
			Input.action_press("guard")
			await _wait(30)
		await _tap("dodge", 1, 3)
		if mode == "brake":
			Input.action_release("move_right")
			Input.action_press("move_left")
		if mode in ["guard", "attack"]:
			Input.action_press(mode)
		await _wait(4)
		if mode == "attack":
			_check("Esquive : frappe à 100 ms", p.state_machine.current_state.name == "Attack")
		await _wait(3)
		var state: StringName = p.state_machine.current_state.name
		match mode:
			"run":
				_check("Esquive : course sans arrêt", state == "Run" and p.velocity.x >= 275)
			"brake":
				_check("Esquive : freinage et retour", state == "Run" and p.velocity.x < 0 and p.position.x < 310)
			"guard", "held":
				_check("Esquive : garde " + mode, state == "Guard" and not p.is_invulnerable()
						and (p.flow.parry_left > 0) == (mode == "guard"))
			"early", "late":
				if mode == "late":
					await _wait(6)
				await _tap("dodge", 1, 5 if mode == "late" else 11)
				_check("Esquive : tampon " + mode, (p.state_machine.current_state.name == "Dodge") == (mode == "late"))
		for action: StringName in ["move_left", "move_right", "guard", "attack"]:
			Input.action_release(action)
		scene.queue_free()
		await _wait(2)


func _test_dodge_extensions() -> void:
	var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var p: Player = scene.get_node("Player")
	scene.get_node("Grunt").queue_free()
	var dummy: Enemy = (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate()
	scene.add_child(dummy)
	p.position = Vector2(220, 656)
	dummy.position = Vector2(255, 656)
	await _wait(5)
	var hp: int = dummy.health.current
	Input.action_press("move_right")
	await _tap("dodge", 1, 7)
	_check("Traversée : réorientation après le croisement", p.position.x > dummy.position.x and p.facing.direction == -1)
	await _tap("attack", 1, 6)
	Input.action_release("move_right")
	_check("Traversée : frappe derrière malgré la direction maintenue", dummy.health.current < hp)
	await _wait(55)
	p.position.x = 280
	dummy.position.x = 700
	p.facing.set_direction(1)
	await _tap("jump", 6)
	await _tap("dodge", 1, 1)
	_check("Air dodge : une charge et protection", p.air_dodges_left == 0 and p.is_invulnerable())
	p.dodge_cooldown_timer = 0
	_check("Air dodge : recharge interdite en vol", not p.can_dodge())
	p.flow.air_left = 0
	Combat.resolve(HitResult.new(p))
	_check("Perfect aérien : une frappe de plus, aucune esquive", p.flow.air_left == 1 and not p.can_dodge())
	await _tap("attack", 1, 1)
	_check("Perfect aérien : sortie immédiate", p.combo.attack == p.flow.AIR and p.flow.air_left == 0)
	TimeDirector.reset_effects()
	await _wait(90)
	_check("Air dodge : recharge à l’atterrissage", p.is_on_floor() and p.air_dodges_left == 1)
	p.position.x = 400
	p.facing.set_direction(1)
	for i in 2:
		await _tap("dodge", 1, 21)
		_check("Fatigue : esquive %d sans pénalité" % (i + 1), p.can_dodge())
	await _tap("dodge", 1, 1)
	_check("Fatigue : troisième recharge allongée", p.dodge_chain == 3 and p.dodge_cooldown_timer > 0.4)
	Combat.resolve(HitResult.new(p))
	_check("Perfect : annulation de la fatigue", p.dodge_chain == 0 and p.dodge_cooldown_timer <= 0.32)
	TimeDirector.reset_effects()
	await _wait(45)
	p.position.x = 300
	p.state_machine.transition_to("attack", {"data": p.first_attack.next_attack})
	await _wait(10)
	await _tap("dodge", 1, 1)
	Combat.resolve(HitResult.new(p))
	await _tap("attack", 1, 1)
	_check("Perfect : riposte intercalée", p.combo.attack == p.riposte_attack)
	await _tap("attack", 1, 9)
	_check("Perfect : reprise au troisième léger", p.combo.attack == p.first_attack.next_attack.next_attack)
	TimeDirector.reset_effects()
	scene.queue_free()
	await _wait(2)


func _test_dodge_regressions() -> void:
	for scenario: String in ["hurt", "second", "dash", "range"]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(200, 656)
		e.position = Vector2(410, 656)
		e.attack_period = 999
		e.chase_speed = 0
		e.facing.set_direction(-1)
		await _wait(6)
		var hit := HitResult.new(p)
		hit.hit_frame = HitboxFrame.new()
		hit.hit_frame.hitstop = 0
		hit.direction = -1
		hit.attacker = e
		match scenario:
			"hurt":
				await _tap("attack", 2, 6)
				_check("J1 actif avant interruption", p.combo.reached_active)
				Combat.resolve(hit)
				await _wait(18)
				await _tap("dodge")
				await _tap("attack", 2, 7)
				_check("Dégâts puis esquive, la chaîne repart à J1", p.combo.attack == p.first_attack)
			"second":
				await _tap("dodge")
				Combat.resolve(hit)
				await _wait(20)
				var extra: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
				extra.position = Vector2(375, 656)
				scene.add_child(extra)
				_check("Renfort teinté dès son apparition", extra.visual.modulate == e.visual.modulate and e.visual.modulate != Color.WHITE)
				await _tap("dodge")
				await _tap("dash")
				_check("La riposte précédente ne débloque pas le dash anticipé", p.riposte_left > 0 and p.state_machine.current_state.name == "Dodge")
				await _wait(5)
				_check("Dash en mémoire à l'ouverture du cancel", p.state_machine.current_state.name == "Dash")
				TimeDirector.reset_effects()
				_check("Fin du ralenti pour les deux ennemis", e.visual.modulate == Color.WHITE and extra.visual.modulate == Color.WHITE)
			"dash":
				p.state_machine.transition_to("attack", {"data": p.first_attack.next_attack})
				await _wait(10)
				await _tap("dodge")
				Combat.resolve(hit)
				await _tap("attack", 2, 5)
				_check("Riposte avant dash", p.combo.attack == p.riposte_attack)
				await _tap("dash")
				await _tap("attack", 2, 2)
				_check("J2, perfect, riposte, dash puis J3", p.combo.attack == p.first_attack.next_attack.next_attack)
			"range":
				e.position.x = p.position.x + 48
				await _wait(3)
				await _tap("dodge", 1, 4)
				e._set_phase(e.Phase.ACTIVE)
				await _wait(19)
				_check("Riposte tardive sur l'attaquant esquivé", p.riposte_target == e and p.riposte_left > 0)
				var hp: int = e.health.current
				await _tap("attack", 1, 18)
				_check("La riposte rejoint la cible après le recul", hp - e.health.current == 18)
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)


func _test_group_guide(debug: DebugService, panels: Panels) -> void:
	for factor: float in [1.0, 0.25]:
		for delay: int in [0, 2]:
			var arena: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
			tree.root.add_child(arena)
			var p: Player = arena.get_node("Player")
			p.position = Vector2(400, 656)
			var enemies: Array[Grunt] = [arena.get_node("Grunt")]
			for i in 3:
				var extra: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
				arena.add_child(extra)
				enemies.append(extra)
			# Le premier dans l'arbre est hors de portée. Les deux derniers
			# frappent de part et d'autre du joueur au même tick.
			var offsets: Array[int] = [100, 30, -36, 36]
			for i in enemies.size():
				var foe := enemies[i]
				foe.position = p.position + Vector2(offsets[i], 0)
				foe.chase_speed = 0
				foe.attack_period = 999
			await _wait(8)
			if factor < 1:
				TimeDirector.bullet_time(4.0, factor)
			for foe in enemies:
				foe._set_phase(foe.Phase.WINDUP)
				foe._timer = foe.windup_time - 0.11
			enemies[1]._timer -= delay * factor / 60.0
			var id := enemies[2].get_instance_id()
			var found := await _wait_until(func() -> bool:
				return panels.guides.has(id) and panels.guides[id].impact_ticks == 3, 60)
			var title := "Groupe x%.2f, décalage %d F" % [factor, delay]
			_check(title + " suivi des quatre ennemis", found and panels.guides.size() == enemies.size())
			if found and panels.guides.size() == enemies.size():
				var prompts := 0
				var simultaneous := 0
				var later := 0
				for guide: Panels.Guide in panels.guides.values():
					if guide.cue == Panels.Guide.Cue.NOW:
						prompts += 1
						_check(title + " premier contact et nombre de frappes", guide.impact_ticks == 3
								and guide.simultaneous == (3 if delay == 0 else 2))
					elif guide.cue == Panels.Guide.Cue.SAME_TICK:
						simultaneous += 1
					elif guide.cue == Panels.Guide.Cue.LATER:
						later += 1
				_check(title + " une seule consigne", prompts == 1 and simultaneous == (2 if delay == 0 else 1)
						and later == (0 if delay == 0 else 1))
				_check(title + " cible lointaine écartée", panels.guides[enemies[0].get_instance_id()].cue == Panels.Guide.Cue.OUT_OF_RANGE)
				var before: int = debug.get_counters().perfect_dodges
				debug.toggle_pause()
				await _wait(2)
				Input.action_press("dodge")
				debug.step_once()
				await _wait(3)
				Input.action_release("dodge")
				debug.toggle_pause()
				await _wait(2)
				_check(title + " deux hitbox actives, un seul perfect", enemies[2].hitbox.is_active()
						and enemies[3].hitbox.is_active() and debug.get_counters().perfect_dodges == before + 1
						and p.riposte_target in enemies.slice(1 if delay == 0 else 2)
						and p.health.current == p.health.max_health)
				if delay > 0:
					var followup: Panels.Guide = panels.guides[enemies[1].get_instance_id()]
					_check(title + " sortie de portée après le perfect", followup.cue == Panels.Guide.Cue.OUT_OF_RANGE
							and followup.impact_ticks == (4 if factor == 1.0 else 2))
					await _wait(maxi(0, followup.impact_ticks - 1))
					var early: bool = enemies[1].hitbox.is_active()
					await _wait(1)
					_check(title + " début de la frappe décalée au tick prévu", not early and enemies[1].hitbox.is_active()
							and not enemies[1].hitbox.has_contact(p, 0) and p.dodge_cooldown_timer > 0
							and debug.get_counters().perfect_dodges == before + 1)
			TimeDirector.reset_effects()
			arena.queue_free()
			await _wait(2)


class MotionCase:
	var title: String
	var gap: float
	var player_speed: float
	var enemy_speed: float
	var cue: Panels.Guide.Cue
	var ticks: int

	func _init(label: String, distance: float, hero: float, foe: float, expected: Panels.Guide.Cue, delay: int) -> void:
		title = label
		gap = distance
		player_speed = hero
		enemy_speed = foe
		cue = expected
		ticks = delay


func _test_moving_guide(debug: DebugService, panels: Panels) -> void:
	# Écart, vitesse joueur, vitesse Grunt, consigne, premier contact à partir du relevé.
	for sample: MotionCase in [
		MotionCase.new("Freinage du joueur", 67, 280, 0, Panels.Guide.Cue.APPROACH, 4),
		MotionCase.new("Fuite du joueur", 50, -280, 0, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Recul du Grunt", 49, 0, 280, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Grunt en mouvement", 72, 0, -280, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Entrée tardive dans la hitbox", 71, 0, -190, Panels.Guide.Cue.WAIT, 7),
		MotionCase.new("Fuite bloquée par le mur", 49, -280, 0, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Saut", 50, 0, 0, Panels.Guide.Cue.OUT_OF_RANGE, -1),
		MotionCase.new("Course et changement de côté", 9, 280, 0, Panels.Guide.Cue.NOW, 4),
		MotionCase.new("Perfect sur la seconde vague", 36, 0, 0, Panels.Guide.Cue.WAIT, 8),
		MotionCase.new("Perfect en mouvement", 72, 0, -280, Panels.Guide.Cue.NOW, 4),
	]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(20 if sample.title == "Fuite bloquée par le mur" else 300, 656)
		e.position = p.position + Vector2(sample.gap, 0)
		e.attack_period = 999
		e.chase_speed = 0
		await _wait(8)
		var title: String = sample.title
		p.velocity.x = sample.player_speed
		e.velocity.x = sample.enemy_speed
		if title == "Perfect sur la seconde vague":
			e.attack_data = e.attack_data.duplicate(true)
			var first: HitboxFrame = e.attack_data.hitbox_frames[0]
			var second := first.duplicate() as HitboxFrame
			first.frame_end = 0
			first.rect = Rect2(8, -40, 4, 28)
			second.frame_start = 4
			second.hit_group = 1
			e.attack_data.hitbox_frames.append(second)
		if title == "Saut":
			p.state_machine.transition_to("jump")
		if title == "Course et changement de côté":
			Input.action_press("move_right")
		e._set_phase(e.Phase.WINDUP)
		e._timer = e.windup_time - 0.058
		await _wait(1)
		var guide: Panels.Guide = panels.guides[e.get_instance_id()]
		var delay: int = sample.ticks
		_check(title + " prévision", guide.cue == sample.cue and (guide.impacts.is_empty()
				if delay < 0 else guide.impact_ticks == delay and guide.impacts.size() == 1))
		if title.begins_with("Perfect"):
			if title == "Perfect sur la seconde vague":
				await _wait(4)
				delay -= 4
				guide = panels.guides[e.get_instance_id()]
				_check(title + " après une première frappe manquée", not e.hitbox.has_contact(p, 0)
						and guide.cue == Panels.Guide.Cue.NOW and guide.impact_ticks == delay and guide.impacts[0].group == 1)
			debug.toggle_pause()
			await _wait(2)
			Input.action_press("dodge")
			debug.step_once()
			await _wait(3)
			Input.action_release("dodge")
			debug.toggle_pause()
			await _wait(delay - 1)
			_check(title + " au tick annoncé", p.riposte_target == e and p.health.current == p.health.max_health)
		elif delay < 0:
			await _wait(12)
			_check(title + " aucun contact", not e.hitbox.has_contact(p, 0) and p.health.current == p.health.max_health)
		else:
			await _wait(delay - 1)
			var early: bool = e.hitbox.has_contact(p, 0)
			await _wait(1)
			_check(title + " contact au tick annoncé", not early and e.hitbox.has_contact(p, 0))
		Input.action_release("move_right")
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)


func _test_multi_guide(panels: Panels) -> void:
	for slow: bool in [false, true]:
		var scene: Sandbox = (load("res://scenes/levels/sandbox.tscn") as PackedScene).instantiate()
		tree.root.add_child(scene)
		var p: Player = scene.get_node("Player")
		var e: Grunt = scene.get_node("Grunt")
		p.position = Vector2(300, 656)
		e.position = Vector2(336, 656)
		e.attack_period = 999
		await _wait(8)
		# Ordre volontairement mélangé. Groupe 7 répété, groupe 8 simultané,
		# groupe 9 à F3, groupe 10 après la fin réelle de la phase active.
		e.attack_data = e.attack_data.duplicate(true)
		var original: HitboxFrame = e.attack_data.hitbox_frames[0]
		e.attack_data.hitbox_frames.clear()
		for spec: Array in [[9, 3], [7, 0], [8, 0], [7, 1], [10, 9]]:
			var segment := original.duplicate() as HitboxFrame
			segment.hit_group = spec[0]
			segment.frame_start = spec[1]
			segment.frame_end = spec[1]
			e.attack_data.hitbox_frames.append(segment)
		if slow:
			TimeDirector.bullet_time(4.0, 0.25)
		e._set_phase(e.Phase.WINDUP)
		e._timer = e.windup_time - 0.01
		# Consommer les groupes sans recul, gel ou changement de trajectoire.
		p.invulnerability.start(2.0)
		var id := e.get_instance_id()
		var title := "Multi-impact " + ("ralenti" if slow else "normal")
		var gap := 12 if slow else 3
		await _wait(1)
		var guide: Panels.Guide = panels.guides[id]
		_check(title + " deux impacts simultanés et un différé", guide.cue == panels.Guide.Cue.NOW
				and guide.simultaneous == 2 and guide.impacts.size() == 3 and guide.impacts[2].group == 9
				and guide.impacts[2].tick == guide.impact_ticks + gap and not e.hitbox.has_contact(p, 7))
		await _wait(guide.impact_ticks)
		guide = panels.guides[id]
		_check(title + " groupes consommés retirés", e.hitbox.has_contact(p, 7) and e.hitbox.has_contact(p, 8)
				and guide.impacts.size() == 1 and guide.impacts[0].group == 9 and guide.impact_ticks == gap)
		await _wait(gap - 1)
		var early: bool = e.hitbox.has_contact(p, 9)
		await _wait(1)
		_check(title + " dernier contact et fin du guide", not early and e.hitbox.has_contact(p, 9)
				and panels.guides[id].cue == panels.Guide.Cue.NONE)
		TimeDirector.reset_effects()
		scene.queue_free()
		await _wait(2)

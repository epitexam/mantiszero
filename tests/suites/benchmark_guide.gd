extends Node

const Panels := preload("res://scripts/ui/debug/entity_panels.gd")

@onready var tree := get_tree()

# Mesure CPU du guide uniquement. Le dessin et le reste du tick sont hors chronomètre.
# Lancer sans autre test en parallèle, avec --fixed-fps 60 et la physique à 60 Hz.
const WARMUP := 20
const SAMPLES := 200


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var debug := Debug
	var director := TimeDirector
	if tree.change_scene_to_file("res://scenes/levels/sandbox.tscn") != OK:
		tree.quit(1)
		return
	await tree.scene_changed
	debug.set_mode(debug.Mode.FIELD)
	debug.toggle()
	var panels: Panels = debug._overlay.get_node("EntityPanels")
	var player := tree.current_scene.get_node("Player") as Player
	var enemies: Array[Grunt] = [tree.current_scene.get_node("Grunt")]
	player.position = Vector2(300, 656)
	for count: int in [1, 4, 12]:
		while enemies.size() < count:
			var enemy: Grunt = (load("res://scenes/enemies/grunt.tscn") as PackedScene).instantiate()
			tree.current_scene.add_child(enemy)
			enemies.append(enemy)
		for index in count:
			enemies[index].position = Vector2(334 + index * 2, 656)
			enemies[index].chase_speed = 0
			enemies[index].attack_period = 999
		for i in 12:
			await tree.physics_frame
		for mode: String in ["off", "idle", "moving", "slow"]:
			if mode == "off":
				debug.toggle_layer(&"ai")
			if mode == "slow":
				director.bullet_time(15, 0.25)
			for enemy in enemies:
				enemy._set_phase(enemy.Phase.WINDUP)
			var values: Array[int] = []
			for i in WARMUP + SAMPLES:
				await tree.physics_frame
				var old_velocity := player.velocity
				var moving := mode == "moving" or mode == "slow"
				if moving:
					player.velocity.x = 280
				for enemy in enemies:
					enemy._timer = 0.01
					if moving:
						enemy.velocity.x = -220
				var start := Time.get_ticks_usec()
				panels._physics_process(1.0 / 60)
				var elapsed := Time.get_ticks_usec() - start
				if i >= WARMUP:
					values.append(elapsed)
				player.velocity = old_velocity
				for enemy in enemies:
					enemy.velocity.x = 0
			values.sort()
			if panels.guides.size() != (0 if mode == "off" else count):
				push_error("Nombre de guides incorrect")
				tree.quit(1)
				return
			print("BENCH ", mode, " n=", count, " drawn=", panels.guides.size(),
					" median_us=", values[99], " p95_us=", values[189])
			if mode == "off":
				debug.toggle_layer(&"ai")
			director.reset_effects()
	tree.quit()

class_name DodgeChainState
extends RefCounted

# Chaîne d'esquives, fatigue et recharge des esquives aériennes.
# Règles pures, sans accès à la scène : le joueur possède l'état et son timer.

const MAX_CHAIN := 3

var chain := 0
var chain_left := 0.0
var cooldown_timer := 0.0
var air_dodges_left := 0


func initialize(max_air_dodges: int) -> void:
	air_dodges_left = max_air_dodges


func reset_on_floor(max_air_dodges: int) -> void:
	air_dodges_left = max_air_dodges


func tick(dt: float) -> void:
	cooldown_timer = maxf(cooldown_timer - dt, 0.0)
	chain_left = maxf(0.0, chain_left - dt)
	if chain_left <= 0.000001:
		chain = 0


func can_dodge(step: float, grounded: bool) -> bool:
	return cooldown_timer <= step and (grounded or air_dodges_left > 0)


func begin_dodge(grounded: bool, tuning: MovementData) -> void:
	if not grounded:
		air_dodges_left -= 1
	chain = mini(MAX_CHAIN, chain + 1)
	chain_left = tuning.dodge_chain_window
	cooldown_timer = tuning.dodge_cooldown
	if chain >= MAX_CHAIN:
		cooldown_timer += tuning.dodge_fatigue_delay


func on_perfect_dodge(tuning: MovementData) -> void:
	if chain >= MAX_CHAIN:
		cooldown_timer = maxf(0.0, cooldown_timer - tuning.dodge_fatigue_delay)
	chain = 0
	chain_left = 0.0

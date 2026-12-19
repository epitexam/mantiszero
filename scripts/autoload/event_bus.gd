extends Node

# Bus central de signaux transverses entre systèmes.
# Déclarer ici les signaux partagés (HUD, audio, score, caméra...)
# plutôt que de coupler directement les nœuds entre eux.

signal enemy_died(enemy: Node)
signal combo_changed(count: int)
signal style_rank_changed(rank: int)
signal hit_landed(result: HitResult)
signal perfect_dodge(result: HitResult)

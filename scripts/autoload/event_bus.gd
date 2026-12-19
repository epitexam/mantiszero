extends Node

# Bus central de signaux transverses entre systèmes.
# Déclarer ici les signaux partagés (HUD, audio, score, caméra...)
# plutôt que de coupler directement les nœuds entre eux.

# EventBus centralise des signaux consommés par d'autres scripts : le
# warning UNUSED_SIGNAL est un faux positif dans ce cas.
@warning_ignore("unused_signal")
signal perfect_dodge_performed(result: HitResult)

@tool
extends RefCounted

## Conserve la connexion directe entre la source et le destinataire.
## Une connexion refusée (doublon, cible invalide) doit faire échouer les tests.
static func attach(source: Signal, target: Callable, flags: int = 0) -> void:
	var result := source.connect(target, flags)
	if result != OK:
		push_error("Connexion de %s à %s impossible (%s)" % [source, target, error_string(result)])

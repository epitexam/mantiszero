# Audit des indicateurs de combat

Référence de départ `4615bc7`, Godot 4.8 stable `6b1d9928d`, physique à 60 Hz.

## Résultats

| Priorité | Reproduction | Correction et contrôle |
|---|---|---|
| Critique | Après un import de `a735351`, charger les nouveaux fichiers sans réindexation. La suite signale 27 erreurs de parsing. `Grunt` manque au registre global et le typage de `grunt`, `urgent` et des phases échoue en cascade. | Les panneaux et le guide préchargent le script de l’ennemi comme type. L’alerte n’en dépend plus. Vérification avec le cache précédent et après import vierge. |
| Haute | À 30 FPS, après une esquive parfaite, une autre frappe décalée de deux ticks s’active au bout de deux ticks alors que le guide en annonce quatre. | Le combat utilise un pas physique par tick. La vitesse de déplacement tient compte du delta que reçoit réellement `move_and_slide`. Le test compare la prévision au début d’activité de la deuxième hitbox. |
| Haute | Deux ou trois Grunts attaquent simultanément. Chaque panneau demande une esquive, mais le premier contact consomme la fenêtre parfaite. | Un seul appel à esquiver pour le contact atteignable le plus proche dans le temps. Les autres frappes indiquent `SIMULTANÉ` ou `FRAPPE SUIVANTE`. L’ordre de l’arbre départage les panneaux à égalité. Seul le combat détermine la cible de riposte. |
| Moyenne | Quatre personnages se touchent près du bord droit, à 210 px du haut. Un seul panneau reste visible. | Les panneaux voisins sont placés en groupe. Le test vérifie les quatre rectangles, leurs limites et leur séparation. |

Le guide utilise la même forme, le même miroir et les mêmes filtres de collision que la hitbox. Il vérifie aussi la ligne de vue entre les torses. Dans le bac à sable, le fauchage à 58 px touche à la limite du rectangle, celui à 58,01 px échoue. Le guide exclut le second.

## Revue des pratiques Godot 4.8

Périmètre de la revue sur la base de `3cabdb9` : alerte en jeu, panneaux de combat, décision d’esquive et lecture des hitbox.

- [Organisation des scènes](https://docs.godotengine.org/en/4.8/tutorials/best_practices/scene_organization.html) — le Grunt transmet le temps de préparation à son alerte. Celle-ci peut être dessinée sans connaître le type ni l’arborescence de son parent.
- [Conventions GDScript](https://docs.godotengine.org/en/4.8/tutorials/scripting/gdscript/gdscript_styleguide.html) — le préfixe `_` signale un détail privé. Les panneaux lisent les phases et chronomètres via des propriétés publiques. L’état d’attaque vérifie la fenêtre de cancel et le joueur expose `can_dodge_next_tick()`. Le guide utilise la référence typée à la hurtbox conservée par le joueur.
- [Accès à l’espace physique](https://docs.godotengine.org/en/4.8/tutorials/physics/ray-casting.html#accessing-space) — la portée, la ligne de vue et la possibilité de se relever sont évaluées en physique, après le combat. Le dessin ne lance aucune requête dans l’espace physique.
- Les scripts d’inspection restent sous `scripts/ui/debug/`, hors de l’export de production. Les scripts du jeu ne les préchargent pas.

## Mesures après correction

- Les 350 contrôles passent aux six cadences simulées de 30 à 360 FPS après un import vierge, ainsi qu’à 60 FPS avec le cache de la révision précédente.
- Sur 270 essais supplémentaires à 60 FPS, dont 216 en groupe, chaque appui de T−5 à T−1 signalé par le guide déclenche un seul perfect. Aucun appui à T−6 ni hors de portée à 58,01 px ne le déclenche. Ces essais couvrent les deux côtés, les écarts de 0, 2 et 6 ticks, le ralenti établi et son expiration pendant la préparation.
- Les 80 enchaînements du banc de référence donnent les mêmes résultats à 30, 60 et 144 FPS que la référence à 60 FPS.
- Les mesures en temps réel donnent 1,499 à 1,506 seconde de ralenti et quatre ticks de gel pour le test de hitstop à 65 ms, contact inclus.
- L’export Linux démarre. L’alerte de combat est incluse et les scripts des panneaux de debug sont exclus.

## Limites

Le guide projette la première activation du fauchage du Grunt aux positions actuelles. Il recalcule la situation à chaque tick joué. Un déplacement, une interruption ou le déclenchement du ralenti peut modifier la prévision. Il ne garantit pas la cible de la riposte et ne simule pas les trajectoires futures. Les attaques à plusieurs vagues indépendantes nécessiteraient une prévision par groupe de contacts.

## Reproduire les contrôles

Dans un profil de test, importer le projet puis exécuter les commandes suivantes à sa racine.

```sh
godot --headless --import
for fps in 30 60 120 144 240 360; do
    godot --headless --fixed-fps "$fps" --script tests/run_tests.gd || exit 1
done
tests/check_combat_fps.sh
tests/check_combat_fps.sh --real
```

La suite teste les bornes T−6, T−5 et T−1, les impacts simultanés de part et d’autre du joueur, un ennemi hors de portée, un coup décalé et le pas à pas pendant une pause. Les scénarios de groupe tournent à vitesse normale et à 25 %. Le contrôle de cadence mesure aussi le déplacement du témoin à chaque tick du ralenti et dès le premier tick de reprise.

## Références officielles Godot 4.8

- [Typage statique de GDScript](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/scripting/gdscript/static_typing.rst) pour l’utilisation d’un script préchargé comme type.
- [Node](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Node.xml) pour le delta physique et les priorités de traitement.
- [SceneTree](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/SceneTree.xml) pour l’ordre des nœuds renvoyés par `get_nodes_in_group`.
- [Shape2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Shape2D.xml) pour le test de collision avec transformations et mouvements.
- [Boucle principale](https://github.com/godotengine/godot/blob/6b1d9928d/main/main.cpp#L4982-L5047) et [CharacterBody2D](https://github.com/godotengine/godot/blob/6b1d9928d/scene/2d/physics/character_body_2d.cpp) pour le facteur de temps commun à plusieurs ticks et le delta de déplacement.

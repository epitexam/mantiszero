# Architecture de MantisZero

Carte de référence du code : ce qui est global, ce qui communique avec quoi, et
ce qu'il ne faut pas casser. Les choix détaillés et leur historique vivent dans
[`audit_godot_4_8.md`](audit_godot_4_8.md) et [`plan.md`](plan.md).

## Moteur et réglages structurants

- Godot **4.8**, GDScript typé, renderer GL Compatibility, physique à 60 Hz,
  interpolation physique activée (`project.godot`).
- Les neuf avertissements de typage (`UNSAFE_*`, `MISSING_AWAIT`,
  `RETURN_VALUE_DISCARDED`, `UNTYPED_DECLARATION`) sont des **erreurs**.

## Autoloads (ordre d'enregistrement)

L'ordre compte : un autoload ne doit lire que ceux qui le précèdent.

| # | Nom | Rôle |
|---|---|---|
| 1 | `EventBus` | Signaux transverses (hits, mort, mission, manette). |
| 2 | `TimeDirector` | Hitstop, ralenti, `Engine.time_scale`, cadence du monde. |
| 3 | `Combat` | Résolution unique des hits et visibilité de ligne. |
| 4 | `GameState` | Graine persistante : drapeaux, statistiques, point de reprise. |
| 5 | `SettingsManager` | `user://settings.cfg`, application audio/vidéo/inputs. |
| 6 | `UIRouter` | Façade de navigation des menus et des fins de partie. |
| 7 | `InputPromptManager` | Dernier périphérique actif, libellés de touches. |
| 8 | `UIAudio` | Retours sonores d'interface sur le bus UI. |
| 9 | `Debug` | Panneau N08, historique, export JSON (builds de debug). |

`UIRouter` délègue la pile d'écrans à `MenuStack` et les modales à `UIModals`
(enfants de l'autoload, pas des autoloads). `scripts/autoload/trace_contracts.gd`
n'est **pas** un autoload : c'est le contrat préchargé par `Debug` et implémenté
par les outils exclus de la release. Le panneau N08 suit le même principe :
`scripts/ui/debug_overlay_contract.gd` (embarqué) définit son interface typée,
l'implémentation vit dans `scripts/ui/debug/` et `scenes/ui/debug/`, exclues de
la release.

## Flux principal

1. Scène principale : `scenes/ui/screens/title_screen.tscn` (N00).
2. `UIRouter` charge les écrans N01-N11 et empile les menus.
3. Le déploiement charge `scenes/levels/level.tscn` : `WorldManager` charge une
   `Room` à la fois depuis `LevelData.rooms`, le joueur persiste, les salles
   sont jetables.
4. L'état de campagne vit dans `GameState` et `user://save.json`.

## Communication

- **Descendante** : appel de méthodes (`UIRouter` -> `MenuScreen`,
  `WorldManager` -> `Room`).
- **Montante** : signaux (`Room.exit_requested`, `MenuScreen.action_requested`,
  `Health.died`, `EventBus.*`).
- Les écrans et les salles ne se connaissent pas entre eux ; l'ancêtre commun
  (router ou monde) fait le lien.
- `Signals.attach()` (`scripts/components/signal_link.gd`) est la connexion
  standard : un doublon ou une cible invalide échoue bruyamment.

## Groupes de nœuds

Déclarés dans les scènes, référencés par `GameGroups` côté scripts.

| Groupe | Porté par | Consommé par |
|---|---|---|
| `player` | `player.tscn` | monde, combat, debug, HUD |
| `enemy` | `grunt.tscn`, `dummy.tscn` | combat, HUD, debug |
| `duel_target` | `grunt.tscn` | `CombatDisplay` |
| `combat_hurtboxes` | `Hurtbox._ready` | `Hitbox` |
| `player_camera` | `Camera2D` du joueur | `CameraProvider` |
| `dialogue_focus` | NPC de la sandbox | tests de dialogue |

## Couches de collision 2D

| Bit | Nom | Usage |
|---|---|---|
| 1 | `world` | sol, murs, plafonds |
| 2 | `player_body` | corps du joueur |
| 3 | `enemy_body` | corps des ennemis |
| 4 | `player_hurtbox` | hurtbox du joueur |
| 5 | `player_hitbox` | hitbox du joueur |
| 6 | `enemy_hurtbox` | hurtbox des ennemis |
| 7 | `enemy_hitbox` | hitbox des ennemis |

## Ordre de traitement physique

Le nombre le plus bas s'exécute en premier.

| Nœud | Priorité | Raison |
|---|---|---|
| `Hurtbox` | 90 | mémoriser le déplacement avant le scan. |
| `Hitbox` | 100 | résoudre après mouvements et entrées. |
| `TimeDirector` | 1000 | geler le combat après les résolutions du tick. |
| `EntityPanels` | 1100 | capture du guide après la simulation. |
| `Debug` | 10000 | capture en dernier. |

## Données partagées (Resources)

`AttackData` (+ `HitboxFrame`, `MotionFrame`), `MovementData`,
`MovementAbilities`, `CameraProfile`, `LevelData`, `LevelCatalog`.
Les ressources d'attaque sont **immutables et partagées** entre instances :
ne jamais écrire dedans à l'exécution.

## Sauvegarde

- `user://save.json`, `user://save.json.bak`, écriture via fichier `.tmp`.
- Format **version 2** ; les fichiers version 1 restent lisibles
  (`scripts/levels/checkpoint_store.gd`).
- Clés : `level_id`, `room_cell` (`[x, y]`, JSON n'a pas de `Vector2i`),
  `flags`, `stats`, `hp`, `side`, `elapsed_ms`, `version`.
- Les clés des requêtes de voyage en mémoire sont définies par `TravelRequest`.
- Toute évolution du format doit rester rétrocompatible en lecture.

## Accessibilité

Implémenté et vérifiable en test :

- noms accessibles sur les contrôles sans texte (`accessibility_name`) et
  descriptions de valeur sur les rangées composites ;
- régions live (`accessibility_live`) sur le toast et l'annonce d'esquive
  parfaite, via AccessKit (Godot 4.8, support lecteur d'écran natif) ;
- mouvement réduit, effets clignotants, bouclage du focus et échelle UI
  jusqu'à 200 % réglables dans N03/N04 ; volumes par bus dont le bus UI ;
- remapping complet, navigation clavier/manette, indices adaptés au
  périphérique, pause en combat, retour universel Échap/B.

Validation manuelle restante (non automatisable ici) : lancer le jeu avec un
lecteur d'écran actif (Orca sous Linux, NVDA sous Windows), parcourir N00 → N11
au clavier et à la manette, vérifier l'annonce du nom, du rôle et de la valeur
de chaque rangée, l'interruption de la narration au changement de focus et
l'annonce des toasts.

## Conventions et points sensibles

- Nom d'état de `StateMachine` : normalisé en `snake_case` ; renommer un nœud
  d'état casse les transitions par chaîne. Utiliser `StateMachine.is_state()`.
- Entrées de salle récupérées par nom (`Entries/Entry_Left`, `Start`,
  `Exits/...`) : renommer un nœud casse le chargement.
- Références `%UniqueName` : valables dans la scène propriétaire uniquement.
- Exports surchargés dans les scènes (`player.tscn`, `grunt.tscn`, salles,
  `HUD.world/player`) : renommer un export casse silencieusement le réglage.
- Les tests accèdent à certains internes par choix de vérification ; tout
  déplacement correspondant doit mettre à jour le test dans le même commit.

## Vérification

```bash
godot --headless --import
godot --headless --script tests/check_types.gd
godot --headless --fixed-fps 60 --script tests/run_tests.gd
tests/check_project.sh
```

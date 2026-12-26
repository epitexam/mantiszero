# Architecture de MantisZero

Carte de référence du code : ce qui est global, ce qui communique avec quoi, et
ce qu'il ne faut pas casser. Les choix détaillés et leur historique vivent dans
[`audit_godot_4_8.md`](audit_godot_4_8.md) et [`plan.md`](plan.md).

## Moteur et réglages structurants

- Godot **4.8**, GDScript typé, renderer GL Compatibility, physique à 60 Hz,
  interpolation physique activée (`project.godot`).
- Les neuf avertissements de typage (`UNSAFE_*`, `MISSING_AWAIT`,
  `RETURN_VALUE_DISCARDED`, `UNTYPED_DECLARATION`) sont des **erreurs**.

## Interface responsive et échelle UI

- `UiLayout` (`scripts/ui/ui_layout.gd`) centralise les métriques logiques :
  taille du viewport divisée par `SettingsManager.ui_scale` (borné de 1,0 à
  2,0), paliers `regular` / `compact` / `tight` (seuils 960×680 puis 600×420),
  marges de page (24/16/12 px), espacements (16/12/8 px) et padding
  (16/12/8 px).
- `UiScaleHost` (`scripts/ui/ui_scale_host.gd`), monté par
  `UiLayout.mount_surface()`, applique `size = UiLayout.logical_size()` et
  `scale = facteur UI` à la surface racine d'un écran ou d'une modale, puis
  émet `layout_changed` après chaque changement de fenêtre ou de réglage.
  `MenuScreen._apply_layout(level)` et les modales recalculent leur géométrie
  à partir de ces métriques.
- L'échelle UI ne s'applique qu'aux surfaces UI (menus, modales, HUD) ; le
  monde, la caméra et le panneau debug N08 restent hors échelle
  (`content_scale_factor = 1.0`, étirement `canvas_items` + `expand`).
- Le HUD de combat calcule sa géométrie pure dans `CombatHudLayout`
  (`scripts/ui/combat_hud_layout.gd`) : cartes de vie prioritaires, indices
  secondaires masqués ou déplacés, retour d'esquive parfaite et zone de chiffres
  bornés à la surface logique. `hud.gd` synchronise ses libellés sur ces bornes
  et centre le libellé d'esquive parfaite même lorsque sa largeur minimale
  dépasse la zone cible.
- Les enveloppes de menus N00-N11 utilisent `MenuFrame` borné aux marges de
  page, avec défilement des contenus denses ; les formulaires N03/N04/N06/N07
  basculent en une colonne et les actions restent accessibles. Les modales
  (confirmation, dialogue, chargement, toast) sont bornées à la zone utile et
  défilantes lorsque leur contenu dépasse.
- La sonde transverse `tests/ui_probe.gd` / `tests/suites/ui_probe.gd` couvre
  la matrice résolutions × échelles × langues EN/FR : écrans de menus N00-N11
  (N08 vérifié hors échelle UI), modales, HUD, cibles de 44 px, bornage,
  défilement, focus et traductions.

## Autoloads (ordre d'enregistrement)

L'ordre compte : un autoload ne doit lire que ceux qui le précèdent.

| # | Nom | Rôle |
|---|---|---|
| 1 | `EventBus` | Signaux transverses (hits, mort, mission, manette). |
| 2 | `TimeDirector` | Hitstop, ralenti, `Engine.time_scale`, cadence du monde. |
| 3 | `Combat` | Résolution unique des hits et visibilité de ligne. |
| 4 | `GameState` | Graine persistante : drapeaux, statistiques, point de reprise. |
| 5 | `PauseCoordinator` | Propriétaire unique de `SceneTree.paused` (raisons `menu`, `result`, `modal`, `debug`, `system`). |
| 6 | `SettingsManager` | `user://settings.cfg`, application audio/vidéo/inputs. |
| 7 | `UIRouter` | Façade de navigation des menus et des fins de partie. |
| 8 | `InputPromptManager` | Dernier périphérique actif, libellés de touches. |
| 9 | `Debug` | Panneau N08, historique, export JSON (builds de debug). |

`UIRouter` est une façade de **150 lignes maximum** (vérifiée par
`tests/check_architecture.gd`) dont l'API publique, les signaux et
`last_action` restent stables. L'assemblage et les flux vivent dans
`scripts/ui/router/`, sous `RouterAssembly` :

| Module | Responsabilité |
|---|---|
| `router_assembly.gd` | Composition des flux, injection des dépendances et orchestration des transitions inter-services. |
| `router_view.gd` | Création de `MenuLayer`, `ModalLayer`, `MenuStack` et `UIModals` sous l'autoload. |
| `navigation_flow.gd` | Pile d'écrans, écran titre N00, détection N09/N10, confirmations et signaux d'écran. |
| `pause_flow.gd` | Ouverture/fermeture/bascule N02 via `MenuPause` et `PauseCoordinator`, sans écriture directe de `SceneTree.paused`. |
| `router_input.gd` | Échap/B, retour au titre et ouverture de pause. |
| `router_actions.gd`, `action_router.gd` | Table `MenuActions`, dispatch des actions et handlers de réglages. |
| `router_events.gd` | Abonnements `EventBus` et messages traduits. |
| `router_inspector.gd` | Construction de `inspect_ui()`. |
| `router_visibility.gd` | Synchronisation calque de debug/UI et émission de `EventBus.ui_blocking_changed(blocked)`. |
| `campaign_flow.gd`, `result_flow.gd`, `transition_gate.gd` | Campagne, fins de partie et chargements de scènes ; `TransitionGate` accepte un chargeur injectable pour les tests. |

`Debug` (`scripts/autoload/debug.gd`) est un adaptateur mince qui hérite de
`DebugController` (`scripts/debug/debug_controller.gd`). Il injecte le snapshot
UI par `set_ui_snapshot_provider(Callable(UIRouter, "inspect_ui"))` avant
`super._ready()`. Toute la logique vit dans `scripts/debug/` :

- `debug_input_router.gd` traduit les raccourcis clavier en intentions ;
- `debug_session.gd` porte la trace, les compteurs, la capture et le post-mortem ;
- `debug_overlay_host.gd`, `debug_time_controls.gd`, `debug_recorder.gd`,
  `debug_quick_actions.gd`, `debug_shortcuts.gd` et `debug_report_exporter.gd`
  portent l'overlay, la pause debug, l'enregistrement et l'export.

`scripts/debug/*` ne référence jamais `UIRouter` directement : l'état de
blocage UI arrive par `EventBus.ui_blocking_changed` et le snapshot UI est
injecté dans `DebugReportExporter.export`. La disponibilité reste conditionnée
par `OS.is_debug_build()` et des sondes `ResourceLoader.exists`. Le contrat
`scripts/autoload/trace_contracts.gd` et `scripts/ui/debug_overlay_contract.gd`
sont embarqués même en release ; l'implémentation `scripts/ui/debug/` et
`scenes/ui/debug/` reste exclue du paquet de production.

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
  `Health.died`, `EventBus.*`, dont `EventBus.ui_blocking_changed` pour le
  blocage des modales).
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
  jusqu'à 200 % réglables dans N03/N04 ; volumes par bus (Master, Music, SFX) ;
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
godot --headless --script tests/check_architecture.gd
godot --headless --fixed-fps 60 --script tests/run_tests.gd
godot --headless --fixed-fps 60 --script tests/low_tps_probe.gd
godot --headless --fixed-fps 60 --script tests/ui_probe.gd
tests/check_project.sh
```

Garde-fous statiques de `tests/check_architecture.gd` : taille maximale de la
façade `ui_router.gd`, absence de `UIRouter` dans `scripts/debug/`, absence de
référence statique à `scripts/ui/debug/` ou `scenes/ui/debug/` hors de
`scripts/ui/debug/`, écriture unique de `SceneTree.paused` et `InputMap`.
`tests/low_tps_probe.gd` bascule temporairement la physique à 10 TPS (28 px par
tick en course), vérifie déplacement, téléportation/spawn et prédiction du
guide jusqu'au contact réel, puis restaure le réglage initial.
`tests/ui_probe.gd` exécute 75 contrôles sur 9 combinaisons résolutions ×
échelles UI en EN et FR (1280×720, 1920×1080, 1280×1024, 800×600 ; échelles
1,0/1,25/1,5/2,0) : les 11 écrans de menus, les modales à long contenu, le HUD,
le panneau debug N08 hors échelle et la complétude des traductions EN/FR.

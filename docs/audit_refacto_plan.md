# Audit de refactoring et plan détaillé — MantisZero (Godot 4.8)

**Portée** : état de `main` (`f84b4e6`) au 25 décembre 2026, Godot `4.8.stable`, arbre de travail avec une seule modification locale sur `project.godot`.
**Nature** : audit statique (lecture du code, de la configuration et des tests) confronté à la documentation officielle Godot 4.8. Aucun changement de comportement n'est proposé dans ce document.

---

## 1. Résumé exécutif

La base est déjà saine sur plusieurs axes : typage strict (8 autoloads, ~10 400 lignes de scripts, 129 scripts `.gd` tests et outils compris), données en `Resource` immuables, sauvegarde transactionnelle avec `.bak`, interpolation physique réinitialisée aux téléportations, accessibilité présente, et une suite de tests inhabituellement complète (`tests/check_project.sh` teste aussi les deux paquets exportés à six cadences).

La dette restante n'est plus « le code est mal typé » mais **la concentration de responsabilités et la propriété partagée d'état global** :

1. **Un blocage immédiat sur la configuration du typage** (modification locale de `project.godot`).
2. **Trois god-objects de service** : `UIRouter` (467 l.), `Debug` (404 l.), `SettingsManager` (329 l.).
3. **Deux propriétaires concurrents de `SceneTree.paused`** (`UIRouter`/`MenuPause` et `Debug`), avec un scénario de désynchronisation identifié par lecture.
4. **Un chemin de transition de monde qui peut laisser le jeu verrouillé** si le retour au titre échoue.
5. Des couplages UI et i18n ciblés, et l'absence de CI malgré un script de vérification solide.

---

## 2. Constats détaillés

### P0 — Le contrat de typage strict est cassé dans l'arbre de travail

- **Constat** : `git diff` montre une seule modification locale : suppression de `gdscript/warnings/inference_on_variant=2` dans `project.godot`. Or `tests/check_types.gd` exige explicitement les 9 catégories, dont `inference_on_variant`, et `docs/architecture.md` documente « neuf avertissements ». `tests/check_project.sh` échouera donc à l'étape `TYPAGE OK`.
- **Action** : restaurer la ligne, ou — si le retrait est volontaire — mettre à jour simultanément `tests/check_types.gd`, `docs/architecture.md` et `docs/audit_godot_4_8.md`. Ne pas laisser l'outil de contrôle diverger de la configuration.

### P1 — Pause : deux propriétaires écrivent directement `SceneTree.paused`

- **Preuves** : `scripts/autoload/debug.gd:247,289,296,310` et `scripts/ui/menu_pause.gd:15,20`.
- **Risque** : `Debug.release_pause()` fait `get_tree().paused = false` sans savoir qui d'autre possède la pause. Exemple : le debug possède la pause (`_owns_pause = true`) ; une confirmation système ou manette s'ouvre et `MenuPause.acquire()` mémorise `_previous = true` ; à la fermeture, `MenuPause.release()` restaure `true`, ou inversement une libération debug lève la pause d'un menu. Les invariants de pause sont répartis entre `UIRouter`, `MenuPause` et `Debug`.
- **Recommandation** : un seul `PauseCoordinator` (petit autoload ou service racine) avec raisons empilées (`MENU`, `MODAL`, `DEBUG`, `RESULT`, `SYSTEM`), `acquire(reason)` / `release(reason)`, écriture unique de `tree.paused`, signal `changed`. `MenuPause`, `Debug` et `UIRouter` deviennent de simples clients.

### P1 — `UIRouter` reste un god-object malgré les extractions

- **Preuves** : `scripts/autoload/ui_router.gd` mêle pile de navigation (`pop_screen`, `_showing_result`), pause (`open_pause`, `close_pause`), flux campagne (`continue_game`, `new_game`, `deploy`, `restart_game`, `_request_deploy`, `_deploy_from_payload`), chargement de scène (`show_loading`, `_on_load_completed`), fins de partie (`_finish_run`, `_show_result`), saisie clavier globale (`_unhandled_input`, `_is_cancel_event`), visibilité debug (`_sync_debug_layer`), périphériques (`_on_controller_disconnected`) et inspection debug (`inspect_ui`). Le `match action` fait environ 45 lignes.
- **Recommandation** : conserver `UIRouter` comme **façade mince** (API publique inchangée pour les tests), déléguer à :
  - `CampaignFlow` : routes, continuer/nouveau/déployer/rejouer/recommencer ;
  - `ResultFlow` : N09/N10 et sortie des résultats ;
  - `TransitionGate` : chargement de scène, verrou de transition, reprise après échec ;
  - `PauseCoordinator` pour la pause ;
  - un `Dictionary[StringName, Callable]` ou des handlers par écran pour le dispatch d'actions.
- **Bénéfice secondaire** : `_sync_debug_layer` et `Debug.finish_run()/leave_result()` deviennent des abonnements à des signaux au lieu d'appels croisés routeur ↔ debug.

### P1 — `WorldManager` : transition non transactionnelle et couplages inverses

- **Preuves** : `scripts/levels/world_manager.gd:111-143` (`travel_to`), `_switch_level` mute `GameState` directement (`GameState.flags.erase`, `GameState.reset/reset_attempt`, `GameState.restore`) après avoir déjà libéré l'ancienne salle ; `_on_exit_requested`, `_ready`, `_on_load_failed` appellent `UIRouter.toast` / `UIRouter.return_to_title`.
- **Bug de verrouillage identifié par lecture** : si `_switch_level` échoue sans salle courante, `travel_to` appelle `UIRouter.return_to_title()` puis `return false` **sans relâcher** `_transitioning`, le fade ni `_set_player_locked(true)`. Si le chargement du titre échoue ensuite (`UIRouter._on_load_failed` se contente de vider `pending_travel` et d'afficher un toast), le monde reste actif, noir et joueur désactivé → soft lock.
- **Autres points** : `GameState.active_seconds += ...` écrit depuis `_physics_process` (ligne 64) ; préchargement synchrone dans `_process` ; cache LRU mélangé à la logique de voyage.
- **Recommandation** : extraire `RoomCache` (cache + prefetch), `RoomSpawner` (marqueurs/fallback), garder un coordinateur de voyage avec séquence **prepare → commit → rollback** :
  1. valider la destination et instancier la salle avant toute mutation ;
  2. appliquer `GameState` via des méthodes encapsulées (`GameState.begin_travel`, `forget_level_flags`, etc.) ;
  3. garantir dans tous les chemins la remise à zéro de `_transitioning`, du fade et du verrou joueur ;
  4. retourner un résultat typé (`TravelResult`) ou émettre un signal, plutôt que d'appeler `UIRouter` depuis le monde ;
  5. test de régression : échec de salle initiale + échec de chargement du titre, absence de verrou résiduel.

### P1 — `SettingsManager` : schéma, persistance et application mélangés

- **Preuves** : `scripts/autoload/settings_manager.gd` : valeurs par défaut dupliquées entre `load_settings` (l. 56-77), `_store_all` (l. 112-129) et `reset_to_defaults` (l. 132-149) ; `save_settings` appelle `_config.save()` directement (pas d'écriture temporaire/`.bak`, contrairement à `checkpoint_store.gd`) ; `save_input_overrides` clone la config par `encode_to_text`/`parse` (l. 316-323) ; `apply_input_overrides` réécrit l'`InputMap` global.
- **Recommandation** : scinder en `SettingsSchema` (table unique des clés/défauts/bornes), `SettingsStore` (lecture/écriture atomique + migration `[display]` → `[video]`), `SettingsApplier` (audio/vidéo/input), et garder `SettingsManager` comme façade et point d'émission `settings_changed`. Un seul endroit définit chaque défaut.

### P2 — `Debug` : 404 lignes, sept responsabilités, touches codées en dur

- **Preuves** : `scripts/autoload/debug.gd` mélange disponibilité/probing (l. 48-62), overlay (l. 148-162), raccourcis clavier physiques F1–F12/Insert/PageUp (l. 190-231), propriété de pause et pas-à-pas (l. 240-312), enregistrement/perf history (l. 299-358), sauvegarde/chargement rapide F5/F9 (l. 315-340), export JSON (l. 380-404), libellés de statut.
- **Recommandation** : `DebugController` (façade d'activation) + `DebugOverlayHost`, `DebugTimeControls` (client de `PauseCoordinator`), `DebugRecorder`, `DebugReportExporter`, `DebugQuickActions`. Regrouper les raccourcis dans une table/actions `InputMap` dédiées, tout en gardant les actions de debug hors release. Attention à conserver le probing `ResourceLoader.exists` qui protège l'export.

### P2 — `MenuStack` : couplage à un chemin de nœud et mélange pile / habillage de scène

- **Preuve** : `scripts/ui/menu_stack.gd:165-171` : `scene.get_node_or_null("HUD") as CanvasLayer`, et `_cover_scene` cache/restaure la scène et le HUD, avec un `Callable` injecté depuis `UIRouter`.
- **Recommandation** : contrat `SceneCover` (méthode ou groupe, ou `_get_configuration_warnings()` à l'éditeur) pour exposer le HUD à masquer ; déplacer l'animation d'entrée et le cover dans un helper `MenuTransitions`/`SceneCoverController`, `MenuStack` ne gardant que pile, focus mémoire et cycle de vie des écrans. `MenuScreen` et sa convention Signal Up / Call Down sont bons à conserver.

### P2 — `Player` : encore trop de micro-états internes ; prévision dupliquée

- **Preuves** : `scripts/player/player.gd` porte environ 19 variables d'état/timers (dash, chaîne d'esquive, riposte, traversée d'ennemi, coyote mural, métriques de saut, forme accroupie, modulations visuelles), des accès directs `$CollisionShape2D`/`$SlideShape` (l. 294-295), et une partie de la logique de mouvement est déjà sortie dans `PlayerLocomotion`/`Dodgeable`/`CombatFlow`. `DodgeProjection`/`DodgeGuide` réencodent encore l'ordre de mouvement et les états autorisés.
- **Recommandation** : poursuivre l'extraction progressive : `DodgeChainState`, `RiposteWindow`, `WallContactState`, `PlayerVisualState`, `AirMetrics` ; centraliser les règles pures dans `PlayerLocomotion` et faire consommer ces fonctions par les états **et** la prévision debug ; remplacer les chemins de nœuds par `%UniqueName` ou références `@onready` typées. Ne rien changer à l'équilibrage : chaque extraction doit passer `movement_tests`, `combat_tests` et les mesures aux six cadences.

### P2 — i18n : chaînes de confirmation non traduites

- **Preuves** : `scripts/autoload/ui_router.gd:209-211,267,463-467` passent des littéraux anglais sans `tr()`, alors que les clés existent dans `localization/ui.csv` (`OVERWRITE SAVE`, `QUIT TO DESKTOP`, `CONTROLLER DISCONNECTED`, etc.).
- **Action** : envelopper dans `tr()` et ajouter un test statique qui vérifie que les clés CSV existantes sont bien utilisées via `tr()` (le test actuel vérifie l'inverse : les clés CSV sont valides).

### P2 — Qualité, CI et données

- **Pas de CI versionnée** (aucun `.github`), alors que `tests/check_project.sh` est prêt pour un job Linux headless et couvre import, typage, boot, campagne, reprises, régressions, six cadences, export `Linux` et `Linux Debug`, et vérification des packs.
- **Données** : `Grunt.active_time = 0.12` (`scripts/enemies/grunt.gd:16`) coupe la timeline `data/attacks/grunt_swipe.tres` (F0–F10). Comportement probablement intentionnel mais implicite : ajouter une validation à l'import ou un champ `playable_active_time` explicite dans `AttackData`, sans changer l'équilibrage.
- **Garde-fous d'architecture absents** : ajouter des tests statiques simples (un seul écrivain de `tree.paused`, un seul module qui mute `InputMap`, pas d'appel `UIRouter`/`Debug` depuis `scripts/levels`, absence de chaînes de confirmation non `tr()`).

### Points forts à préserver

- Contrat de typage strict et harnais `tests/check_types.gd`.
- `SignalLink`/`Signals.attach` pour les connexions vérifiées.
- `checkpoint_store.gd` : validation stricte, version 2 rétrocompatible, écriture temporaire + sauvegarde `.bak`.
- Interpolation physique : `reset_physics_interpolation()` aux téléportations.
- `InputBuffer` : neutralisation des entrées quand un champ de texte a le focus.
- Accessibilité (noms, régions live, mouvement réduit, remapping) et tests multi-cadences.
- Profils d'export séparés avec vérification des packs.

---

## 3. Plan de refactoring détaillé

| Lot | Contenu | Fichiers principaux | Critères de sortie | Effort indicatif |
|---|---|---|---|---|
| **0. Baseline verte** | Restaurer `inference_on_variant=2` (ou aligner contrat + docs) ; lancer `tests/check_project.sh` ; consigner le résultat | `project.godot`, `tests/check_types.gd`, `docs/architecture.md` | `TYPAGE OK`, tous les checks et packs passent | 0,5 j |
| **1. Pause unique** | Créer `PauseCoordinator` (raisons empilées, écriture unique) ; migrer `MenuPause`, `Debug`, `UIRouter` (`clear_stack`, `_finish_run`) | nouvel autoload/service, `scripts/ui/menu_pause.gd`, `scripts/autoload/debug.gd`, `scripts/autoload/ui_router.gd` | Tests : pause menu + debug imbriqués, confirm pendant pause debug, N02/N09/N10, step debug ; aucune écriture `paused =` hors coordinateur | 1–2 j |
| **2. Éclater `UIRouter`** | Extraire `CampaignFlow`, `ResultFlow`, `TransitionGate`, table de dispatch ; `tr()` sur les chaînes ; `UIRouter` façade < 150 l. | `scripts/autoload/ui_router.gd`, nouveaux `scripts/ui/router/*.gd` | API publique et `last_action`/`inspect_ui` inchangés ; suites `ui_tests`, `regressions`, `campaign` vertes ; tests des nouveaux flux | 2–3 j |
| **3. Voyage transactionnel** | Extraire `RoomCache`, `RoomSpawner`, `TravelResult` ; préparer avant mutation ; garantir rollback/déverrouillage ; découpler `UIRouter`/`Debug` ; encapsuler `GameState` ; test soft-lock | `scripts/levels/world_manager.gd`, `scripts/autoload/game_state.gd`, `scripts/levels/campaign_routes.gd`, `scripts/levels/travel_request.gd` | Tests échec salle initiale + échec retour titre, échec milieu de campagne, cache/prefetch inchangés, six cadences vertes, `reset_physics_interpolation` conservé | 2–3 j |
| **4. Réglages** | `SettingsSchema` (défauts uniques), `SettingsStore` (atomique + migration), `SettingsApplier`, façade `SettingsManager` | `scripts/autoload/settings_manager.gd`, nouveaux `scripts/settings/*.gd` | Tests fichier corrompu/tronqué/non inscriptible, migration `[display]`, reset persistant après apply, remap aller-retour | 1–2 j |
| **5. Debug modulaire** | `DebugController`, `DebugOverlayHost`, `DebugTimeControls`, `DebugRecorder`, `DebugReportExporter`, `DebugQuickActions` ; table de raccourcis | `scripts/autoload/debug.gd`, `scripts/ui/debug/*`, `project.godot` | Tests F1–F12/F3/F5/F9, post-mortem, export JSON ; `check_pack` tools=false/true ; pas de chargement de classe exclue | 2–3 j |
| **6. Contrat UI/menu** | Contrat `SceneCover` pour le HUD ; extraire cover + animation de `MenuStack` | `scripts/ui/menu_stack.gd`, `scripts/autoload/ui_router.gd`, `scripts/ui/hud.gd`/scène niveau | N02 masque/restaure le HUD sauf en résultat ; tests `ui_tests` et accessibilité | 1 j |
| **7. Découpage `Player`** | `DodgeChainState`, `RiposteWindow`, `WallContactState`, `PlayerVisualState`, `AirMetrics` ; règles pures partagées avec la prévision ; `%UniqueName` | `scripts/player/player.gd`, `scripts/player/*.gd`, `scripts/ui/debug/dodge_projection.gd`, `scripts/ui/debug/dodge_guide.gd`, scènes | `movement_tests`, `combat_tests`, benchmarks guide équivalents ou meilleurs ; aucun changement de timing | 3–5 j |
| **8. Outillage et finitions** | CI (workflow Linux appelant `check_project.sh`), garde-fous statiques, validation `AttackData`/salles à l'import, explicitation `Grunt.active_time`, i18n | `.github/workflows/*`, `tests/*`, `scripts/data/*`, `scripts/enemies/grunt.gd` | CI verte sur PR ; tests statiques ajoutés ; aucun changement de gameplay | 1–2 j |

**Dépendances** : 0 → 1 → 2 → 3 ; 4 peut démarrer après 0 ; 5 après 1 ; 6 et 7 en parallèle de 3/4 ; 8 en continu puis en clôture. Total estimé : **15–22 jours-homme**, dont 4–6 jours pour les lots 0–2 qui couvrent l'essentiel du risque.

**Stratégie de migration** : à chaque lot, conserver les API publiques appelées par les tests (ou mettre à jour le test dans le même commit, règle déjà documentée dans `docs/architecture.md`), déplacer le comportement sans le réécrire, et ajouter les tests de non-régression **avant** l'extraction.

### Détail par lot

#### Lot 0 — Baseline verte

1. Restaurer `gdscript/warnings/inference_on_variant=2` ou acter sa suppression dans `tests/check_types.gd` et les documents d'architecture.
2. Exécuter `tests/check_project.sh` sur une copie propre et noter l'état de référence.
3. Vérifier que la branche de travail ne contient aucune autre modification non intentionnelle.

#### Lot 1 — Pause unique

1. Définir `PauseCoordinator` avec un ensemble de raisons empilées et un compteur de références par raison.
2. Centraliser l'écriture de `SceneTree.paused` et la restauration de l'état précédent.
3. Migrer `MenuPause`, `Debug` (`_owns_pause`, `toggle_pause`, `_begin_tick`, `release_pause`) et `UIRouter` (`_finish_run`, `clear_stack`).
4. Ajouter des tests d'imbrication des pauses et de sortie de résultat/debug.
5. Ajouter un garde-fou statique interdisant `paused =` hors du coordinateur.

#### Lot 2 — Éclater `UIRouter`

1. Extraire le flux de campagne dans `CampaignFlow` (routes, continuer, nouveau, déployer, rejouer, recommencer).
2. Extraire le flux de résultat dans `ResultFlow` (N09/N10, sortie commune, libération de pause).
3. Extraire le verrou de chargement dans `TransitionGate`.
4. Remplacer le `match` d'actions par une table de handlers typés.
5. Envelopper les chaînes de confirmation dans `tr()`.
6. Réduire `UIRouter` à une façade déléguant aux services, en conservant `inspect_ui`, `last_action` et les signaux existants.

#### Lot 3 — Voyage transactionnel

1. Séparer le cache de salles et le préchargement dans `RoomCache`.
2. Séparer la résolution des marqueurs/fallback dans `RoomSpawner`.
3. Définir un résultat de voyage typé et supprimer les appels directs à `UIRouter`/`Debug` depuis le monde.
4. Encapsuler les mutations de `GameState` (reset, replay, next, restore, flags) derrière des méthodes dédiées.
5. Garantir la libération du verrou joueur et du fade dans tous les chemins d'échec.
6. Ajouter les tests de régression sur les échecs de chargement de salle et de titre.

#### Lot 4 — Réglages

1. Créer `SettingsSchema` avec une définition unique des clés, types, bornes et valeurs par défaut.
2. Créer `SettingsStore` pour la lecture, la migration `[display]` → `[video]` et l'écriture atomique avec secours.
3. Créer `SettingsApplier` pour l'application audio/vidéo/accessibilité et les overrides d'entrées.
4. Conserver `SettingsManager` comme façade et émetteur de `settings_changed`.
5. Ajouter les tests de robustesse (fichier corrompu, partiel, non inscriptible) et de persistance du reset.

#### Lot 5 — Debug modulaire

1. Créer une façade `DebugController` qui conserve `is_available()`, `toggle()`, etc.
2. Séparer l'hôte de l'overlay, les contrôles de temps, l'enregistreur et l'export de rapport.
3. Regrouper les raccourcis dans une table ou des actions dédiées.
4. Conserver les sondes `ResourceLoader.exists` pour les profils d'export.
5. Vérifier les packs `tools=false` et `tools=true`.

#### Lot 6 — Contrat UI/menu

1. Définir un contrat de couverture de scène (méthode ou groupe) pour le HUD et la scène sous-jacente.
2. Extraire la gestion cover/animation de `MenuStack`.
3. Vérifier le comportement de N02 (pause) et des résultats vis-à-vis du HUD.

#### Lot 7 — Découpage `Player`

1. Extraire les états purs et timers sans changer les valeurs de tuning.
2. Faire partager les fonctions de règles entre les états réels et la prévision debug.
3. Remplacer les accès directs aux nœuds par des références typées ou noms uniques.
4. Mesurer avant/après avec les tests de mouvement, de combat et le banc de guidage.

#### Lot 8 — Outillage et finitions

1. Ajouter un workflow CI Linux qui exécute `tests/check_project.sh`.
2. Ajouter les garde-fous statiques d'architecture.
3. Ajouter la validation des ressources d'attaque et des marqueurs de salle à l'import.
4. Rendre explicite la durée active du Grunt ou la validation de la timeline.
5. Finaliser les tests i18n.

---

## 4. Confrontation avec la documentation officielle Godot

Vérification faite sur la documentation **Godot 4.8** (`docs.godotengine.org/en/stable` correspond à 4.8 au moment de la vérification).

| Recommandation du plan | Référence officielle | Verdict / adaptation |
|---|---|---|
| Typage strict et avertissements en erreurs | [Static typing](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html), [Warning system](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/warning_system.html) | **Confirmé** : Godot recommande le typage et permet de promouvoir les warnings en erreurs. Aucune obligation d'activer les 9 catégories : c'est un choix de projet, mais il doit rester cohérent avec `check_types.gd`. |
| Limiter/sculpter les autoloads, déléguer à des objets | [Singletons (Autoload)](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html), [Autoloads vs regular nodes](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html) | **Confirmé** : les autoloads conviennent aux systèmes larges et autonomes, mais la doc met en garde contre l'état/accès global. Ne pas ajouter d'autoload pour chaque extraction ; un seul petit `PauseCoordinator` est justifié car il doit survivre aux scènes et être partagé. Ne jamais `free()` un autoload (rappelé par la doc et déjà commenté dans `debug.gd`). |
| Contrats/DI à la place des chemins `HUD`, `get_parent()`, sous-scènes autonomes | [Scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html) | **Confirmé et même renforcé** : la doc recommande des scènes sans dépendances, l'injection depuis le parent, et cite `_get_configuration_warnings()` pour autodocumenter les dépendances (utile pour `PlayerFx`, `CombatDisplay`, etc.). |
| Un seul propriétaire de la pause | [Pausing games and process mode](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html), [SceneTree.paused](https://docs.godotengine.org/en/stable/classes/class_scenetree.html) | **Confirmé sur le mécanisme** (`paused` + `process_mode` par nœud), **complété par l'architecture** : la doc ne prescrit pas de coordinateur, mais l'exemple simple pause/fermeture ne couvre pas plusieurs propriétaires concurrents. Le coordinateur est une réponse au besoin spécifique du projet. |
| Contrôles debug via `InputMap` plutôt que touches physiques en dur | [Using InputEvent](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html) | **Confirmé** : la doc rappelle que `InputMap` n'est pas sauvegardé et doit être géré explicitement (déjà fait par `SettingsManager`), et que les entrées passent par actions/événements. Les touches F1–F12 codées en dur contournent ce mécanisme ; les regrouper en actions ou au minimum en table de raccourcis cohérente. Pour la saisie UI, la doc confirme que `accept_event()` n'empêche pas l'état global `Input` : la suppression existante dans `InputBuffer` est alignée. |
| Préserver `reset_physics_interpolation` aux téléportations, logique en physique | [Using physics interpolation](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/using_physics_interpolation.html) | **Confirmé** : la doc exige de déplacer la logique dans `_physics_process` et d'appeler `reset_physics_interpolation()` après placement/téléportation. Elle recommande aussi de tester temporairement à 10 TPS pour révéler les défauts : bon ajout de test pour le lot 3. |
| Sauvegarde/paramètres : JSON versionné + config UI ; atomicité ajoutée | [Saving games](https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html) | **Confirmé** : `ConfigFile` est recommandé pour les réglages utilisateur ; la doc rappelle les limites de JSON (`Vector2` non supporté), ce que `checkpoint_store.gd` gère déjà. L'écriture atomique temp+`.bak` n'est pas imposée par la doc : c'est une amélioration d'ingénierie justifiée par le crash-safe déjà appliqué aux sauvegardes. |
| Chargement de salle asynchrone seulement si mesuré | [Background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html) | **Confirmé avec nuance** : `load_threaded_request` existe, mais `load_threaded_get()` bloque s'il n'est pas prêt ; la doc conseille d'attendre ou de vérifier le statut. Compte tenu du chargement de scripts déjà sensible au premier boot, garder le préchargement simple tant que les mesures ne montrent pas de pic. |
| Deux profils d'export (release sans debug, debug avec outils) | [Exporting projects](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html) | **Confirmé** : filtres d'exclusion configurables et export par presets ; la doc valide `export_presets.cfg` versionné. Le probing `ResourceLoader.exists` dans `Debug` est la bonne pratique pour éviter les dépendances incohérentes entre profils. |
| Couplage faible et signaux plutôt qu'appels croisés | [Scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html), [Singletons (Autoload)](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html) | **Confirmé** : la doc recommande les signaux pour « répondre » et les appels explicites du parent pour « démarrer », ce qui valide de garder `UIRouter` comme façade appelante et de faire remonter les événements du monde/debug par signaux. |

**Synthèse de la confrontation** : aucune recommandation du plan n'est contredite par la documentation Godot 4.8. Trois points sont des **ajouts d'architecture propres au projet** que la doc ne prescrit pas mais ne déconseille pas : le coordinateur de pause multi-propriétaires, l'écriture atomique des réglages, et la séparation schéma/store/applier. Un point mérite vigilance : la doc insiste sur le fait que les autoloads ne doivent pas devenir des fourre-tout globaux — le découpage de `UIRouter`/`Debug` doit donc retirer des responsabilités, pas créer de nouveaux autoloads.

---

## 5. Vérification

Commandes de référence (déjà utilisées par le projet) :

```bash
godot --headless --import
godot --headless --script tests/check_types.gd
godot --headless --fixed-fps 60 --script tests/run_tests.gd
tests/check_project.sh
```

Pour les lots 3 et 7, ajouter une passe d'interpolation à faible cadence physique (par exemple 10 TPS) et comparer les mesures du banc de guidage avant/après.

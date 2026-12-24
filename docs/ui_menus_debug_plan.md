# Plan d'implémentation — Menus N00–N11 & Debug N08

> **Projet** : mantiszero
> **Moteur** : Godot 4.8.stable (GDScript, GL Compatibility)
> **Branche** : `feat/ui-menus-debug`
> **Statut** : plan validé, prêt à exécuter
> **Dernière mise à jour** : 20 décembre 2026
>
> **Document historique** : ce plan décrit le périmètre initial du chantier. Les
> références à `UIAudio`, au bus `UI` et à l'ordre des autoloads sont obsolètes :
> les sons d'interface et l'autoload ont été supprimés dans `feat/menu-ux-a11y`.
> Consulter [architecture.md](architecture.md) pour l'état actuel.

---

## 0. Décisions verrouillées

| Sujet | Décision |
|---|---|
| Marque UI | **MANTISZERO** |
| Résolution de référence | **1280×720** (`canvas_items` + `expand`) |
| Polices | **Téléchargées depuis Google Fonts** (dépôt officiel), avec licences OFL |
| Raccourcis debug | Table validée : F3 toggle, F11 compact, F10 cycle, F1/F2/F4/F12 calques, F5/F9 save/load, 1–7 caméra |
| Périmètre | **Tout N00–N11 + Debug N08** |
| Scène principale | **N00** à la fin de la branche |
| Exclus | `DialogueBox`, refonte complète du `CombatHUD` |
| Audio | `UIAudio` + bus `UI` dans le périmètre, **sans assets** (stubs silencieux) |
| Langue UI | **Anglais** (langue source), chaînes prêtes pour `tr()` / `fr.csv` futur |
| Sélection de secteur | **2 secteurs réels** (`level_01`, `level_02`) |
| Thème | `theme/mantiszero_theme.tres` |

---

## 1. Branche Git

Branche créée depuis `main` :

```bash
git switch -c feat/ui-menus-debug main
```

Équivalent Git < 2.23 : `git checkout -b feat/ui-menus-debug main`.

---

## 2. Arborescence cible

### 2.1 Nouveaux fichiers

```text
res://
├── assets/
│   ├── fonts/
│   │   ├── Unbounded[wght].ttf
│   │   ├── SpaceGrotesk[wght].ttf
│   │   ├── SpaceMono-Bold.ttf
│   │   ├── OFL-Unbounded.txt / OFL-SpaceGrotesk.txt / OFL-SpaceMono.txt
│   │   ├── unbounded_extra_bold.tres      # FontVariation 800
│   │   ├── unbounded_black.tres           # FontVariation 900
│   │   └── space_grotesk_bold.tres        # FontVariation 700
│   ├── icons/                            # arrow_left.svg, arrow_right.svg, close.svg, lock.svg
│   └── images/ui/                        # 9 fonds HD (couvrent les 15 maquettes par partage)
│       ├── bg_title_hd.png               # page de garde
│       ├── bg_main_menu_hd.png           # menu principal + confirmation
│       ├── bg_pause_hd.png               # pause + mission échouée
│       ├── bg_settings_hd.png            # paramètres + crédits
│       ├── bg_video_hd.png
│       ├── bg_level_select_hd.png        # sélection + bilan de secteur
│       ├── bg_controls_hd.png
│       ├── bg_menu_controls_hd.png
│       └── bg_debug_hd.png
├── audio/
│   └── default_bus_layout.tres           # Master / Music / SFX / UI
├── theme/
│   ├── build_theme.gd                    # générateur CLI reproductible
│   └── mantiszero_theme.tres
├── data/levels/
│   └── catalog.tres                      # LevelCatalog : level_01 + level_02
├── export_presets.cfg                    # preset Linux, filtres d'exclusion debug
├── scenes/ui/
│   ├── ui_lab.tscn
│   ├── components/
│   │   ├── menu_panel.tscn
│   │   ├── menu_header.tscn
│   │   ├── menu_footer.tscn
│   │   ├── menu_button.tscn
│   │   ├── brutal_meter.tscn
│   │   ├── toggle_row.tscn
│   │   ├── segmented_group.tscn
│   │   ├── option_cycler.tscn
│   │   └── sector_card.tscn
│   ├── screens/
│   │   ├── title_screen.tscn            # N00
│   │   ├── main_menu.tscn               # N01
│   │   ├── pause_menu.tscn              # N02
│   │   ├── settings_menu.tscn           # N03
│   │   ├── video_settings.tscn          # N04
│   │   ├── level_select.tscn            # N05
│   │   ├── keybindings_menu.tscn        # N06
│   │   ├── menu_controls.tscn           # N07
│   │   ├── game_over.tscn               # N09
│   │   ├── mission_clear.tscn           # N10
│   │   └── credits.tscn                 # N11
│   ├── modals/
│   │   ├── confirm_modal.tscn
│   │   ├── loading_screen.tscn
│   │   └── toast_banner.tscn
│   └── debug/
│       ├── debug_overlay.tscn            # N08 (vue)
│       └── debug_section.tscn            # panneau réutilisable
└── scripts/
    ├── autoload/
    │   ├── ui_router.gd
    │   ├── settings_manager.gd
    │   ├── input_prompt_manager.gd
    │   ├── ui_audio.gd
    │   └── debug.gd                      # N08 (logique), inerte hors debug
    ├── levels/
    │   └── level_catalog.gd              # class_name LevelCatalog
    └── ui/
        ├── menu_screen.gd                # class_name MenuScreen
        ├── menu_actions.gd               # constantes StringName
        ├── ui_tokens.gd                  # source de vérité du design
        ├── input_binding_registry.gd      # validation des conflits de touches
        ├── components/
        │   ├── menu_button.gd
        │   ├── brutal_meter.gd
        │   ├── toggle_row.gd
        │   ├── segmented_group.gd
        │   ├── option_cycler.gd
        │   ├── responsive_grid.gd
        │   └── sector_card.gd
        ├── screens/
        │   ├── title_screen.gd
        │   ├── main_menu.gd
        │   ├── pause_menu.gd
        │   ├── settings_menu.gd
        │   ├── video_settings.gd
        │   ├── level_select.gd
        │   ├── keybindings_menu.gd
        │   ├── menu_controls.gd
        │   ├── game_over.gd
        │   ├── mission_clear.gd
        │   └── credits.gd
        ├── modals/
        │   ├── confirm_modal.gd
        │   ├── loading_screen.gd
        │   └── toast_banner.gd
        └── debug/
            ├── debug_overlay.gd
            ├── debug_section.gd
            ├── debug_row.gd
            ├── debug_provider.gd
            └── providers/
                ├── performance_provider.gd
                ├── player_provider.gd
                ├── combat_provider.gd
                ├── scene_provider.gd
                └── camera_provider.gd
```

### 2.2 Fichiers existants modifiés

| Fichier | Modification |
|---|---|
| `project.godot` | Autoloads, `gui/theme/custom`, `gui/common/snap_controls_to_pixels=true`, bus layout, `internationalization/locale/fallback="en"`, `run/main_scene` → N00 en fin de branche |
| `scenes/levels/level.tscn` | Retrait de `DebugOverlay` ; `LevelCatalog` à la place du dictionnaire `levels` |
| `scenes/levels/sandbox.tscn` | Retrait de `DebugOverlay` |
| `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` | Thème global + label FPS optionnel |
| `scripts/autoload/event_bus.gd` | Signaux `player_died`, `restart_requested`, `return_to_title_requested`, `toast_requested`, `hit_resolved`, `mission_completed` |
| `scripts/autoload/game_state.gd` | `has_save()`, `pending_travel`, `run_stats`, `reset_run_stats()` |
| `scripts/levels/world_manager.gd` | `LevelCatalog`, consommation de `pending_travel`, redémarrage via EventBus |
| `scripts/levels/level_data.gd` | Métadonnées : `display_name`, `sector_code`, `description`, `threat`, `order` |
| `data/levels/level_01.tres`, `level_02.tres` | Remplissage des métadonnées |
| `scripts/player/player.gd` | `_on_died()` → `EventBus.player_died` (plus de `reload_current_scene`) |
| `scripts/combat/combat.gd` | Émission de `EventBus.hit_resolved` |
| `scripts/combat/debug_draw.gd` | Filtrage par calque `Debug.is_layer_enabled()` |
| `tests/run_tests.gd` | Tests UI, thème, settings, router, debug |
| `README.md` | Contrôles et structure |

### 2.3 Fichiers supprimés (après parité)

- `scenes/ui/debug_overlay.tscn`
- `scripts/ui/debug_overlay.gd` (+ `.uid` généré)

---

## 3. Architecture technique

### 3.1 Principes

- **GDScript fortement typé** : `class_name` partout où c'est réutilisable, `@export` typés, `StringName` pour les identifiants, collections typées (`Array[MenuScreen]`, `Dictionary[StringName, PackedScene]`).
- **Signal Up, Call Down** : un écran émet `action_requested(action, payload)` ; seul l'`UIRouter` décide de la navigation et appelle les méthodes publiques des écrans.
- **Composition** : composants `.tscn` réutilisables, écrans minces.
- **Thème unique** : aucun style en dur hors couleurs sémantiques du debug.
- **Debug isolé** : autoload permanent mais inerte hors build debug.

### 3.2 Theme & tokens

- `ui_tokens.gd` centralise la palette (`surface #141313`, `surface-container #201F1F`, `on-surface #E5E2E1`, `outline #90918B`, `primary #E5E2E1`, `on-primary #141313`…), les espacements 4/8/16/24/32/40, les rayons 0 et les durées 60 ms / 140 ms.
- `build_theme.gd` (script CLI) génère `mantiszero_theme.tres` : `godot --headless --script theme/build_theme.gd`.
- Tous les `StyleBoxFlat` : rayon 0, `anti_aliasing = false`, `shadow_size = 0`, bordure 1 px (2 px au focus).
- Variations : `MenuPanel`, `MenuButtonPrimary`, `MenuButtonSecondary`, `MenuButtonIcon`, `ToggleCell`, `SegmentCell`, `SectorCard` (Button) ; `BadgeNumeric`, `DisplayXL`, `DisplayLG`, `HeadlineLG`, `HeadlineMD`, `BodyMD`, `LabelLG`, `MonoTelemetry`, `SectionTitle` (Label) ; `DebugPanel`, `DebugHeader`, `DebugValue`.
- Rôles typographiques : Unbounded 900/800 (64/40/24/18 px), Space Grotesk 700 (16/15 px), Space Mono 700 (12 px, chiffres tabulaires).

### 3.3 `UIRouter` (autoload)

- `Node` en `PROCESS_MODE_ALWAYS`, avec deux `CanvasLayer` enfants : `MenuLayer` (20) et `ModalLayer` (30).
- Registre paresseux des écrans (`load()` au premier usage, jamais de `preload` de tous les écrans).
- API : `push_screen(id, context)`, `pop_screen()`, `replace_screen()`, `clear_stack()`, `toggle_pause()`, `confirm(title, message, on_confirm)`, `toast(message)`, `show_loading(path)`.
- Pile `Array[MenuScreen]` : l'écran précédent est masqué, pas libéré.
- Transition d'entrée 140 ms (`TRANS_CUBIC` / `EASE_OUT`), coupée si `reduced_motion`.
- Pause : `get_tree().paused = true` ; les menus restant en `ALWAYS`, le monde est figé alors que l'UI répond.
- Signaux : `screen_pushed`, `screen_popped`, `game_restart_requested`, `game_quit_requested`, `deploy_requested`.

### 3.4 `MenuScreen` & actions

- Base `Control` : `signal action_requested(action: StringName, payload: Variant)`, `@export screen_id: StringName`, `@export screen_title: String`, `focus_first()`, `on_context(context)`.
- `menu_actions.gd` : `&"back"`, `&"screen.settings"`, `&"screen.video"`, `&"screen.keybinds"`, `&"screen.menu_controls"`, `&"screen.credits"`, `&"screen.level_select"`, `&"pause.resume"`, `&"game.restart"`, `&"game.deploy"`, `&"game.quit"`, `&"settings.apply"`, `&"settings.reset"`.

### 3.5 Composants

| Composant | Rôle | Signal |
|---|---|---|
| `MenuPanel` | Panneau central header/corps/footer | — |
| `MenuFrame` | Cadre commun : fond, voile dégradé, panneau | `content()` |
| `MenuHeader` | RETOUR + titre + badge `N*` | `back_pressed` |
| `MenuFooter` | Rappels de raccourcis | `set_hints(left, right)` |
| `MenuActionBar` | Barre d'actions de fin de menu (norme) | `secondary_pressed`, `primary_pressed` |
| `MenuButton` | Index / libellé / raccourci | `pressed` (hérite de `Button`) |
| `BrutalMeter` | Jauge segmentée | `value_changed(value)` |
| `ToggleRow` | OFF/ON | `toggled(on)` |
| `SegmentedGroup` | Choix exclusif | `option_selected(index)` |
| `OptionCycler` | ◀ valeur ▶ | `option_changed(index)` |
| `SectorCard` | Carte de secteur | `selected(level_id)` |
| `ResponsiveGrid` | Colonnes dynamiques | — |

Les enfants décoratifs des boutons ont `mouse_filter = MOUSE_FILTER_IGNORE`.

**Norme de fin de menu** : les paires d'actions utilisent `MenuActionBar` - marges 16/8, séparation 16, boutons d'au moins 44 px de haut, secondaire à gauche puis primaire à droite. Adoptée par N03, N04, N05, N06, N07 et N11, et vérifiée par un test structurel dans `tests/run_tests.gd`.

### 3.6 `SettingsManager`, inputs & persistance

- `user://settings.cfg` (`ConfigFile`) : `audio`, `video`, `game`, `accessibility`, `input`.
- Application : buses `AudioServer`, `DisplayServer.window_set_mode()`, `window_set_vsync_mode()`, `Engine.max_fps`, `get_tree().root.content_scale_factor` (0,85–1,25).
- Remapping : `InputMap.load_from_project_settings()` au boot, puis application des overrides utilisateur. La doc Godot 4.8 précise que les changements runtime de l'`InputMap` ne sont **jamais** sauvegardés par le moteur : la persistance est donc explicite.
- `InputBindingRegistry` : détection de conflit via `InputEvent.is_match()`, refus des touches réservées (`Échap`, `Entrée`, `Espace`, flèches, `Tab`, `F1–F12`), prompt de remplacement.
- Capture de touche : `_input` dédié (avant la GUI), consomme tout, `Échap` annule la capture uniquement.
- Priorité : GUI focalisée → `UIRouter._unhandled_input` → `Debug._unhandled_input` (ordre des autoloads), avec `set_input_as_handled()` à chaque consommation.

### 3.7 Debug N08 (autoload dédié)

- `debug.gd` : `extends CanvasLayer`, `layer = 100`, `PROCESS_MODE_ALWAYS`.
- Garde unique `OS.is_debug_build()` (équivalent au tag `debug` de la doc 4.8) évaluée en tête de `_ready()` **avant tout `load()`**.
- En release : `_available = false`, `visible = false`, process et input désactivés, **jamais `queue_free()`** (la doc Autoload interdit de libérer un singleton au runtime).
- Chargement paresseux de `debug_overlay.tscn` via `load()` (chaîne), pour permettre l'exclusion du dossier de l'export release.
- Modes `FULL` / `COMPACT` (F11), cycle de section en compact (F10), sections fermables, F8 rouvre tout.
- Calques monde `boxes`, `labels`, `velocities`, `ai` exposés par `is_layer_enabled()` ; `DebugDraw` les filtre.
- Fournisseurs (`DebugProvider.collect() -> Array[DebugRow]`) : performance (FPS, ms process/physics, draw calls, objets), player (état, vitesse, coyote, buffer, i-frames, facing, sauts/dashes, cooldowns, combo, PV), combat (timescale, bullet time, compteurs de hits/perfect dodges), scene (scène, salle, nœuds, ennemis), camera (profils scannés dans `data/camera/`, zoom, look-ahead).
- Rafraîchissement à ~10 Hz, uniquement visible ; aucune allocation par frame.
- Migration de l'ancien overlay : profils caméra 1–7, F5 sauvegarde, F9 chargement, puis suppression des anciens fichiers.

**Table d'occupation des touches**

| Touche | Propriétaire | Contexte |
|---|---|---|
| Échap | UIRouter | Menus : retour ; jeu : pause |
| Entrée / Espace | GUI (`ui_accept`) | Bouton focalisé |
| Flèches / D-pad | GUI (`ui_*`) | Menus |
| F1 / F2 / F4 / F12 | Debug (calques) | Overlay visible |
| F3 | `debug_toggle` | Global |
| F5 / F9 | Debug (save / load) | Overlay visible + gameplay |
| F6 / F7 / F8 | Debug (gel / pas / rouvrir) | Overlay visible |
| F10 / F11 | Debug (cycle / compact) | Overlay visible |
| 1–7 | Debug (profils caméra) | Overlay visible + gameplay |

### 3.8 Intégration gameplay

- **Pause** ouvre N02. La reprise respecte une pause externe. Réessayer restaure l’état à l’entrée de la salle.
- **Mort et fin de secteur** ouvrent respectivement N09 et N10 après le dernier événement de combat. Échap ou B ramène au titre.
- **Démarrage** passe par `CampaignRoutes`. Le catalogue valide la destination avant de remplir `GameState.pending_travel`. Le chargement de scène reste sur le thread principal. Le monde consomme la demande et n’applique la progression qu’après instanciation de la salle.
- **Continuer** tente le fichier principal puis la copie de secours. Une erreur laisse le menu et la progression en place.
- **Nouvelle partie** demande confirmation si un profil existe. Le choix du secteur est annulable jusqu’au déploiement réussi.
- **Retour au titre** vide la pile après acceptation du changement de scène et libère la pause détenue par le menu.
- **Ordre des autoloads** : `EventBus`, `TimeDirector`, `Combat`, `GameState`, `SettingsManager`, `UIRouter`, `InputPromptManager`, `UIAudio`, `Debug`.

### 3.9 Responsive

- Base 1280×720 conservée ; `SafeMargin` 24 px ; panneaux centrés et bornés en largeur (512–768 px).
- `ResponsiveGrid` : `columns = 1` si largeur < 960 px ou hauteur < 680 px, recalcul uniquement sur changement.
- Corps des panneaux toujours dans un `ScrollContainer` vertical (en-tête/pied figés), pas de reparentage runtime.
- Cibles ≥ 44 px, échelle typographique bornée, libellés critiques jamais tronqués.

### 3.10 Localisation anglaise

- Anglais = langue source et clé de traduction (`"CONTINUE"`, `"SETTINGS"`, `"DEPLOY"`).
- `tr()` pour les chaînes dynamiques ; auto-traduction native des `Label`/`Button` conservée ; `Auto Translate` désactivé sur les valeurs dynamiques.
- Contexte `tr()` pour les mots ambigus ; placeholders nommés via `String.format()`.
- Glossaire : `SECTOR`, `UNIT`, `ACTIVE / INACTIVE`, `DEPLOY`, `PRIMARY / SECONDARY`, `RANK`, `TIME`, `DAMAGE`, `FRAGMENTS`, `PARRIES`.
- Aucun fichier de traduction dans cette branche ; `internationalization/locale/fallback = "en"`. `fr.csv` s'ajoutera plus tard sans retoucher les scènes.
- QA : pseudolocalisation activée pour vérifier la marge +30 %.

### 3.11 Écrans ↔ maquettes

| ID | Maquette | Scène |
|---|---|---|
| N00 | page_de_garde | `title_screen.tscn` |
| N01 | menu_principal | `main_menu.tscn` |
| N02 | menu_pause | `pause_menu.tscn` |
| N03 | param_tres | `settings_menu.tscn` |
| N04 | vid_o | `video_settings.tscn` |
| N05 | s_lection_de_secteur | `level_select.tscn` |
| N06 | contr_les | `keybindings_menu.tscn` |
| N07 | contr_les_menu | `menu_controls.tscn` |
| N08 | debug_overlay | `debug_overlay.tscn` (autoload) |
| N09 | mission_chou_e | `game_over.tscn` |
| N10 | bilan_de_secteur | `mission_clear.tscn` |
| N11 | cr_dits | `credits.tscn` |
| Modal | modale_de_confirmation | `confirm_modal.tscn` |
| Loading | chargement_secteur | `loading_screen.tscn` |

### 3.12 Piles `CanvasLayer`

| Layer | Contenu |
|---|---|
| 0 | Monde / gameplay 2D |
| 10 | HUD de combat |
| 15 | Dialogue (hors périmètre) |
| 20 | Menus N00–N11 (`MenuLayer`) |
| 30 | Modales, toasts (`ModalLayer`) |
| 100 | Debug N08 |

### 3.13 Références Godot 4.8

*Multiple resolutions*, *Theme type variations*, *Using Fonts*, *Singletons (Autoload)*, *Using InputEvent*, *Input examples*, *Internationalizing games*, *Feature tags*, *Exporting projects*, *Project organization*, *Background loading*.

---

## 4. Checklist d'implémentation

Chaque phase se termine par une suite headless verte et un commit conventionnel (`feat(ui): …`, `feat(debug): …`).

### Phase 0 — Socle : branche, assets, thème
- [x] `git switch -c feat/ui-menus-debug main`
- [ ] Télécharger les 3 familles de polices + licences OFL ; créer les `FontVariation` 700/800/900
- [ ] Copier les 9 fonds HD dans `assets/images/ui/` et importer (Lossless)
- [ ] Créer les icônes SVG manquantes (flèches, croix, verrou)
- [ ] Écrire `ui_tokens.gd`
- [ ] Écrire `build_theme.gd` et générer `mantiszero_theme.tres`
- [ ] Créer `audio/default_bus_layout.tres` (Master / Music / SFX / UI)
- [ ] `project.godot` : `gui/theme/custom`, `snap_controls_to_pixels`, bus layout, fallback `en`
- [ ] Créer `export_presets.cfg` (preset Linux, exclusion du debug en release)
- [ ] Créer le squelette `ui_lab.tscn`
- **Critère de sortie** : le projet s'ouvre sans erreur, le thème s'applique, un bouton de test s'affiche dans `ui_lab`.

### Phase 1 — Composants & base d'écran
- [ ] `MenuScreen`, `MenuActions`
- [ ] `MenuPanel`, `MenuFrame`, `MenuHeader`, `MenuFooter`, `MenuActionBar`, `MenuButton`
- [ ] `BrutalMeter`, `ToggleRow`, `SegmentedGroup`, `OptionCycler`, `SectorCard`, `ResponsiveGrid`
- [ ] Focus clavier/manette, `mouse_filter = IGNORE` sur les enfants décoratifs
- **Critère de sortie** : navigation complète au clavier dans `ui_lab`, états hover/focus/pressed/disabled visibles.

### Phase 2 — Autoloads & entrées
- [ ] `SettingsManager` (chargement, application, sauvegarde, signal)
- [ ] `UIRouter` (layers 20/30, pile, pause, transitions, modales, toasts, loading)
- [ ] `InputPromptManager` (clavier/manette, déconnexion)
- [ ] `UIAudio` (bus `UI`, stubs)
- [ ] `InputBindingRegistry` (conflits, touches réservées)
- [ ] Nouveaux signaux `EventBus`
- [ ] Autoloads déclarés dans `project.godot` dans l'ordre documenté
- **Critère de sortie** : tests `settings` round-trip et pile du router verts.

### Phase 3 — Pause & réglages
- [ ] N02 Pause + action `pause` dans `level.tscn`
- [ ] N03 Paramètres, N04 Vidéo
- [ ] N06 Contrôles, N07 Contrôles menu
- [ ] `ConfirmModal` (focus trap, ANNULER pré-focalisé, `[ÉCHAP]` = annuler)
- [ ] `ToastBanner`
- **Critère de sortie** : pause/reprise/retour, réglages persistants après redémarrage.

### Phase 4 — Debug N08
- [ ] `debug.gd` : garde `OS.is_debug_build()`, état, modes, calques, compteurs
- [ ] `debug_overlay.tscn` : barre supérieure, vue complète, vue compacte, sections fermables
- [ ] `DebugSection`, `DebugRow`, `DebugProvider` + 5 fournisseurs
- [ ] Migration caméra 1–7 et F5/F9 depuis l'ancien overlay
- [ ] `DebugDraw` filtré par calque + hooks entités
- [ ] Retrait de `DebugOverlay` de `level.tscn` / `sandbox.tscn` ; suppression des anciens fichiers
- [ ] Smoke test d'un export release (overlay absent, aucune erreur)
- **Critère de sortie** : F3/F11/F10/calques opérationnels, aucune erreur en release.

### Phase 5 — Frontend
- [ ] `LevelCatalog` + métadonnées `LevelData` + `catalog.tres` ; adaptation `WorldManager` / `level.tscn`
- [ ] N00 Titre (MANTISZERO) → N01
- [ ] N01 Menu principal (CONTINUE / NEW GAME / SETTINGS / CREDITS / QUIT)
- [ ] N05 Sélection (2 secteurs réels) + `LoadingScreen`
- [ ] N11 Crédits
- [ ] `GameState.has_save()` et `pending_travel`
- [ ] `run/main_scene` → N00
- **Critère de sortie** : boucle complète menu → niveau → pause → menu.

### Phase 6 — Fin de partie & HUD
- [ ] N09 Mission échouée branchée sur `player_died` (verrou 300 ms)
- [ ] N10 Bilan de secteur + `GameState.run_stats` (temps, dégâts, fragments, parades)
- [ ] Hooks `Health` / `Combat` / `GameState`
- [ ] HUD : thème + label FPS piloté par les réglages
- **Critère de sortie** : mort → N09 ; N10 testable via un déclencheur de debug.

### Phase 7 — Validation finale
- [ ] Responsive : 1280×720, 1280×1024, 1920×1080, 2560×1080, 800×600
- [ ] Focus clavier + manette sur chaque écran, aucun piège
- [ ] Pseudolocalisation +30 %, contraste WCAG 2.2 AA
- [ ] Mouvement réduit (transitions 0 ms)
- [ ] `godot --headless --script tests/run_tests.gd` vert
- [ ] Export release final (pas de debug, pas d'erreur)
- [ ] `README.md` mis à jour

---

## 5. Tests & critères de validation (DoD)

Tests headless à ajouter dans `tests/run_tests.gd` :
- `SettingsManager` : valeurs par défaut, écriture/lecture d'un fichier temporaire.
- `UIRouter` : push/pop, taille de pile, pause/reprise (sans fuite d'écrans).
- Thème : présence des variations clés ; contrôle de contraste des paires principales (≥ 4,5:1 texte, ≥ 3:1 bordures).
- Debug : `Debug.is_available() == OS.is_debug_build()`, toggle de visibilité, calques.
- Instanciation de chaque écran N00–N11 et de chaque modale, avec focus initial effectif.
- Non-régression des tests existants (Level, cache de salles, facing, hitbox, perfect dodge).

DoD :
1. Navigation 100 % clavier/manette sans souris, `[ÉCHAP]` universel.
2. Aucun style en dur dans les écrans : tout passe par le Theme.
3. Debug inactif en release, sans erreur.
4. Suite headless verte, 60 FPS avec overlay complet.
5. Aucune régression sur les tests existants.

---

## 6. Risques maîtrisés

- **Microcopy anglais** : réécriture maquette par maquette, glossaire verrouillé, contexte `tr()` pour les ambiguïtés.
- **Polices** : source Google Fonts officielle + licences ; fallback `Noto Sans`/`SystemFont` ; plan B fourniture manuelle.
- **Garde release** : autoload jamais libéré, `OS.is_debug_build()` avant tout chargement, exclusion à l'export, smoke test release obligatoire.
- **Conflits de touches** : registre de bindings, touches réservées, priorité d'input documentée, persistance explicite des overrides.
- **Ampleur** : 7 phases avec commits et tests intermédiaires, frontière stricte (pas de dialogue ni de refonte HUD), composants et Theme mutualisés.

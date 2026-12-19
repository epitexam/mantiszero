# MantisZero — Plan de jeu et idées

> Hack'n'slash 2D sous **Godot 4.8** (GDScript), **vue de côté**.
> Inspirations principales : **Devil May Cry**, **No More Heroes**, **Bayonetta**.
> Univers : **fantaisie urbaine** à Paris et en région parisienne, France, années 2010-2015.
> Mouvement : parkour + magie légère, kit hybride (base complète + bonus à trouver).
> Statut : pré-production / prototype.
> Dernière mise à jour : 19 décembre 2026.

---

## Sommaire

1. [Vision et cadre](#1-vision-et-cadre)
2. [Inspirations et mécaniques signature](#2-inspirations-et-mécaniques-signature)
3. [Piliers de design](#3-piliers-de-design)
4. [Scope et jalons](#4-scope-et-jalons)
5. [Roadmap du prototype](#5-roadmap-du-prototype)
6. [Catalogue des systèmes](#6-catalogue-des-systèmes)
7. [Mouvement](#7-mouvement)
8. [Architecture technique](#8-architecture-technique)
9. [Système de salles (grille Metroidvania)](#9-système-de-salles-grille-metroidvania)
10. [Game feel : checklist](#10-game-feel--checklist)
11. [Definition of done des fondations](#11-definition-of-done-des-fondations)
12. [Règles d'hygiène / anti-dette](#12-règles-dhygiène--anti-dette)
13. [Backlog d'idées](#13-backlog-didées)
14. [Questions ouvertes](#14-questions-ouvertes)
15. [Références](#15-références)

---

## 1. Vision et cadre

- **Genre** : hack'n'slash 2D (« character action game »), combat au corps à corps rapide, centré sur les combos et la maîtrise.
- **Moteur** : Godot 4.8, GDScript, renderer GL Compatibility (déjà configuré).
- **Nom du projet** : `mantiszero`.
- **Vue** : de côté (sidescroll), gravité classique, saut, juggles et launchers naturels en 2D. Décision verrouillée.
- **Univers** : fantaisie urbaine (« urban fantasy ») à Paris et en région parisienne, France, années 2010-2015. Le Paris réel (métro, toits haussmanniens, catacombes, La Défense, banlieue) sert de décor, avec une couche surnaturelle discrète.
- **Ton** : parkour + magie légère (dash spectral, plateformes fantômes, grappin magique).
- **Mouvement** : kit hybride - base complète dès le départ, bonus optionnels à trouver (voir section 7).
- **Art** : placeholders géométriques au début (`ColorRect`, `TileMapLayer` basique, capsules). La direction artistique vient après la validation du gameplay.

---

## 2. Inspirations et mécaniques signature

| Inspiration | Mécaniques signature à prototyper |
|---|---|
| **Devil May Cry** | Chaînes de combo light/heavy, launcher, juggle aérien, style rank (D→SSS), taunt, switch d'armes, command attacks, orbes rouges |
| **Bayonetta** | Dodge offset, perfect dodge → Witch Time, jauge de magie, wicked weaves / attaques spéciales |
| **No More Heroes** | Finishers / takedowns sur ennemi stun, ranking de combat, boss fights |
| **Castlevania / Super Metroid** | Structure de niveau en salles interconnectées (grille logique) |

---

## 3. Piliers de design

D'après l'analyse du genre, un hack'n'slash se juge sur :

1. **L'attaque** : variété fonctionnelle des coups (couverture, dégâts, potentiel de combo) et des strings.
2. **La défense** : dodge, parry, block, i-frames, cancel windows, et le niveau d'engagement demandé.
3. **Les ennemis** : lisibilité des attaques (telegraph), contrôle d'espace, agressivité, variété des menaces.

Et le ressenti (« control feel ») repose sur :

- **Combo system** : enchaînements rythmés light / heavy / launcher.
- **Crowd control** : gérer plusieurs ennemis à la fois.
- **Défense instantanée** : i-frames, cancel, bonus pour l'esquive précise (Witch Time).

Pour ce projet, un quatrième pilier s'ajoute : **le mouvement** (plateforme précise + traversée métroidvania), détaillé en section 7.

> Principe directeur : **le feel avant le contenu**. Une attaque fun à spammer contre un seul ennemi vaut mieux que dix ennemis sans juice.

---

## 4. Scope et jalons

| Jalon | Contenu | Objectif |
|---|---|---|
| **MVP « feel »** | Mouvement, dodge, 1 attaque → combo 3 coups, input buffer, hitbox/hurtbox, hitstop, dummy ennemi | Prouver que le combat est amusant |
| **Vertical slice** | Launcher + juggle, Witch Time, parry, 2–3 ennemis avec IA, style meter simple, HUD, 1 arène à vagues, 1 mini-boss, écran de rank | Prouver la boucle complète |
| **Jeu complet** | Progression, shop, difficultés, training mode, NG+, plus d'armes/movesets, salles, contenu | Produit fini |

Le vrai risque : sauter directement au jalon 3. Les systèmes de méta-progression n'ont aucune valeur si le combat du jalon 1 n'est pas fun.

---

## 5. Roadmap du prototype

### Étape 0 — Setup projet (≈ 1 h)

- Input map clavier + manette.
- Layers de collision nommés.
- Arborescence de dossiers.
- Autoloads vides (`EventBus`, `Hitstop`).
- Scène `sandbox.tscn` (laboratoire de test).
- Commit git initial.

### Étape 1 — Squelette d'acteur + mouvement de base (≈ 3 h)

- `state.gd` + `state_machine.gd` génériques.
- `player.tscn` : `CharacterBody2D` + placeholder + `StateMachine`.
- États `idle`, `run`, `jump_rise`, `jump_fall` : vue de côté, horizontal + saut.
- Saut à hauteur variable, coyote time, jump buffer, fast fall.
- `MovementData` (Resource) pour tous les paramètres.
- Label de debug de l'état courant.

**Critère** : le perso bouge et saute avec un feel de plateforme correct.

### Étape 2 — Premier hit (≈ 3 h)

- État `attack` + `AnimationPlayer` placeholder.
- Hitbox / hurtbox activées via Call Method Tracks.
- `dummy.tscn` : hurtbox + health + flash + knockback.
- `AttackData` (Resource) vide.

**Critère** : frapper le dummy le fait clignoter et reculer.

### Étape 3 — Feel (≈ 2 h)

- Hitstop, screenshake, son de hit (pitch aléatoire), particules d'impact.

**Critère** : « ça fait mal » même avec des rectangles. Sinon, on ne passe pas à la suite.

### Étape 4 — Buffer + combo (≈ 3 h)

- Input buffer (~0,2 s).
- Combo de 3 coups via `next_attack` + fenêtres de cancel.

**Critère** : 3 coups enchaînés en rythmant ou en martelant, sans sensation de blocage.

### Étape 5 — Défense + ennemi (≈ 4–5 h)

- État `dodge` avec i-frames.
- `grunt.tscn` : FSM chase → windup → attack → stun → dead, avec telegraph lisible.
- État `hurt` du joueur (hitstun + i-frames de récupération).

**Critère** : un vrai duel 1v1 (j'attaque, j'esquive, je punis).

### Étape 6 — Boucle d'arène (≈ 2 h)

- Arène verrouillée, vagues de spawn, écran de victoire.
- HUD minimal (vie, combo counter).

**Critère** : une session de 2 minutes jouable de bout en bout.

### Après le prototype

Witch Time, parry, launcher/juggle, style meter, boss, salles interconnectées, progression, training mode, mouvements déblocables (wall jump, double saut, air dash, grappin).

Total estimé pour des fondations jouables : **≈ 15–20 h**.

---

## 6. Catalogue des systèmes

### A. Combat joueur

| Système | Détail | Priorité |
|---|---|---|
| Mouvement & facing | horizontal + saut (vue de côté), accélération, coyote time, jump buffer | MVP |
| Dash / dodge | i-frames, directionnel, sol et air | MVP |
| Perfect dodge → Witch Time | fenêtre précise → ralenti ennemis + bonus | Slice |
| Parry / block | fenêtre de garde, guard break, riposte | Slice |
| Attaques | light / heavy / launcher, strings, command attacks, air attacks | MVP → Slice |
| Combo graph | chaînage, branches, cancel windows, finishers | MVP |
| Input buffer | ~0,2 s d'anticipation | MVP |
| Hitbox / hurtbox | multi-hit par cible, layers, détection | MVP |
| Hit reactions | flinch, stagger, launch, stun, knockdown, death | Slice |
| Juggle | gravité, hitstun aérien, décroissance | Slice |
| Hitstop & feedback | freeze frames, shake, flash, particules, SFX | MVP |
| Ressource de combat | jauge magie / Devil Trigger / concentration | Slice |
| Style rank | D→SSS, décroissance, reset si touché | Slice |
| Taunt | gagne du style (très DMC) | Complet |
| Switch d'armes | movesets multiples | Complet |
| Grab / finisher | takedown sur ennemi stun (très NMH) | Complet |

### B. Ennemis & IA

- Archétypes : mob de base, brute, distance, bouclier, volant.
- Telegraph / anticipation lisible pour chaque attaque.
- IA par état : idle → aggro → chase → attack → stun → dead.
- Gestion de groupe : max N attaques simultanées, distribution d'aggro.
- Vagues & spawn : arènes verrouillées, composition évolutive.
- Boss : patterns par phases, fenêtres d'invulnérabilité, enrage.
- Élite / affixes pour le endgame.

### C. Méta-jeu & boucle

- Santé, dégâts, mort, respawn, checkpoints.
- Flow de niveau : couloirs + arènes + portes, secret missions éventuelles.
- Écran de classement par combat (style, temps, dégâts subis) → médaille.
- Progression : nouveaux moves, armes, HP max.
- Économie : orbes/halos + shop.
- Difficultés multiples + remix d'ennemis.
- Mode entraînement (training dummy avec stats de frames) — indispensable au genre.
- NG+ / boss rush / défis.

### D. Infrastructure de production

- HUD (barres, combo counter, rank meter, indicateur de cible).
- Camera 2D (suivi, look-ahead, limites, shake).
- Menus : pause, options, remap, audio, vidéo.
- Save/load, support manette, accessibilité, localisation, achievements, crédits, tutoriel.
- Audio : bus mixer, musique dynamique liée au rank.

---

## 7. Mouvement

### 7.1 Philosophie

Trois couches, dans cet ordre de priorité :

1. **Noyau plateforme** : le feel de base (course, saut, dash) doit être bon avant tout le reste.
2. **Mouvement lié au combat** : jump cancel, dash cancel, dodge offset, juggle.
3. **Traversée** : exploration et découverte de Paris.

Décisions verrouillées :

- **Vue de côté** (sidescroll), gravité classique.
- **Kit hybride** : base complète dès le départ + bonus optionnels à trouver.
- **Parkour + magie légère** : mouvements crédibles, touches surnaturelles discrètes.
- **Échelle de référence** : perso 28×64 px, zoom caméra 1,35 (zone visible ~948×533), look-ahead caméra ~56 px.

### 7.2 Kit de base (dès le départ)

| Move | Input | Rôle |
|---|---|---|
| Course | Stick / A-D | déplacement principal |
| Saut variable | Saut (maintenu = plus haut) | plateforme |
| Dash spectral | Dash | mobilité + i-frames courtes (afterimage, particules) |
| Wall jump | Saut contre un mur | remonter entre deux façades |
| Slide | Bas + dash au sol | passages bas (catacombes, bouches de métro) |
| Drop-through | Bas + saut | traverser les plateformes en un sens |
| Fast fall | Bas en l'air | précision |

### 7.3 Bonus optionnels (hybride)

Ils ouvrent des salles secrètes, raccourcis et collectibles, jamais le chemin principal.

| Move | Effet |
|---|---|
| Double saut | une plateforme fantôme apparaît sous les pieds |
| Air dash | un dash supplémentaire en l'air |
| Grappin / chaîne magique | accrochage à des points dédiés (antennes, lampadaires) |
| Wall cling / wall run | accrochage prolongé aux murs (flavor mante de `mantiszero`) |

Règle de level design : **chaque sortie du chemin principal est atteignable avec le kit de base.**

### 7.4 États de la StateMachine

`Idle, Run, Land, JumpRise, JumpFall, DoubleJump, DashGround, AirDash, DodgeGround, WallSlide, WallJump, Slide, Ladder, Hurt`

Les états de combat (`Attack`, `Launcher`, `AirAttack`…) partagent le même FSM et peuvent transitionner vers `AirDash` / `JumpRise` selon les fenêtres de cancel.

Les états `DoubleJump`, `AirDash`, `Grapple`, `WallCling` ne s'activent que si le flag correspondant de `MovementAbilities` est débloqué.

### 7.5 Paramètres (MovementData, en Resource)

Valeurs de départ indicatives pour un perso de 64 px de haut (zoom caméra 1,5), à tuner manette en main :

| Paramètre | Départ | Note |
|---|---|---|
| `max_speed` | 280 px/s | course |
| `acceleration` / `friction` | 1800 / 2200 px/s² | réactivité |
| `jump_velocity` | −700 px/s | ≈ 153 px de hauteur |
| `gravity_rise` / `gravity_fall` | 1600 / 2000 px/s² | chute plus lourde que la montée |
| `max_fall_speed` | 900 px/s | |
| `jump_cut_factor` | 0,5 | saut court |
| `coyote_time` / `jump_buffer` | 0,10 / 0,15 s | |
| `air_control` | 0,65 | |
| `dash_speed` / `dash_duration` | 600 px/s / 0,12 s | ≈ 72 px |
| `dash_iframes` / `dash_cooldown` | 0,12 / 0,35 s | |
| `fast_fall_multiplier` | 1,5 | |
| `wall_slide_speed` | 120 px/s | |
| `air_jumps` | 0 puis 1 | déblocable |

### 7.6 Intégration au combat

- **Jump cancel** : une attaque aérienne se cancel en saut (si saut aérien restant).
- **Dash cancel** : la recovery de certaines attaques se cancel en dash.
- Launcher → juggle : le mouvement vertical devient un outil de combo.
- **Dodge offset** : attaquer pendant l'esquive continue le combo.
- Les attaques ennemies forcent à alterner saut / dash / esquive (balayage bas à sauter, projectile à esquiver…).

### 7.7 Notes d'implémentation Godot

- `CharacterBody2D` + `move_and_slide()` dans le `physics_update` de l'état ; `up_direction = Vector2.UP`, `floor_snap_length ≈ 8`.
- Vitesse horizontale (accélération) et verticale (gravité) gérées séparément.
- Plateformes en un sens : `one_way_collision`, drop-through en désactivant la collision quelques frames.
- Plateformes mobiles : `AnimatableBody2D` (il transporte le joueur), pas `StaticBody2D`.
- Interpolation physique activée contre le tremblement.
- Debug overlay (F3) : vitesse, état, sauts restants, coyote/buffer restants.

### 7.8 Paris en vue de côté

| Lieu | Verbe de mouvement |
|---|---|
| Toits haussmanniens (zinc, cheminées) | course sur toits, wall jump entre bâtiments, plateformes en un sens |
| Métro (rames, quais, ligne 6 aérienne) | plateformes mobiles, timing, passages étroits |
| Catacombes / égouts | couloirs bas → slide, espaces confinés, noir |
| Quais de Seine, péniches | plateformes flottantes, eau = hazard |
| La Défense, tours de verre | verticalité, ascenseurs, air dash |
| Banlieue années 2010 (tours, cages d'escalier) | escaliers, toits de HLM, grappin sur antennes |

Ambiance 2010-2015 : le Paris contemporain de l'époque (métro, RER, Vélib', premiers smartphones) recouvert d'une couche surnaturelle discrète — « Paris sous Paris ».

### 7.9 Ordre de développement

1. Run + saut variable + coyote + buffer (le feel de base).
2. Dash sol + i-frames.
3. Jump cancel / dash cancel sur les attaques existantes.
4. Wall slide + wall jump.
5. Double saut + air dash.
6. Slide, grappin, plateformes mobiles.

### 7.10 Facing & auto-facing

État implémenté :

- Composant `Facing` réutilisable (joueur, grunt) : `direction` (±1), verrou, `face_input`, `face_toward`, `face_away_from`, `face_nearest`.
- Mirroring uniquement sur `VisualPivot` et `HitboxPivot` (`scale.x`), jamais sur le corps physique.
- Règles : input de marche → facing (sauf verrou) ; dash → fixe le facing ; dodge → ne le change jamais ; wall slide → vers le mur ; wall jump → opposé ; attaque → verrouille le facing, avec auto-face vers l'ennemi le plus proche si aucun input (priorité input > ennemi > courant).

Reste à faire :

- **Facing d'arrivée de salle** : le LevelManager devra orienter le joueur vers l'intérieur à chaque chargement (opposé du côté d'arrivée).
- **Lock-on** : maintenir `facing.face_toward(cible)` pendant le verrouillage, avec profil caméra dédié.
- **Command moves directionnels** : quand le système d'attaques le permettra, ils pourront forcer le facing malgré le verrou.
- **Nuance dodge/input à confirmer** : un input directionnel peut retourner le perso juste avant l'esquive (pas pendant) ; verrouiller le facing pendant le buffer du dodge si on veut une esquive arrière stricte.

---

## 8. Architecture technique

### 8.1 Patterns utiles

| Pattern | Où | Pourquoi |
|---|---|---|
| Composition de nœuds (component) | Player, ennemis, boss | Réutiliser `Hurtbox`, `Health`, `Flash` partout |
| Finite State Machine (FSM) | Joueur, ennemis, boss, flow du jeu | Un FSM par acteur + un FSM séparé pour le jeu (menu → mission → pause → results) |
| Data-driven (Custom Resources) | `AttackData`, `EnemyData`, `WaveData` | Tuner sans coder, tout dans l'inspecteur |
| Hierarchical State Machine (HSM) | Plus tard si besoin | Quand `Attack` aura des sous-états startup/active/recovery |
| Signals (observer) | Hurtbox, Health, StyleMeter | Découplage entre composants |
| EventBus (autoload) | HUD, audio, score, caméra | Un seul bus global, pas dix autoloads |
| Mediator : `CombatResolver` | Résolution des coups | Dégâts, knockback, hitstop, style, combo counter au même endroit |
| Command pattern | Inputs → commandes bufferisées | Remap, replay, IA qui émet les mêmes commandes que le joueur |
| AnimationTree StateMachine | Locomotion | La logique ne dépend pas de l'animation |
| Blackboard | IA ennemis/boss | Données partagées (cible, cooldowns, dernière position vue) |
| Behavior Tree / Utility AI | Boss complexes, plus tard | À ignorer tant que le besoin n'existe pas |
| Object pooling | Particules, chiffres de dégâts, projectiles | Les hack'n'slash génèrent beaucoup d'objets courts |
| Mediator / service léger | Autoloads | Peu d'autoloads : `EventBus`, `GameDirector`, `AudioManager`, `SaveManager`, `Hitstop` |

Principe d'or sur l'animation : **la logique ne dépend pas de l'animation**. L'animation suit l'état ; seules les Call Method Tracks déclenchent les événements de frames (hitbox on/off).

### 8.2 ECS : non

- L'ECS pur brille avec des milliers d'entités hétérogènes ; ce n'est pas le besoin d'un hack'n'slash solo.
- Godot n'a pas d'ECS natif ; les addons combattent le scene tree.
- On utilise l'*entity-component* à la Godot : chaque nœud enfant est un composant (`Health`, `Hurtbox`, `Hitbox`, `InputBuffer`, `StateMachine`…).
- Si un sous-système a besoin d'optimisation data-oriented un jour, il sera isolé, pas généralisé.

### 8.3 Arborescence du projet

```
res://
├── assets/
│   ├── sprites/       # player/, enemies/, fx/
│   ├── audio/         # sfx/, music/
│   └── fonts/
├── data/
│   ├── attacks/       # attack_1.tres, attack_2.tres...
│   ├── enemies/
│   └── rooms/
├── scenes/
│   ├── player/        # player.tscn + states/
│   ├── enemies/       # dummy.tscn, grunt.tscn
│   ├── combat/        # hitbox.tscn, hurtbox.tscn
│   ├── levels/        # sandbox.tscn, arena.tscn, level.tscn
│   ├── rooms/         # room_00.tscn, room_10.tscn...
│   └── ui/            # hud.tscn, debug_overlay.tscn
└── scripts/
    ├── autoload/      # event_bus.gd, hitstop.gd
    ├── player/
    ├── enemies/
    ├── combat/        # hitbox.gd, hurtbox.gd, combat_resolver.gd
    ├── state_machine/ # state.gd, state_machine.gd
    ├── levels/        # level_manager.gd, room.gd, room_exit.gd
    └── data/          # attack_data.gd, room_data.gd
```

Conventions : fichiers `snake_case`, classes `PascalCase` (`class_name Hitbox`), scènes en minuscules, Resources suffixées `_data`.

### 8.4 Input map

| Action | Clavier | Manette |
|---|---|---|
| `move_left` | A, ← | Stick gauche (axe 0, −) |
| `move_right` | D, → | Stick gauche (axe 0, +) |
| `attack` | J, clic gauche | X / Carré (bouton 2) |
| `heavy` | K | Y / Triangle (bouton 3) |
| `dodge` | Shift, L | B / Rond (bouton 1) |
| `jump` | Espace | A / Croix (bouton 0) |
| `pause` | Échap | Start |
| `debug_toggle` | F3 | — |

Deadzone manette : 0,25. `move_up/down` en réserve (lock-on, échelles) en vue de côté.

### 8.5 Layers de collision (2D Physics)

| # | Nom | Layer de… | Mask (regarde) |
|---|---|---|---|
| 1 | `world` | décor, sol | — |
| 2 | `player_body` | corps joueur | 1 |
| 3 | `enemy_body` | corps ennemis | 1 |
| 4 | `player_hurtbox` | hurtbox joueur | 7 |
| 5 | `player_hitbox` | hitbox joueur | 6 |
| 6 | `enemy_hurtbox` | hurtbox ennemis | 5 |
| 7 | `enemy_hitbox` | hitbox ennemis | 4 |

Corps physiques : collision avec le monde uniquement. Hitbox/hurtbox : `Area2D` entre elles. Joueur et ennemis ne se bloquent pas entre eux au début.

### 8.6 Autoloads

1. `EventBus` — signaux transverses (`combo_changed`, `style_rank_changed`, `enemy_died`…).
2. `Hitstop` — gel bref du temps sur impact.

Règle : n'ajouter `AudioManager`, `GameDirector`, `SaveManager` que quand un deuxième script en a besoin. Pas de god-autoload.

### 8.7 State machine (principe)

- `State` : nœud avec `enter()`, `exit()`, `update(delta)`, `physics_update(delta)`.
- `StateMachine` : nœud qui possède la liste des états enfants, l'état courant, et `transition_to(nom, msg)`.
- Un acteur = un FSM. Réutilisable pour le joueur, les ennemis, les boss, et séparément pour le flow du jeu (menu → mission → pause → results).

### 8.8 Combat : hitbox / hurtbox / resolver (principe)

- `Hitbox` (`Area2D`) : porte une `AttackData`, garde une liste des cibles déjà touchées par swing (anti double-hit).
- `Hurtbox` (`Area2D`) : émet un signal quand touchée.
- `CombatResolver` : applique le hit (dégâts, knockback, hitstop, points de style, combo counter) à partir d'un `HitResult`. C'est la source de vérité unique.

### 8.9 Debug & outillage

- Overlay F3 : hitboxes visibles, état courant, FPS, valeurs des jauges.
- Frame data affichée sur le dummy (mode training plus tard).
- Pause propre via `process_mode` (`PAUSABLE` / `WHEN_PAUSED` / `ALWAYS`), pas `get_tree().paused` partout.

---

## 9. Système de salles (grille Metroidvania)

### 9.1 Principe

- **Une seule salle chargée à la fois**, à l'origine `(0, 0)` : la grille `Vector2i` est purement logique.
- La carte est un `Dictionary` : `Vector2i(x, y)` → `PackedScene` de salle. Une case absente = un trou ; les contours du niveau sont irréguliers.
- **Le joueur et le LevelManager sont persistants** ; les salles sont jetables (`queue_free`).
- Chaque salle est autonome : géométrie, collisions, entrées (Marker2D), sorties (Area2D), bornes caméra.

### 9.2 Structure des scènes

**Level (persistante)**

```
Level (Node2D)                          [level_manager.gd]
├── RoomContainer (Node2D)
├── Player (instance player.tscn)       # persistant, groupe "player"
└── UI (CanvasLayer)
    ├── FadeRect (ColorRect)            # noir, alpha 0, mouse_filter = Ignore
    └── DebugLabel (Label)
```

**Room (template, dupliquée par salle)**

```
Room (Node2D)                           [room.gd]
│   camera_bounds = Rect2(0, 0, 1280, 720)
├── Background (ColorRect)
├── Geometry (StaticBody2D)             # layer 1 : world
│   ├── Floor (CollisionShape2D)
│   ├── WallLeft (CollisionShape2D)
│   └── ...
├── Visuals (Node2D)                    # ColorRects alignés sur les collisions
├── Entries (Node2D)
│   ├── Entry_Left (Marker2D)           # ~48 px à l'intérieur
│   ├── Entry_Right (Marker2D)
│   ├── Entry_Top (Marker2D)
│   └── Entry_Bottom (Marker2D)
├── Start (Marker2D)                   # optionnel : spawn initial du niveau
└── Exits (Node2D)
    ├── Exit_Left (Area2D)              [room_exit.gd] direction = LEFT
    │   └── CollisionShape2D            # mask = player_body (layer 2)
    ├── Exit_Right (Area2D)
    ├── Exit_Top (Area2D)
    └── Exit_Bottom (Area2D)
```

### 9.3 Flux de transition

```
joueur touche Exit_Right de la salle (0,0)
        │ exit_requested(RIGHT)
        ▼
LevelManager : cible = (0,0) + (1,0) = (1,0)
        ▼
fade out → free salle → instancie rooms[(1,0)]
    → joueur placé sur Entry_Left (côté opposé à la sortie)
    → limites caméra de la nouvelle salle → fade in
```

Responsabilités :

- `RoomExit` : détecte le corps du joueur (groupe `player`), émet la direction.
- `Room` : relaie les sorties, expose les Marker2D d'entrée et les bornes caméra.
- `LevelManager` : carte `Dictionary`, cellule courante, chargement/déchargement, téléportation, fade, verrouillage du joueur pendant la transition.

### 9.4 Règles et pièges

1. Les Marker2D d'entrée sont à ≥ 48 px à l'intérieur, jamais dans une zone de sortie (sinon boucle de transition).
2. Une sortie sans voisin = un trou : mettre un mur dans la géométrie, ou ne créer l'Exit que là où un voisin existe.
3. Garder un flag `_transitioning` actif jusqu'à la fin du fade in contre les doubles déclenchements.
4. `queue_free()` différé pour que l'ancienne salle reste valide jusqu'à la fin de la frame.
5. `reset_smoothing()` sur la caméra après téléportation.
6. Le joueur doit être dans le groupe `player`, et l'Exit doit masquer `player_body`.
7. Orienter le joueur vers l'intérieur de la salle à l'arrivée (champ `facing`).
8. En vue de côté, les entrées/sorties hautes et basses servent aux escaliers, trous et passages verticaux.

### 9.5 Évolutions

- Chargement threadé (`ResourceLoader.load_threaded_request`) quand les salles grossiront.
- Salles sur plusieurs cellules : plusieurs clés pointent vers la même scène (offset d'apparition à gérer).
- `RoomData` (Resource) par salle : musique, ennemis à spawn, nom, etc.
- Sauvegarde : persister la cellule courante et le côté d'arrivée.
- Carte/minimap générée depuis le Dictionary.
- Portes, clés et abilities à la Metroidvania (double saut, dash aérien…).

---

## 10. Game feel : checklist

- [ ] Hitstop 40–80 ms sur impact.
- [ ] Screenshake court (0,1–0,2 s), intensity par attaque.
- [ ] Flash blanc de l'ennemi (2 frames).
- [ ] Knockback + squash sur impact.
- [ ] Particules d'impact + slash sprite.
- [ ] Son de hit avec pitch aléatoire (±10 %).
- [ ] Chiffres de dégâts (optionnel, plus tard).
- [ ] Input buffer ~0,2 s.
- [ ] Cancel windows généreuses au début, resserrées au tuning.
- [ ] Animation de windup lisible pour TOUTES les attaques ennemies.

---

## 11. Definition of done des fondations

Les fondations sont saines quand :

1. Un nouvel ennemi se crée en dupliquant une scène + une Resource, sans toucher au code du joueur.
2. Une nouvelle attaque s'ajoute en créant un `.tres`, sans coder.
3. Chaque mécanique est testable isolément dans sa propre scène.
4. 10 ennemis à l'écran tournent à 60 FPS.
5. Manette en main, c'est déjà amusant avec des rectangles colorés.

---

## 12. Règles d'hygiène / anti-dette

- Une responsabilité par script ; les composants (`Health`, `Flash`) ne connaissent pas le jeu autour d'eux.
- Les valeurs (dégâts, timings) vont dans des Resources, jamais en dur.
- Le debug arrive dès l'étape 2 : hitbox visibles, état affiché, jauges.
- Pas d'abstraction avant le deuxième usage réel : pas d'ECS, pas de HSM, pas de behavior tree tant que le besoin n'existe pas.
- Une scène de test par système.
- Commit à chaque étape validée ; jouer à la manette à chaque étape.
- Jamais de méta-progression avant que le duel 1v1 soit fun.
- Peu d'autoloads.
- Séparer logique et animation.

---

## 13. Backlog d'idées

### Combat
- Dodge offset (continuer un combo après l'esquive).
- Witch Time sur perfect dodge (ralenti ennemis).
- Parry → stagger → riposte.
- Launcher + juggle aérien avec decay.
- Style rank D→SSS avec décroissance et reset si touché.
- Taunt pour gagner du style.
- Switch d'armes (épée / poings / arme à distance).
- Command attacks (demi-cercle ou bouton + direction).
- Finisher / takedown sur ennemi stun (façon NMH).
- Attaques chargées.
- Ennemis « armored » (super armor) et « shielded ».

### Ennemis & boss
- Grunt : attaque simple telegraphed.
- Ranged : contrôle de l'espace par projectiles.
- Brute : super armor, attaque lente mais lourde.
- Volant : menace verticale.
- Mini-boss à 2 phases.
- Boss final multi-phases avec invulnérabilité entre phases.

### Méta
- Écran de classement de fin de mission (style / temps / dégâts).
- Shop avec orbes.
- Oubliettes / secret missions.
- Training mode avec frame data.
- Difficultés : Normal / Hard / « Must Die ».
- NG+ et boss rush.
- Musique dynamique qui monte avec le rank.

### Level design
- Salles interconnectées en grille (Castlevania/Metroid).
- Salles secrètes avec récompense.
- Gates d'abilities à la Metroidvania.
- Minimap générée depuis le Dictionary des salles.
- Décors parisiens : toits haussmanniens, métro, catacombes, quais de Seine, La Défense.

### Mouvement
- Wall cling / wall run (flavor mante).
- Grind sur rames de métro ou rails.
- Plateformes fantômes temporaires.
- Dash spectral avec afterimage.
- Grappin magique sur points d'accroche.
- Slide sous obstacles.

### Présentation
- HUD : vie, jauge de magie, combo counter, rank meter.
- Écran titre, menus, remap, options audio/vidéo.
- Localisation (FR/EN au minimum).

---

## 14. Questions ouvertes

- **Direction artistique** : pixel art, HD 2D, vectoriel simple, monochrome coloré ?
- **Personnage / histoire** : qui est MantisZero dans ce Paris fantastique ? (mantis + cyberpunk ? zéro = début d'une série ?)
- **Taille des salles** : 1280×720 par cellule, ou plus grandes ?
- **Armes** : une seule arme au début, ou un moveset unique sans switch ?
- **Difficulté cible** : accessible ou exigeant (style DMC / Bayonetta) ?
- **Durée cible** : prototype court, jeu complet de 30 min, 2 h… ?

---

## 15. Références

- Ludolib, *Hack & Slash* (genre, piliers du « character action ») : https://ludolib.net/en/Game-Design--and--Art/Game-Genres/Hack--and--Slash
- CritPoints, *Comparing Stylish Action Games* (attack / enemy / defense design) : https://critpoints.net/2017/09/01/comparing-stylish-action-games/
- Summer Engine, template *Hack and Slash* (systèmes du genre) : https://summerengine.com/templates/action-fighting/hack-and-slash/hack-and-slash.md
- Documentation Godot 4 : https://docs.godotengine.org

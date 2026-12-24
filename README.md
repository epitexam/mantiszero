# MantisZero

Hack'n'slash 2D en développement, sous **Godot 4.8** (GDScript), vue de côté.

**Univers** : fantaisie urbaine à Paris et en région parisienne, années 2010-2015.
**Inspirations** : Devil May Cry, No More Heroes, Bayonetta, Castlevania / Super Metroid.
**Mouvement** : parkour + magie légère, kit hybride (base complète, bonus à trouver).

## Lancer le jeu

Ouvrir le projet dans Godot 4.8 et lancer la scène principale (écran titre `N00`), ou :

```
godot
```

Pour tester directement le gameplay sans passer par le menu :

```
godot res://scenes/levels/level.tscn
```

`scenes/levels/sandbox.tscn` est la scène de test (parcours de mouvement, dummy, grunt) : à lancer avec F6.
`scenes/ui/ui_lab.tscn` prévisualise les composants d'interface.

## Campagne et reprise

Le premier déploiement réussi et chaque entrée dans une nouvelle salle enregistrent la campagne dans `user://save.json`. Annuler la sélection de secteur laisse la partie intacte. Le jeu vérifie le nouveau fichier avant de remplacer le précédent et conserve une copie `.bak`. **Continuer** essaie cette copie si la sauvegarde principale est illisible ou si sa destination est invalide. Les sauvegardes de version 1 restent lisibles.

- **Réessayer** restaure la salle, le côté d’arrivée, les PV, les ennemis vaincus et les statistiques au dernier point de reprise. Les actions effectuées depuis cette entrée sont annulées.
- **Rejouer le secteur** réinitialise ses drapeaux et ses statistiques. Le portail de fin du premier secteur ouvre le bilan en campagne. Échap et B ramènent au titre depuis un bilan ou une défaite.
- Le chronomètre mesure le temps de jeu actif. Les transitions, la pause et le hitstop sont exclus. Le ralenti ne modifie pas la durée réelle comptabilisée.
- Lancer directement une scène depuis l’éditeur ne crée pas de sauvegarde de campagne au démarrage. F5 et F9 utilisent leur propre fichier de debug.

## Tests

Depuis un clone vierge, importer le projet puis vérifier les types et exécuter la suite principale sans ouvrir de fenêtre.

```sh
godot --headless --import
godot --headless --script tests/check_types.gd
godot --headless --script tests/run_tests.gd
```

[Le contrôle de typage](tests/check_types.gd) vérifie que les neuf catégories définies dans `project.godot` restent au niveau erreur. Il compile tous les scripts GDScript du projet, y compris les outils et les tests. L’inférence statique avec `:=` reste autorisée quand le type est déterminé à la compilation.

La suite principale couvre le gameplay, les paramètres, la navigation, la pause, le contraste WCAG, les panneaux de debug et le focus des écrans N00 à N11. Pour ajouter des cas, modifier les suites dans `tests/suites/`. Les lanceurs dans `tests/` attendent que Godot ait enregistré les autoloads avant de charger ces suites.

Pour contrôler une copie sans cache sous Linux, lancer `tests/check_project.sh` depuis un dépôt Git. Le script utilise un profil temporaire, vérifie le typage, le démarrage, la reprise de chaque salle dans un nouveau processus, les menus, les commandes, les six cadences de combat et les deux paquets Linux. Il échoue en cas d’erreur moteur, de délai dépassé ou de marqueur de succès manquant. La variable `GODOT` permet de choisir le binaire 4.8.

Le profil **Linux** cible la production. Choisir **Linux Debug** et activer l’export avec débogage pour embarquer les panneaux. Les deux profils excluent les tests et les outils d’édition.

Pour mesurer le coût CPU du guide au repos, en mouvement et au ralenti, lancer après import la commande suivante.

```bash
godot --headless --fixed-fps 60 --script tests/benchmark_guide.gd
```

Les [résultats de l’audit et des sept phases](docs/audit_godot_4_8.md) précisent les conditions de mesure.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Courir | A/D ou ←/→ | Stick gauche |
| Sauter | Espace | A / Croix |
| Attaque légère | J | X / Carré |
| Attaque lourde | K | Y / Triangle |
| Garde et parade | F | LB / L1 |
| Dash / air dash | L ou Shift | RB |
| Esquive | Ctrl | B / Rond |
| S'accroupir / ramper | Bas | Stick bas |
| Pause | Échap | Start |
| Panneau debug | F3 | - |

[Guide des combos, parades, exécutions et hitbox](docs/combat.md)

### Esquive et riposte

Au sol, appuyer sur **Ctrl** ou **B / Rond** pour reculer sans se retourner. Une direction horizontale au moment de l’appui choisit le côté, même si la commande attend la fin d’un hitstop. Le dash reste dédié au déplacement.

| Temps depuis le départ de l’esquive | Effet |
|---|---|
| 0 à 83 ms | Le premier contact déclenche le ralenti et ouvre une riposte unique. |
| 83 à 150 ms | Protection ordinaire, sans bonus. |
| 150 à 250 ms | Fin du freinage au neutre, sortie en course ou en garde au sol. |
| 320 ms | Nouvelle esquive disponible (480 ms si fatigue). |

- Appuyer sur attaque pendant l’impulsion pour enchaîner dès 100 ms. Saut et dash au sol deviennent aussi disponibles à ce moment.
- Maintenir une direction pour repartir en course, ou inverser après l’impulsion pour freiner et revenir. Maintenir la garde pour la reprendre sans parade automatique. Une nouvelle pression de garde pendant l’esquive peut déclencher une parade.
- **Traversée**. Passer derrière un adversaire puis attaquer dans les 250 ms pour le viser même si la direction reste maintenue.
- **Esquive aérienne**. Même commande, une charge par passage en l’air. Se poser pour la récupérer.
- **Fatigue**. À partir de trois esquives espacées de moins de 650 ms chacune, la recharge augmente de 160 ms. Une esquive parfaite annule cette pénalité.
- **Esquive parfaite**. Pendant 450 ms, la carte du joueur affiche RIPOSTE et la touche d’attaque. La riposte permet de sortir immédiatement de l’esquive, vise l’ennemi proche, inflige 18 dégâts et reprend au coup suivant de la chaîne conservée, ou au deuxième coup par défaut.
- **Conservation du combo**. Après sa première frame active, annuler le premier ou deuxième coup par une esquive ordinaire permet de reprendre au coup suivant pendant le mouvement et jusqu’à 150 ms après sa fin. Les esquives successives ne prolongent pas indéfiniment cette fenêtre.
- Les coups avec étourdissement interrompent la préparation ou la frappe du Grunt. Sa phase devient `STAGGER` pendant la durée définie par le coup.

Les réglages se trouvent dans `MovementData` et `data/attacks/riposte.tres`. N08 affiche les temps restants de recharge, de riposte et d’invulnérabilité.

### Panneau de debug (N08, build debug uniquement)

| Touche | Effet |
|---|---|
| F3 | Afficher / masquer |
| Maj + F3 | Vue combat avec les panneaux au-dessus des personnages |
| F11 / F10 | Mode complet / compact · section suivante |
| F1 / F2 / F4 / F12 | Calques boîtes / barres des personnages / vitesses / guide d’esquive |
| F5 / F9 | Sauvegarde et chargement de salle dans `user://debug_quick.json` |
| 1–7 | Profils caméra |
| F6 / F8 | Gel du jeu / rouvrir et replacer tous les panneaux |
| Glisser le titre / × | Déplacer un panneau / le fermer |
| Ctrl + F12 | Exporter un rapport JSON local |
| Insert | En pause F6, simuler un tick physique puis revenir en pause |
| Page précédente / suivante | Suspendre puis consulter un tick plus ancien / plus récent |
| Fin | Revenir au dernier tick sans reprendre le jeu |

**Pause du jeu.** Le menu de pause masque immédiatement le HUD et les panneaux de debug, y compris dans les paramètres. F3 reste inactif pendant cette pause. À la reprise, les panneaux retrouvent leur disposition et la trace de combat est conservée. Pour étudier une frappe avec les panneaux visibles, utiliser F6.

**Travailler le perfect dodge.** Ouvrir la vue combat avec **Maj + F3**. Le curseur blanc parcourt la préparation en jaune, les frappes actives en orange et la récupération en gris. Au-dessus du Grunt, le trait vert indique la fenêtre parfaite. `PERFECT DANS 08 F` annonce son ouverture dans huit ticks physiques. Quand le bandeau vert affiche **[CTRL] DODGE !**, appuyer sur la touche indiquée ou sur le bouton de la manette. `T-03` signifie que la première frappe est prévue dans trois ticks. La prévision suit le mouvement du joueur et du Grunt, le décor et le ralenti. `EN APPROCHE` signifie que la trajectoire actuelle mène au contact, mais qu’un appui immédiat ne donnerait pas de perfect. Attendre le bandeau vert.

**Attaques à plusieurs impacts.** Les traits blancs repèrent les contacts prévus si la direction est maintenue. `SÉRIE ×2` signale deux contacts à venir. Une vague manquée laisse le guide actif pour la suivante. Chaque groupe déjà résolu disparaît du décompte, même si sa hitbox reste visible.

**En groupe**, suivre le seul bandeau vert. Si deux coups sont prévus au même tick, le panneau principal affiche `2 IMPACTS` et le second affiche `SIMULTANÉ`. Un seul appui suffit, avec une seule récompense. `FRAPPE SUIVANTE` signale un coup décalé dont la prévision sera recalculée après le premier contact. Voir [l’audit du guide](docs/audit_indicateurs.md).

**F2** masque les panneaux. **F4** trace les vecteurs de vitesse indépendamment des panneaux. **F12** retire uniquement le guide. **F6** puis **Insert** permet d’avancer tick par tick. **F11** revient à la télémétrie et **F3** ferme le debug. En jeu normal, les deux traits du losange se remplissent avant l’impact. Le passage au rouge signale le danger, avant l’ouverture de la fenêtre parfaite.

**Inspecter un coup.** Ouvrir N08 avant le duel. La section 09 conserve les 120 derniers ticks physiques joués (2 s à 60 Hz). Cliquer sur la frise pour suspendre et lire un instantané. Le haut cyan indique les entrées et consommations, le bas jaune les contacts. Une barre courte indique uniquement des doublons.

- `INPUT +/-` montre les pressions et relâchements, `HELD` les commandes maintenues, `BUFFER` les entrées en attente et `CONSUMED` celles utilisées par les états.
- `ATTACK` indique la frame de l’attaque et ses groupes actifs. `NEAREST` décrit l’ennemi le plus proche. `CONTACT` identifie les deux combattants, le groupe, les dégâts effectifs ou le motif du rejet (`PERFECT`, `I-FRAMES`, `DUPLICATE`).
- La consultation ne rembobine pas le monde. Insert repart de l’état réel. Maintenir une commande jusqu’au pas pour la tester. Pendant un arrêt sur impact, plusieurs pas peuvent être nécessaires avant que le personnage bouge.
- F6 reprend le jeu. F3 ferme le panneau et efface la trace. Les numéros # sont ceux de Godot et peuvent sauter pendant la pause.

**Gel à l’impact.** La section 09 indique `HITSTOP` pendant le gel. Le joueur, les ennemis et leurs attaques restent figés. Les commandes de saut, attaque, dash et esquive restent en mémoire sans perdre de temps de validité. Elles sont disponibles à la reprise selon les règles de l’état courant. Dans le rapport JSON, `hitstop` indique le gel indépendamment de `scale`, qui conserve la vitesse du moteur pendant le ralenti.

**Après la mort ou la victoire**, le HUD et N08 disparaissent. Si N08 enregistrait, F3 permet de relire la trace jusqu’au retour au menu ou au redémarrage, sans reprendre la partie.

**Diagnostiquer l’interface et les performances.** La section 10 indique la scène, la pile des menus, la fenêtre modale, la source de la pause, le focus, le contrôle survolé, le périphérique, la langue et la dernière action. La section 01 affiche les intervalles réels entre images sur dix secondes, leur 95ᵉ percentile et le pic. La ligne de référence correspond à 60 images/s.

**Exporter.** Ouvrir F3 avant de reproduire le problème pour enregistrer les historiques. Ctrl + F12 ou le bouton EXPORT JSON écrit les données disponibles dans `user://diagnostic_*.json`. Dans Godot, ouvrir le dossier des données utilisateur depuis le menu Projet. Le rapport reste local.

## Structure

```
assets/     polices, icônes, fonds d'interface
audio/      bus audio (Master / Music / SFX / UI)
data/       Resources (attaques, mouvement, caméra, salles, catalogue de niveaux)
docs/       plan de jeu et plan UI/debug
scenes/     scènes Godot (player, enemies, levels, ui)
scripts/    GDScript (player, combat, enemies, state_machine, components, ui, autoload...)
tests/      tests headless
theme/      Theme global et générateur
```

## Interface

- Menus N00–N11 gérés par l'autoload `UIRouter` (pile de navigation, pause,
  modales, toasts, écran de chargement).
- Panneau de debug N08 isolé dans l'autoload `Debug`, inerte hors build de
  debug (`OS.is_debug_build()`).
- Les textes localisés passent par `tr()` et le catalogue français et anglais `localization/ui.csv`.
- Style centralisé dans `theme/mantiszero_theme.tres` (néo-brutalisme
  monochrome, angles droits, filets 1 px, inversion encre/craie au focus).
  Godot ouvre `theme/bootstrap.tres` avant d’importer les polices. Au démarrage,
  `UIRouter` fusionne le thème complet dans ce thème global pour tous les menus et le HUD.
  Dans la vue 2D, l’extension `addons/mantis_theme` applique ce même thème à l’ouverture de la première scène.

## Conventions

- GDScript typé quand c'est raisonnable, tabs, `snake_case` pour les fichiers/fonctions, `PascalCase` pour les `class_name`.
- Logique découplée de la présentation : les corps physiques ne sont jamais mirrorés, seuls les pivots visuel/hitbox le sont.
- Signal Up, Call Down : les écrans émettent des actions, l'UIRouter décide de la navigation.
- Le plan détaillé du jeu vit dans [`docs/plan.md`](docs/plan.md), le plan UI/debug dans [`docs/ui_menus_debug_plan.md`](docs/ui_menus_debug_plan.md).

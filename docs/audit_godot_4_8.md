# Audit technique de Mantiszero sous Godot 4.8

**Référence** — [`feat/combat-dodge` à `61b9314`](https://github.com/epitexam/mantiszero/tree/61b9314), Godot `4.8.stable.official.6b1d9928d`, Linux, physique à 60 Hz.

> **Document historique** : les constats portent sur cet état du dépôt. La note
> sur les sons manquants de `UIAudio` (section 2, P2) ne s'applique plus :
> `UIAudio`, le bus `UI` et les sons d'interface ont été supprimés dans
> `feat/menu-ux-a11y`. Consulter [architecture.md](architecture.md) pour
> l'état actuel.

**Décision recommandée** — sécuriser en premier la reprise de campagne et le redémarrage. Ensuite, séparer les responsabilités du HUD, des commandes et du routeur. Conserver le résolveur de combat et ses paramètres pendant ces travaux. Le principal coût mesuré ici concerne l’outil d’entraînement.

Un défaut de parcours peut exister avec des scripts valides. Les mentions **reproduit** décrivent un essai exécuté, **lecture** un constat dans le dépôt, **risque** une conséquence possible et **proposition** un choix d’architecture. Les priorités expriment l’impact pour ce projet. Godot n’impose ni un nombre maximal d’autoloads, ni une architecture de sauvegarde particulière.

## Suivi du typage strict après les sept phases

Godot 4.8 compile les **142 scripts**, tests et outils compris, sans diagnostic sur les sept catégories du tableau de l’audit initial, ni sur `inference_on_variant` et `unsafe_void_return`. Les neuf catégories sont configurées au niveau erreur dans [project.godot](../project.godot). L’inférence statique avec `:=` reste autorisée [9].

Après un import, `godot --headless --script tests/check_types.gd` reproduit le contrôle. [Le script Linux](../tests/check_project.sh) l’exécute aussi sur une copie sans cache. La suite principale compte désormais 393 vérifications. Les chiffres ci-dessous décrivent les étapes antérieures à cette migration.

## Résultats après les sept phases

Les constats numérotés qui suivent décrivent la révision initiale. Les mesures ci-dessous portent sur les changements locaux de `feat/combat-dodge`, sous Godot 4.8 stable à 60 Hz physiques.

| Phase | Changement et contrôle |
|---|---|
| 1 | Le routeur vérifie les sauvegardes et les destinations avant le transfert. Une cellule absente, une mauvaise racine, un JSON tronqué ou une version inconnue laissent le menu intact en l’absence de secours valide. Une erreur de voyage conserve la salle active. |
| 2 | Les fichiers de campagne version 2 passent par une écriture temporaire vérifiée et une sauvegarde de secours. Deux processus ont écrit puis repris les 11 salles des deux secteurs avec les PV attendus et le joueur au sol. Le parcours des 22 sorties et le contrôle des nœuds orphelins passent. |
| 3 | Le combat recalcule la disponibilité de l’exécution à 10 Hz en physique et revalide la cible à la frappe. Tests réussis avec et sans thread physique séparé. Saisir J dans le filtre laisse le joueur au repos. |
| 4 | La pause et les destinations de campagne sont séparées de la pile. Vérification du retour au titre avec Échap et B simulé, des paramètres invalides et de l’échec d’écriture. Le réglage d’impact de caméra respecte le mouvement réduit. De brefs sons synthétisés suppléent les cinq OGG absents. |
| 5 | Le paquet de production exclut les panneaux. Les deux exécutables Linux démarrent. Une copie instrumentée de l’export de développement reçoit F3 et F1 et vérifie le redessin. F4 fonctionne indépendamment des barres. |
| 6 | Les états partagent la locomotion et les règles de déclenchement de l’esquive. Les neuf situations de déplacement vérifiées donnent la même décision dans le guide et dans le jeu. La frappe de base du Grunt garde ses scans F0 à F6. |
| 7 | La projection s’arrête au repos et après le dernier segment utile. Les segments actifs partagent la liste des cibles par tick. Les formes de détection sont réutilisées. Le HUD suit les valeurs visibles et les chargements voisins sont répartis sur plusieurs images. |

**Contrôles automatisés.** [Le script Linux](../tests/check_project.sh) part d’une copie sans cache et isole les données utilisateur. Les 377 contrôles de la suite principale passent à chacune des six cadences simulées. Le banc temporel mesure 90 ticks de ralenti et 4 ticks de hitstop pour 65 ms, de 30 à 360 FPS. Une sonde complémentaire de 270 cas de portée, de ralenti et d’attaques simultanées ou décalées ne relève aucun écart entre indication et récompense. Les 131 scripts, 48 scènes, 33 ressources et le shader ont été chargés sans erreur avec les réglages du projet.

**Typage avant la migration stricte.** En reproduisant les passes strictes une catégorie à la fois, le code hors tests passe de 28 à 0 déclarations sans type, de 118 à 27 accès à des méthodes potentiellement non sûrs et de 70 à 41 accès à des propriétés potentiellement non sûrs. Les réglages du projet sont inchangés. Les scripts de test accèdent dynamiquement aux autoloads et aux scènes. Leurs relevés respectifs passent de 21 à 26, de 355 à 436 et de 426 à 497, avec les nouveaux bancs inclus.

### Coût du guide avant et après la phase 7

Médiane de trois passages par situation, en millisecondes CPU pour le calcul des panneaux. [Le banc](../tests/benchmark_guide.gd) écarte 20 ticks de chauffe puis mesure 200 appels par situation. Les chiffres ci-dessous comparent les relevés réalisés pendant l’implémentation, indépendamment de la première campagne de mesure de la section 5.

| Grunts | Au repos | En mouvement | En mouvement au ralenti | p95 au ralenti |
|---:|---:|---:|---:|---:|
| 1 | 0,153 → 0,068 | 0,316 → 0,267 | 0,654 → 0,382 | 0,898 → 0,511 |
| 4 | 0,306 → 0,138 | 0,723 → 0,648 | 1,556 → 1,209 | 1,980 → 1,418 |
| 12 | 0,658 → 0,330 | 1,861 → 1,683 | 4,375 → 3,660 | 5,326 → 4,459 |

Une sonde séparée, sur cinq séries de 2 000 appels, mesure une médiane de 8,43 puis 5,47 ms par série pour le HUD au repos et 7,97 puis 3,77 ms pour les deux requêtes de plafond et de sol combinées. Le premier chargement de la scène de niveau prend encore environ 46 à 49 ms dans cette machine, contre quelques microsecondes lorsque la ressource est en cache. Le chargement des scripts reste sur le thread principal pour préserver le premier démarrage.

**Limites.** Tests en mode sans affichage. Ces durées isolent le CPU et ne prédisent ni les FPS du jeu complet ni le coût GPU. Les essais de manette utilisent des événements simulés. Le rendu sur matériel cible et le ressenti des sons et de la caméra restent à apprécier en jeu.

## Étendue des vérifications

| Contrôle | Résultat |
|---|---|
| Inventaire de la révision | 379 fichiers suivis, 121 GDScript et 11 684 lignes, dont 115 scripts sous `scripts/`. Neuf autoloads, un plugin d’éditeur et un générateur de thème. |
| Import et chargement | Import vierge. 121 scripts chargés, 33 ressources `.tres`, 48 scènes instanciées hors arbre et un shader chargé. Un cas de nœud orphelin hors arbre est détaillé plus bas. |
| Monde | Deux secteurs, 11 salles accessibles par le graphe, 22 sorties avec destination et marqueur d’arrivée. Visite directe de chaque salle pendant 100 ticks, quatre réapparitions de secours. |
| Suite existante | 377 contrôles réussis à chacune des six cadences simulées de 30, 60, 120, 144, 240 et 360 FPS. Banc temporel séparé stable à 90 ticks de ralenti et quatre ticks de gel sur le cas à 65 ms. |
| Présentation et données | Thème, polices, commandes, audio, localisation, caméra, HUD, panneaux, menus et shader examinés. Les 167 clés du CSV sont uniques et renseignées en français et anglais. Les 41 clés littérales distinctes passées directement à `tr()` existent. Ce relevé ne couvre pas les clés construites dynamiquement. |
| Export | Export Linux release, lancement de l’écran titre et lancement du bac à sable via une copie avec scène initiale modifiée. Test séparé du PCK avec le moteur de développement. |

Revue statique de l’ensemble du dépôt, puis lecture approfondie des chemins à risque et sondes dans des copies isolées. Les exécutions sont sans affichage. Elles ne mesurent ni le GPU, ni la lisibilité à toutes les résolutions, ni les manettes physiques. Aucun profil de jeu existant n’a servi aux essais.

## 1. Campagne et monde

### P0 · Continuer peut charger un monde sans salle — reproduit

[`UIRouter.continue_game`](../scripts/autoload/ui_router.gd#L278) appelle [`GameState.load_from`](../scripts/autoload/game_state.gd#L71) sans validateur. Le fichier est appliqué en mémoire avant de vérifier la destination. [`WorldManager.travel_to`](../scripts/levels/world_manager.gd#L100) libère le joueur même si la première salle n’a pas pu être créée. La protection contre les chutes exige une salle valide à la ligne 57.

Dans un profil isolé, charger ce JSON via Continuer reproduit le défaut.

```json
{"version":1,"level_id":"level_01","room_cell":[999,999],"flags":{"injected":true}}
```

Après 120 ticks, `current_room == null`, le drapeau est déjà appliqué et le joueur atteint environ 2 123 px en Y. Le chargement rapide F9 vérifie déjà la destination avec `world.can_restore`. Le test existant utilise cette variante protégée.

**Correction** — lire dans un objet temporaire, valider le catalogue, la cellule, la ressource et le type de racine avant de modifier la session. N’engager la transition qu’après validation. En cas d’échec, garder le menu ou la salle précédente, afficher l’erreur et vider la demande de voyage obsolète. Vérifier les retours de changement de scène [1].

**Validation** — tester Continuer lui-même avec un fichier valide, tronqué, d’une version inconnue, d’une salle retirée et d’une scène dont la racine est incorrecte. Un échec conserve les drapeaux et ne laisse jamais un joueur actif sans salle.

### P1 · La campagne ne crée pas le fichier attendu — lecture et reproduction

Le menu active Continuer selon l’existence de [`user://save.json`](../scripts/autoload/game_state.gd#L8). L’unique appel applicatif à `save_to` est [F5](../scripts/autoload/debug.gd#L301) et écrit `user://debug_quick.json`. Déployer, changer de salle, revenir au titre laisse `has_save()` à faux sur un profil vierge. La confirmation d’écrasement réinitialise seulement la mémoire. L’unique émission de `mission_completed` provient du [bouton de debug](../scripts/ui/debug/debug_overlay.gd#L318).

**Proposition** — définir le moment de validation d’une étape de campagne, par exemple à l’entrée réussie dans une salle. Séparer la progression durable, les statistiques de tentative et les captures de debug. Décider explicitement des éléments restaurés, notamment santé et ennemis vaincus. Écrire dans un fichier temporaire, fermer, vérifier et remplacer en conservant une copie de secours. L’ouverture directe en `WRITE` tronque immédiatement la sauvegarde précédente [2]. Ne pas effacer l’ancienne partie si le joueur annule la sélection. Brancher la fin de secteur sur une condition de jeu définie.

### P1 · Réessayer retourne au premier secteur — reproduit

Déployer `level_02`, enregistrer deux éliminations et un drapeau, puis appeler [`restart_game()`](../scripts/autoload/ui_router.gd#L308), utilisé par Pause et Défaite. La scène rechargée repart sur `level_01`, avec les deux éliminations et le drapeau. [Le monde](../scripts/levels/world_manager.gd#L28) a déjà consommé `pending_travel`. Le plan de navigation prévoit de [recharger la salle courante](ui_menus_debug_plan.md#L274). Le chronomètre de [GameState](../scripts/autoload/game_state.gd#L33) avance aussi pendant la pause, de 2 à 3 secondes dans l’essai en temps réel.

**Correction** — distinguer recommencer la salle, rejouer le secteur et reprendre la campagne. Mémoriser le point de reprise et l’état initial associé. Définir les statistiques propres à chaque tentative et utiliser un temps de jeu actif pour le classement si la pause doit être exclue. Tester les deux secteurs et une salle contenant un ennemi déjà vaincu.

### P2 · Arrivées et téléportations — reproduit et risque visuel

- Sans côté d’arrivée, les cellules `(0,1)`, `(2,1)`, `(0,2)` et `(3,2)` du premier secteur n’ont ni `Start` ni `Entry_Left`. [Le repli](../scripts/levels/world_manager.gd#L203) place le joueur en `(640,360)`, puis la physique le replace près de Y = 350. Les quatre personnages testés finissent au sol. Ajouter des marqueurs de reprise sûrs et contrôler toutes les pièces à l’import.
- Arriver par la gauche avec le regard vers la gauche conserve ce regard. [`RoomExit.LEFT`](../scripts/levels/room_exit.gd#L7) vaut 0. Le calcul `-arrival_side` produit 0, ignoré par `Facing`. Associer explicitement gauche à +1 et droite à −1.
- L’interpolation est [activée](../project.godot#L496). Appeler `reset_physics_interpolation()` après les téléportations dans `world_manager.gd:60,211` et `sandbox.gd:26`, conformément à [3]. Vérifier séparément la caméra et les traces du joueur. Aucun artefact graphique n’a été mesuré ici.

## 2. HUD, menus et commandes

### P1 · Requête physique depuis le rendu — reproduit sous configuration optionnelle

[`CombatDisplay._process`](../scripts/ui/combat_display.gd#L125) appelle `_scan()`, puis [`target_for_finish()`](../scripts/components/combat_flow.gd#L128) et [`Combat.clear_path()`](../scripts/combat/combat.gd#L49). Le HUD interroge alors `direct_space_state`. Le même scan est appelé dans `_ready()`.

Dans une copie, activer `physics/2d/run_on_separate_thread`, donner 100 de tension au joueur et placer un Grunt à 4 PV à 32 px. Godot signale `Space state is inaccessible right now` puis `intersect_ray` sur une valeur nulle. Ce mode est désactivé par défaut. La documentation limite ces accès au traitement physique [4].

**Correction** — calculer la disponibilité de l’exécution dans le combat au tick physique et publier un booléen au HUD. Revalider la cible à la consommation de la commande. Tester les deux modes physiques, le passage derrière un mur et la disparition de la cible.

### P1 · Échap ferme le bilan sans rétablir le HUD — reproduit

Déclencher le bilan N10, puis appuyer sur Échap. La pile passe de `[N10]` à `[]`, la simulation reprend, le HUD reste masqué et le debug reste en analyse de fin de partie. Le [routeur](../scripts/autoload/ui_router.gd#L81) réserve un traitement spécial à N09. `pop_screen()` libère la pause en l’absence de N02, alors que `clear_stack()` assure la sortie des résultats. Le scénario dépend aujourd’hui de l’action de debug.

**Correction** — fournir une sortie commune aux deux résultats et traiter les retours clavier, manette et bouton de la même façon. Un résultat ne doit pouvoir se fermer que vers une destination définie. Tester l’ordre des événements de pause, déconnexion, fin de mission et chargement [1].

### P1 · Saisir une commande dans le filtre lance une attaque — reproduit

Ouvrir F3, focaliser le filtre avec F7, taper J. La zone contient `j` et le joueur entre dans `Attack`. [Le tampon](../scripts/player/input_buffer.gd#L19) et les états lisent `Input` directement. Accepter un événement dans un `Control` ne neutralise pas cet état global [5].

**Correction** — donner au joueur un contexte de commandes commun aux axes, boutons et entrées mémorisées. Suspendre les commandes de jeu pendant la saisie de texte et purger les actions résiduelles à la sortie. Conserver les commandes volontaires du pas à pas. Tester J, déplacement, saut, esquive et retour au jeu.

### P2 · Réglages et retours utilisateur

- **Reproduit** — dans une configuration de test, `[input]` avec `dodge="bad data"` fait passer les deux commandes d’esquive à zéro. [SettingsManager](../scripts/autoload/settings_manager.gd#L244) efface avant de valider. Vérifier la liste d’actions autorisées et construire les événements valides avant de remplacer les valeurs par défaut [5].
- **Lecture** — [`BindingList.reset_bindings`](../scripts/ui/components/binding_list.gd#L56) recharge toutes les commandes depuis N06 ou N07 et marque la liste propre. N06 et N07 sauvegardent ensuite les deux familles. Isoler les changements par écran. Le routeur à la ligne 476 et les deux menus de commandes annoncent la réussite sans tester le retour de sauvegarde. Tester un chemin non inscriptible [2].
- **Lecture** — `camera_impact` est modifiable et persiste, mais aucun effet de caméra ne le consomme. Les cinq sons de `UIAudio` attendent des fichiers OGG absents. Signaler les fonctions indisponibles ou les brancher avant livraison. Respecter le mode de mouvement réduit lors du branchement.

## 3. Outils de debug et livraison

### P1 · Le paquet de production pose problème avec un moteur de développement — reproduit

[`export_presets.cfg`](../export_presets.cfg#L9) exclut les panneaux et scripts de debug pour le seul profil Linux. [`Debug._ready()`](../scripts/autoload/debug.gd#L47) les charge dès que `OS.is_debug_build()` vaut vrai. Lancer le PCK exporté hors du dépôt avec le binaire Godot de développement reproduit l’absence de `performance_history.gd` puis un appel à `new()` sur `null`. **Le binaire release démarre normalement.** Seul le modèle Linux release était installé. Le test du PCK ne remplace pas un test de l’exécutable exporté avec le modèle debug [6].

Dans une copie, un paquet incluant les outils et excluant `tests/*, addons/mantis_theme/*, theme/build_theme.gd` rétablit F3. La release d’origine embarque quatre scripts de test, le plugin et le générateur. L’export allégé démarre et passe de 89 854 832 à 89 783 608 octets. L’intérêt est surtout d’éviter les dépendances incohérentes.

**Correction** — créer deux profils Linux, développement et production. Vérifier la présence des ressources avant d’initialiser les outils. Ne pas précharger une classe exclue depuis un script livré. Ajouter un test de démarrage depuis un répertoire vide pour chaque profil, incluant F3 en développement.

### P2 · Calques et durée de vie des nœuds

- **Reproduit** — en développement, `boxes` vaut vrai dès le démarrage alors que `recording` vaut faux. [DebugDraw](../scripts/combat/debug_draw.gd#L11) vérifie la couche seule. Sur une [hurtbox](../scripts/combat/hurtbox.gd#L31), le compteur du signal `draw` reste à 1 après ouverture puis F1. Il passe à 2 après `queue_redraw()`. Écouter les changements d’ouverture et de couche et invalider le dessin à chaque changement, y compris pendant la pause [7].
- **Lecture** — F4 change `velocities` et le libellé de la barre. Aucun dessin ne lit cette couche. Ajouter les vecteurs dans la vue terrain ou retirer le raccourci annoncé jusqu’à son implémentation.
- **Reproduit hors arbre** — [`DebugOverlay`](../scripts/ui/debug/debug_overlay.gd#L38) crée `_floating_layer` à l’initialisation et ne l’attache que dans `_ready()`. Instancier puis libérer la scène avant ajout à l’arbre laisse un `Control` orphelin. Créer le contrôle dans `_ready()` ou dans la scène. Les changements de salle normaux testés terminent avec zéro nœud orphelin [3].

## 4. Refontes recommandées

### Séparer les décisions du combat et leur présentation

Conserver le point de résolution `Combat.resolve`, la consommation par groupe, le balayage commun `Hitbox.Sweep`, le temps physique de `TimeDirector` et la trajectoire joueur partagée entre les ennemis. Les tests actuels couvrent les bornes du perfect, les contacts simultanés et les variations de cadence.

- [`Player.can_dodge_next_tick`](../scripts/player/player.gd#L163), les états et [`DodgeProjection`](../scripts/ui/debug/dodge_projection.gd#L60) encodent en parallèle les états autorisés et l’ordre du déplacement. `Idle` et `Run` ont presque le même traitement. Extraire d’abord les décisions communes de locomotion et de cancel dans des fonctions typées sans effet de bord. Tester la prévision contre le mouvement réel au sol, en l’air, contre un mur, en garde et en sortie d’attaque. Garder les transitions et les effets dans les états.
- [`Grunt`](../scripts/enemies/grunt.gd#L12) coupe son attaque à 0,12 s, alors que `grunt_swipe.tres` définit F0 à F10. À vitesse normale, le passage en récupération précède le huitième scan, donc F0 à F6 sont jouées. Le guide reproduit cette coupure. Rendre la durée intentionnelle explicite et vérifier les ressources à l’import. Étendre automatiquement à F10 modifierait l’équilibrage.
- Distinguer les frames de contenu à 60 images/s des ticks de simulation. [`EntityPanels`](../scripts/ui/debug/entity_panels.gd#L341) multiplie la recharge et la fenêtre par 60, alors que [`DodgeGuide`](../scripts/ui/debug/dodge_guide.gd#L38) utilise la fréquence physique. Ce choix coïncide aujourd’hui. Tester séparément une physique modifiée avant de la prendre en charge.

### Réduire les dépendances entre scènes

- **Navigation** — [UIRouter](../scripts/autoload/ui_router.gd) concentre 583 lignes de pile, focus, pause, chargement, confirmations, campagne et fins de partie. Extraire d’abord la session et ses destinations, puis la gestion de pause. Exposer des entrées explicites pour défaite, bilan, modalité et retour. Remplacer la surveillance générale de `tree_changed` par `scene_changed` avec une synchronisation initiale, après avoir testé les écrans lancés directement et les tests qui assignent `current_scene` [1].
- **Scènes UI** — 75 appels `get_node()` ou `get_parent()` dans les 11 scripts d’écran. Le coût principal est le risque de casser un chemin en déplaçant un conteneur. Utiliser des noms uniques dans leur scène propriétaire, des références exportées typées et des méthodes de composants. [CombatDisplay](../scripts/ui/combat_display.gd#L13) et [PlayerFx](../scripts/components/player_fx.gd#L18) dépendent aussi du grand-parent. Fournir explicitement la source des données et la racine des effets [8].
- **Services** — conserver les signaux utiles aux différents systèmes. `restart_requested`, `return_to_title_requested` et `toast_requested` n’ont ni producteur ni consommateur dans les scripts. Les supprimer après vérification des connexions sérialisées ou leur confier un rôle précis. Scinder l’autoload `Debug` en activation, capture et export seulement à mesure que le typage des interfaces le justifie.

### Renforcer progressivement le typage

Les 121 scripts de la révision initiale se chargeaient avec les réglages de cette révision. Dans des copies indépendantes, une catégorie habituellement désactivée a été promue en erreur à la fois [9]. Le tableau compte les couples fichier–ligne distincts signalés directement pour cette catégorie. La compilation des dépendances peut s’arrêter en cascade. Ces nombres sont des relevés de migration, ne s’additionnent pas et ne constituent pas un décompte de bugs.

| Avertissement | Hors tests | Tests |
|---|---:|---:|
| `untyped_declaration` | 28 | 21 |
| `unsafe_property_access` | 70 | 426 |
| `unsafe_method_access` | 118 | 355 |
| `unsafe_call_argument` | 91 | 233 |
| `unsafe_cast` | 15 | 6 |
| `missing_await` | 3 | 1 |
| `return_value_discarded` | 241 | 14 |

Commencer par les accès aux historiques typés `RefCounted` dans `debug.gd:20–22`, aux états et aux ressources de configuration. Garder les contrats nécessaires à la compilation hors des répertoires exclus de la release. Préférer des méthodes typées aux lectures dynamiques de champs. Traiter les retours des écritures et chargements en priorité. Les appels `connect()` et les coroutines déclenchées sans attente peuvent être volontaires. Examiner leur intention avant de modifier leur comportement.

## 5. Performance

### Mesure du guide

Chronométrage de l’appel à `EntityPanels._physics_process()` par `Time.get_ticks_usec()` dans le bac à sable, en vue combat, moteur de développement sans affichage. Chaque série comprend 20 appels d’échauffement puis 200 mesures. Les Grunts visibles sont maintenus au début de la préparation. Les essais mobiles injectent +280 px/s au joueur et −220 px/s aux Grunts à chaque relevé. Le ralenti est à 25 %. Les mesures excluent le dessin, le rendu GPU et le reste du tick. Douze Grunts constituent un test de charge artificiel [10].

| Grunts | Guide coupé, médiane | Immobiles, médiane | Mouvement, médiane | Mouvement ralenti, médiane | Mouvement ralenti, p95 |
|---:|---:|---:|---:|---:|---:|
| 1 | 0,004 ms | 0,158 ms | 0,329 ms | 0,722 ms | 1,321 ms |
| 4 | 0,004 ms | 0,326 ms | 0,758 ms | 1,790 ms | 2,633 ms |
| 12 | 0,005 ms | 0,724 ms | 2,038 ms | 4,860 ms | 7,015 ms |

Au second passage, le cas le plus chargé donne 4,294 ms de médiane et 5,024 ms au p95. Comparer plusieurs passages sur la même machine. Le calcul du guide est exclu de la release.

**Optimisations à tester, dans cet ordre**

1. Dans [`DodgeGuide._forecast`](../scripts/ui/debug/dodge_guide.gd#L80), arrêter la projection après le dernier segment encore possible. Réutiliser les segments validés d’une même ressource et les objets de calcul temporaires. Comme la préparation peut changer d’orientation, évaluer la position du joueur au moment où le regard se verrouille lorsque le modèle le permet. Conserver un calcul par tick dans la fenêtre verte. Comparer les ticks et groupes prédits avant et après chaque modification.
2. En jeu, [`Hitbox._scan`](../scripts/combat/hitbox.gd#L126) parcourt toutes les hurtbox pour chaque segment actif. Mesurer les oppositions nombreuses avant d’introduire un index spatial. Un premier essai peu invasif consiste à regrouper les cibles par camp. Préserver les balayages des cibles sorties du volume, l’ordre de résolution et les coups simultanés.
3. [`Crouch`](../scripts/player/states/crouch.gd#L26) et `Slide` peuvent appeler `can_stand()` plusieurs fois par tick après un même déplacement. Calculer le résultat une fois et réutiliser les formes de contrôle du plafond et du sol devant le Grunt. Mesurer les allocations et la durée physique.
4. Le HUD reconstruit des tableaux d’état et de flèches à chaque rendu, même sans ennemi. Tester des mises à jour sur changement de santé, de tension ou de cible. Préserver les animations en cours. Les calculs de finisher passent d’abord en physique.
5. Les chargements du [menu](../scripts/ui/modals/loading_screen.gd#L39) et des [salles voisines](../scripts/levels/world_manager.gd#L185) sont synchrones. Mesurer les temps à froid et à chaud, chargement et instanciation séparés. Si les pics le justifient, tester `load_threaded_request` sur des ressources isolées puis interroger le statut avant récupération [11]. Rejouer le premier démarrage vierge, car le projet documente un précédent problème de chargement des scripts.
6. Côté rendu, le shader de fond applique un bruit par fragment et le HUD dessine des textes. Les résultats sans affichage ne justifient pas de les réécrire. Comparer les temps GPU sur le matériel cible à 720p et 1080p, menu ouvert et en pause, avant de changer le rendu.

## 6. Ordre de livraison proposé

| Lot | Travail | Condition de sortie |
|---|---|---|
| 1 | Validation de Continuer et retour sûr si une salle échoue | Aucun état partiellement appliqué, aucun joueur sans salle |
| 2 | Sauvegarde de campagne, reprise, points d’apparition et statistiques | Aller-retour entre secteurs, redémarrage du processus et reprise de chaque salle vérifiés |
| 3 | Requête de finisher et commandes en contexte UI | Les deux modes physiques passent, la saisie ne lance aucune attaque |
| 4 | Pause et résultats, paramètres et remappage | Retour cohérent à la manette et au clavier, défauts de configuration récupérables |
| 5 | Profils d’export, calques et contrôles automatisés | Release sans outils, développement avec F3 et F1 fonctionnels |
| 6 | Contrats typés et logique commune du mouvement | Aucun changement de timing de combat, baisse des avertissements ciblés |
| 7 | Optimisations mesurées | Comparaison avant/après sur plusieurs passages, sans régression de contact ni de fenêtre |

Intégrer chaque reproduction au lot correspondant. Aucune configuration CI versionnée n’a été trouvée. Automatiser d’abord l’import propre, le démarrage, les tests et la lecture des journaux, puis les exports. Une sonde interrompue par une erreur GDScript peut laisser un processus ouvert ou un code de sortie trompeur. Utiliser une limite d’exécution, contrôler les erreurs et exiger le marqueur de succès.

### Vérification de base

Dans une copie de travail et avec un profil utilisateur temporaire, exécuter depuis la racine du dépôt sous Linux.

```bash
set -eu
export HOME="$(mktemp -d)"
export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config" XDG_CACHE_HOME="$HOME/cache"
godot --headless --import
godot --headless --fixed-fps 60 --script tests/boot_level.gd
for fps in 30 60 120 144 240 360; do
    godot --headless --fixed-fps "$fps" --script tests/run_tests.gd
done
tests/check_combat_fps.sh
```

Le kit de sondes séparé complète ces commandes. Il utilise un instantané Git et des profils temporaires. Les erreurs des scénarios invalides et des passes de typage renforcé sont attendues sur la révision auditée.

## Références officielles

Les références d’API pointent vers les sources documentaires du moteur utilisé. Les guides sont ceux de la branche 4.8.

1. [SceneTree, changement de scène, signaux et pause](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/SceneTree.xml)
2. [FileAccess et modes d’écriture](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/FileAccess.xml#L653-L655), [ConfigFile](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/ConfigFile.xml), [sauvegarde](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/io/saving_games.rst)
3. [Node, cycle de vie et interpolation](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Node.xml#L873)
4. [Accès à l’espace physique](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/physics/ray-casting.rst#L36-L45), [paramètres du moteur](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/ProjectSettings.xml)
5. [Input et commandes globales](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Input.xml#L8), [InputMap](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/InputMap.xml), [événements](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/inputs/inputevent.rst)
6. [OS.is_debug_build](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/OS.xml), [filtres d’export](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/export/exporting_projects.rst)
7. [CanvasItem et queue_redraw](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/CanvasItem.xml#L609)
8. [Organisation des scènes et dépendances](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/best_practices/scene_organization.rst)
9. [Typage statique](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/scripting/gdscript/static_typing.rst), [avertissements](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/scripting/gdscript/warning_system.rst), [conventions GDScript](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/scripting/gdscript/gdscript_styleguide.rst)
10. [Mesures et optimisation](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/performance/general_optimization.rst)
11. [Chargement en arrière-plan](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/io/background_loading.rst)

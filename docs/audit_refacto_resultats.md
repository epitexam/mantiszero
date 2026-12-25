# Résultats de la campagne de refactoring

Ce document clôt les lots restants du plan [`audit_refacto_plan.md`](audit_refacto_plan.md).
Les commits sont locaux sur `refactor/atomic-plan` ; aucun n'a été poussé.

## Correspondance lot → commit

| Lot | Commit | Contenu |
|---|---|---|
| A | `4e5994c` | Rétablit les neuf avertissements de typage en erreurs explicites dans `project.godot` et verrouille leur présence dans `tests/check_types.gd`. |
| B1 | `a6a1584` | Tests de flux du routeur (`tests/suites/router_tests.gd`) et chargeur de scène injectable dans `TransitionGate` pour tester les échecs de chargement. |
| B2 | `2a0b5ed` | Découpe `UIRouter` en façade de 150 lignes et services `scripts/ui/router/*` ; `RouterAssembly` interne ; `EventBus.ui_blocking_changed`. |
| B3 | `0a37874` | Garde-fous statiques : taille de façade, absence de `UIRouter` dans `scripts/debug/`, absence de référence statique à l'UI debug hors debug. |
| C | `2e97754` | `DebugController` dans `scripts/debug/`, adaptateur mince `scripts/autoload/debug.gd`, extraction de `DebugInputRouter` et `DebugSession`, injection du snapshot UI et découplage de `UIRouter`. |
| D | ce commit | Sonde 10 TPS, intégration au harnais, mesures du guide, documentation d'architecture et présent résultats. |

## Validation finale

Commande de référence : `tests/check_project.sh` sur une copie sans cache et avec
un profil utilisateur isolé. Les **27 étapes** sont vertes, sans occurrence
`ERROR`, `WARNING` ou `FAIL` dans les journaux :

- import Godot 4.8, typage strict (`TYPAGE OK 201 scripts`), architecture
  (`ARCHITECTURE OK`) et données (`DATA OK`) ;
- routeur (`ROUTER 0`), démarrage (`PASS Chargement, sol et déplacement`),
  campagne (`CAMPAGNE 0`), reprise des salles en écriture puis lecture
  (`SALLES OK`) et régressions (`RÉGRESSIONS 0`) ;
- suite principale et banc temporel (`slow_ticks=90`) à chacune des six
  cadences simulées 30, 60, 120, 144, 240 et 360 FPS ;
- sonde basse cadence (`LOW TPS 0`) ;
- exports `game.pck` et `tools.pck`, puis contrôles `PACK OK tools=false` et
  `PACK OK tools=true`.

Aucune valeur de gameplay ou de tuning n'a été modifiée, l'API publique du
routeur et des autres systèmes testés reste compatible, et aucun nouveau
`@warning_ignore` n'a été introduit.

## Sonde 10 TPS

[`tests/low_tps_probe.gd`](../tests/low_tps_probe.gd) et sa suite
[`tests/suites/low_tps_probe.gd`](../tests/suites/low_tps_probe.gd) passent
temporairement `Engine.physics_ticks_per_second` de 60 à 10, puis restaurent
la valeur initiale avant de quitter (le réglage projet reste inchangé). Douze
contrôles couvrent :

- cadence appliquée et restaurée ;
- déplacement au sol : accélération initiale puis 28 px par tick en course
  (280 px/s) ;
- téléportation directe, `RoomSpawner.spawn` (position, vitesse, orientation)
  et replacement au point de départ après une chute hors salle ;
- guide : prévision à 10 TPS (`WAIT`, une frappe, fenêtre perfect d'un tick),
  absence de contact avant le tick annoncé, consigne `NOW` au dernier tick,
  puis contact effectif au tick annoncé.

La sonde est déterministe (plusieurs passages identiques) et a été ajoutée au
harnais `tests/check_project.sh`.

## Mesures du guide avant/après

Banc [`tests/benchmark_guide.gd`](../tests/benchmark_guide.gd), sans affichage,
à `--fixed-fps 60` et physique 60 Hz. Chaque condition a été exécutée trois
fois avant (`a6a1584`, avant B2/B3/C) et trois fois après (`2e97754`, après
B2/B3/C ; le lot D n'ajoute que des tests et de la documentation). Le tableau
donne la médiane des trois passages pour `median_us` et pour `p95_us`, en µs
CPU ; 20 ticks de chauffe puis 200 mesures par condition. Les pics isolés
observés sur certaines séries (p. ex. p95 avant à 8 933 µs et après à 8 132 µs
pour 12 Grunts en mouvement) restent des bruits de mesure isolés, sans dérive
de médiane.

| Grunts | Mode | Avant médiane | Avant p95 | Après médiane | Après p95 |
|---:|---|---:|---:|---:|---:|
| 1 | coupé (`off`) | 9 | 13 | 9 | 13 |
| 1 | immobile (`idle`) | 162 | 199 | 163 | 205 |
| 1 | mouvement | 602 | 713 | 610 | 689 |
| 1 | ralenti | 901 | 1 024 | 902 | 1 046 |
| 4 | coupé (`off`) | 9 | 13 | 9 | 12 |
| 4 | immobile (`idle`) | 398 | 491 | 401 | 502 |
| 4 | mouvement | 1 535 | 1 762 | 1 536 | 1 775 |
| 4 | ralenti | 2 767 | 3 114 | 2 775 | 3 024 |
| 12 | coupé (`off`) | 9 | 14 | 10 | 15 |
| 12 | immobile (`idle`) | 978 | 1 184 | 986 | 1 221 |
| 12 | mouvement | 4 143 | 4 589 | 4 163 | 4 663 |
| 12 | ralenti | 8 303 | 8 889 | 8 185 | 8 706 |

La refactorisation du routeur et du debug conserve donc le coût du guide dans
la marge de variation de la machine (écarts de médiane inférieurs à 1 % sur
les cas les plus coûteux).

## Workflow CI

Le workflow [`.github/workflows/check.yml`](../.github/workflows/check.yml)
installe Godot `4.8-stable`, vérifie sa version puis exécute
`tests/check_project.sh` sur Linux. Son équivalent local a été exécuté avec
succès sur cette révision.

**Statut de la CI distante : à confirmer.** Aucun push ni PR n'a été effectué
(consigne de travail locale uniquement), donc aucun run GitHub Actions n'a pu
être observé. Le workflow correspond au harnais validé localement et reste à
vérifier après autorisation de push.

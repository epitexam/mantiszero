# MantisZero — plan UX combat, menus et diagnostic

Audit du commit `d77dc7c` de `feat/ui-menus-debug` sous Godot 4.8. Ce plan complète `ui_menus_debug_plan.md`. Il propose d’étendre le HUD, initialement hors périmètre. Les priorités reposent sur le code et les tests. La qualité visuelle reste à mesurer en jeu.

## Décisions proposées

- Garder le thème MantisZero, les composants existants et la référence 1280 × 720. Adapter les marges et le contraste du document de design à cette base. Utiliser 1280 × 1024 comme cas de test 5:4.
- Conserver F3 pour N08 et F11 pour le mode compact. Le raccourci F5 proposé dans le document Knightrock écraserait la commande de sauvegarde rapide actuelle.
- Première livraison jouable ciblée sur une question simple. Après un échange rapide, le joueur sait-il combien de vie il lui reste, si son esquive était parfaite et quand il peut agir à nouveau ?

## Lot 1 — P0 · Sécuriser les essais

| Observation | Changement proposé | Critère de sortie |
|---|---|---|
| Dans `scripts/autoload/debug.gd`, F6 inverse la pause, F3 masque le panneau et F6 est ignoré panneau fermé. | Mémoriser la pause prise par N08. La libérer à la fermeture ou au changement de scène si aucun menu ne la réclame. Afficher « Simulation en pause ». | F3 → F6 → F3 rend la main. Ouvrir puis fermer N08 ne dépause jamais un menu. |
| F5/F9 appellent les méthodes par défaut de `game_state.gd` sur `user://save.json`. | Réserver un fichier de test, afficher le résultat et vérifier le niveau avant de charger. | Sauvegarde normale inchangée après F5/F9. Fichier absent ou invalide signalé sans téléportation. |
| Deux tests de `tests/run_tests.gd` exigent +1 même à 10/10. | Initialiser le curseur à 5 dans chaque test, restaurer le réglage, tester séparément les bornes et le focus. | 5 → 6 au clavier et via ui_right, 10 → 10, 0 → 0. Suite indépendante du profil. |
| `settings_manager.gd:72,78` lit des clés historiques absentes. | Tester leur présence avec has_section_key avant lecture. | Premier lancement sans erreur, ancien profil migré, choix vidéo récents préservés. |

## Lot 2 — P1 · Lire le combat en un regard

Référence visuelle — `prototype_gameplay_duel_knightrock.html`, uniquement l’interface joueur. Garder les panneaux sombres à angles droits, les filets fins, les chiffres à largeur fixe et les trois ancrages supérieurs. Les noms et valeurs illustrent la composition.

| Zone | En duel | En exploration ou contre un groupe |
|---|---|---|
| Haut gauche | Identité, PV chiffrés, dix segments, disponibilité du dash | Même position pour préserver les repères |
| Haut centre | Secteur et commande de pause adaptée au périphérique | Afficher le secteur à l’entrée, puis alléger le bandeau |
| Haut droite | Nom, PV, arme et action annoncée du rival | Masquer le panneau sans adversaire désigné. Éviter les changements de cible à chaque coup. |
| Bas gauche | Rappel des commandes au premier duel ou sur demande | Aide contextuelle selon les actions débloquées et les touches réassignées |

1. **Vie.** Dans `scenes/ui/hud.tscn`, garder 24 px de marge et le centre du duel dégagé. À 85/100, remplir huit segments et demi. Le prototype en remplit huit. Vérifier aussi 1/100, 0/100 et 140/200. Distinguer visuellement la perte récente des PV restants.
2. **Synchronisation.** Dans `scripts/ui/hud.gd`, initialiser la jauge depuis Health et la reconnecter au changement de joueur. Health expose actuellement died. Prévoir un signal de variation couvrant dégâts, soins et restauration. Vérifier la réapparition et les transitions entre salles.
3. **Esquive.** Garder le signal perfect_dodge_performed. Remplacer le zoom de 1,4× par un libellé fixe quand reduced_motion est actif. Traduire la chaîne. Tester deux esquives rapprochées pendant le ralenti, sans doublon ni texte bloqué.
4. **Dash.** Réserver la seconde ligne au dash. Au sol, indiquer la récupération réelle. En l’air, afficher les charges restantes selon air_dashes_left et abilities.max_air_dashes. Une charge restante pendant dash_cooldown_timer ne doit pas sembler immédiatement utilisable. Garder le retour d’esquive parfaite distinct.
5. **Données conditionnelles.** Masquer Fury et la parade tant que les mécaniques correspondantes ne sont pas disponibles. Remplacer les touches fixes par les commandes configurées. Afficher « TIR ◇ » uniquement sur un signal fiable de préparation du tir. Doubler cette annonce d’un indice sur l’adversaire pour garder le regard sur le duel.
6. **Recette.** Tester le passage groupe → duel → exploration, un nom long en 5:4 et une bascule clavier → manette en plein combat. Si la largeur manque, retirer d’abord le nom du secteur, puis abréger l’arme. Préserver les PV et le signal d’attaque.

## Lot 3 — P1 · Fluidifier la reprise

- Parcours de référence à la manette et au clavier — titre → secteur → combat → pause → options → retour → reprise. Restaurer la rangée et le défilement précédents. Une validation de menu ne déclenche aucune attaque à la reprise.
- En défaite, mettre en évidence la destination exacte de « Réessayer ». Tester qu’une pression unique relance au point annoncé et que le maintien du bouton ne valide pas deux écrans.
- Dans UI Lab, comparer focus, survol, désactivation et conflit de touches sur les fonds les plus clairs. Combiner contour et marqueur, viser 4,5:1 pour les textes ordinaires. Vérifier les libellés français longs et les glyphes après alternance clavier/manette.

## Lot 4 — P2 · Expliquer un coup litigieux avec N08

**Verdict.** Bonne couverture de l’état instantané. Le manque principal est la chronologie. Un compteur de coups ne permet pas de savoir pourquoi une esquive a raté deux ticks plus tôt.

| Couverture actuelle | Ajout prioritaire | Exemple de vérification |
|---|---|---|
| PlayerProvider et CombatProvider — état, buffer, i-frames, cooldowns, combo, hitstop, compteurs | Journal circulaire des 120 derniers ticks physiques avec entrée, état, fenêtre active, cible, décision et motif de rejet | Sur le dummy, distinguer une attaque multi-segments valide d’un deuxième impact ignoré pour le même groupe. |
| F1 boîtes, F2 étiquettes, F4 vitesses, F12 IA, F6 pause | Figer le journal et parcourir les ticks enregistrés sans modifier la simulation. Afficher l’état de l’ennemi ciblé. | Retrouver le dernier tick invulnérable et le premier vulnérable sur une esquive limite. |
| SceneProvider, CameraProvider, profils 1–7 | Ajouter à la capture niveau, salle, profil et version du jeu. | Refaire le même trajet vertical puis horizontal et comparer les limites caméra. |
| PerformanceProvider — FPS, temps de traitement, physique, appels de dessin, nœuds orphelins | Mesurer les intervalles entre images, le 95e percentile et les pics sur 10 s. Distinguer ces mesures du temps CPU de traitement. | Comparer le même combat panneau fermé, compact puis complet sur une version graphique. |
| Filtre F7, réouverture F8, cycle F10, navigation par rangées | Ajouter une vue UI avec écran actif, focus, périphérique, propriétaire de la pause et dernière action consommée. | Diagnostiquer un retour de modale et vérifier que taper dans le filtre ne pilote pas le joueur. |

Étendre les fournisseurs de `scripts/ui/debug/providers/`. Collecter la chronologie uniquement en mode diagnostic actif. Conserver le garde OS.is_debug_build() et contrôler sur un export release que les raccourcis et écritures de debug restent inactifs.

## Protocole de validation

- **Mesuré** — après import, `godot --headless --script tests/run_tests.gd` sur deux répertoires XDG_DATA_HOME temporaires. Profil vierge 135/137. Avec uniquement master=0.5 dans la section audio de settings.cfg, 137/137. Les deux échecs dépendent donc du volume initial. Le test manette injecte une action logique, il ne valide pas le matériel.
- **À jouer** — sandbox puis niveau réel, 1280 × 720, 1280 × 1024 et 2560 × 1080. Vérifier absence de chevauchement avec FPS et N08 compact, visibilité des attaques et accès à la dernière option sans souris.
- **À observer** — faire jouer trois personnes sans expliquer le HUD. Après un duel, demander vie restante et résultat de l’esquive. Relever erreurs, retours involontaires et temps de reprise. Comparer les mêmes tâches avant et après le lot 2. Garder les captures et les incidents reproductibles pour la prochaine itération.

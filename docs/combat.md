# Combat et volumes de frappe

## Prise en main

| Commande par défaut | Clavier | Xbox / PlayStation |
|---|---|---|
| Léger | J | X / Carré |
| Lourd | K | Y / Triangle |
| Garde et parade | F | LB / L1 |
| Esquive | Ctrl | B / Rond |
| Saut | Espace | A / Croix |

Les touches sont réassignables. Le tampon de 200 ms mémorise la verticale au moment de la pression lourde. L’esquive utilise un tampon plus court de 100 ms pour éviter les doubles départs involontaires. Le gel à l’impact conserve les commandes.

### Routes à essayer dans le bac à sable

| Séquence | Résultat |
|---|---|
| J → J → J | Chaîne initiale terminée par l’uppercut |
| J → K → J | Balayage puis uppercut |
| J → J → K ou J → K → K | Fracture, 110 points de pression contre la garde |
| K → J | Arc lourd puis deuxième attaque légère |
| K → K ou ↑ + K | Ascension |
| Ascension qui touche → Espace → J → J → K | Poursuite en saut, deux volées et projection vers le sol |
| F juste avant le contact → J | Parade puis revers |
| ↓ + K près d’une cible affaiblie | Rupture au sol ou Chute libre en l’air si la tension suffit |

Une touche qui inflige des dégâts ouvre par défaut 140 ms pour passer au maillon suivant ou annuler au sol vers la garde. Ascension autorise aussi le saut pendant cette fenêtre. Un coup bloqué ou manqué doit attendre le délai normal de chaînage de la ressource. L’esquive et le dash gardent leurs propres autorisations au sol. En l’air, trois frappes au maximum avant de toucher le sol limitent les relances.

Le recul horizontal du dernier impact de J2 vaut 80 px/s et J3 avance à 320 px/s à la frame 3. Les légers restent annulables immédiatement. Les bornes de `dash_frames` et `dodge_frames` sont inclusives, avec −1 pour une fin libre. Arc lourd ouvre le dash à F6, Fracture à F8 et Rupture à F7. Rupture ouvre l’esquive à F3.

### Défense

À 60 Hz, l’esquive au neutre dure 15 ticks, dont 9 invulnérables et 5 parfaits au départ. Dès 100 ms, attaque, saut et dash peuvent interrompre le freinage. À 150 ms, une direction maintenue relance la course et la garde maintenue reprend sans nouvelle parade. Une frappe active qui aurait touché la position de départ pendant ces 5 ticks déclenche aussi la récompense parfaite une seule fois (NEAR MISS). La reprise de combo après esquive ou dash exige que le coup précédent ait atteint sa première frame active.

#### Vérifier le timing dans la vue combat

Avec **Maj + F3**, les fenêtres orange décrivent les segments actifs du Grunt. Les repères blancs montrent les contacts prévus sur la trajectoire actuelle. Le trait vert couvre le créneau du perfect. Le bandeau vert vérifie aussi la trajectoire que prendrait une esquive au prochain tick avec la direction maintenue. Une accélération, une chute interrompue ou un changement de côté peuvent donc modifier le délai affiché.

Pour construire une attaque à plusieurs frappes, donner un `hit_group` distinct à chaque vague qui doit pouvoir toucher à nouveau. Réutiliser le même groupe pour plusieurs formes d’un seul coup. Le Grunt coupe la hitbox à la fin de `active_time`, même si la ressource définit des segments au-delà. Les tests de la vue combat construisent ces variantes sur une copie de la ressource de fauchage.

#### Enchaînements après esquive

Le premier perfect ralentit le monde à 25 % pendant 1,5 s hors pause. Une nouvelle réussite conserve ses récompenses sans prolonger le ralenti. Après le retour à vitesse normale, il faut attendre 350 ms avant un autre ralenti. Seule une réussite sur l’esquive en cours autorise une sortie immédiate. Une riposte encore disponible pendant l’esquive suivante respecte le délai normal de 100 ms.

Le ralenti dure 90 ticks physiques à 60 Hz. Il continue pendant le hitstop. La pause suspend les deux effets. Les contacts du même tick sont tous résolus avant le gel et la durée restante la plus longue l’emporte. Le tick de contact est inclus dans la mesure. Pour 65 ms, on compte le contact et trois ticks gelés. Pour 100 ms, on compte le contact et six ticks gelés.

Le fondu de transition garde sa durée normale. Une fois la nouvelle salle chargée, le jeu rétablit la vitesse normale et efface les effets de combat, les commandes en attente et la suite du combo. Un ennemi ajouté dans la salle en cours adopte immédiatement la teinte du ralenti.

- **Traversée**. Le changement de côté se détecte sur le déplacement réel. La première attaque dans les 250 ms vise en priorité la cible dépassée si elle reste proche et accessible. Un mur bloque toujours la frappe.
- **Riposte**. Après J → J actif → esquive parfaite, appuyer sur J pour riposter immédiatement, puis sur J pour sortir le troisième léger. La fenêtre de reprise couvre les 450 ms de riposte. Un dash après la première frame active de la riposte conserve J3. Subir un coup réinitialise la chaîne à J1.
- **Portée**. La riposte donne la priorité à l’attaquant esquivé si le chemin est dégagé, jusqu’à 144 px horizontalement et 56 px verticalement. Au-delà de 104 px horizontaux, elle augmente l’impulsion de 220 px/s au maximum. Les collisions restent actives.
- **En l’air**. Une esquive par passage en l’air, indépendante du dash aérien. Elle interrompt la chute sans ajouter de hauteur. Se poser recharge la capacité. Esquiver après la première volée active permet de reprendre à la deuxième. Une esquive parfaite rend une frappe aérienne (plafond de trois), sans rendre la charge d’esquive.
- **Fatigue**. Les deux premiers départs gardent 320 ms de recharge. Dès le troisième, si chaque intervalle reste inférieur à 650 ms, la recharge passe à 480 ms. Une esquive parfaite retire immédiatement le supplément et remet le compteur à zéro. Le HUD affiche la recharge pénalisée ou une charge aérienne épuisée. Le panneau joueur indique la charge et la série.

La garde protège de face. Les 100 premières millisecondes permettent de parer une frappe, avec 400 ms entre deux ouvertures de parade. Une parade accorde 120 ms de protection, un gel de 55 ms et 500 ms pour contrer. Maintenir F absorbe ensuite les coups jusqu’à épuisement de la garde. Une rupture laisse passer les dégâts. La garde remonte hors blocage après 1,2 s sans impact.

Le Grunt passe en garde bleue pendant 550 ms après sa récupération. Son dos est exposé. Briser ses 100 points de garde garantit au moins 600 ms d’étourdissement. Ces durées suivent le temps de l’ennemi pendant le ralenti.

### Style, tension et exécutions

Le rang va de D à SSS, par paliers de 30. Un coup inédit dans les quatre dernières attaques réussies donne 24 points. La répétition rapporte de moins en moins, puis zéro à partir de trois répétitions dans cet historique. Le style décroît après 1,8 s et perd 60 % sur un coup reçu.

La tension plafonne à 100. Une attaque réussie rapporte 12 points, ou 4 en cas de répétition. Une parade ou esquive parfaite donne 20 points. Une attaque reçue retire 15 points. Plusieurs segments ou victimes du même mouvement ne multiplient pas la prime.

À 60 points, le HUD propose l’exécution sur une cible proche, à 35 % des PV ou moins (seuil arrondi au supérieur et plafonné à 60 PV). Portée horizontale de 96 px et écart vertical maximal de 40 px au sol ou 72 px en l’air. La cible est verrouillée au départ. Les 60 points sont dépensés au contact effectif. Sans cible admissible, la commande utilise la branche lourde normale.

## Réglage et diagnostic

Les fichiers de `data/attacks/` définissent les branches légère et lourde, les temps, les impulsions, la pression sur la garde et les rectangles actifs. Les bornes de chaque segment sont inclusives à 60 Hz. Deux rectangles de même groupe ne touchent chaque combattant qu’une fois, même avec plusieurs zones vulnérables. Deux groupes distincts permettent des impacts successifs.

Les zones vulnérables enregistrent leur déplacement après celui des personnages. Chaque segment teste la translation relative entre deux ticks actifs, y compris si la cible sort du volume. Un changement de direction du pivot ou un déplacement supérieur à 160 px limite le test à la position finale. Les rotations intermédiaires ne sont pas simulées. Le recul utilise le côté initial du contact. Un rayon entre les torses bloque les coups, la visée automatique et les exécutions à travers les murs pleins.

La frise montre de haut en bas les entrées, les frames actives, les cancels disponibles et les contacts. La ligne CANCEL indique les options au tick sélectionné, y compris en récupération.

F3 ouvre le diagnostic. F1 affiche les volumes, F6 fige le jeu et Insert avance d’un tick. La section 09 consigne les entrées, la fenêtre de parade, la confirmation, le rang, la tension et les résultats de contact. Ctrl + F12 exporte la trace.

## Références techniques consultées

- [IKEMEN GO, logique des personnages](https://github.com/ikemen-engine/Ikemen-GO/blob/develop/src/char.go) distingue les contacts, la garde et les budgets de jonglage. Ici, le budget de trois frappes appartient au joueur et se réinitialise à l’atterrissage.
- [FightingICE, FrameData](https://github.com/TeamFightingICE/FightingICE/blob/master/src/struct/FrameData.java) représente les combattants et les attaques à un numéro d’image donné. N08 conserve des valeurs indépendantes des nœuds de scène.
- [Godot 4.8, Area2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Area2D.xml) précise le délai de mise à jour des chevauchements après un déplacement.
- [Shape2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Shape2D.xml) documente le test immédiat `collide_with_motion`.

## Vérification du démarrage

Exécuter `godot --headless --fixed-fps 60 --script tests/boot_level.gd` dans un processus neuf après import. Le test ouvre le niveau via UIRouter, vérifie la salle et le sol, puis maintient la direction droite pendant 15 ticks. Lancer ensuite `godot --headless --fixed-fps 60 --script tests/run_tests.gd`.

## Vérification des fréquences

Après import, lancer `tests/check_combat_fps.sh` pour simuler 30, 60, 120, 144, 240 et 360 FPS avec la physique à 60 Hz. Le test déclenche une esquive contre un Grunt, vérifie la reprise de la poursuite et mesure le déplacement d’un second ennemi à 22,5 puis 90 px/s. Il vérifie aussi le gel avec et sans ralenti et inverse l’ordre de deux impacts simultanés.

Lancer `tests/check_combat_fps.sh --real` pour mesurer les mêmes scénarios en temps réel. La sortie indique la fréquence obtenue et les durées mesurées entre les ticks. La tolérance de mesure est d’une image à la fréquence demandée, plus 3 ms. Les assertions sur le nombre de ticks restent exactes dans les deux modes.

# Combat et volumes de frappe

## Prise en main

| Commande par défaut | Clavier | Xbox / PlayStation |
|---|---|---|
| Léger | J | X / Carré |
| Lourd | K | Y / Triangle |
| Garde et parade | F | LB / L1 |
| Esquive | Ctrl | B / Rond |
| Saut | Espace | A / Croix |

Les touches sont réassignables. Le tampon de 200 ms mémorise la verticale au moment de la pression lourde. Le gel à l’impact conserve les commandes.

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

### Défense

La garde protège de face. Les 100 premières millisecondes permettent de parer une frappe, avec 400 ms entre deux ouvertures de parade. Une parade accorde 120 ms de protection, un gel de 55 ms et 500 ms pour contrer. Maintenir F absorbe ensuite les coups jusqu’à épuisement de la garde. Une rupture laisse passer les dégâts. La garde remonte hors blocage après 1,2 s sans impact.

Le Grunt passe en garde bleue pendant 550 ms après sa récupération. Son dos est exposé. Briser ses 100 points de garde garantit au moins 600 ms d’étourdissement. Ces durées suivent le temps de l’ennemi pendant le ralenti.

### Style, tension et exécutions

Le rang va de D à SSS, par paliers de 30. Un coup inédit dans les quatre dernières attaques réussies donne 24 points. La répétition rapporte de moins en moins, puis zéro à partir de trois répétitions dans cet historique. Le style décroît après 1,8 s et perd 60 % sur un coup reçu.

La tension plafonne à 100. Une attaque réussie rapporte 12 points, ou 4 en cas de répétition. Une parade ou esquive parfaite donne 20 points. Une attaque reçue retire 15 points. Plusieurs segments ou victimes du même mouvement ne multiplient pas la prime.

À 60 points, le HUD propose l’exécution sur une cible proche, à 35 % des PV ou moins (seuil arrondi au supérieur et plafonné à 60 PV). Portée horizontale de 96 px et écart vertical maximal de 40 px au sol ou 72 px en l’air. La cible est verrouillée au départ. Les 60 points sont dépensés au contact effectif. Sans cible admissible, la commande utilise la branche lourde normale.

## Réglage et diagnostic

Les fichiers de `data/attacks/` définissent les branches légère et lourde, les temps, les impulsions, la pression sur la garde et les rectangles actifs. Les bornes de chaque segment sont inclusives à 60 Hz. Deux rectangles de même groupe ne touchent chaque combattant qu’une fois, même avec plusieurs zones vulnérables. Deux groupes distincts permettent des impacts successifs.

Le gestionnaire interroge directement les zones vulnérables après les déplacements, avec un tampon de résultats réutilisé. Il traite la frame zéro et les segments franchis entre deux ticks. Le balayage suit la translation de l’attaquant entre deux ticks actifs jusqu’à 160 px. Il ne reconstitue pas le mouvement relatif complet d’une cible rapide ni les rotations intermédiaires. Le tampon accepte jusqu’à 1 024 intersections par requête.

F3 ouvre le diagnostic. F1 affiche les volumes, F6 fige le jeu et Insert avance d’un tick. La section 09 consigne les entrées, la fenêtre de parade, la confirmation, le rang, la tension et les résultats de contact. Ctrl + F12 exporte la trace.

## Références techniques consultées

- [IKEMEN GO, logique des personnages](https://github.com/ikemen-engine/Ikemen-GO/blob/develop/src/char.go) distingue les contacts, la garde et les budgets de jonglage. Ici, le budget de trois frappes appartient au joueur et se réinitialise à l’atterrissage.
- [FightingICE, FrameData](https://github.com/TeamFightingICE/FightingICE/blob/master/src/struct/FrameData.java) représente les combattants et les attaques à un numéro d’image donné. N08 conserve des valeurs indépendantes des nœuds de scène.
- [Godot 4.8, Area2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/Area2D.xml) précise le délai de mise à jour des chevauchements après un déplacement.
- [PhysicsDirectSpaceState2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/PhysicsDirectSpaceState2D.xml) et [PhysicsIntersectShapeResult2D](https://github.com/godotengine/godot/blob/6b1d9928d/doc/classes/PhysicsIntersectShapeResult2D.xml) documentent la requête immédiate et le tampon réutilisable de Godot 4.8.

Les durées, coûts et dégâts sont des choix de conception pour MantisZero à ajuster en jeu.

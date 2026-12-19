# MantisZero

Hack'n'slash 2D en développement, sous **Godot 4.8** (GDScript), vue de côté.

**Univers** : fantaisie urbaine à Paris et en région parisienne, années 2010-2015.
**Inspirations** : Devil May Cry, No More Heroes, Bayonetta, Castlevania / Super Metroid.
**Mouvement** : parkour + magie légère, kit hybride (base complète, bonus à trouver).

## Lancer le jeu

Ouvrir le projet dans Godot 4.8 et lancer la scène principale (`scenes/levels/level.tscn`), ou :

```
godot res://scenes/levels/level.tscn
```

`scenes/levels/sandbox.tscn` est la scène de test (parcours de mouvement, dummy, grunt) : à lancer avec F6.

## Tests

Suite de tests headless (aucune fenêtre requise) :

```
godot --headless --script tests/run_tests.gd
```

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Courir | A/D ou ←/→ | Stick gauche |
| Sauter | Espace | A / Croix |
| Attaquer | J | X / Carré |
| Dash / air dash | L ou Shift | RB |
| Esquive | Ctrl | B / Rond |
| S'accroupir / ramper | Bas | Stick bas |
| Plan caméra / debug | F3 + touches 1-7 | - |

## Structure

```
scenes/     scènes Godot (player, enemies, levels, ui)
scripts/    GDScript (player, combat, enemies, state_machine, components, data...)
data/       Resources (attaques, mouvement, caméra, salles)
docs/       plan de jeu (docs/plan.md)
tests/      tests headless
```

## Conventions

- GDScript typé quand c'est raisonnable, tabs, `snake_case` pour les fichiers/fonctions, `PascalCase` pour les `class_name`.
- Logique découplée de la présentation : les corps physiques ne sont jamais mirrorés, seuls les pivots visuel/hitbox le sont.
- Le plan détaillé du jeu vit dans [`docs/plan.md`](docs/plan.md).

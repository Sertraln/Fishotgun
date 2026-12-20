# Fishotgun sous Godot

Portage du jeu Fishotgun (version Python/Ursina, dossiers `client/`, `server/` et `shared/`) vers **Godot 4.8**.

## Ouvrir le projet

1. Lancer Godot 4.8.
2. « Importer », choisir `godot/project.godot`.
3. Appuyer sur F5 pour jouer.

Le projet utilise le moteur de rendu « Compatibilité » (OpenGL) : il tourne sur la plupart des PC, y compris sans carte graphique récente.

## Commandes

| Action | Touche (AZERTY) |
| --- | --- |
| Avancer, reculer, gauche, droite | Z, S, Q, D (ou flèches) |
| Courir | Maj |
| Sauter | Espace |
| Interagir | E |
| Pause | Échap |
| Caméra | Souris |

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Organisation

- `assets/` : modèles, textures, musiques, sons, police et données (CSV) repris du projet d'origine.
- `scenes/` : `main_menu.tscn`, `world.tscn`, `player.tscn`.
- `scripts/` : logique du jeu ; `scripts/autoload/` contient `Game` (réglages, touches) et `Music` (musique et ambiance).
- `shaders/` : eau (portée du shader Ursina) et terrain (herbe, roche, sable).

## Avancement

- [x] Étape 1 : monde, terrain avec collisions, arbres, boutique, marchand, points de pêche visibles, lapin avec gravité, saut, pentes et collisions, caméra qui évite le décor, animations avec fondu, musique (playlist aléatoire) et chants d'oiseaux, menu principal et pause.
- [ ] Étape 2 : combat de pêche.
- [ ] Étape 3 : Fishodex, inventaire, boutique, améliorations, sauvegarde.
- [ ] Étape 4 et suivantes : munitions, casino, arrêts de bus, shaders, menus en carnet, paramètres.

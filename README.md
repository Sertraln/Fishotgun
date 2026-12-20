# Fishotgun

Jeu de pêche au fusil à pompe par Rabbit Hole, porté de Python/Ursina vers **Godot 4.8**. L'ancienne version Python reste consultable dans l'historique Git (avant le commit de nettoyage).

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
| Sauter (maintenir pour enchaîner) | Espace |
| Interagir | E |
| Pause | Échap |
| Caméra | Souris |
| Avancer l'heure d'1 h (test) | N |
| Pêche : tirer | Clic gauche |
| Pêche : abandonner | Échap |

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Organisation

Le projet Godot est dans le dossier `godot/`.

- `assets/` : modèles, textures, musiques, sons, police et données (CSV) repris du projet d'origine.
- `scenes/` : `main_menu.tscn`, `world.tscn`, `player.tscn`, `fishing.tscn` (combat de pêche).
- `scripts/` : logique du jeu ; `scripts/autoload/` contient `Game` (réglages, touches, progression), `FishDB` (les 24 poissons et leurs raretés), `Music` (musique et ambiance) et `Transition` (fondu en iris).
- `shaders/` : eau (portée du shader Ursina, partagée entre le monde et l'écran de pêche), terrain (herbe, roche, sable), ciel (skybox d'origine) et iris.

## Avancement

- [x] Étape 1 : monde, terrain avec collisions, arbres, boutique, marchand, points de pêche visibles, lapin avec gravité, saut, pentes et collisions, caméra qui évite le décor, animations avec fondu, musique (playlist aléatoire) et chants d'oiseaux, menu principal et pause.
- [x] Étape 2 : combat de pêche. Au point de pêche, E ouvre l'écran de pêche (transition en iris). Quatre ombres de poissons nagent (75 % abondants, 20 % discrets, 5 % insaisissables) ; le premier tir réussi choisit le poisson, les autres s'enfuient. Garder le viseur près du poisson fait monter la pression (dégâts doublés à partir de 80 %), sinon elle baisse et le poisson s'échappe à 0. Un poisson blessé nage plus vite. Le poisson attrapé est ajouté à l'inventaire (Fishodex à l'étape 3).
- [x] Cycle jour/nuit : une journée dure 24 minutes (1 minute = 1 heure), horloge en haut à droite. Le soleil traverse le ciel, aube et crépuscule orangés, nuit bleutée avec étoiles et lune ; l'eau (monde et pêche) suit la lumière. Réglage dans `Game.day_length_seconds`.
- [ ] Étape 3 : Fishodex, inventaire, boutique, améliorations, sauvegarde.
- [ ] Étape 4 et suivantes : munitions, casino, arrêts de bus, shaders, menus en carnet, paramètres.

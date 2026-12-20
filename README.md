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
| Interagir (pêcher, parler, secouer un arbre, ramasser, prendre le bus, entrer au casino) | E |
| Pause (carte du village) | Échap |
| Zoom de la caméra | Molette |
| Avancer l'heure d'1 h (test) | N |
| Pêche : tirer | Clic gauche |
| Pêche : abandonner | Échap |

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Organisation

Le projet Godot est dans le dossier `godot/`.

- `assets/` : modèles, textures, musiques, sons, police et données (CSV) repris du projet d'origine.
- `scenes/` : `main_menu.tscn` (écran d'accueil sur le village), `world.tscn`, `player.tscn`, `fishing.tscn` (combat de pêche), `casino.tscn` (machine à poissons).
- `scripts/` : logique du jeu ; `scripts/autoload/` contient `Game` (réglages, touches, progression), `FishDB` (les 24 poissons et leurs raretés), `Music` (musique et ambiance) et `Transition` (fondu en iris).
- `shaders/` : eau (portée du shader Ursina, partagée entre le monde et l'écran de pêche), terrain (herbe, roche, sable), ciel (skybox d'origine) et iris.

## Avancement

- [x] Étape 1 : monde, terrain avec collisions, arbres, boutique, marchand, points de pêche visibles, lapin avec gravité, saut, pentes et collisions, caméra qui évite le décor, animations avec fondu, musique (playlist aléatoire) et chants d'oiseaux, menu principal et pause.
- [x] Étape 2 : combat de pêche. Au point de pêche, E ouvre l'écran de pêche (transition en iris). Quatre ombres de poissons nagent (75 % abondants, 20 % discrets, 5 % insaisissables) ; le premier tir réussi choisit le poisson, les autres s'enfuient. Garder le viseur près du poisson fait monter la pression (dégâts doublés à partir de 80 %), sinon elle baisse et le poisson s'échappe à 0. Un poisson blessé nage plus vite. Le poisson attrapé est ajouté à l'inventaire (Fishodex à l'étape 3).
- [x] Cycle jour/nuit : une journée dure 24 minutes (1 minute = 1 heure), horloge en haut à droite. Le soleil traverse le ciel, aube et crépuscule orangés, nuit bleutée avec étoiles et lune ; l'eau (monde et pêche) suit la lumière. Réglage dans `Game.day_length_seconds`.
- [x] Style Animal Crossing (voir le plan dans le projet), sauf la carte qui reste la même :
    - caméra fixe et basse qui suit le lapin (caméra libre possible avec `Game.free_camera = true`) ;
    - monde en rouleau (courbure réglable dans Projet > Paramètres > Shader Globals, `world_curve`) ;
    - ciel bleu à nuages ronds (la skybox peinte reste disponible : `use_painted` dans le matériau du ciel) ;
    - ombrage doux à deux tons, ombres rondes sous le lapin et les arbres, herbe en pavés losanges, falaises à rayures ;
    - arbres ronds provisoires (2 sur 3), à remplacer par un modèle Blender ;
    - ombres de poissons qui nagent aux points de pêche ;
    - lapin qui rebondit en marchant ;
    - bulles de dialogue lettre par lettre avec une voix synthétisée provisoire (le marchand parle) ;
    - heure réelle en option (menu pause), musique selon l'heure (matin, après-midi, soir, nuit), oiseaux le jour seulement ;
    - pluie certains jours, arbres à secouer (écailles), coquillages et étoiles de mer à ramasser sur la plage.
- [x] Proportions revues (arbres ronds plus trapus, sapins plus petits, boutique et marchand réduits), caméra tournée vers le nord (le haut de l'écran = le haut de la carte).
- [x] Arrêts du Fishobus : 5 arrêts (les 4 positions de la branche « bus » d'Ursina + un devant la boutique), on choisit sa destination dans une bulle de dialogue.
- [x] Casino : petit bâtiment provisoire, machine à poissons à trois rouleaux (mises de 10, 50 ou 100 écailles, environ 87 % des mises rendues en moyenne), musique « Casino Magouilles ». On commence avec 100 écailles.
- [x] Écran d'accueil : le logo seul sur le village, caméra qui tourne doucement. Menu pause : carte du village (lapin, boutique, casino, arrêts, points de pêche), infos du jour et boutons (heure réelle, caméra fixe ou libre, écran d'accueil, quitter).
- [ ] Étape 3 : Fishodex, inventaire, boutique, améliorations, sauvegarde.
- [ ] Étape 4 et suivantes : munitions, casino, arrêts de bus, shaders, menus en carnet, paramètres.

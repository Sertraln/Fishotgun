# Fishotgun

Jeu de pêche au fusil à pompe par Rabbit Hole, porté de Python/Ursina vers **Godot 4.8**. L'ancienne version Python reste consultable dans l'historique Git (avant le commit de nettoyage).

## Ouvrir le projet

1. Lancer Godot 4.8.
2. « Importer », choisir `godot/project.godot`.
3. Appuyer sur F5 pour jouer.

Le projet utilise le moteur de rendu « Compatibilité » (OpenGL) : il tourne sur la plupart des PC, y compris sans carte graphique récente.

## Commandes

| Action | Touche (AZERTY) | Manette |
| --- | --- | --- |
| Avancer, reculer, gauche, droite | Z, S, Q, D (ou flèches) | Stick gauche ou croix |
| Courir | Maj | LB, gâchette gauche ou clic du stick gauche |
| Sauter (maintenir pour enchaîner) | Espace | A |
| Interagir, s'asseoir | E | X |
| Fishodex, inventaire et primes | F | Y |
| Carte et guidage à pied | C | Vue |
| Pause et réglages | Échap | Menu |
| Retour dans les menus | Échap | B |
| Naviguer dans les menus | Souris | Croix ou stick gauche, A pour valider |
| Caméra fixe ou libre | Réglages pour choisir, souris en mode libre, molette pour zoomer | Stick droit en mode libre |
| Avancer d’une heure en temps de jeu | N | |
| Pêche : tirer | Clic gauche | Croix pour choisir le poisson, A pour tirer, puis QTE (A, B, X ou Y à temps) |
| Charger ou retirer une cartouche spéciale | R | RB ou gâchette droite |
| Abandonner la pêche | Échap | Menu |
| Récupérer après le retour sur la rive | Clic sur Récupérer ou Entrée | A |

Rendu façon DS (réglages, jauge « Rendu DS » de 0 à 4, 1 par défaut) : image 3D en basse résolution agrandie sans lissage, textures du décor à 64 px au plus proche voisin (celles des personnages gardent leur taille), couleurs sur 5 bits par canal avec un léger tramage. 0 désactive l'effet.

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Une partie

Le menu montre le lac en 3D. Le lapin tient le fusil devant lui et le remet dans son dos quand tu joues.

- Repère les bancs de poissons et les panneaux en bois sur les berges. Sur la minicarte, la tête de lapin indique ta position et la flèche jaune suit la caméra. Sur la carte, choisis un lac pour le rejoindre à pied.
- Vise une des quatre ombres et tire. Suis ta cible pour maintenir la précision. En bas, la tête du lapin est calme, joyeuse (tir réussi, dégâts doublés) ou apeurée (précision basse, plus de munitions). À 80 %, les dégâts doublent. À zéro, le poisson s'échappe.
- Après le retour sur la rive, récupère ta prise. Une animation indique sa rareté. Une prise en attente reste disponible si tu quittes avant de la récupérer.
- Après trois prises dans ce lac, cherche la couronne. Chaque roi rapporte une fois 500 écailles.
- Consulte les fiches des 24 espèces et récupère les primes de collection avec F. Le marchand rachète les prises et améliore le fusil jusqu'au niveau 10. Les fiches restent débloquées après la vente.
- Tu démarres avec 30 tirs. Le marchand vend 20 tirs pour 50 écailles ou 5 cartouches spéciales pour 150. Dans la boutique, chaque produit est une carte (icône, nom, quantité, prix) : un clic achète, ou vend un exemplaire de la prise. Tu obtiens une cartouche spéciale toutes les trois prises. Appuie sur R puis tire pour quadrupler les dégâts et regagner toute la précision en cas de touche.
- Rejoins un des cinq arrêts signalés par un B et appelle le FishoBus avec E. Choisis une destination dans sa bulle. Le trajet est gratuit.
- Secoue chaque pommier une fois par jour. Approche-toi des écailles pour les ramasser. Si les abeilles sortent, fuis pendant dix secondes ou saute dans l’eau. Un K.-O. te ramène devant la boutique avec ton inventaire.
- Une journée dure 24 minutes. Les réglages permettent de suivre l’heure de l’ordinateur et de choisir la caméra. La météo, les coquillages et les arbres se renouvellent à minuit.
- Le menu pause propose la scène de fin : le FishoBus, le trajet, l'accident, puis le logo et les crédits (Échap pour passer, une fois l'accident montré).
- Le Fishodex complet lance la scène de fin la première fois ; ensuite elle reste disponible dans le menu pause.
- Dix trouvailles (clins d'œil à Animal Crossing et à d'autres œuvres) sont cachées dans le village : E pour les examiner, elles s'inscrivent dans le carnet (Fishodex, bouton Trouvailles).
- Console de triche : ↑ ↑ ↓ ↓ ← → ← → B A (ou Ctrl + Maj + V), puis « aide ».
- Au Casino Magouilles, entre avec E puis approche-toi d’un des trois jeux : machine à sous (Espace lance un tour), roulette et course de poissons (mise libre). À 0 écaille, le videur te jette dehors. Échap ramène dans la salle puis au village.

## Chances au casino

Chaque tour a une chance sur deux de rapporter un bénéfice, quelle que soit la mise. Les montants versés incluent la mise.

| Combinaison | Probabilité | Versement pour une mise de 10 | Bilan net |
| --- | ---: | ---: | ---: |
| Trois symboles différents | 50 % | 0 | −10 |
| Paire | 40 % | 15 | +5 |
| Trio | 10 % | 40 | +30 |

## Projet Godot

Le dossier `godot/` contient les scènes, les scripts, les shaders et les ressources. Les positions des 20 bancs de poissons et des arrêts sur la rive sont en coordonnées monde dans `assets/data/pdpeche.csv`. Pour actualiser le relief de la carte après modification du terrain, lancer `godot --headless --script res://tools/bake_atlas.gd` depuis `godot/` puis réimporter `assets/ui/atlas.png`.

Les chemins et les bosquets sont calculés une fois pour toutes par `godot --headless --script res://tools/bake_paths.gd` (depuis `godot/`), qui écrit `assets/textures/terrain/paths.png` (usure de l'herbe et distance à la rive ; les motifs viennent de `mosaic_grass.png` et `mosaic_dirt.png`) et `assets/data/groves.csv` (sapins ajoutés). À relancer, puis réimporter, si le terrain, les arrêts ou les points de pêche bougent. Pour déplacer un sapin ajouté, modifier directement le CSV.

Les barrières suivent la côte et le pied des collines : `xvfb-run godot --rendering-driver opengl3 --script res://tools/bake_fences.gd` (depuis `godot/`, avec un affichage) écrit `assets/data/fences.csv`, un poteau par ligne. À relancer si le terrain, les chemins, les arbres ou les bâtiments bougent. Les clôtures du village sont dessinées à la main dans la constante `YARDS` de cet outil ; un poteau ou un type de panneau se change aussi directement dans le CSV.

La progression et les réglages sont enregistrés dans `user://lake.cfg`, avec une copie de secours `lake.cfg.bak`. Les espèces sont enregistrées par identifiant.

Les variantes de personnages `*_rounded.glb` réutilisent les squelettes et textures des modèles d'origine. Pour les reconstruire après une modification des modèles sources, lancer `python tools/characters.py` depuis `godot/`, puis laisser Godot réimporter les fichiers.

## Vérification

Depuis `godot/`, après import des ressources, lancer `godot --headless --script res://tests/lake_run.gd`. Le test utilise un profil distinct et affiche `LAKE RUN OK` après vérification des berges, des commandes, du dialogue, de la capture, de la sauvegarde, du commerce, du FishoBus, du casino sur 100 000 tours, des écailles et des abeilles.

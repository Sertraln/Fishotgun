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
| Fishodex, inventaire et primes | F |
| Carte, guidage et bus | M |
| Pause et réglages | Échap |
| Caméra | Souris |
| Pêche : tirer | Clic gauche |
| Charger ou retirer une cartouche spéciale | R |
| Abandonner la pêche | Échap |
| Récupérer après le retour sur la rive | Clic sur Récupérer ou Entrée |

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Une partie

Le menu montre le lac en 3D. Le lapin tient le fusil devant lui et le remet dans son dos quand tu joues.

- Repère les bancs de poissons et les panneaux en bois sur les berges. Sur la minicarte, la tête de lapin indique ta position et la flèche jaune suit la caméra. Sur la carte, choisis un lac pour le rejoindre à pied.
- Vise une des quatre ombres et tire. Suis ta cible pour maintenir la pression. À 80 %, les dégâts doublent. À zéro, le poisson s'échappe.
- Après le retour sur la rive, récupère ta prise. Une animation indique sa rareté. Une prise en attente reste disponible si tu quittes avant de la récupérer.
- Le premier poisson d'un lac débloque le bus. Après trois prises dans ce lac, cherche la couronne. Chaque roi rapporte une fois 500 écailles.
- Consulte les fiches des 24 espèces et récupère les primes de collection avec F. Le marchand rachète les prises et améliore le fusil jusqu'au niveau 10. Les fiches restent débloquées après la vente.
- Les tirs ordinaires sont illimités. Tu obtiens une cartouche spéciale toutes les trois prises. Appuie sur R puis tire pour quadrupler les dégâts et regagner toute la pression en cas de touche.

## Projet Godot

Le dossier `godot/` contient les scènes, les scripts, les shaders et les ressources. Les positions des 20 bancs de poissons et des arrêts sur la rive sont en coordonnées monde dans `assets/data/pdpeche.csv`. Le relief de la carte est précalculé dans `assets/ui/atlas.png`.

La progression et les réglages sont enregistrés dans `user://lake.cfg`, avec une copie de secours `lake.cfg.bak`. Les espèces sont enregistrées par identifiant.

Les variantes de personnages `*_rounded.glb` réutilisent les squelettes et textures des modèles d'origine. Pour les reconstruire après une modification des modèles sources, lancer `python tools/characters.py` depuis `godot/`, puis laisser Godot réimporter les fichiers.

## Vérification

Depuis `godot/`, après import des ressources, lancer `godot --headless --script res://tests/lake_run.gd`. Le test utilise un profil distinct et affiche `LAKE RUN OK` après vérification des berges, des commandes, du dialogue, de la capture, de la sauvegarde, du commerce et du bus.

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
| Avancer, reculer, gauche, droite | Z, S, Q, D (ou flèches) | Stick gauche |
| Courir | Maj | Gâchette droite |
| Sauter (maintenir pour enchaîner) | Espace | A |
| Interagir, s'asseoir | E | X |
| Sac, armes et poissons | I ou Tab | Clic du stick gauche |
| Porter ou ranger un poisson du sac | 1 à 9 | LB et RB (poisson d'avant, d'après) |
| Choisir l'appât | X | ↓ |
| Fishodex | F | Croix haut ou Y |
| Carte et guidage à pied (molette : zoom, glisser : déplacer) | M (ou C) | Vue ou croix gauche |
| Enrouler ou dérouler les quêtes | J | R3 |
| Relire les dernières répliques | L | Y pendant un dialogue |
| Mode photo (tout se fige : caméra libre, filtres et poses ; photos dans Images/Fishotgun) | P | Menu pause |
| Pause et réglages | Échap | Menu |
| Retour dans les menus | Échap | B |
| Naviguer dans les menus | Souris | Croix ou stick gauche, A pour valider |
| Tourner la caméra | Souris, molette pour zoomer | Stick droit |
| Avancer d’une heure en temps de jeu | N | |
| Pêche : lancer l'appât, puis tirer | Clic gauche | A |
| Abandonner la pêche | Échap | Menu |
| Mettre la prise dans le sac | Clic gauche | A |

Rendu façon DS (réglages, onglet « Graphismes », bouton « Filtre pixel » pour l'enlever ou le remettre, jauge « Taille des pixels ») : image 3D en gros pixels lus au plus proche voisin, chacun ramené à la couleur la plus proche de la palette du jeu (près de 3000 couleurs, `assets/textures/ds_palette.png`, calculée par `tools/palette.py`). Un tramage entre deux couleurs de la palette simule les nuances. La taille est le côté d'un gros pixel en pixels d'écran : 1 est le plus fin, le dernier dépend de la taille de la fenêtre (5 en 720p, 8 en 1080p). Les textures des objets sont toujours affichées pixel par pixel, sans lissage.

Les options graphiques sont réunies dans l'onglet « Graphismes » des réglages : filtre pixel, contours noirs, plein écran et animations. « Contours noirs : non » masque le trait des personnages, des objets et du Fishobus (paramètre global `outlines`, lu par `shaders/line.gdshader`).

Les touches sont déclarées par position physique : sur un clavier QWERTY, ce sont W, S, A, D.

## Une partie

Le menu montre le lac en 3D. « Jouer » ouvre les trois sauvegardes ; « Effacer » demande confirmation et ne touche qu’à cette partie, les réglages restent. Le lapin tient son arme devant lui et la remet dans son dos quand tu joues.

- On pêche partout le long des rives : approche-toi de l'eau, un banc de poissons vient nager devant toi.
- La carte (M) se tire à la souris et se zoome à la molette ; un clic sur un lac, un arrêt ou un bâtiment ouvre sa fiche, avec « M'y guider ». Le volcan et la Banquise sont cachés sous les nuages tant que tu n'y as pas trouvé un arrêt de FishoBus : ils se dissipent à l'ouverture suivante de la carte.
- Sur la minicarte, la tête de lapin indique ta position et une flèche jaune montre où la caméra regarde. La boussole du haut n'affiche que le Terrier et l'arrêt connu le plus proche, plus ce qui est à moins de 45 m.
- La Grande Mâchoire est un lac d'eau chaude perché au pied d'un volcan. On y monte à pied par le sud-est de la plaine, par le nord, en longeant le Lac Carotte, ou depuis la Banquise. Le plateau a deux autres lacs, plus au nord : le Bain-Marie et la Cocotte. Sa cascade tombe dans le Lac Carotte. Un pont en bois relie ses deux berges juste au-dessus de la cascade ; on peut aussi y pêcher.
- Le monde a trois zones : le village (les trois lacs de la plaine), le volcan et la Banquise. Chaque poisson ne vit que dans la sienne, et chaque zone a les siens dans toutes les raretés. Le Fishodex a un onglet par zone.
- Chaque zone a son boss : le Grand Surgelé dort sous la glace de la Banquise, le Croque-Magma vit dans le volcan, et la Carpe Dorée, au village, ne se montre qu'à qui a battu les deux autres. Le combat du Croque-Magma existe ; pas encore les deux autres : pour l'instant, le Fishodex se complète sans les boss.
- La Banquise est au nord, derrière le casino : on y va à pied par le sentier. On pêche dans le Grand Frisson depuis la rive, et on saute de plaque en plaque jusqu'à la grande, au milieu.
- Le Cœlacanthe d'Obsidienne est l'Impossible du volcan, et ne vit que dans la Cœlacave : une touche sur huit au moins y est la sienne, et il n'a que la moitié de la vie d'un autre Impossible.
- À l'arrivée du bus, on entre dans Scarabourg, le village des scarabées. Scarabienvenue accueille et répond aux questions. Scarabraise, le forgeron, trempe l'arme dans la lave : elle frappe une fois et demie plus fort pendant cinq prises, et un boss compte pour une. Scarabosse, le vieux fou, cherche cinq œufs de phénix cachés dans la zone et donne un indice pour chacun ; quand les cinq éclosent, il offre une plume qui relève une fois par combat de boss.
- Au nord du volcan, les geysers emportent le lapin qui passe dessus. En retombant, il plane, ce qui permet d'aller loin. Le plus gros, la Théière, monte jusqu'à un nuage.
- Près du pont, Scarabert, le scarabée explorateur, propose une suite de missions. Comme tous ceux qui ont une quête pour toi, il porte un gros « ! » jaune ; une bulle, c'est juste pour parler. Contre deux Poissons-pierre, une Koï Magma puis une Murène Merguez, il rend les trois morceaux d'une pioche volcanique (il accepte les poissons en plusieurs fois) ; c'est Scarabraise, à la forge, qui la fabrique. Contre un Cœlacanthe d'Obsidienne, il fait sortir de l'eau des pierres à sauter une à une jusqu'au volcan. Là-bas, un arrêt de FishoBus permet de revenir sans sauter, et un sentier monte à l'entrée du volcan. Le reste de l'île est fermé par un mur invisible (`Volcano.shut`), y compris du côté de la crête de l'est. Le Croque-Magma y attend : on n'entre que si tous les joueurs sont devant la porte et que personne ne pêche. On esquive en marchant et en sautant, on tire quand le cercle se referme. Le combat a deux temps : en armure, il est déjà coriace, et on lui prend surtout de la vie en lui tirant trois fois dans la gueule (trois par lapin) quand il mord la corniche ; puis son armure éclate et il s'enrage, météores et vagues de lave ensemble. Toutes les armes y font les mêmes dégâts. Seul, on a trois vies ; à deux, deux chacun ; à trois ou quatre, une seule. À plusieurs, un lapin à terre revient au bout de dix secondes si un autre tient encore debout. Une fois le boss battu, l'entrée est bouchée pour de bon.
- Le chemin noir de la rive ouest finit devant une grotte bouchée par des éboulis. La pioche volcanique l'ouvre : c'est la Cœlacave, un étang où ne nagent que des poissons volcaniques.
- Choisis un appât (X), lance-le dans l'eau et attends : des ombres viennent tourner, l'une mord, et la couleur du remous annonce sa rareté. Elle bondit ensuite hors de l'eau : tire quand le cercle touche l'anneau doré. Laisse passer les cercles rouges, ce sont des feintes. Un raté est pardonné, au second le poisson s'échappe. On pêche sans changer d'écran, dans les lacs comme dans la Cœlacave. La toute première pêche s'ouvre sur une leçon en cinq pages illustrées, à relire avec J au bord de l'eau.
- Plus un poisson est rare, plus il a de vie, plus il va vite et plus il court loin ; il accélère aussi quand sa vie baisse. Les deux raretés du haut se promènent dans tout le lac, et la caméra recule d'autant. Tant qu'une espèce n'est pas au Fishodex, son nom reste « ??? » pendant le combat.
- Le Fishodex garde les variantes attrapées : la fiche d'un poisson montre sa version normale, Shiny, Golden ou Celestial. Une variante, n'importe laquelle, suffit pour compter l'espèce (100 %) et donne aussi la normale ; les avoir toutes mène à 200 %. Les boss n'en ont pas.
- Au premier bond, on voit si le poisson est spécial : rien pour un poisson normal, des éclats blancs pour un *Shiny* (valeur x1,5), des étoiles dorées pour un *Golden* (x2), des éclats violets et des orbites pour un *Celestial* (x3).
- La taille n'a pas de plafond, mais chaque multiple de plus est huit fois plus rare. Les gros valent davantage et résistent mieux.
- La lance ne coûte rien. Le marchand vend ensuite, dans l'ordre, le pistolet (deux tirs par bond), l'arc (le tir parfait compte double), le harpon (il ralentit le bond suivant), la mitraillette (trois perles par tir) et le fusil à pompe, la meilleure des six. Une arme n'est en vente qu'une fois la précédente au niveau 5 ; ses deux derniers niveaux coûtent à peu près le prix de la suivante, à toi de choisir. Chaque arme a ses propres améliorations, et une peau spéciale au niveau 7 : la Fishotgun, une carpe koï qui recrache un canon, y devient tout en or.
- Le sac a trois places au départ, neuf au plus. Quand il est plein, vends ou relâche une prise pour continuer. Un poisson choisi dans le sac est tenu à deux mains devant le lapin, à sa vraie taille.
- Une prise va dans le sac aussitôt. Si tu quittes le jeu pendant l'animation, elle t'attend à ton retour.
- Avec F, consulte les fiches de toutes les espèces, avec un petit indice pour trouver chacune. Une espèce découverte saute hors du livre, en haut de l'écran, jusqu'à ce que tu ailles la voir ; un clic sur sa fiche enlève l'étiquette « Nouveau ». Le même carnet a un onglet Quêtes (la quête principale, étape par étape, et celles des gens qu'on croise) et un onglet Carte. Les fiches restent débloquées après la vente.
- Il n'y a pas de munitions, ce sont les appâts qu'on use. Tu démarres avec 5 vers de terre, et les miettes de pain sont gratuites et sans limite. Le marchand vend six appâts : chacun change les chances de rareté, la taille ou les mutations. Il t'offre une Carotte d'or, et t'explique à quoi elle sert, quand tu reviens avec ta première prise.
- Il y a quatre arrêts de FishoBus : la boutique, deux au volcan et un à la Banquise. La première fois que tu en atteins un à pied, le FishoBus vient te présenter les environs et l'arrêt est débloqué. Ensuite, appelle-le avec E depuis n'importe quel arrêt et choisis ta destination sur sa carte. Le trajet est gratuit.
- Secoue chaque pommier une fois par jour. Approche-toi des écailles pour les ramasser. Si les abeilles sortent, fuis pendant dix secondes ou saute dans l’eau. Un K.-O. te ramène devant la boutique avec ton sac.
- Une journée dure 24 minutes. La météo, les coquillages et les arbres se renouvellent à minuit.
- Le menu pause propose la scène de fin : le FishoBus, le trajet, l'accident, celui qui attendait derrière le sapin, son GPS et sa route de nuit, une autre ville sous la neige, puis le logo et les crédits. Chaque réplique attend Espace, Entrée, E ou un clic ; Échap met n'importe quelle cinématique en pause, avec « Reprendre » et, une fois l'accident montré, « Passer la scène ». À la fin, « Continuer à jouer » reprend la partie juste avant le départ du bus.
- On joue de 1 à 4 sur le même écran (`scripts/autoload/party.gd`, `scripts/split.gd`). Une manette de plus rejoint avec X (« Appuyez sur X pour rejoindre », dessiné comme sur cette manette : Xbox, PlayStation ou Switch), quand on la branche, au choix du lapin ou dans la pause (X repart, Y change de lapin) ; P1 garde le clavier et la souris, ou prend une manette. L'image est commune tant qu'on est proches, recule quand on s'écarte, puis un rondin la coupe : P1 en haut, P2 et P3 en bas ; elle se recolle quand on se retrouve. Une pause, un dialogue ou une cinématique arrêtent tout le monde. Le FishoBus n'emmène que celui qui l'appelle : il choisit son arrêt et voyage dans sa vue pendant que les autres jouent. Seule la découverte d'un arrêt se regarde à tous, sans déplacer personne. Tant que quelqu'un pêche ou voyage, les scènes plein écran et les portes attendent (`world.busy_mate`). À la pêche, chacun a son poisson et son appât dans sa vue, et voit ceux des autres en fantôme, à leur couleur. Chacun a son sac, ses écailles, ses appâts et ses armes (`Game.kits`), et ses prises valent leur plein prix.
- « Jouer » montre trois parties (`scripts/save_page.gd`, `user://lake.cfg`, `lake_2.cfg`, `lake_3.cfg`) : une place libre est un dessin au crayon, une partie commencée a son image en couleurs (`tools/parties.gd` les photographie dans le jeu ; une seule étape de l'histoire est illustrée pour l'instant). Les réglages suivent le joueur d'une partie à l'autre. On choisit ensuite « Seul ou en coop » ou « Multi en ligne » (images : `tools/salons.gd`).
- En ligne (`scripts/autoload/net.gd`, `pals.gd`, `pal.gd`), P1 crée la partie et donne un code ; de 2 à 4 joueurs, d'ordinateur à ordinateur, sans serveur de jeu. Chacun joue sa propre partie, avec son sac et son Fishodex, et voit les autres dans le même village, sur la carte et la boussole ; l'heure et le temps sont communs, la pause n'arrête que soi. Les scènes de l'histoire se vivent ensemble : tous ceux qui commencent leur histoire la commencent au même moment, un seul fait avancer (P1, ou celui qui est allé voir le marchand) et les autres voient les mêmes répliques et ses réponses. La découverte d'un arrêt aussi : elle attend que personne ne pêche, et un joueur occupé la voit dès qu'il est libre. Les trajets en bus et la fin restent à chacun. Si la box de P1 bloque, le jeu de l'ami affiche un code de retour que P1 tape sur sa page. Derrière une adresse partagée (4G, certains campus), ça ne passe pas : il faudrait un relais. Le code contient l'adresse internet de P1, et le jeu demande cette adresse à un serveur STUN public (Cloudflare, puis Google).
- Là où la souris est libre (pièces, menus, casino), le stick droit promène une patte à la couleur du joueur, et A clique ; le stick gauche ou la croix passent d'un bouton à l'autre (`scripts/ui/pad_hands.gd`).
- Une nouvelle partie s'ouvre sur la nuit de la naissance, racontée par Mamie, puis on choisit son lapin parmi les quatre de la portée (`scripts/hero_pick.gd`, `scripts/kin.gd` ; on peut être plusieurs sur le même le temps d'hésiter, mais P1 ne lance que si chacun a le sien et que les autres sont prêts) ; suivent l'enfance en photos, l'anniversaire, et le Fishodex que Mamie confie pour retrouver les parents (`scripts/intro.gd`). Passer la scène mène quand même au choix ; elle commence ensuite dans le terrier de la famille Clapier, sur deux niveaux. Mamie y tricote dans son fauteuil : on peut lui parler, et elle raconte l'enfance à la demande. Une fois dehors, la boussole en haut de l'écran et sa flèche mènent au marchand, qui offre la lance (pas de pêche avant), puis à l'arrêt Boutique, où le FishoBus présente les environs, puis à la première pêche. D'ici là, rien d'autre ne répond, et un lapin qui s'égare fait demi-tour tout seul. On revient au terrier quand on veut par la porte ronde de la butte, au bord du chemin de l'ouest, à trente pas de la place du village. Dans une pièce (terrier, casino, Bureau), Échap met en pause ; on sort par la porte.
- Au casino, Lionel garde le Bureau derrière un cordon rouge ; il répond à trois questions. Il ne l'ouvre qu'avec un Fishodex complet. En fouillant le Bureau, on trouve un GPS : le FishoBus propose alors le Terminus, qui lance la scène de fin. Ensuite elle reste disponible dans le menu pause.
- Dix trouvailles (clins d'œil à Animal Crossing et à d'autres œuvres) sont cachées dans le village : E pour les examiner, elles s'inscrivent dans le carnet (Fishodex, onglet Clins d'œil).
- Console de triche : ↑ ↑ ↓ ↓ ← → ← → B A (ou Ctrl + Maj + V), puis « help ». Les commandes sont en anglais (`speed` enlève la limite de vitesse, `speed reset` la remet). Les triches et les réglages sont gardés d'une partie à l'autre. `quest 0` à `quest 6` choisit l'étape de la quête de Scarabert (4 : aller à la forge). `flame` trempe l'arme, `eggs` donne les œufs de phénix. `bait 1` à `bait 5` impose la rareté du poisson, `bait` la remet au hasard. Pour tester vite : F1 ouvre la console quand le jeu est lancé depuis Godot, `all` débloque tout, `fishodex 12` donne douze espèces (`fishodex 0` le vide, `fishodex 200` donne aussi toutes les variantes), `tp volcan` ou `tp 30 -8` téléporte, `enter bureau` entre dans une pièce, `fly` vole, `time stop` fige l'heure, `slow 0.3` ralentit, `coop 3` ajoute de fausses manettes pour essayer l'écran partagé à soi seul (clic droit : libère la souris, puis clic sur le lapin ou la vue à conduire ; seulement depuis Godot), `boss`, `boss combat`, `boss mue` (le deuxième temps) et `boss fin` lancent le Croque-Magma à cet endroit et `boss reset` rouvre le volcan ; `ending tree`, `ending road`, `ending town` et `ending credits` lancent la fin à cet endroit ; `intro`, `intro choix`, `intro album` et `intro birthday` font de même pour le début.
- Au Casino Magouilles, entre avec E puis approche-toi d’un des trois jeux : machine à sous (Espace lance un tour), roulette et course de poissons (mise libre). À 0 écaille, Lionel te met dehors. Échap ramène du jeu à la salle ; on en ressort par le tapis.

## Chances au casino

Chaque tour a une chance sur deux de rapporter un bénéfice, quelle que soit la mise. Les montants versés incluent la mise.

| Combinaison | Probabilité | Versement pour une mise de 10 | Bilan net |
| --- | ---: | ---: | ---: |
| Trois symboles différents | 50 % | 0 | −10 |
| Paire | 40 % | 15 | +5 |
| Trio | 10 % | 40 | +30 |

## Projet Godot

Le dossier `godot/` contient les scènes, les scripts, les shaders et les ressources. Les 18 berges où mènent les sentiers et le guidage sont en coordonnées monde dans `assets/data/pdpeche.csv` ; les arrêts de bus et leur présentation sont dans `BUS_STOPS` (`scripts/world.gd`). Pour actualiser le relief de la carte après modification du terrain, lancer `godot --headless --script res://tools/bake_atlas.gd` depuis `godot/` puis réimporter `assets/ui/atlas.png` et `assets/ui/areas.png` (à quel lac appartient chaque coin de la carte). Le même outil dessine le reste de l'île dans `assets/ui/atlas_far.png` ; ajouter `-- far` pour ne refaire que cette image.

Les armes (modèles, chiffres, prix et améliorations) sont dans `scripts/weapons.gd`, les espèces, tailles et mutations dans `scripts/autoload/fish_db.gd`. Les icônes en pixels de la boutique viennent de `tools/bake_icons.gd`. L'étalage derrière le marchand est dans `scripts/shop_stock.gd` : une arme ajoutée au jeu doit y être accrochée à la main.

Le plateau du volcan (forme décrite dans `scripts/volcano.gd`) vient de `tools/bake_volcano.gd`. Si le relief change, relancer les outils dans cet ordre, en réimportant les images entre deux : `bake_volcano`, `bake_shore`, `bake_paths`, `bake_fences`, `bake_stones`, `bake_atlas`. `bake_paths` réécrit aussi `groves.csv` : garder l'ancien fichier pour ne pas replanter les bosquets, ou ajouter `-- chemins` pour ne refaire que les sentiers.

La Banquise suit le même chemin : sa forme (sol, lac, plaques de glace) est dans `scripts/glacier.gd`, qui ne dépend de rien pour que les outils puissent le lire, et son décor dans `scripts/banquise.gd`. `bake_volcano` sculpte les deux régions (`volcan.res` et `banquise.res`).

Les accents, la cédille et les signes (`…`, `•`, flèches) de la police `assets/font/FishoFont.ttf` sont posés sur ses lettres par `python3 tools/accents.py assets/font/FishoFont.ttf` (depuis `godot/`, avec `fonttools`). À relancer si une lettre est redessinée.

Le modèle du FishoBus est sculpté pixel par pixel dans `assets/textures/fish/fishobus.png` par `tools/bake_fishobus.gd` : si le dessin change, relancer l'outil.

La carpe dorée de la fontaine vient de `blender --background --python tools/fontaine.py`, et le curseur (flèche et main) de `godot --headless --script res://tools/souris.gd` (les deux depuis `godot/`, puis réimporter).

La plaine n'a plus que trois lacs (Petit Museau, Lac Carotte, Lac des Pins) : les autres ont été comblés dans `terrain.obj` par `blender --background --python tools/combler.py`, à relancer sur un terrain neuf avant les autres outils. Les poissons des deux raretés du haut sont dessinés par `godot --headless --script res://tools/legendes.gd`, ceux des zones et les boss par `tools/poissons.gd` (`-- nom1 nom2` pour n'en refaire que certains).

Les chemins et les bosquets sont calculés une fois pour toutes par `godot --headless --script res://tools/bake_paths.gd` (depuis `godot/`), qui écrit `assets/textures/terrain/paths.png` (usure de l'herbe et distance à la rive ; les motifs viennent de `mosaic_grass.png` et `mosaic_dirt.png`) et `assets/data/groves.csv` (sapins ajoutés). À relancer, puis réimporter, si le terrain, les arrêts ou les points de pêche bougent. Pour déplacer un sapin ajouté, modifier directement le CSV.

Les barrières suivent la côte et le pied des collines : `xvfb-run godot --rendering-driver opengl3 --script res://tools/bake_fences.gd` (depuis `godot/`, avec un affichage) écrit `assets/data/fences.csv`, un poteau par ligne. À relancer si le terrain, les chemins, les arbres ou les bâtiments bougent. Les clôtures du village sont dessinées à la main dans la constante `YARDS` de cet outil ; un poteau ou un type de panneau se change aussi directement dans le CSV.

Le pont est placé par les constantes `SOUTH` et `NORTH` de `scripts/bridge.gd` (25 m, la longueur du modèle `pont.glb`). S'il bouge, relancer `bake_paths` puis `bake_atlas` : le sentier et la carte le suivent.

Les premiers pas (la lance chez le marchand, l'arrêt Boutique, la première pêche) sont décrits par `Quests.first_steps()` ; la boussole (`scripts/compass.gd`) y mène avec sa flèche. Les limites à ne pas franchir pendant ce temps sont dans `Quests.WAYS`.

Les photos de la leçon de pêche (`scripts/fishing/fish_lesson.gd`) sont prises dans le vrai jeu par `godot --resolution 1920x1080 --script res://tools/lecon_peche.gd`, à relancer puis réimporter si l'interface de pêche change.

Les lapins de la famille vivent par `scripts/alive.gd` (regards, clignements, bouche) et `scripts/grip.gd` (pattes posées sur un objet). Leurs expressions viennent de `tools/bake_faces.gd`, à relancer puis réimporter après `tools/famille.py` ; celles du marchand, de `tools/bake_moods.gd`.

La quête du volcan tient dans `scripts/beetle.gd` (Scarabert), `scripts/ford.gd` (le gué), `scripts/coelacave.gd` (la grotte) et `scripts/crater.gd` (l'intérieur du volcan) ; la grotte et le cratère partagent leur entrée et leur salle dans `scripts/cavern.gd`. Leurs emplacements sont des constantes de `scripts/volcano.gd`, lues aussi par `bake_volcano` et `bake_paths`. Le village est dans `scripts/scarab_town.gd`, ses habitants héritent de `scripts/scarab.gd`, les œufs et leurs cachettes sont dans `scripts/phoenix.gd`, les geysers dans `scripts/geyser.gd` et le nuage dans `scripts/cloud_isle.gd`. Les modèles du village viennent de `tools/scarabees_village.py` (habitants) et `tools/scarabourg.py` (bâtiments, œuf, phénix), lancés comme celui-ci. Les modèles de Scarabert et de la pioche viennent de `blender --background --python tools/scarabee.py`, à lancer depuis `godot/`.

La progression et les réglages sont enregistrés dans `user://lake.cfg`, avec une copie de secours `lake.cfg.bak`. Les espèces sont enregistrées par identifiant.

Les variantes de personnages `*_rounded.glb` réutilisent les squelettes et textures des modèles d'origine. Pour les reconstruire après une modification des modèles sources, lancer `python tools/characters.py` depuis `godot/`, puis laisser Godot réimporter les fichiers. Pour le lapin, lancer plutôt `blender --background --python tools/couture.py` (il recoud aussi les raccords du corps), puis `tools/famille.py` de la même façon : toute la famille, Pruneau compris (`pruneau.glb`, le lapin du joueur), est habillée à partir de lui.

## Vérification

Depuis `godot/`, après import des ressources, lancer `godot --headless --script res://tests/lake_run.gd`. Le test utilise un profil distinct et affiche `LAKE RUN OK` après vérification des armes, des tailles, des mutations, du sac, de la reprise des anciennes sauvegardes, des berges, du volcan, du pont, de la découverte des lacs et des arrêts, des commandes, du dialogue, de la capture, de la sauvegarde, du commerce, du FishoBus, du casino sur 100 000 tours, des écailles et des abeilles.

`res://tests/story_run.gd` joue l'histoire de bout en bout (terrier, premiers pas avec le marchand et le bus, Lionel, tableau, Bureau, GPS, Terminus, scène de fin jusqu'au menu) et affiche `STORY RUN OK`.

`res://tests/coop_run.gd` joue la coop locale avec de fausses manettes (rejoindre, partir, écran coupé et recollé, pêche côte à côte, chacun son sac et sa bourse, bus pris seul, découverte d'un arrêt à tous) et affiche `COOP RUN OK`.

`res://tests/net_run.gd` lance deux jeux sur la même machine, qui se rejoignent avec un code, choisissent leur lapin et se voient dans le village, et affiche `P1 NET RUN OK`. Il ne parle ni à la box ni à internet.

La quête du volcan a son propre test : `godot --headless --script res://tests/quest_run.gd` la joue de bout en bout (poissons de chaque eau, missions, forge, éboulis, grotte, gué sauté dans les deux sens, arrêt et entrée du volcan) et affiche `QUEST RUN OK`.

`res://tests/volcano_run.gd` joue le reste du plateau (vieilles sauvegardes, accueil, trempe, chaque geyser) ; avec `-- oeufs`, il va chercher les cinq œufs au clavier et les fait éclore. Les deux affichent `VOLCANO RUN OK`.

extends Node
## Base de données des poissons et règles de rareté (chargé sous le nom "FishDB").
## Reprise de shared/registry.py et server/fishing_manager.py de la version Ursina.

enum Rarity { ABONDANTS, DISCRETS, INSAISISSABLES, INESPERES, IMPOSSIBLES }
enum Category { COMMUN, CRUSTACE, REQUIN, MAGIQUE, VOLCANIQUE, LEGENDE, POLAIRE, SUCRE, EPICE, METAL }
enum Zone { VILLAGE, VOLCAN, BANQUISE, RUCHE, DESERT, MINE }

## Nom et prix de base de chaque rareté. Le combat se règle dans BaitHunt.RANKS.
const RARITY_STATS := {
	Rarity.ABONDANTS: {"label": "Abondant", "price": 70},
	Rarity.DISCRETS: {"label": "Discret", "price": 220},
	Rarity.INSAISISSABLES: {"label": "Insaisissable", "price": 800},
	Rarity.INESPERES: {"label": "Inespéré", "price": 3000},
	Rarity.IMPOSSIBLES: {"label": "Impossible", "price": 8000},
}

const CATEGORY_SHADOWS := {
	Category.COMMUN: "res://assets/textures/shadows/communs.png",
	Category.CRUSTACE: "res://assets/textures/shadows/crustaces.png",
	Category.REQUIN: "res://assets/textures/shadows/requins.png",
	Category.MAGIQUE: "res://assets/textures/shadows/magiques.png",
	Category.VOLCANIQUE: "res://assets/textures/shadows/communs.png",
	Category.LEGENDE: "res://assets/textures/shadows/magiques.png",
	Category.POLAIRE: "res://assets/textures/shadows/communs.png",
	Category.SUCRE: "res://assets/textures/shadows/communs.png",
	Category.EPICE: "res://assets/textures/shadows/communs.png",
	Category.METAL: "res://assets/textures/shadows/communs.png",
}

## Mutations : elles ne se voient qu'une fois le poisson choisi. « skin » : voir shaders/skins.gdshaderinc.
const MUTATIONS := [
	{"name": "", "value": 1.0, "odds": 0.0, "color": Color("fff4d8")},
	{"name": "Shiny", "value": 1.5, "odds": 0.08, "color": Color("ffffff")},
	{"name": "Golden", "value": 2.0, "odds": 0.03, "color": Color("ffc93c")},
	{"name": "Celestial", "value": 3.0, "odds": 0.008, "color": Color("c79bff")},
]

## « cm » : longueur d'un poisson de taille x1. « hint » : piste donnée par le Fishodex.
## « nature » : famille dont il prend l'ombre et la nage (la sienne par défaut).
## « zone » : la page du Fishodex où il est, et les seules eaux où il vit. « only » : le seul lac de cette zone.
## « boss » : le gardien de sa zone.
const FISH := [
	{"id": "bar_commun", "cm": 70, "name": "Bar Commun", "rarity": Rarity.ABONDANTS, "zone": Zone.VILLAGE, "category": Category.COMMUN, "description": "Un prédateur discret aux reflets d’argent, c'est aussi le préféré des alcoolos.", "hint": "Partout où il y a des pins."},
	{"id": "sardine", "cm": 35, "name": "Sardine", "rarity": Rarity.ABONDANTS, "zone": Zone.VILLAGE, "category": Category.COMMUN, "description": "Petite mais insaisissable, pour ne pas finir serrée.", "hint": "Petite ombre, près des pins."},
	{"id": "barracuda", "cm": 120, "name": "Barracuda", "rarity": Rarity.ABONDANTS, "zone": Zone.VOLCAN, "category": Category.COMMUN, "description": "Une torpille vivante aux dents acérées et au regard glacé.", "hint": "Longe les rives brûlantes de la Grande Friture."},
	{"id": "piranha", "cm": 45, "name": "Piranha", "rarity": Rarity.DISCRETS, "zone": Zone.VILLAGE, "category": Category.COMMUN, "description": "Minuscule monstre des rivières, capable de transformer la panique en carnage.", "hint": "L'Amuse-Bouche, avec un peu de patience."},
	{"id": "poisson_clown", "cm": 38, "name": "Poisson Clown", "rarity": Rarity.DISCRETS, "zone": Zone.VILLAGE, "category": Category.COMMUN, "description": "Le roi comme le bouffon des récifs colorés.", "hint": "Se cache dans la Marinade."},
	{"id": "poisson_lune", "cm": 180, "name": "Poisson Lune", "rarity": Rarity.INSAISISSABLES, "zone": Zone.BANQUISE, "category": Category.COMMUN, "description": "Un géant paisible qui n'orbite plus autour de la terre.", "hint": "Énorme et rare : il flotte entre les glaçons."},
	{"id": "crevette", "cm": 30, "name": "Crevette", "rarity": Rarity.ABONDANTS, "zone": Zone.VILLAGE, "category": Category.CRUSTACE, "description": "Petite acrobate marine, toujours prête à bondir hors du danger.", "hint": "Une ombre à pinces, au Lac Carotte."},
	{"id": "moule", "cm": 30, "name": "Moule", "rarity": Rarity.ABONDANTS, "zone": Zone.VILLAGE, "category": Category.CRUSTACE, "description": "Bien accrochée à son rocher, elle traverse les tempêtes sans bouger d’un pouce.", "hint": "Ne bouge guère, au Lac Carotte."},
	{"id": "crabe", "cm": 50, "name": "Crabe", "rarity": Rarity.DISCRETS, "zone": Zone.VILLAGE, "category": Category.CRUSTACE, "description": "Un guerrier à pinces, toujours prêt à défendre son territoire avec férocité.", "hint": "Marche de travers au Lac Carotte."},
	{"id": "homard", "cm": 60, "name": "Homard", "rarity": Rarity.DISCRETS, "zone": Zone.BANQUISE, "category": Category.CRUSTACE, "description": "Un noble crustacé, arborant une armure rouge et des pinces redoutables.", "hint": "Rouge de froid, au fond du Congélo."},
	{"id": "araignee_de_mer", "cm": 95, "name": "Araignée de mer", "rarity": Rarity.INSAISISSABLES, "zone": Zone.BANQUISE, "category": Category.CRUSTACE, "description": "Un prédateur à huit pattes, se faufilant dans les recoins sombres pour attraper ses proies.", "hint": "Très rare, tapie sous la banquise."},
	{"id": "cracken", "cm": 240, "name": "Cracken", "rarity": Rarity.INSAISISSABLES, "zone": Zone.BANQUISE, "category": Category.CRUSTACE, "description": "Un titan des abysses aux tentacules colossaux, terreur des mers… soumis à quelques problèmes d'addiction.", "hint": "Le Congélo a un très gros locataire."},
	{"id": "baby_shark", "cm": 85, "name": "Baby Shark", "rarity": Rarity.ABONDANTS, "zone": Zone.VILLAGE, "category": Category.REQUIN, "description": "Un petit requin espiègle, ayant traumatisé toute une génération à lui tout seul...", "hint": "Fait ses dents au Lac Carotte."},
	{"id": "requin_tigre", "cm": 190, "name": "Requin Tigre", "rarity": Rarity.ABONDANTS, "zone": Zone.VOLCAN, "category": Category.REQUIN, "description": "Un prédateur redoutable avec des rayures distinctives, capable de s’attaquer à une grande variété de proies, même les plus coriaces.", "hint": "Rayé comme une braise, il rôde près du volcan."},
	{"id": "requin_scie", "cm": 200, "name": "Requin Scie", "rarity": Rarity.ABONDANTS, "zone": Zone.BANQUISE, "category": Category.REQUIN, "description": "Un prédateur à la mâchoire en forme de scie, capable de trancher ses proies en un clin d’œil.", "hint": "Il découpe la glace du Congélo."},
	{"id": "requin_blanc", "cm": 240, "name": "Requin Blanc", "rarity": Rarity.DISCRETS, "zone": Zone.BANQUISE, "category": Category.REQUIN, "description": "Le roi des océans, un prédateur redoutable au sourire terrifiant.", "hint": "Blanc sur blanc : ouvre l'œil, à la banquise."},
	{"id": "tralalero_tralala", "cm": 165, "name": "Tralalero Tralala", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VILLAGE, "category": Category.REQUIN, "description": "Un terrible monstre à 3 pattes, il sème la terreur sur internet et porte des... sneakers?", "hint": "Bruits de sneakers au Lac Carotte…"},
	{"id": "requin_gobelin", "cm": 185, "name": "Requin Gobelin", "rarity": Rarity.INSAISISSABLES, "zone": Zone.BANQUISE, "category": Category.REQUIN, "description": "Un prédateur des profondeurs, aussi connu comme le plus hideux des requins.", "hint": "Si laid qu'il se cache sous la glace."},
	{"id": "poisson_arc_en_ciel", "cm": 110, "name": "Poisson Arc-en-ciel", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VILLAGE, "category": Category.MAGIQUE, "description": "Un poisson légendaire capable de nager à travers les arcs-en-ciel, autrefois connu par tous.", "hint": "Se mire dans la Marinade."},
	{"id": "fishobus", "cm": 220, "name": "Fishobus", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VILLAGE, "category": Category.MAGIQUE, "description": "Un poisson magique en forme de bus, transportant les voyageurs à travers les océans vers des destinations mystérieuses.", "hint": "Il fait halte à la Marinade."},
	{"id": "poisson_joel", "cm": 60, "name": "Poisson Joel", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VILLAGE, "category": Category.MAGIQUE, "description": "Un poisson marginal, très réaliste, et surtout ressemblant étrangement au porte-clés de Joël...", "hint": "Rare, comme son porte-clés. La Marinade."},
	{"id": "raie_ectoplasme", "cm": 170, "name": "Raie Ectoplasme", "rarity": Rarity.INSAISISSABLES, "zone": Zone.BANQUISE, "category": Category.MAGIQUE, "description": "Une raie fantomatique qui glisse dans les eaux sombres en laissant une traînée d’ectoplasme luminescent.", "hint": "Hante les eaux gelées du nord."},
	{"id": "poisson_radioactif", "cm": 80, "name": "Poisson Radioactif", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VOLCAN, "category": Category.MAGIQUE, "description": "Un poisson irradié, émettant une lueur étrange, capable de survivre dans les environnements les plus hostiles.", "hint": "Une lueur louche dans l'eau chaude du volcan."},
	{"id": "magiquarpe", "cm": 90, "name": "Magiquarpe", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VILLAGE, "category": Category.MAGIQUE, "description": "Décevant comme prise... Mais ce poisson cache bien des secrets.", "hint": "Trempette dans la Marinade."},
	{"id": "poisson_pierre", "cm": 40, "name": "Poisson-pierre", "rarity": Rarity.ABONDANTS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il se prend pour un caillou. Les cailloux, eux, ne mordent pas.", "hint": "Un caillou qui nage près du volcan."},
	{"id": "tilapia_natron", "cm": 30, "name": "Tilapia du Natron", "rarity": Rarity.ABONDANTS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il vit dans une eau à 40 degrés et trouve encore le moyen d'avoir froid.", "hint": "Aime l'eau chaude de la Grande Friture."},
	{"id": "cyprinodon_diable", "cm": 30, "name": "Cyprinodon du Diable", "rarity": Rarity.DISCRETS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Tout son peuple tient dans un seul trou d'eau, au fond du désert. Celui-ci a déménagé.", "hint": "Petit et discret, au pied du volcan."},
	{"id": "koi_magma", "cm": 90, "name": "Koï Magma", "rarity": Rarity.DISCRETS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Une carpe porte-bonheur, à condition de ne pas la caresser.", "hint": "Une lueur de lave sous l'eau du volcan."},
	{"id": "baudroie_cratere", "cm": 150, "name": "Baudroie du Cratère", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Elle porte son propre volcan sur le dos. Il est rarement éteint.", "hint": "Rare : suis la lanterne, eaux volcaniques."},
	{"id": "coelacanthe_obsidienne", "cm": 180, "name": "Cœlacanthe d'Obsidienne", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "only": COELACAVE, "description": "On le croyait disparu depuis soixante millions d'années. Il dormait derrière des éboulis.", "hint": "Dort dans une grotte bouchée, au bout du chemin noir."},
	{"id": "axolotl_royal", "cm": 60, "name": "Axolotl Royal", "rarity": Rarity.INESPERES, "zone": Zone.VILLAGE, "category": Category.LEGENDE, "description": "Il règne sur trois cailloux et une algue. Avec beaucoup de bienveillance.", "hint": "Sa Majesté règne sur les lacs du village."},
	{"id": "anguille_orage", "cm": 190, "name": "Anguille d'Orage", "rarity": Rarity.INESPERES, "zone": Zone.VILLAGE, "category": Category.LEGENDE, "nature": Category.COMMUN, "description": "Elle a avalé un éclair quand elle était petite. Elle ne l'a jamais digéré.", "hint": "Si un lac du village crépite, tiens bien ta lance."},
	{"id": "narval_sorbet", "cm": 230, "name": "Narval Sorbet", "rarity": Rarity.INESPERES, "zone": Zone.BANQUISE, "category": Category.LEGENDE, "nature": Category.REQUIN, "description": "Sa corne est à la fraise. Ne la lèche pas, il déteste ça.", "hint": "Il fond au soleil : cherche-le au froid."},
	{"id": "leviathan_poche", "cm": 70, "name": "Léviathan de Poche", "rarity": Rarity.INESPERES, "zone": Zone.VOLCAN, "category": Category.LEGENDE, "description": "La terreur des abysses, en format voyage. Il rugit, mais il faut tendre l'oreille.", "hint": "De minuscules empreintes, dans la cendre."},
	{"id": "baleine_etoilee", "cm": 400, "name": "Baleine Étoilée", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.BANQUISE, "category": Category.LEGENDE, "nature": Category.REQUIN, "description": "Quand elle remonte respirer, il manque un bout du ciel.", "hint": "Compte les étoiles, au-dessus de la banquise."},
	{"id": "lapoisson", "cm": 100, "name": "Lapoisson", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.VILLAGE, "category": Category.LEGENDE, "description": "Des oreilles, des écailles. Personne n'ose lui demander de quel côté de la famille il vient.", "hint": "Un cousin éloigné, venu habiter près du village."},
	{"id": "guppy_braise", "cm": 30, "name": "Guppy Braise", "rarity": Rarity.ABONDANTS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Sa queue brûle depuis toujours. Il nage très vite, au cas où.", "hint": "Une allumette qui frétille, près du volcan."},
	{"id": "raie_plancha", "cm": 110, "name": "Raie Plancha", "rarity": Rarity.DISCRETS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Saisie des deux côtés, rosée au milieu. Elle a choisi le citron elle-même.", "hint": "Ça sent bon le grillé, à la Grande Friture."},
	{"id": "murene_merguez", "cm": 140, "name": "Murène Merguez", "rarity": Rarity.DISCRETS, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Piquante des deux côtés. Ne la pique surtout pas avec une fourchette, elle a horreur de ça.", "hint": "Suis la fumée, au bord de l'eau chaude."},
	{"id": "hippocampe_soufre", "cm": 45, "name": "Hippocampe de Soufre", "rarity": Rarity.INSAISISSABLES, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Il sent l'œuf pourri. Personne n'a encore trouvé les mots pour le lui dire.", "hint": "Pince-toi le nez, près du volcan."},
	{"id": "poisson_phenix", "cm": 95, "name": "Poisson-Phénix", "rarity": Rarity.INESPERES, "zone": Zone.VOLCAN, "category": Category.LEGENDE, "nature": Category.COMMUN, "description": "Il renaît de ses cendres chaque fois qu'on le fait cuire. C'est très décourageant.", "hint": "Une plume brûlante flotte au pied du volcan."},
	{"id": "calamar_fusee", "cm": 160, "name": "Calamar Fusée", "rarity": Rarity.INESPERES, "zone": Zone.VOLCAN, "category": Category.LEGENDE, "nature": Category.MAGIQUE, "description": "Dix bras, un réacteur, et aucun plan de vol.", "hint": "Compte à rebours sous l'eau du volcan…"},
	{"id": "hareng_glacon", "cm": 35, "name": "Hareng Glaçon", "rarity": Rarity.ABONDANTS, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.COMMUN, "description": "Livré déjà surgelé. Il a l'air de trouver ça très bien.", "hint": "Un cube qui nage, au Congélo."},
	{"id": "truite_flocon", "cm": 50, "name": "Truite Flocon", "rarity": Rarity.ABONDANTS, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.COMMUN, "description": "Elle les gobe un par un, et jure qu'ils ont tous un goût différent.", "hint": "Un flocon sous l'eau, à la banquise."},
	{"id": "morue_doudoune", "cm": 90, "name": "Morue en Doudoune", "rarity": Rarity.ABONDANTS, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.COMMUN, "description": "Sa mère lui a dit de se couvrir. Sa mère avait raison.", "hint": "Bien au chaud dans l'eau glacée du nord."},
	{"id": "crabe_moufle", "cm": 45, "name": "Crabe à Moufles", "rarity": Rarity.DISCRETS, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.CRUSTACE, "description": "Il ne pince plus personne, mais il fait de très beaux bonjours.", "hint": "Il salue de loin, au Congélo."},
	{"id": "poisson_manchot", "cm": 70, "name": "Poisson-Manchot", "rarity": Rarity.DISCRETS, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.COMMUN, "description": "Des ailes qui ne volent pas, des nageoires qui glissent. Il fait ce qu'il peut, avec élégance.", "hint": "Il glisse sur le ventre, près de la glace."},
	{"id": "meduse_aurore", "cm": 130, "name": "Méduse Aurore", "rarity": Rarity.INESPERES, "zone": Zone.BANQUISE, "category": Category.LEGENDE, "nature": Category.MAGIQUE, "description": "Les nuits où elle danse, tout le nord croit voir des lumières dans le ciel.", "hint": "Des rideaux de lumière, mais sous l'eau."},
	{"id": "poisson_loupe", "cm": 45, "name": "Poisson-Loupe", "rarity": Rarity.ABONDANTS, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.COMMUN, "only": Pays.CARAMEL, "description": "Tout ce qu'on voit au travers est trop grand. Surtout les petites lignes.", "hint": "Presque invisible, dans le Caramel."},
	{"id": "goujon_pollen", "cm": 35, "name": "Goujon Pollen", "rarity": Rarity.ABONDANTS, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.COMMUN, "description": "Il butine toute la journée. Personne n'a osé lui dire qu'il était un poisson.", "hint": "Il fait « bzz » sous l'eau, chez les abeilles."},
	{"id": "carpe_alveole", "cm": 85, "name": "Carpe Alvéole", "rarity": Rarity.DISCRETS, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.COMMUN, "description": "Chaque écaille est à louer. Eau courante, forcément.", "hint": "Des petites cases dorées, dans le miel."},
	{"id": "sole_tartine", "cm": 60, "name": "Sole Tartine", "rarity": Rarity.INSAISISSABLES, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.COMMUN, "description": "Elle tombe toujours du côté du miel.", "hint": "Elle dort à plat, au fond du sucre."},
	{"id": "espadon_frelon", "cm": 210, "name": "Espadon-Frelon", "rarity": Rarity.INESPERES, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.REQUIN, "description": "Il ne pique qu'une fois. Il le rappelle souvent.", "hint": "Un dard qui dépasse, chez les abeilles."},
	{"id": "meduse_gelee", "cm": 140, "name": "Méduse Gelée Royale", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.MAGIQUE, "description": "On l'appelle Majesté. Elle tremble quand même.", "hint": "Une couronne qui flotte, du côté de Byzzance."},
	{"id": "rouget_harissa", "cm": 40, "name": "Rouget Harissa", "rarity": Rarity.ABONDANTS, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.COMMUN, "description": "Il a goûté l'eau du lac. Il regrette encore.", "hint": "Il fume, là où l'eau pique les yeux."},
	{"id": "fugu_cactus", "cm": 50, "name": "Fugu Cactus", "rarity": Rarity.ABONDANTS, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.COMMUN, "description": "Il a besoin d'un câlin. Personne ne se dévoue.", "hint": "Vert, rond, et mieux vaut ne pas s'asseoir dessus."},
	{"id": "poisson_chameau", "cm": 130, "name": "Poisson-Chameau", "rarity": Rarity.DISCRETS, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.COMMUN, "description": "Il boit une fois par semaine. Il vit pourtant dans l'eau.", "hint": "Deux bosses, au milieu du désert."},
	{"id": "raie_tapis", "cm": 160, "name": "Raie Tapis-Volant", "rarity": Rarity.INSAISISSABLES, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.MAGIQUE, "description": "Trois vœux par jour. Aucun n'a marché.", "hint": "Un tapis qui sèche. Dans l'eau."},
	{"id": "murene_jarre", "cm": 150, "name": "Murène en Jarre", "rarity": Rarity.INESPERES, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.MAGIQUE, "description": "C'est elle qui joue de la flûte. C'est le charmeur qui danse.", "hint": "Tends l'oreille : un petit air, au désert."},
	{"id": "ichtyo_fossile", "cm": 240, "name": "Ichtyo-Fossile", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.REQUIN, "description": "Il a déterré trois paléontologues. Il leur a pris un chapeau.", "hint": "Très vieux, très maigre, sous le sable mouillé."},
	{"id": "goujon_boulon", "cm": 35, "name": "Goujon à Boulon", "rarity": Rarity.ABONDANTS, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.COMMUN, "description": "Il faut un tournevis pour le vider. Personne n'ose.", "hint": "Il tinte contre les cailloux, à la mine."},
	{"id": "loche_taupe", "cm": 45, "name": "Loche-Taupe", "rarity": Rarity.ABONDANTS, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.COMMUN, "description": "Elle ne voit rien, et trouve ça reposant.", "hint": "Elle creuse le fond du lac, à la mine."},
	{"id": "poisson_lanterne", "cm": 75, "name": "Poisson-Lanterne", "rarity": Rarity.DISCRETS, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.COMMUN, "description": "Il fait les trois-huit. Sous l'eau, on ne sait jamais où on en est.", "hint": "Un casque et des cernes, au Papier Alu."},
	{"id": "brochet_canif", "cm": 110, "name": "Brochet Canif", "rarity": Rarity.INSAISISSABLES, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.REQUIN, "description": "Une lame, une scie, un tire-bouchon. Et des dents, au cas où.", "hint": "Il coupe les reflets du Papier Alu."},
	{"id": "poisson_cloche", "cm": 95, "name": "Poisson-Cloche", "rarity": Rarity.INESPERES, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.MAGIQUE, "description": "Il suffit de lui tirer la langue pour qu'il sonne.", "hint": "Ça sonne sous l'eau. Les taupes adorent."},
	{"id": "carpe_diamant", "cm": 120, "name": "Carpe Diamant", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.MAGIQUE, "description": "Incassable. Elle a essayé. L'étiquette est restée dessus.", "hint": "Elle brille plus que le reflet, à la mine."},
	# Les boss : un par zone. On ne les croise pas à la pêche, il faut aller les chercher.
	{"id": "grand_surgele", "cm": 900, "name": "Le Grand Surgelé", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.BANQUISE, "category": Category.POLAIRE, "nature": Category.REQUIN, "boss": true, "description": "Quatre cents millions d'années de sieste, et c'est toi qui le réveilles. Il a gardé le drapeau du dernier qui a essayé.", "hint": "Quelque chose ronfle sous la glace."},
	{"id": "croque_magma", "cm": 1100, "name": "Le Croque-Magma", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.VOLCAN, "category": Category.VOLCANIQUE, "nature": Category.REQUIN, "boss": true, "description": "Il mâche des cailloux et les fait passer avec de la lave. Son dentiste a changé de métier.", "hint": "Il loge à l'intérieur du volcan, sous la lave."},
	{"id": "carpe_doree", "cm": 700, "name": "La Carpe Dorée", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.VILLAGE, "category": Category.LEGENDE, "nature": Category.MAGIQUE, "boss": true, "description": "Tout le village jette des pièces à sa statue depuis toujours. Elle les a comptées, et il en manque une.", "hint": "Elle ne se montre qu'à qui a battu tous les autres."},
	{"id": "saumon_laque", "cm": 800, "name": "Le Saumon Laqué", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.RUCHE, "category": Category.SUCRE, "nature": Category.REQUIN, "boss": true, "description": "Une couche de miel par an, depuis cent ans. Il ne nage plus : il glisse.", "hint": "Il bouche quelque chose, au Grand Sirop."},
	{"id": "anguille_tandoori", "cm": 1300, "name": "L'Anguille Tandoori", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.DESERT, "category": Category.EPICE, "nature": Category.REQUIN, "boss": true, "description": "Marinée cent ans, cuite de tous les côtés. La brochette n'a pas suffi.", "hint": "Elle ne mange que ce qui pique."},
	{"id": "sardine_blindee", "cm": 600, "name": "La Sardine Blindée", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.MINE, "category": Category.METAL, "nature": Category.REQUIN, "boss": true, "description": "Elle a peur de tout. Alors elle a gardé la boîte.", "hint": "Une boîte, au fond de la mine. Il manque la clé."},
	{"id": "don_brochet", "cm": 1250, "name": "Don Magouille", "rarity": Rarity.IMPOSSIBLES, "zone": Zone.VILLAGE, "category": Category.LEGENDE, "nature": Category.REQUIN, "boss": true, "description": "Un brochet. Il ne triche jamais, il est très poli, et il avait peur des hameçons.", "hint": "Il connaît tous les appâts."},
]


func count() -> int:
	return FISH.size()


func get_fish(index: int) -> Dictionary:
	return FISH[index]


func stats(index: int) -> Dictionary:
	return RARITY_STATS[FISH[index]["rarity"]]


func index_of(id: String) -> int:
	for i in FISH.size():
		if FISH[i].id == id:
			return i
	return -1


## Taille d'une prise, en multiple de la longueur de l'espèce. Autour de x1, plus petit et plus grand sont aussi
## rares l'un que l'autre, x1,5 comme x0,5 : chaque écart de 0,5 l'est cinq fois plus. Jamais sous x0,2, et sans plafond en haut.
func roll_size() -> float:
	var off := -log(1.0 - randf()) / log(25.0 - 1.5 * Game.luck)
	return 1.0 + off if randf() < 0.5 else 1.0 - fmod(off, 0.8)


func roll_mutation(boost := 1.0) -> int:
	var roll := randf() / (1.0 + 0.15 * Game.luck) / boost
	for m in [3, 2, 1]:
		roll -= MUTATIONS[m].odds
		if roll < 0.0:
			return m
	return 0


func image_path(index: int) -> String:
	return "res://assets/textures/fish/%s.png" % FISH[index]["id"]


## Famille dont le poisson a l'ombre et la nage.
func nature(index: int) -> int:
	return FISH[index].get("nature", FISH[index].category)


func shadow_path(index: int) -> String:
	return CATEGORY_SHADOWS[nature(index)]


const FAMILIES := ["Poissons", "Crustacés", "Requins", "Créatures magiques", "Poissons volcaniques", "Légendes", "Poissons polaires", "Poissons sucrés", "Poissons épicés", "Poissons de métal"]
const TINTS := [Color("65e2ce"), Color("ff9960"), Color("83caff"), Color("de9aff"), Color("ff7d5c"), Color("ffd35e"), Color("bfe6f5"), Color("ffc95a"), Color("ff8f4d"), Color("b9c6da")]

## Dans l'ordre de Zone : nom et lacs.
const ZONES := [["Le village", [0, 4, 5]], ["Le volcan", [1, 7, 8, COELACAVE]], ["La banquise", [6, Pays.GLACONS]],
	["La ruche", [Pays.GRAND_SIROP, Pays.CARAMEL]], ["Le désert", [Pays.PAPRIKA, Pays.CURCUMA]], ["La mine", [Pays.MIROIR]]]


## Par numéro : nom, familles qu'on y croise le plus, centre, et arrêt de bus dont la découverte révèle le lac.
## Les numéros sont dans les sauvegardes, les berges (pdpeche.csv) et la carte (areas.png) : ne pas les changer.
const LAKES := {
	0: ["Lac Carotte", [Category.CRUSTACE, Category.REQUIN], Vector2(17, 18), "boutique"],
	1: ["La Grande Friture", [Category.VOLCANIQUE], Vector2(98, 84), "volcan"],
	4: ["La Marinade", [Category.COMMUN, Category.MAGIQUE], Vector2(-48, 57), "boutique"],
	5: ["L'Amuse-Bouche", [Category.COMMUN], Vector2(-58, 2), "boutique"],
	7: ["Bain-Marie", [Category.VOLCANIQUE, Category.COMMUN], Vector2(135, 24), "volcan"],
	8: ["La Cocotte", [Category.VOLCANIQUE, Category.MAGIQUE], Vector2(129, -50), "volcan"],
	6: ["Le Congélo", [Category.REQUIN, Category.POLAIRE], Vector2(-9, -94), "glacier"],
	Pays.GLACONS: ["Le Bac à Glaçons", [Category.POLAIRE, Category.CRUSTACE], Vector2(123, -142), "glacier"],
	Pays.GRAND_SIROP: ["Grand Sirop", [Category.SUCRE], Vector2(-199, 26), "ruche"],
	Pays.CARAMEL: ["Le Caramel", [Category.SUCRE], Vector2(-172, -108), "ruche"],
	Pays.PAPRIKA: ["Lac Paprika", [Category.EPICE], Vector2(-128, 225), "desert"],
	Pays.CURCUMA: ["Lac Curcuma", [Category.EPICE], Vector2(-180, 141), "desert"],
	Pays.MIROIR: ["Le Papier Alu", [Category.METAL], Vector2(18, 233), "mine"],
}
## La région sous les nuages de la carte : celle du volcan, au numéro de son lac.
const CLOUDED := 1
const FROZEN := 6
## Les régions qui ont leurs propres nuages, levés le jour où l'on y trouve un arrêt de FishoBus (lake_map.gd).
const SHROUDS := {CLOUDED: &"veil", 7: &"veil", 8: &"veil", FROZEN: &"rime", Pays.GLACONS: &"rime", Pays.GRAND_SIROP: &"honey", Pays.CARAMEL: &"honey",
	Pays.PAPRIKA: &"dune", Pays.CURCUMA: &"dune", Pays.MIROIR: &"mole"}
## L'étang de la grotte. Il n'est pas dans LAKES : la carte n'a que les plans d'eau du dehors.
const COELACAVE := 10


func is_lake(lake: int) -> bool:
	return lake == COELACAVE or LAKES.has(lake)


func lake_families(lake: int) -> Array:
	return [Category.VOLCANIQUE] if lake == COELACAVE else LAKES[lake][1]


func is_boss(index: int) -> bool:
	return FISH[index].has("boss")


## Sa rareté, ou « Boss ».
func label(index: int) -> String:
	return "Boss" if is_boss(index) else stats(index).label


## Peut-on croiser ce poisson ici ? Chacun reste dans sa zone. Dans la grotte, rien que des volcaniques et les légendes.
func lives_in(index: int, lake: int) -> bool:
	var fish: Dictionary = FISH[index]
	if fish.has("boss") or fish.get("only", lake) != lake or not lake in ZONES[fish.zone][1]:
		return false
	return lake != COELACAVE or fish.category in [Category.VOLCANIQUE, Category.LEGENDE]


## Le lac où il se plaît le plus, ou -1 s'il se promène dans toute sa zone.
func home(index: int) -> int:
	var fish: Dictionary = FISH[index]
	for lake: int in ZONES[fish.zone][1]:
		if fish.get("only", lake) == lake and not fish.has("boss") and fish.category in lake_families(lake):
			return lake
	return -1


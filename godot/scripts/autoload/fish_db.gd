extends Node
## Base de données des 30 poissons et règles de rareté (chargé sous le nom "FishDB").
## Reprise de shared/registry.py et server/fishing_manager.py de la version Ursina.

enum Rarity { ABONDANTS, DISCRETS, INSAISISSABLES }
enum Category { COMMUN, CRUSTACE, REQUIN, MAGIQUE, VOLCANIQUE }

## Statistiques de combat par rareté.
## Réglées avec les armes (scripts/weapons.gd) : au fusil, un poisson de taille moyenne tient
## environ 3, 10 ou 30 s au niveau 1, et moitié moins au niveau 7. tests/lake_run.gd le vérifie.
## dash : secondes entre deux coups de queue (0 = jamais).
## speed : vitesse de nage (unités par seconde), turn : vitesse de rotation (degrés par seconde),
## size : taille de la silhouette (1 = taille normale).
const RARITY_STATS := {
	Rarity.ABONDANTS: {"label": "Abondant", "hp": 110, "speed": 4.4, "turn": 110.0, "size": 1.35, "price": 70, "dash": 3.4, "color": Color(1, 1, 1)},
	Rarity.DISCRETS: {"label": "Discret", "hp": 320, "speed": 5.6, "turn": 160.0, "size": 1.1, "price": 220, "dash": 2.3, "color": Color(1.0, 0.84, 0.0)},
	Rarity.INSAISISSABLES: {"label": "Insaisissable", "hp": 950, "speed": 7.6, "turn": 260.0, "size": 1.8, "price": 800, "dash": 1.6, "color": Color(0.7, 0.4, 1.0)},
}

## Chances de tirage de chaque rareté (comme la version Ursina : 75 %, 20 %, 5 %).
const RARITY_WEIGHTS := {Rarity.ABONDANTS: 0.75, Rarity.DISCRETS: 0.20, Rarity.INSAISISSABLES: 0.05}

const CATEGORY_SHADOWS := {
	Category.COMMUN: "res://assets/textures/shadows/communs.png",
	Category.CRUSTACE: "res://assets/textures/shadows/crustaces.png",
	Category.REQUIN: "res://assets/textures/shadows/requins.png",
	Category.MAGIQUE: "res://assets/textures/shadows/magiques.png",
	Category.VOLCANIQUE: "res://assets/textures/shadows/communs.png",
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
## « only » : seul lac où il vit.
const FISH := [
	{"id": "bar_commun", "cm": 70, "name": "Bar Commun", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Un prédateur discret aux reflets d’argent, c'est aussi le préféré des alcoolos.", "hint": "Partout où il y a des pins."},
	{"id": "sardine", "cm": 35, "name": "Sardine", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Petite mais insaisissable, pour ne pas finir serrée.", "hint": "Petite ombre, près des pins."},
	{"id": "barracuda", "cm": 120, "name": "Barracuda", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Une torpille vivante aux dents acérées et au regard glacé.", "hint": "Longe les rives de La Virgule."},
	{"id": "piranha", "cm": 45, "name": "Piranha", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Minuscule monstre des rivières, capable de transformer la panique en carnage.", "hint": "Petit Museau, avec un peu de patience."},
	{"id": "poisson_clown", "cm": 38, "name": "Poisson Clown", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Le roi comme le bouffon des récifs colorés.", "hint": "Se cache au Lac des Pins."},
	{"id": "poisson_lune", "cm": 180, "name": "Poisson Lune", "rarity": Rarity.INSAISISSABLES, "category": Category.COMMUN, "description": "Un géant paisible qui n'orbite plus autour de la terre.", "hint": "Énorme et rare : insiste côté pins."},
	{"id": "crevette", "cm": 30, "name": "Crevette", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Petite acrobate marine, toujours prête à bondir hors du danger.", "hint": "Une ombre à pinces, au Lac Carotte."},
	{"id": "moule", "cm": 30, "name": "Moule", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Bien accrochée à son rocher, elle traverse les tempêtes sans bouger d’un pouce.", "hint": "Ne bouge guère, aux Cisailles."},
	{"id": "crabe", "cm": 50, "name": "Crabe", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un guerrier à pinces, toujours prêt à défendre son territoire avec férocité.", "hint": "Marche de travers au Lac Carotte."},
	{"id": "homard", "cm": 60, "name": "Homard", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un noble crustacé, arborant une armure rouge et des pinces redoutables.", "hint": "Aux Cisailles, quand il veut bien."},
	{"id": "araignee_de_mer", "cm": 95, "name": "Araignée de mer", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un prédateur à huit pattes, se faufilant dans les recoins sombres pour attraper ses proies.", "hint": "Très rare, au fond des Cisailles."},
	{"id": "cracken", "cm": 240, "name": "Cracken", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un titan des abysses aux tentacules colossaux, terreur des mers… soumis à quelques problèmes d'addiction.", "hint": "Le Lac Carotte a un très gros locataire."},
	{"id": "baby_shark", "cm": 85, "name": "Baby Shark", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un petit requin espiègle, ayant traumatisé toute une génération à lui tout seul...", "hint": "Dent de lait, évidemment."},
	{"id": "requin_tigre", "cm": 190, "name": "Requin Tigre", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur redoutable avec des rayures distinctives, capable de s’attaquer à une grande variété de proies, même les plus coriaces.", "hint": "Rayé, il rôde à Dent de lait."},
	{"id": "requin_scie", "cm": 200, "name": "Requin Scie", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur à la mâchoire en forme de scie, capable de trancher ses proies en un clin d’œil.", "hint": "Scie tranquille à Dent de lait."},
	{"id": "requin_blanc", "cm": 240, "name": "Requin Blanc", "rarity": Rarity.DISCRETS, "category": Category.REQUIN, "description": "Le roi des océans, un prédateur redoutable au sourire terrifiant.", "hint": "Dent de lait, un jour de chance."},
	{"id": "tralalero_tralala", "cm": 165, "name": "Tralalero Tralala", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un terrible monstre à 3 pattes, il sème la terreur sur internet et porte des... sneakers?", "hint": "Bruits de sneakers à Dent de lait…"},
	{"id": "requin_gobelin", "cm": 185, "name": "Requin Gobelin", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un prédateur des profondeurs, aussi connu comme le plus hideux des requins.", "hint": "Si laid qu'il se montre peu, au sud."},
	{"id": "poisson_arc_en_ciel", "cm": 110, "name": "Poisson Arc-en-ciel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson légendaire capable de nager à travers les arcs-en-ciel, autrefois connu par tous.", "hint": "Se mire dans le Lac Miroir."},
	{"id": "fishobus", "cm": 220, "name": "Fishobus", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson magique en forme de bus, transportant les voyageurs à travers les océans vers des destinations mystérieuses.", "hint": "Son terminus : la Lune Crochue."},
	{"id": "poisson_joel", "cm": 60, "name": "Poisson Joel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson marginal, très réaliste, et surtout ressemblant étrangement au porte-clés de Joël...", "hint": "Rare, comme son porte-clés. Lac Miroir."},
	{"id": "raie_ectoplasme", "cm": 170, "name": "Raie Ectoplasme", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Une raie fantomatique qui glisse dans les eaux sombres en laissant une traînée d’ectoplasme luminescent.", "hint": "Hante les eaux de la Lune Crochue."},
	{"id": "poisson_radioactif", "cm": 80, "name": "Poisson Radioactif", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson irradié, émettant une lueur étrange, capable de survivre dans les environnements les plus hostiles.", "hint": "Une lueur louche au Lac Miroir."},
	{"id": "magiquarpe", "cm": 90, "name": "Magiquarpe", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Décevant comme prise... Mais ce poisson cache bien des secrets.", "hint": "Trempette à la Lune Crochue."},
	{"id": "poisson_pierre", "cm": 40, "name": "Poisson-pierre", "rarity": Rarity.ABONDANTS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il se prend pour un caillou. Les cailloux, eux, ne mordent pas.", "hint": "Un caillou qui nage près du volcan."},
	{"id": "tilapia_natron", "cm": 30, "name": "Tilapia du Natron", "rarity": Rarity.ABONDANTS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il vit dans une eau à 40 degrés et trouve encore le moyen d'avoir froid.", "hint": "Aime l'eau chaude de la Grande Mâchoire."},
	{"id": "cyprinodon_diable", "cm": 30, "name": "Cyprinodon du Diable", "rarity": Rarity.DISCRETS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Tout son peuple tient dans un seul trou d'eau, au fond du désert. Celui-ci a déménagé.", "hint": "Petit et discret, au pied du volcan."},
	{"id": "koi_magma", "cm": 90, "name": "Koï Magma", "rarity": Rarity.DISCRETS, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Une carpe porte-bonheur, à condition de ne pas la caresser.", "hint": "Une lueur de lave sous l'eau du volcan."},
	{"id": "baudroie_cratere", "cm": 150, "name": "Baudroie du Cratère", "rarity": Rarity.INSAISISSABLES, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Elle porte son propre volcan sur le dos. Il est rarement éteint.", "hint": "Rare : suis la lanterne, eaux volcaniques."},
	{"id": "coelacanthe_obsidienne", "cm": 180, "name": "Cœlacanthe d'Obsidienne", "rarity": Rarity.INSAISISSABLES, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "only": COELACAVE, "description": "On le croyait disparu depuis soixante millions d'années. Il dormait derrière des éboulis.", "hint": "Dort dans une grotte bouchée, au bout du chemin noir."},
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


## Taille d'une prise, en multiple de la longueur de l'espèce. Sans plafond, mais chaque x1
## de plus est huit fois plus rare : x2 une fois sur 13, x3 une sur 100, x5 une sur 7 000.
func roll_size() -> float:
	return 0.75 - log(1.0 - randf()) / log(8.0 - 0.4 * Game.luck)


func roll_mutation(boost := 1.0) -> int:
	var roll := randf() / (1.0 + 0.15 * Game.luck) / boost
	for m in [3, 2, 1]:
		roll -= MUTATIONS[m].odds
		if roll < 0.0:
			return m
	return 0


## Rareté en clair, la même en combat et au moment de la prise.
func rarity_title(index: int) -> String:
	return "Poisson %s" % (stats(index).label as String).to_lower()


func image_path(index: int) -> String:
	return "res://assets/textures/fish/%s.png" % FISH[index]["id"]


## Famille dont le poisson a l'ombre et la nage.
func nature(index: int) -> int:
	return FISH[index].get("nature", FISH[index].category)


func shadow_path(index: int) -> String:
	return CATEGORY_SHADOWS[nature(index)]


const ZONES := ["Bois des pins", "Côte des pinces", "Fosses du sud", "Eaux mystiques", "Eaux volcaniques"]
const FAMILIES := ["Poissons", "Crustacés", "Requins", "Créatures magiques", "Poissons volcaniques"]
const TINTS := [Color("65e2ce"), Color("ff9960"), Color("83caff"), Color("de9aff"), Color("ff7d5c")]


## Nom, famille, centre, et arrêt de bus dont la découverte révèle le lac.
const LAKES := [
	["Lac Carotte", 1, Vector2(17, 18), "est"],
	["Grande Mâchoire", 4, Vector2(98, 84), "volcan"],
	["Les Cisailles", 1, Vector2(101, -40), "est"],
	["Dent de lait", 2, Vector2(-14, 111), "volcan"],
	["Lac des Pins", 0, Vector2(-48, 57), "prairie"],
	["Petit Museau", 0, Vector2(-58, 2), "boutique"],
	["La Virgule", 0, Vector2(-69, -40), "ouest"],
	["Lac Miroir", 3, Vector2(-1, -70), "boutique"],
	["Lune Crochue", 3, Vector2(-56, -122), "ouest"],
]
## L'étang de la grotte. Il n'est pas dans LAKES : la carte n'a que les plans d'eau du dehors.
const COELACAVE := 10


func is_lake(lake: int) -> bool:
	return lake == COELACAVE or lake in range(LAKES.size())


func lake_zone(lake: int) -> int:
	return Category.VOLCANIQUE if lake == COELACAVE else int(LAKES[lake][1])


## Peut-on croiser ce poisson ici ? Les volcaniques ne quittent pas leur eau chaude, où tout le
## monde passe ; dans la grotte, il n'y a qu'eux.
func lives_in(index: int, zone: int, lake := -1) -> bool:
	var fish: Dictionary = FISH[index]
	if fish.get("only", lake) != lake:
		return false
	if fish.category == Category.VOLCANIQUE:
		return zone == Category.VOLCANIQUE
	return lake != COELACAVE


## Une place locale garantie. Au lac miroir et dans la grotte, la magie reste une rencontre rare.
func generate_pool(size := 4, zone := 0, lake := -1) -> Array[int]:
	var pool: Array[int] = []
	for slot in size:
		var roll := randf()
		var rare_chance: float = 0.18 if zone == Category.MAGIQUE or lake == COELACAVE else RARITY_WEIGHTS[Rarity.INSAISISSABLES]
		var rarity := Rarity.INSAISISSABLES
		rare_chance += 0.015*Game.luck
		if roll >= rare_chance:
			rarity = Rarity.DISCRETS if roll < rare_chance + RARITY_WEIGHTS[Rarity.DISCRETS] + 0.025*Game.luck else Rarity.ABONDANTS
		var local: Array[int] = []
		var all: Array[int] = []
		for i in FISH.size():
			if FISH[i].rarity == rarity and lives_in(i, zone, lake):
				all.append(i)
				if FISH[i].category == zone:
					local.append(i)
		var choices := local if not local.is_empty() and (slot == 0 or randf() < 0.66) else all
		var fresh := choices.filter(func(i): return i not in pool)
		pool.append(choices.pick_random() if fresh.is_empty() else fresh.pick_random())
	return pool

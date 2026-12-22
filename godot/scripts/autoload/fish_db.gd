extends Node
## Base de données des 24 poissons et règles de rareté (chargé sous le nom "FishDB").
## Reprise de shared/registry.py et server/fishing_manager.py de la version Ursina.

enum Rarity { ABONDANTS, DISCRETS, INSAISISSABLES }
enum Category { COMMUN, CRUSTACE, REQUIN, MAGIQUE }

## Statistiques de combat par rareté.
## Rééquilibrées par rapport à Ursina (200 / 500 / 1200 PV pour 5 dégâts au niveau 1,
## soit jusqu'à 240 clics) : avec le délai entre deux tirs, un combat dure de 5 à 30 s au niveau 1.
## speed : vitesse de nage (unités par seconde), turn : vitesse de rotation (degrés par seconde),
## size : taille de la silhouette (1 = taille normale).
const RARITY_STATS := {
	Rarity.ABONDANTS: {"label": "Abondant", "hp": 60, "speed": 4.0, "turn": 90.0, "size": 1.5, "price": 100, "color": Color(1, 1, 1)},
	Rarity.DISCRETS: {"label": "Discret", "hp": 150, "speed": 5.0, "turn": 130.0, "size": 1.0, "price": 300, "color": Color(1.0, 0.84, 0.0)},
	Rarity.INSAISISSABLES: {"label": "Insaisissable", "hp": 400, "speed": 8.0, "turn": 260.0, "size": 2.2, "price": 1000, "color": Color(0.7, 0.4, 1.0)},
}

## Chances de tirage de chaque rareté (comme la version Ursina : 75 %, 20 %, 5 %).
const RARITY_WEIGHTS := {Rarity.ABONDANTS: 0.75, Rarity.DISCRETS: 0.20, Rarity.INSAISISSABLES: 0.05}

const CATEGORY_SHADOWS := {
	Category.COMMUN: "res://assets/textures/shadows/communs.png",
	Category.CRUSTACE: "res://assets/textures/shadows/crustaces.png",
	Category.REQUIN: "res://assets/textures/shadows/requins.png",
	Category.MAGIQUE: "res://assets/textures/shadows/magiques.png",
}

const FISH := [
	{"id": "bar_commun", "name": "Bar Commun", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Un prédateur discret aux reflets d’argent, c'est aussi le préféré des alcoolos."},
	{"id": "sardine", "name": "Sardine", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Petite mais insaisissable, pour ne pas finir serrée."},
	{"id": "barracuda", "name": "Barracuda", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Une torpille vivante aux dents acérées et au regard glacé."},
	{"id": "piranha", "name": "Piranha", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Minuscule monstre des rivières, capable de transformer la panique en carnage."},
	{"id": "poisson_clown", "name": "Poisson Clown", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Le roi comme le bouffon des récifs colorés."},
	{"id": "poisson_lune", "name": "Poisson Lune", "rarity": Rarity.INSAISISSABLES, "category": Category.COMMUN, "description": "Un géant paisible qui n'orbite plus autour de la terre."},
	{"id": "crevette", "name": "Crevette", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Petite acrobate marine, toujours prête à bondir hors du danger."},
	{"id": "moule", "name": "Moule", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Bien accrochée à son rocher, elle traverse les tempêtes sans bouger d’un pouce."},
	{"id": "crabe", "name": "Crabe", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un guerrier à pinces, toujours prêt à défendre son territoire avec férocité."},
	{"id": "homard", "name": "Homard", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un noble crustacé, arborant une armure rouge et des pinces redoutables."},
	{"id": "araignee_de_mer", "name": "Araignée de mer", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un prédateur à huit pattes, se faufilant dans les recoins sombres pour attraper ses proies."},
	{"id": "cracken", "name": "Cracken", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un titan des abysses aux tentacules colossaux, terreur des mers… soumis à quelques problèmes d'addiction."},
	{"id": "baby_shark", "name": "Baby Shark", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un petit requin espiègle, ayant traumatisé toute une génération à lui tout seul..."},
	{"id": "requin_tigre", "name": "Requin Tigre", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur redoutable avec des rayures distinctives, capable de s’attaquer à une grande variété de proies, même les plus coriaces."},
	{"id": "requin_scie", "name": "Requin Scie", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur à la mâchoire en forme de scie, capable de trancher ses proies en un clin d’œil."},
	{"id": "requin_blanc", "name": "Requin Blanc", "rarity": Rarity.DISCRETS, "category": Category.REQUIN, "description": "Le roi des océans, un prédateur redoutable au sourire terrifiant."},
	{"id": "tralalero_tralala", "name": "Tralalero Tralala", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un terrible monstre à 3 pattes, il sème la terreur sur internet et porte des... sneakers?"},
	{"id": "requin_gobelin", "name": "Requin Gobelin", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un prédateur des profondeurs, aussi connu comme le plus hideux des requins."},
	{"id": "poisson_arc_en_ciel", "name": "Poisson Arc-en-ciel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson légendaire capable de nager à travers les arcs-en-ciel, autrefois connu par tous."},
	{"id": "fishobus", "name": "Fishobus", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson magique en forme de bus, transportant les voyageurs à travers les océans vers des destinations mystérieuses."},
	{"id": "poisson_joel", "name": "Poisson Joel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson marginal, très réaliste, et surtout ressemblant étrangement au porte-clés de Joël..."},
	{"id": "raie_ectoplasme", "name": "Raie Ectoplasme", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Une raie fantomatique qui glisse dans les eaux sombres en laissant une traînée d’ectoplasme luminescent."},
	{"id": "poisson_radioactif", "name": "Poisson Radioactif", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson irradié, émettant une lueur étrange, capable de survivre dans les environnements les plus hostiles."},
	{"id": "magiquarpe", "name": "Magiquarpe", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Décevant comme prise... Mais ce poisson cache bien des secrets."},]


func count() -> int:
	return FISH.size()


func get_fish(index: int) -> Dictionary:
	return FISH[index]


func stats(index: int) -> Dictionary:
	return RARITY_STATS[FISH[index]["rarity"]]


## Rareté en clair, la même en combat et au moment de la prise.
func rarity_title(index: int) -> String:
	return "Poisson %s" % (stats(index).label as String).to_lower()


func image_path(index: int) -> String:
	return "res://assets/textures/fish/%s.png" % FISH[index]["id"]


func shadow_path(index: int) -> String:
	return CATEGORY_SHADOWS[FISH[index]["category"]]


const ZONES := ["Bois des pins", "Côte des pinces", "Fosses du sud", "Eaux mystiques"]
const FAMILIES := ["Poissons", "Crustacés", "Requins", "Créatures magiques"]
const TINTS := [Color("65e2ce"), Color("ff9960"), Color("83caff"), Color("de9aff")]


const LAKES := [
	["Lac Carotte", 1, Vector2(17, 18)],
	["Grande Mâchoire", 2, Vector2(98, 84)],
	["Les Cisailles", 1, Vector2(101, -40)],
	["Dent de lait", 2, Vector2(-14, 111)],
	["Lac des Pins", 0, Vector2(-48, 57)],
	["Petit Museau", 0, Vector2(-58, 2)],
	["La Virgule", 0, Vector2(-69, -40)],
	["Lac Miroir", 3, Vector2(-1, -70)],
	["Lune Crochue", 3, Vector2(-56, -122)],
]


## Une place locale garantie. Au lac miroir, la magie reste une rencontre rare.
func generate_pool(size := 4, zone := 0) -> Array[int]:
	var pool: Array[int] = []
	for slot in size:
		var roll := randf()
		var rare_chance: float = 0.18 if zone == Category.MAGIQUE else RARITY_WEIGHTS[Rarity.INSAISISSABLES]
		var rarity := Rarity.INSAISISSABLES
		rare_chance += 0.015*Game.luck
		if roll >= rare_chance:
			rarity = Rarity.DISCRETS if roll < rare_chance + RARITY_WEIGHTS[Rarity.DISCRETS] + 0.025*Game.luck else Rarity.ABONDANTS
		var local: Array[int] = []
		var all: Array[int] = []
		for i in FISH.size():
			if FISH[i].rarity == rarity:
				all.append(i)
				if FISH[i].category == zone:
					local.append(i)
		var choices := local if not local.is_empty() and (slot == 0 or randf() < 0.66) else all
		var fresh := choices.filter(func(i): return i not in pool)
		pool.append(choices.pick_random() if fresh.is_empty() else fresh.pick_random())
	return pool

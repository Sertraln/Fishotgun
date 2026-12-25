extends Node
## Base de données des poissons et règles de rareté (chargé sous le nom "FishDB").
## Reprise de shared/registry.py et server/fishing_manager.py de la version Ursina.

enum Rarity { ABONDANTS, DISCRETS, INSAISISSABLES, INESPERES, IMPOSSIBLES }
enum Category { COMMUN, CRUSTACE, REQUIN, MAGIQUE, VOLCANIQUE, LEGENDE }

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
	{"id": "barracuda", "cm": 120, "name": "Barracuda", "rarity": Rarity.ABONDANTS, "category": Category.COMMUN, "description": "Une torpille vivante aux dents acérées et au regard glacé.", "hint": "Longe les rives du Lac des Pins."},
	{"id": "piranha", "cm": 45, "name": "Piranha", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Minuscule monstre des rivières, capable de transformer la panique en carnage.", "hint": "Petit Museau, avec un peu de patience."},
	{"id": "poisson_clown", "cm": 38, "name": "Poisson Clown", "rarity": Rarity.DISCRETS, "category": Category.COMMUN, "description": "Le roi comme le bouffon des récifs colorés.", "hint": "Se cache au Lac des Pins."},
	{"id": "poisson_lune", "cm": 180, "name": "Poisson Lune", "rarity": Rarity.INSAISISSABLES, "category": Category.COMMUN, "description": "Un géant paisible qui n'orbite plus autour de la terre.", "hint": "Énorme et rare : insiste côté pins."},
	{"id": "crevette", "cm": 30, "name": "Crevette", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Petite acrobate marine, toujours prête à bondir hors du danger.", "hint": "Une ombre à pinces, au Lac Carotte."},
	{"id": "moule", "cm": 30, "name": "Moule", "rarity": Rarity.ABONDANTS, "category": Category.CRUSTACE, "description": "Bien accrochée à son rocher, elle traverse les tempêtes sans bouger d’un pouce.", "hint": "Ne bouge guère, au Lac Carotte."},
	{"id": "crabe", "cm": 50, "name": "Crabe", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un guerrier à pinces, toujours prêt à défendre son territoire avec férocité.", "hint": "Marche de travers au Lac Carotte."},
	{"id": "homard", "cm": 60, "name": "Homard", "rarity": Rarity.DISCRETS, "category": Category.CRUSTACE, "description": "Un noble crustacé, arborant une armure rouge et des pinces redoutables.", "hint": "Au Lac Carotte, quand il veut bien."},
	{"id": "araignee_de_mer", "cm": 95, "name": "Araignée de mer", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un prédateur à huit pattes, se faufilant dans les recoins sombres pour attraper ses proies.", "hint": "Très rare, au fond du Lac Carotte."},
	{"id": "cracken", "cm": 240, "name": "Cracken", "rarity": Rarity.INSAISISSABLES, "category": Category.CRUSTACE, "description": "Un titan des abysses aux tentacules colossaux, terreur des mers… soumis à quelques problèmes d'addiction.", "hint": "Le Lac Carotte a un très gros locataire."},
	{"id": "baby_shark", "cm": 85, "name": "Baby Shark", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un petit requin espiègle, ayant traumatisé toute une génération à lui tout seul...", "hint": "Fait ses dents au Lac Carotte."},
	{"id": "requin_tigre", "cm": 190, "name": "Requin Tigre", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur redoutable avec des rayures distinctives, capable de s’attaquer à une grande variété de proies, même les plus coriaces.", "hint": "Rayé, il rôde au Lac Carotte."},
	{"id": "requin_scie", "cm": 200, "name": "Requin Scie", "rarity": Rarity.ABONDANTS, "category": Category.REQUIN, "description": "Un prédateur à la mâchoire en forme de scie, capable de trancher ses proies en un clin d’œil.", "hint": "Scie tranquille au Lac Carotte."},
	{"id": "requin_blanc", "cm": 240, "name": "Requin Blanc", "rarity": Rarity.DISCRETS, "category": Category.REQUIN, "description": "Le roi des océans, un prédateur redoutable au sourire terrifiant.", "hint": "Lac Carotte, un jour de chance."},
	{"id": "tralalero_tralala", "cm": 165, "name": "Tralalero Tralala", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un terrible monstre à 3 pattes, il sème la terreur sur internet et porte des... sneakers?", "hint": "Bruits de sneakers au Lac Carotte…"},
	{"id": "requin_gobelin", "cm": 185, "name": "Requin Gobelin", "rarity": Rarity.INSAISISSABLES, "category": Category.REQUIN, "description": "Un prédateur des profondeurs, aussi connu comme le plus hideux des requins.", "hint": "Si laid qu'il se montre peu. Lac Carotte."},
	{"id": "poisson_arc_en_ciel", "cm": 110, "name": "Poisson Arc-en-ciel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson légendaire capable de nager à travers les arcs-en-ciel, autrefois connu par tous.", "hint": "Se mire dans le Lac des Pins."},
	{"id": "fishobus", "cm": 220, "name": "Fishobus", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson magique en forme de bus, transportant les voyageurs à travers les océans vers des destinations mystérieuses.", "hint": "Il fait halte au Lac des Pins."},
	{"id": "poisson_joel", "cm": 60, "name": "Poisson Joel", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson marginal, très réaliste, et surtout ressemblant étrangement au porte-clés de Joël...", "hint": "Rare, comme son porte-clés. Lac des Pins."},
	{"id": "raie_ectoplasme", "cm": 170, "name": "Raie Ectoplasme", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Une raie fantomatique qui glisse dans les eaux sombres en laissant une traînée d’ectoplasme luminescent.", "hint": "Hante les eaux du Lac des Pins."},
	{"id": "poisson_radioactif", "cm": 80, "name": "Poisson Radioactif", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Un poisson irradié, émettant une lueur étrange, capable de survivre dans les environnements les plus hostiles.", "hint": "Une lueur louche au Lac des Pins."},
	{"id": "magiquarpe", "cm": 90, "name": "Magiquarpe", "rarity": Rarity.INSAISISSABLES, "category": Category.MAGIQUE, "description": "Décevant comme prise... Mais ce poisson cache bien des secrets.", "hint": "Trempette au Lac des Pins."},
	{"id": "poisson_pierre", "cm": 40, "name": "Poisson-pierre", "rarity": Rarity.ABONDANTS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il se prend pour un caillou. Les cailloux, eux, ne mordent pas.", "hint": "Un caillou qui nage près du volcan."},
	{"id": "tilapia_natron", "cm": 30, "name": "Tilapia du Natron", "rarity": Rarity.ABONDANTS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Il vit dans une eau à 40 degrés et trouve encore le moyen d'avoir froid.", "hint": "Aime l'eau chaude de la Grande Mâchoire."},
	{"id": "cyprinodon_diable", "cm": 30, "name": "Cyprinodon du Diable", "rarity": Rarity.DISCRETS, "category": Category.VOLCANIQUE, "nature": Category.COMMUN, "description": "Tout son peuple tient dans un seul trou d'eau, au fond du désert. Celui-ci a déménagé.", "hint": "Petit et discret, au pied du volcan."},
	{"id": "koi_magma", "cm": 90, "name": "Koï Magma", "rarity": Rarity.DISCRETS, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Une carpe porte-bonheur, à condition de ne pas la caresser.", "hint": "Une lueur de lave sous l'eau du volcan."},
	{"id": "baudroie_cratere", "cm": 150, "name": "Baudroie du Cratère", "rarity": Rarity.INSAISISSABLES, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "description": "Elle porte son propre volcan sur le dos. Il est rarement éteint.", "hint": "Rare : suis la lanterne, eaux volcaniques."},
	{"id": "coelacanthe_obsidienne", "cm": 180, "name": "Cœlacanthe d'Obsidienne", "rarity": Rarity.INSAISISSABLES, "category": Category.VOLCANIQUE, "nature": Category.MAGIQUE, "only": COELACAVE, "description": "On le croyait disparu depuis soixante millions d'années. Il dormait derrière des éboulis.", "hint": "Dort dans une grotte bouchée, au bout du chemin noir."},
	{"id": "axolotl_royal", "cm": 60, "name": "Axolotl Royal", "rarity": Rarity.INESPERES, "category": Category.LEGENDE, "description": "Il règne sur trois cailloux et une algue. Avec beaucoup de bienveillance.", "hint": "Sa Majesté se déplace où bon lui semble."},
	{"id": "anguille_orage", "cm": 190, "name": "Anguille d'Orage", "rarity": Rarity.INESPERES, "category": Category.LEGENDE, "nature": Category.COMMUN, "description": "Elle a avalé un éclair quand elle était petite. Elle ne l'a jamais digéré.", "hint": "Si l'eau crépite, tiens bien ta lance."},
	{"id": "narval_sorbet", "cm": 230, "name": "Narval Sorbet", "rarity": Rarity.INESPERES, "category": Category.LEGENDE, "nature": Category.REQUIN, "description": "Sa corne est à la fraise. Ne la lèche pas, il déteste ça.", "hint": "Il fond au soleil, alors il ne traîne pas."},
	{"id": "leviathan_poche", "cm": 70, "name": "Léviathan de Poche", "rarity": Rarity.IMPOSSIBLES, "category": Category.LEGENDE, "description": "La terreur des abysses, en format voyage. Il rugit, mais il faut tendre l'oreille.", "hint": "On n'a retrouvé que ses minuscules empreintes."},
	{"id": "baleine_etoilee", "cm": 400, "name": "Baleine Étoilée", "rarity": Rarity.IMPOSSIBLES, "category": Category.LEGENDE, "nature": Category.REQUIN, "description": "Quand elle remonte respirer, il manque un bout du ciel.", "hint": "Compte les étoiles : il en manque ?"},
	{"id": "lapoisson", "cm": 100, "name": "Lapoisson", "rarity": Rarity.IMPOSSIBLES, "category": Category.LEGENDE, "description": "Des oreilles, des écailles. Personne n'ose lui demander de quel côté de la famille il vient.", "hint": "Un cousin éloigné. Très éloigné."},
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


const FAMILIES := ["Poissons", "Crustacés", "Requins", "Créatures magiques", "Poissons volcaniques", "Légendes"]
const TINTS := [Color("65e2ce"), Color("ff9960"), Color("83caff"), Color("de9aff"), Color("ff7d5c"), Color("ffd35e")]


## Par numéro : nom, familles qu'on y croise le plus, centre, et arrêt de bus dont la découverte révèle le lac.
## Les numéros sont dans les sauvegardes, les berges (pdpeche.csv) et la carte (areas.png) : ne pas les changer.
const LAKES := {
	0: ["Lac Carotte", [Category.CRUSTACE, Category.REQUIN], Vector2(17, 18), "boutique"],
	1: ["Grande Mâchoire", [Category.VOLCANIQUE], Vector2(98, 84), "volcan"],
	4: ["Lac des Pins", [Category.COMMUN, Category.MAGIQUE], Vector2(-48, 57), "boutique"],
	5: ["Petit Museau", [Category.COMMUN], Vector2(-58, 2), "boutique"],
}
## La région sous les nuages de la carte : celle du volcan, au numéro de son lac.
const CLOUDED := 1
## L'étang de la grotte. Il n'est pas dans LAKES : la carte n'a que les plans d'eau du dehors.
const COELACAVE := 10


func is_lake(lake: int) -> bool:
	return lake == COELACAVE or LAKES.has(lake)


func lake_families(lake: int) -> Array:
	return [Category.VOLCANIQUE] if lake == COELACAVE else LAKES[lake][1]


## Peut-on croiser ce poisson ici ? Les volcaniques ne quittent pas leur eau chaude, où tout le
## monde passe ; dans la grotte, il n'y a qu'eux. Les légendes, elles, vont où elles veulent.
func lives_in(index: int, lake: int) -> bool:
	var fish: Dictionary = FISH[index]
	if fish.get("only", lake) != lake:
		return false
	if fish.category == Category.VOLCANIQUE:
		return Category.VOLCANIQUE in lake_families(lake)
	return lake != COELACAVE or fish.category == Category.LEGENDE


class_name Kin
extends RefCounted
## Les quatre de la portée : celui qu'on choisit au début du jeu (intro.gd) est celui qu'on joue.
## Dans l'ordre de Den.KIDS, qui donne leur nom et leur couleur.

## mark : sa tête sur la minimap et la boussole (tools/reperes.gd) ; size : taille dans le jeu, Pruneau servant de mesure ; coat : à quoi on le reconnaît ; about : son caractère.
## « word » : ce que Mamie en dit au-dessus du panier, et ce qu'en dit un client du Terminus, au mot près.
const LIST := [
	{"id": "pruneau", "size": 1.0, "model": preload("res://assets/models/pruneau.glb"), "face": preload("res://assets/ui/portraits/pruneau.png"), "mark": preload("res://assets/ui/minimap/tete_pruneau.png"),
		"coat": "Pelage blanc, une tache sur l'œil", "about": "Pose cent questions et retient toutes les réponses. Ne lâche jamais une promesse, ni un goûter.",
		"word": "Tendre comme tout, Pruneau. On n'en ferait qu'une bouchée."},
	{"id": "civet", "size": 1.07, "model": preload("res://assets/models/civet.glb"), "face": preload("res://assets/ui/portraits/civet.png"), "mark": preload("res://assets/ui/minimap/tete_civet.png"),
		"coat": "Pelage chocolat, une oreille qui tombe", "about": "Le calme en personne. Dort n'importe où, se réveille à l'odeur de la soupe, et partage toujours. Presque.",
		"word": "Laissons reposer Civet. Demain, ce sera encore meilleur."},
	{"id": "terrine", "size": 0.94, "model": preload("res://assets/models/terrine.glb"), "face": preload("res://assets/ui/portraits/terrine.png"), "mark": preload("res://assets/ui/minimap/tete_terrine.png"),
		"coat": "Pelage gris-bleu, une fleur à l'oreille", "about": "Trois idées d'avance sur tout le monde, et un petit sourire en coin. Sait très bien qui a fini le gâteau.",
		"word": "Un peu froide au début, Terrine. Mais à l'intérieur, il n'y a que du bon."},
	{"id": "moutarde", "size": 0.86, "model": preload("res://assets/models/moutarde.glb"), "face": preload("res://assets/ui/portraits/moutarde.png"), "mark": preload("res://assets/ui/minimap/tete_moutarde.png"),
		"coat": "Pelage roux, un épi que rien n'aplatit", "about": "Saute d'abord, regarde ensuite. La plus grande taille de la portée, à condition de compter les oreilles.",
		"word": "Ah, Moutarde ! Il en faut très peu pour que ça monte au nez."},
]

## La couleur de leur pelage.
const FUR := [Color("fff6ea"), Color("74452f"), Color("7389ab"), Color("ee9636")]
## La couleur de P1, P2, P3 et P4.
const SEATS := [Color("e5534b"), Color("4b8fe5"), Color("4fae52"), Color("f2c230")]


## La place du joueur dans la liste.
static func hero() -> int:
	return maxi(0, LIST.find_custom(func(one): return one.id == Game.hero))


static func title(i := hero()) -> String:
	return Den.KIDS[i][0]


## Ceux qu'on joue d'abord, P1 en tête, puis les autres dans l'ordre.
static func cast() -> Array:
	return Party.cast() + range(4).filter(func(i): return not i in Party.cast())

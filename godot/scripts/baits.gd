class_name Baits
## Les appâts de la nouvelle pêche : ce qu'ils coûtent et ce qu'ils changent au tirage.
## luck : chances de rareté multipliées ; night, rain : encore multipliées la nuit, sous la pluie ;
## size : taille multipliée ; shine : chances de mutation multipliées ; floor : cran garanti (BaitHunt.RANKS).
## Prix réglés par simulation : chacun rapporte à sa façon, et les plus chers ne paient qu'avec une bonne arme.

## Toujours là, même sans une écaille : on peut pêcher quoi qu'il arrive.
const FREE := "miettes"
const LIST := {
	"miettes": {"name": "Miettes de pain", "note": "Le reste du casse-croûte.", "price": 0, "pack": 0, "luck": 0.5, "night": 1.0, "rain": 1.0, "size": 1.0, "shine": 1.0, "floor": 0, "tint": Color("d9a860")},
	"ver": {"name": "Ver de terre", "note": "Le classique. Il sort quand il pleut.", "price": 40, "pack": 10, "luck": 1.0, "night": 1.0, "rain": 1.5, "size": 1.0, "shine": 1.0, "floor": 0, "tint": Color("e08a86")},
	"luisant": {"name": "Ver luisant", "note": "La nuit, on ne voit que lui.", "price": 240, "pack": 6, "luck": 1.2, "night": 1.7, "rain": 1.0, "size": 1.0, "shine": 1.0, "floor": 0, "tint": Color("8fdc5a")},
	"maki": {"name": "Maki", "note": "Les gros morceaux en raffolent.", "price": 300, "pack": 5, "luck": 1.4, "night": 1.0, "rain": 1.0, "size": 1.3, "shine": 1.0, "floor": 0, "tint": Color("ff9a78")},
	"disco": {"name": "Boule à facettes", "note": "Ils viennent pour danser.", "price": 400, "pack": 5, "luck": 1.6, "night": 1.0, "rain": 1.0, "size": 1.0, "shine": 4.0, "floor": 0, "tint": Color("b79cff")},
	"carotte": {"name": "Carotte d'or", "note": "Un sacrifice, pour un lapin.", "price": 480, "pack": 3, "luck": 5.0, "night": 1.0, "rain": 1.0, "size": 1.0, "shine": 1.0, "floor": 0, "tint": Color("ffc93c")},
	"etoile": {"name": "Étoile tombée", "note": "Fais un vœu.", "price": 1500, "pack": 1, "luck": 25.0, "night": 1.0, "rain": 1.0, "size": 1.0, "shine": 1.0, "floor": 2, "tint": Color("7fd4ff")},
}


static func icon(id: String) -> String:
	return "res://assets/ui/icons/appat_%s.png" % id


static func owned(id: String) -> bool:
	return id == FREE or int(Game.baits.get(id, 0)) > 0


## Ses effets en clair, tirés des chiffres.
static func perks(id: String) -> String:
	var of: Dictionary = LIST[id]
	if of.floor:
		return "Insaisissable au moins, rareté x%d" % of.luck
	var parts: PackedStringArray = ["Rareté x%s" % _times(of.luck)]
	if of.night > 1.0:
		parts[0] += ", x%s la nuit" % _times(of.luck * of.night)
	if of.rain > 1.0:
		parts[0] += ", x%s sous la pluie" % _times(of.luck * of.rain)
	if of.size > 1.0:
		parts.append("Taille +%d %%" % roundi((of.size - 1.0) * 100.0))
	if of.shine > 1.0:
		parts.append("Mutations x%s" % _times(of.shine))
	return "  •  ".join(parts)


static func _times(v: float) -> String:
	return str(snappedf(v, 0.1)).trim_suffix(".0").replace(".", ",")


## Prend un appât dans la boîte. Le dernier parti, on repasse aux miettes.
static func spend() -> String:
	var id: String = Game.bait if owned(Game.bait) else FREE
	if id != FREE:
		Game.baits[id] -= 1
	if not owned(id):
		Game.baits.erase(id)
		Game.bait = FREE
	Game.changed.emit()
	# Quitter le jeu ne rend pas un appât déjà lancé.
	Game.save_soon()
	return id


static func luck(id: String) -> float:
	var of: Dictionary = LIST[id]
	var dark := Game.time_of_day < 6.0 or Game.time_of_day >= 20.0
	return of.luck * (of.night if dark else 1.0) * (of.rain if Game.is_raining() else 1.0) * (1.0 + 0.1 * Game.luck)

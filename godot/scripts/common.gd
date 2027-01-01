class_name Common
extends RefCounted
## L'avancée que P1 partage en ligne (Game.COMMON) : ce qui a changé entre deux instants, et comment l'ajouter ailleurs.
## Deux joueurs peuvent changer la même chose en même temps : on s'envoie donc des écarts, jamais l'état entier.

## Ce qui s'additionne : si l'un vend pendant que l'autre achète, les deux comptent.
const SUMS := ["scales", "catches", "totals", "records", "given"]
## Ce qui ne fait que monter : le plus grand gagne, et la même découverte, vue à deux, ne compte qu'une fois.
## shortcut: deux joueurs qui achètent le même niveau dans le même quart de seconde le paient deux fois ; pour l'éviter,
## faire passer les achats par P1.
const PEAKS := ["luck", "bag_slots", "arms", "best", "eggs", "bosses", "computer", "story"]
## Plus de clés que ça dans un message : ce n'est pas le jeu qui l'a écrit.
const MOST := 2000


## Les écarts de « before » à « now » ; une clé partie d'un dictionnaire vaut null.
static func diff(before: Dictionary, now: Dictionary) -> Dictionary:
	var news := {}
	for key: String in now:
		if now[key] is Dictionary:
			var part := {}
			for id in now[key]:
				if not before[key].has(id) or before[key][id] != now[key][id]:
					part[id] = now[key][id] - int(before[key].get(id, 0)) if key in SUMS else now[key][id]
			for id in before[key]:
				if not now[key].has(id):
					part[id] = null
			if part:
				news[key] = part
		elif now[key] != before[key]:
			news[key] = now[key] - before[key] if key in SUMS else now[key]
	return news


## Ajoute ces écarts à « state ». Ce qui n'a pas la bonne forme est ignoré : ça vient d'une autre machine.
static func merge(state: Dictionary, news: Dictionary) -> void:
	for key in news:
		if not state.has(key) or typeof(news[key]) != typeof(state[key]):
			continue
		if news[key] is Dictionary:
			if news[key].size() > MOST:
				continue
			for id in news[key]:
				var said: Variant = news[key][id]
				if said == null:
					state[key].erase(id)
				elif _known(key, id) and (said is int or said is bool) and typeof(said) == typeof(state[key].get(id, said)):
					state[key][id] = _joined(key, state[key].get(id), said)
		else:
			state[key] = _joined(key, state[key], news[key])
	state.luck = clampi(state.luck, 0, 5)
	state.bag_slots = clampi(state.bag_slots, 3, 3 + Game.BAG_COSTS.size())
	for id in state.arms:
		state.arms[id] = clampi(state.arms[id], 1, Weapons.MAX_LEVEL)


static func _joined(key: String, mine: Variant, said: Variant) -> Variant:
	if mine == null or said is bool:
		return said
	return mine + said if key in SUMS else maxi(mine, said) if key in PEAKS else mine | said if key == "forms" else said


static func _known(key: String, id: Variant) -> bool:
	match key:
		"arms": return Weapons.LIST.has(id)
		"unlocked", "forms", "best", "totals", "given": return id is String and FishDB.index_of(id) >= 0
		"zones": return id in Pays.NAMES
		"shut": return id is int and id >= 0 and id < Pays.GATES.size()
		"discovered": return id is int and FishDB.LAKES.has(id)
	return id is String and id.length() < 40

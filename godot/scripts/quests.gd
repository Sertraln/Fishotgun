class_name Quests
## Le journal des quêtes : ce qu'affichent le parchemin de suivi (HUD) et la carte.
## Une nouvelle quête n'a qu'à s'ajouter dans log_book().

## Le bout de la route, sur le GPS du Don. Personne n'y est jamais arrivé.
const TERMINUS := Vector3(138, 0, -142)

enum State { OPEN, ACTIVE, DONE }


## Une entrée par personnage : {who, tint, node, at, head, state, title, goals: [[nom, trouvés, voulus]], hint}.
## tint : sa couleur, pour écrire son nom ; node : son nœud dans le monde ; head : construit sa tête sous un Node3D.
static func log_book() -> Array[Dictionary]:
	var all: Array[Dictionary] = [_beetle()]
	if Game.dex_complete():
		all.append(_terminus())
	return all


static func active() -> Array[Dictionary]:
	return log_book().filter(func(q): return q.state == State.ACTIVE)


## Le Fishodex est complet : Lionel, le Bureau, puis le Terminus.
static func _terminus() -> Dictionary:
	var q := {"who": Lionel.TITLE, "tint": Color("f0a048"), "node": "Casino", "at": CasinoBuilding.SPOT, "head": Lionel.head,
		"state": State.ACTIVE, "title": "Le Bureau", "goals": [], "hint": "Montre ton Fishodex au casino."}
	if Game.office_open:
		q.hint = "Fouille derrière le cordon."
	if Game.gps:
		q.title = "Le Terminus"
		# Tous les arrêts y mènent : le guidage choisit le plus proche.
		q.node = "FishoBus"
		q.at = TERMINUS
		q.hint = "Appelle le FishoBus à un arrêt."
		if Game.ending_seen:
			q.state = State.DONE
			q.hint = "Le paradis vous attendait."
	return q


static func _beetle() -> Dictionary:
	var q := {"who": Beetle.TITLE, "tint": Beetle.TINT, "node": "Beetle", "at": Vector3(Beetle.SPOT.x, 0, Beetle.SPOT.y), "head": Beetle.head,
		"state": State.ACTIVE, "title": "", "goals": [], "hint": ""}
	match Game.quest:
		0:
			q.state = State.OPEN
			q.title = "L'explorateur du volcan"
			q.hint = "Va lui parler, au pied du volcan."
			return q
		1:
			q.title = "Poissons contre pioche"
			q.hint = "Ils nagent juste là, dans son lac."
		2:
			q.title = "Le dormeur d'obsidienne"
			q.hint = "Il dort dans la Cœlacave." if Game.cave_open else "Casse les éboulis du chemin noir."
		_:
			q.state = State.DONE
			q.title = "Le gué du volcan"
			q.hint = "Les pierres sont sorties de l'eau !"
			return q
	var ready := true
	for id: String in Game.QUESTS[Game.quest]:
		var need: int = Game.QUESTS[Game.quest][id]
		# Ce qui est dans le sac compte déjà : il ne reste qu'à le lui porter.
		var have := mini(need, int(Game.given.get(id, 0)) + Game.bag.filter(func(f): return f.id == id).size())
		ready = ready and have == need
		q.goals.append([FishDB.get_fish(FishDB.index_of(id)).name, have, need])
	if ready:
		q.hint = "Tout y est : apporte-lui !"
	return q

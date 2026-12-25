class_name Quests
## Le journal des quêtes : ce qu'affichent le parchemin de suivi (HUD) et la carte.
## Une nouvelle quête n'a qu'à s'ajouter dans log_book().

## Le bout de la route, sur le GPS du Don. Personne n'y est jamais arrivé.
const TERMINUS := Vector3(138, 0, -142)

enum State { OPEN, ACTIVE, DONE }
## Les premiers pas : la lance du marchand, l'arrêt de la boutique, la première prise.
enum Step { NONE = -1, GIFT, STOP, FISH }

const KEEPER := preload("res://assets/models/Shopkeeper_rounded.glb")


## Une entrée par personnage : {who, tint, node, at, head, state, title, goals: [[nom, trouvés, voulus]], hint}.
## tint : sa couleur, pour écrire son nom ; node : son nœud dans le monde ; head : construit sa tête sous un Node3D.
static func log_book() -> Array[Dictionary]:
	var all: Array[Dictionary] = [_beetle()]
	if Game.dex_complete():
		all.append(_terminus())
	if first_steps() != Step.NONE:
		all.append(_beginning())
	return all


static func first_steps() -> Step:
	if Game.arms.is_empty():
		return Step.GIFT
	if Game.catches > 0 or Game.pending_index() >= 0:
		return Step.NONE
	return Step.FISH if Game.stops.has("boutique") else Step.STOP


static func _beginning() -> Dictionary:
	var q := {"who": "Le marchand", "tint": Color("f2a35c"), "node": "ShopkeeperTalk", "at": Vector3(-28, 0, -9), "head": _keeper_head,
		"state": State.ACTIVE, "title": "Un ami de la famille", "goals": [], "hint": "Va le voir à sa boutique."}
	match first_steps():
		Step.STOP:
			q.title = "Le bus-poisson"
			q.hint = "Approche-toi de l'arrêt Boutique."
			q.at = Vector3(-16.5, 0, 17.6)
		Step.FISH:
			q.title = "Première pêche"
			q.hint = "%s : va au bord de l'eau." % Game.lake_name(5)
			q.at = Vector3(FishDB.LAKES[5][2].x, 0, FishDB.LAKES[5][2].y)
	return q


## Sa tête et sa casquette, sans le reste.
static func _keeper_head(root: Node3D) -> void:
	var look := KEEPER.instantiate()
	for name: String in ["head", "ears", "Plane"]:
		var made := look.find_child(name, true, false) as MeshInstance3D
		if made:
			var pose := made.transform
			var above := made.get_parent()
			while above != look:
				pose = (above as Node3D).transform * pose
				above = above.get_parent()
			made.owner = null
			made.get_parent().remove_child(made)
			root.add_child(made)
			made.transform = pose
			Toon.apply(made)
	look.free()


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

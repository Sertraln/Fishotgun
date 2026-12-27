class_name Quests
## Le journal des quêtes : ce qu'affichent le parchemin de suivi (HUD) et la carte.
## Une nouvelle quête n'a qu'à s'ajouter dans log_book().

## La quête principale : retrouver Papa et Maman. Une étape après l'autre, dans l'ordre de saga_step().
const SAGA := ["Un ami de la famille", "Le bus-poisson", "Première pêche", "Un livre à remplir", "Le Bureau", "Le Terminus"]

## Le bout de la route, sur le GPS du Don. Personne n'y est jamais arrivé.
const TERMINUS := Vector3(138, 0, -142)

## Ceux qui donnent les quêtes annexes.
const FOLK := ["Beetle", "Scarabraise", "Scarabosse"]

enum State { OPEN, ACTIVE, DONE }
## Les premiers pas : la lance du marchand, l'arrêt de la boutique, la première prise.
enum Step { NONE = -1, GIFT, STOP, FISH }

## L'étang de la première pêche.
const POND := 5
## Le chemin de chaque premier pas (x, z), et jusqu'où l'on peut s'en écarter, en mètres.
const WAYS := {
	Step.GIFT: [[Vector2(-54.5, -13), Vector2(-28, -4)], 17.0],
	Step.STOP: [[Vector2(-54.5, -13), Vector2(-28, -4), Vector2(-16.5, 17.6)], 17.0],
	Step.FISH: [[Vector2(-16.5, 17.6), Vector2(-28, -4), Vector2(-54.5, -13), Vector2(-58, 2)], 24.0],
}
const SCOLD := {
	Step.GIFT: "Pas par là ! Le marchand d'abord : suis la flèche.",
	Step.STOP: "Pas par là ! L'arrêt Boutique d'abord : suis la flèche.",
	Step.FISH: "Pas par là ! Ta première pêche d'abord : suis la flèche.",
}

const KEEPER := preload("res://assets/models/Shopkeeper_rounded.glb")


## Une entrée par personnage : {who, tint, node, at, head, state, title, goals: [[nom, trouvés, voulus]], hint}.
## tint : sa couleur, pour écrire son nom ; node : son nœud dans le monde ; head : construit sa tête sous un Node3D.
static func log_book() -> Array[Dictionary]:
	var all: Array[Dictionary] = [_beetle()]
	if Game.brood or Game.greeted:
		all.append(_eggs())
	if Game.dex_complete():
		all.append(_terminus())
	if first_steps() != Step.NONE:
		all.append(_beginning())
	return all


## Ce personnage a quelque chose à proposer, ou attend qu'on revienne le voir (attention.gd).
static func calls(node: String) -> bool:
	# Scarabienvenue n'a pas de quête, mais il ne tient plus en place tant qu'on ne lui a pas parlé.
	if node == "Scarabienvenue":
		return not Game.greeted
	return log_book().any(func(q): return q.node == node and q.get("calls", false))


## L'étape en cours de la quête principale ; SAGA.size() quand l'histoire est finie.
static func saga_step() -> int:
	if first_steps() != Step.NONE:
		return first_steps()
	if not Game.dex_complete():
		return 3
	return SAGA.size() if Game.ending_seen else 5 if Game.gps else 4


## Ce qu'il faut faire maintenant pour avancer dans la quête principale.
static func saga_hint() -> String:
	match saga_step():
		0, 1, 2: return _beginning().hint
		3: return "Attrape un poisson de chaque espèce, dans tous les lacs du pays."
		4, 5: return _terminus().hint
	return "Le paradis vous attendait. La soupe aussi."


## Les autres quêtes, dans l'ordre de log_book().
static func side_quests() -> Array[Dictionary]:
	return log_book().filter(func(q): return q.node in FOLK)


static func first_steps() -> Step:
	if Game.kits[0].arms.is_empty():
		return Step.GIFT
	if Game.catches > 0 or Game.pending_index() >= 0:
		return Step.NONE
	return Step.FISH if Game.stops.has("boutique") else Step.STOP


## De « at » vers le chemin du premier pas en cours : zéro s'il est assez près. « inside » : marge à reprendre.
static func way_back(at: Vector3, inside := 0.0) -> Vector2:
	var step := first_steps()
	if step == Step.NONE:
		return Vector2.ZERO
	var here := Vector2(at.x, at.z)
	var trail: Array = WAYS[step][0]
	var best := Vector2.INF
	for i in trail.size() - 1:
		var near := Geometry2D.get_closest_point_to_segment(here, trail[i], trail[i + 1])
		if here.distance_to(near) < here.distance_to(best):
			best = near
	return best - here if here.distance_to(best) > WAYS[step][1] - inside else Vector2.ZERO


static func _beginning() -> Dictionary:
	var q := {"who": "Le marchand", "tint": Color("f2a35c"), "node": "ShopkeeperTalk", "at": Vector3(-28, 0, -9), "head": _keeper_head,
		"state": State.ACTIVE, "title": SAGA[0], "goals": [], "hint": "Va le voir à sa boutique."}
	match first_steps():
		Step.GIFT:
			q.calls = true
		Step.STOP:
			q.title = SAGA[1]
			q.hint = "Approche-toi de l'arrêt Boutique."
			q.at = Vector3(-16.5, 0, 17.6)
		Step.FISH:
			q.title = SAGA[2]
			q.hint = "%s : va au bord de l'eau." % Game.lake_name(POND)
			q.at = Vector3(FishDB.LAKES[POND][2].x, 0, FishDB.LAKES[POND][2].y)
	return q


## Le marchand tel qu'à sa boutique, casquette comprise ; la vignette cadre sa tête.
static func _keeper_head(root: Node3D) -> void:
	var look := KEEPER.instantiate()
	root.add_child(look)
	Toon.apply(look)
	Toon.outline(look)
	KeeperIdle.setup(look)
	root.set_meta("focus", AABB(Vector3(-0.5, 1.0, -0.4), Vector3(1.0, 1.1, 0.5)))


## Combien toute l'équipe en a dans ses sacs.
static func _in_bags(id: String) -> int:
	return range(Party.size()).reduce(func(sum, i): return sum + Game.kits[i].bag.filter(func(f): return f.id == id).size(), 0)


static func active() -> Array[Dictionary]:
	return log_book().filter(func(q): return q.state == State.ACTIVE)


## Le Fishodex est complet : Lionel, le Bureau, puis le Terminus.
static func _terminus() -> Dictionary:
	var q := {"who": Lionel.TITLE, "tint": Color("f0a048"), "node": "Casino", "at": CasinoBuilding.SPOT, "head": Lionel.head,
		"state": State.ACTIVE, "title": SAGA[4], "goals": [], "hint": "Montre ton Fishodex au casino."}
	if Game.office_open:
		q.hint = "Fouille derrière le cordon."
	else:
		q.calls = true
	if Game.gps:
		q.title = SAGA[5]
		# Tous les arrêts y mènent : le guidage choisit le plus proche.
		q.node = "FishoBus"
		q.at = TERMINUS
		q.hint = "Appelle le FishoBus à un arrêt."
		if Game.ending_seen:
			q.state = State.DONE
			q.hint = "Le paradis vous attendait."
	return q


## Les cinq œufs de Scarabosse.
static func _eggs() -> Dictionary:
	var q := {"who": Scarabosse.TITLE, "tint": Scarabosse.TINT, "node": "Scarabosse", "at": Vector3(Scarabosse.SPOT.x, 0, Scarabosse.SPOT.y), "head": Scarabosse.head,
		"state": State.ACTIVE, "title": "Cinq œufs de phénix", "goals": [], "hint": "Au chaud, en haut, ou bien cachés."}
	match Game.brood:
		0:
			q.state = State.OPEN
			q.calls = true
			q.title = "Le vieux fou du village"
			q.hint = "Va le voir, dans sa coquille."
		1:
			var found := Game.eggs.size()
			q.goals = [["Œufs de phénix", found, Phoenix.LIST.size()]]
			if Game.eggs.values().has(1):
				q.calls = true
				q.hint = "Rapporte-lui ta trouvaille."
		_:
			q.state = State.DONE
			q.hint = "Ils sont cinq, et tous ont faim."
	return q


static func _beetle() -> Dictionary:
	var q := {"who": Beetle.TITLE, "tint": Beetle.TINT, "node": "Beetle", "at": Vector3(Beetle.SPOT.x, 0, Beetle.SPOT.y), "head": Beetle.head,
		"state": State.ACTIVE, "title": "", "goals": [], "hint": ""}
	match Game.quest:
		0:
			q.state = State.OPEN
			q.calls = true
			q.title = "L'explorateur du volcan"
			q.hint = "Va lui parler, au pied du volcan."
			return q
		1:
			q.title = "Une pioche : le fer"
			q.hint = "Les lacs du volcan en sont pleins."
		2:
			q.title = "Une pioche : le feu"
			q.hint = "Vise la lueur orange, au volcan."
		3:
			q.title = "Une pioche : le manche"
			q.hint = "Vise la fumée, au volcan."
		Game.AT_FORGE:
			q.title = "À la forge !"
			q.hint = "Porte tout ça à Scarabraise."
			q.node = "Scarabraise"
			q.at = Vector3(ScarabTown.FORGE.x, 0, ScarabTown.FORGE.y)
			q.calls = true
			return q
		5:
			q.title = "Le dormeur d'obsidienne"
			q.hint = "Il dort dans la Cœlacave." if Game.cave_open else "Casse les éboulis du chemin noir."
		_:
			q.state = State.DONE
			q.title = "Le gué du volcan"
			q.hint = "Les pierres mènent au volcan."
			return q
	var ready := true
	for id: String in Game.QUESTS[Game.quest]:
		var need: int = Game.QUESTS[Game.quest][id]
		# Ce qui est dans le sac compte déjà : il ne reste qu'à le lui porter.
		var have := mini(need, int(Game.given.get(id, 0)) + _in_bags(id))
		ready = ready and have == need
		q.goals.append([FishDB.get_fish(FishDB.index_of(id)).name, have, need])
	if ready:
		q.calls = true
		q.hint = "Tout y est : apporte-lui !"
	return q

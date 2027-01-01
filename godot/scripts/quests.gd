class_name Quests
## Le journal des quêtes : ce qu'affichent le parchemin de suivi (HUD) et la carte.
## Une nouvelle quête n'a qu'à s'ajouter dans log_book() ; ses textes et ses poissons, dans quetes.txt.

## La quête principale : retrouver Papa et Maman. Une étape après l'autre, dans l'ordre de saga_step().
## Leurs mots sont dans quetes.txt.
const SAGA := ["histoire.lance", "histoire.bus", "histoire.peche", "histoire.disquette", "histoire.volcan", "histoire.glace", "histoire.ruche", "histoire.desert", "histoire.mine", "histoire.bureau", "histoire.terminus", "histoire.centre"]
## Les premiers pas, un par Step.
const PACES := ["histoire.lance", "histoire.bus", "histoire.peche", "histoire.retour"]
## Les quatre zones d'après le volcan, dans l'ordre : chacune cache la disquette d'après, de la 2 à la 5.
const TOUR := ["glace", "ruche", "desert", "mine"]

## Le bout de la route, sur le GPS du Don. Personne n'y est jamais arrivé.
const TERMINUS := Vector3(138, 0, -142)

## Ceux qui donnent les quêtes annexes.
const FOLK := ["Beetle", "Scarabraise", "Scarabosse"]

enum State { OPEN, ACTIVE, DONE }
## Les premiers pas : la lance du marchand, l'arrêt de la boutique, la première prise, et la lui montrer.
enum Step { NONE = -1, GIFT, STOP, FISH, BACK }

## L'étang de la première pêche.
const POND := 5
## Le chemin de chaque premier pas (x, z), et jusqu'où l'on peut s'en écarter, en mètres.
const WAYS := {
	Step.GIFT: [[Vector2(-54.5, -13), Vector2(-28, -9.5)], 17.0],
	Step.STOP: [[Vector2(-54.5, -13), Vector2(-28, -9.5), Vector2(-17.5, 14), Vector2(-18.5, 28)], 17.0],
	Step.FISH: [[Vector2(-18.5, 28), Vector2(-17.5, 14), Vector2(-28, -9.5), Vector2(-54.5, -13), Vector2(-58, 2)], 24.0],
	Step.BACK: [[Vector2(-18.5, 28), Vector2(-17.5, 14), Vector2(-28, -9.5), Vector2(-54.5, -13), Vector2(-58, 2)], 24.0],
}
const KEEPER := preload("res://assets/models/Shopkeeper_rounded.glb")


## Une entrée par personnage : {who, tint, node, at, head, state, title, goals: [[nom, trouvés, voulus]], hint}.
## tint : sa couleur, pour écrire son nom ; node : son nœud dans le monde ; head : construit sa tête sous un Node3D.
static func log_book() -> Array[Dictionary]:
	var all: Array[Dictionary] = [_beetle()]
	if Game.brood or Game.greeted:
		all.append(_eggs())
	if papa_step():
		all.append(_papa())
	all.append_array(Conte.entries())
	if tour_step() < TOUR.size() and _tour():
		all.append(_tour())
	if office_ready() or Game.gps:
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
		return mini(first_steps(), Step.FISH)
	if papa_step() and not Game.gps:
		return 3
	# Revenu du Terminus, ou la pièce jetée : il reste une case, sans rien dedans.
	if Game.ending_seen or Game.story.has("centre.voeu"):
		return SAGA.size() if int(Game.story.get("disquette", 0)) >= 6 else 11
	if Game.gps:
		return 10
	if int(Game.bosses.get("croque_magma", 0)) < 2:
		return 4
	return 5 + tour_step()


## La zone du moment dans TOUR ; TOUR.size() quand les cinq disquettes sont vues.
static func tour_step() -> int:
	if int(Game.bosses.get("croque_magma", 0)) < 2:
		return 0
	return clampi(int(Game.story.get("disquette", 0)) - 1, 0, TOUR.size())


## La cinquième disquette est vue : Lionel décroche le cordon du Bureau.
static func office_ready() -> bool:
	return tour_step() == TOUR.size()


## Entre deux zones : la disquette à rapporter, ou la porte à ouvrir. Vide quand l'histoire de la zone suit son cours.
static func _tour() -> Dictionary:
	if int(Game.bosses.get("croque_magma", 0)) < 2:
		return {}
	var zone: String = TOUR[tour_step()]
	var step := 5 + tour_step()
	var home := Vector3(Burrow.SPOT.x, 0, Burrow.SPOT.z)
	var q := {"who": "Papa", "tint": Color("7fb2e6"), "node": "Burrow", "at": home, "head": _papa_head, "state": State.ACTIVE, "title": Textes.field(SAGA[step], "titre"), "goals": [], "hint": ""}
	if Game.items.has("disquette_%d" % (tour_step() + 2)):
		q.hint = Textes.field("histoire.disquette", "indice_suivante", {"numero": tour_step() + 2})
		return q
	if Game.zones.has(zone):
		return {}
	# Le Désert n'a pas de porte : on y entre par n'importe où, botté.
	var gate := Pays.GATES.find_custom(func(one): return int(one.z) - 1 == Pays.NAMES.find(zone))
	q.node = "Portes/Porte%d" % gate
	q.at = Vector3(Pays.GATES[gate].x, 0, Pays.GATES[gate].y)
	q.hint = Textes.field(SAGA[step], "indice")
	return q


## Où mène l'étape du moment, dans log_book() ; -1 : nulle part de précis.
static func saga_entry() -> int:
	var all := log_book()
	match saga_step():
		3: return all.find_custom(func(q): return q.who == "Papa" or q.get("tale", "") == "village")
		4: return 0
		5, 6, 7, 8:
			var zone: String = TOUR[tour_step()]
			var here := all.find_custom(func(q): return q.who == "Papa")
			return here if here >= 0 else all.find_custom(func(q): return q.get("tale", "") == zone)
		9, 10: return all.size() - 1
	return -1


## Ce qu'il faut faire maintenant pour avancer dans la quête principale.
static func saga_hint() -> String:
	match saga_step():
		0, 1, 2: return _beginning().hint
		3: return _papa().hint
		4: return Textes.field(SAGA[4], "indice")
		5, 6, 7, 8:
			var q := _tour()
			return q.hint if q else Conte.entry(TOUR[tour_step()]).hint
		9, 10: return _terminus().hint
		11: return Textes.field(SAGA[11], "indice_disquette" if Game.items.has("disquette_6") else "indice")
	return Textes.field(SAGA[11], "indice_rentres" if Retour.done() else "indice_fin")


## Les autres quêtes, dans l'ordre de log_book().
static func side_quests() -> Array[Dictionary]:
	return log_book().filter(func(q): return q.node in FOLK)


static func first_steps() -> Step:
	if Game.arms.is_empty():
		return Step.GIFT
	if Game.shop_gift:
		return Step.NONE
	if Game.catches > 0 or Game.pending_index() >= 0:
		return Step.BACK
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
	var q := {"who": "Le marchand", "tint": Color("f2a35c"), "node": "ShopkeeperTalk", "at": Vector3(-28, 0, -14.5), "head": _keeper_head,
		"state": State.ACTIVE, "title": Textes.field(PACES[first_steps()], "titre"), "goals": [], "hint": Textes.field(PACES[first_steps()], "indice", {"lac": Game.lake_name(POND)})}
	match first_steps():
		Step.GIFT, Step.BACK:
			q.calls = true
		Step.STOP:
			q.at = Vector3(-18.5, 0, 28)
		Step.FISH:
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


## Les cinq disquettes sont vues : Lionel, le Bureau, puis le Terminus.
static func _terminus() -> Dictionary:
	var q := {"who": Lionel.TITLE, "tint": Color("f0a048"), "node": "Casino", "at": CasinoBuilding.SPOT, "head": Lionel.head,
		"state": State.ACTIVE, "title": Textes.field(SAGA[9], "titre"), "goals": [], "hint": Textes.field(SAGA[9], "indice")}
	if Game.office_open:
		q.hint = Textes.field(SAGA[9], "indice_ouvert")
	else:
		q.calls = true
	if Game.gps:
		q.title = Textes.field(SAGA[10], "titre")
		# Tous les arrêts y mènent : le guidage choisit le plus proche.
		q.node = "FishoBus"
		q.at = TERMINUS
		q.hint = Textes.field(SAGA[10], "indice")
		if Game.ending_seen:
			q.state = State.DONE
			q.hint = Textes.field(SAGA[10], "indice_fini")
	return q


## Entre la première prise et le volcan : le village (contes/village.gd), l'ordinateur, le coffre, la clé à montrer au
## marchand, la porte. 0 : rien à faire.
static func papa_step() -> int:
	if first_steps() != Step.NONE or Game.zone_open(Pays.VOLCAN):
		return 0
	return (5 if Game.story.has("village.cle") else 4) if Game.items.has("cle_scarabees") else 3 if Game.computer == Game.WATCHED else 2 if Game.items.has("disquette_1") else 1


static func _papa() -> Dictionary:
	var step := papa_step()
	if step == 1:
		return Village.page()
	var shop := Vector3(-28, 0, -14.5)
	var home := Vector3(Burrow.SPOT.x, 0, Burrow.SPOT.z)
	var gate := Pays.GATES[0]
	return {"who": "Papa", "tint": Color("7fb2e6"), "node": ["Burrow", "Burrow", "ShopkeeperTalk", "Portes/Porte0"][step - 2],
		"at": [home, home, shop, Vector3(gate.x, 0, gate.y)][step - 2], "head": _papa_head,
		"state": State.ACTIVE, "title": Textes.field(SAGA[3], "titre_disquette"), "goals": [], "calls": step == 4,
		"hint": Textes.field(SAGA[3], ["indice_ordinateur", "indice_coffre", "indice_cle", "indice_porte"][step - 2])}


static func _papa_head(root: Node3D) -> void:
	var look := preload("res://assets/models/papa.glb").instantiate()
	root.add_child(look)
	Toon.apply(look)
	Toon.outline(look)
	root.set_meta("focus", AABB(Vector3(-0.64, 1.0, -0.6), Vector3(1.28, 1.7, 1.2)))


## Les cinq œufs de Scarabosse.
static func _eggs() -> Dictionary:
	const ID := "scarabosse.quete"
	var q := {"who": Scarabosse.TITLE, "tint": Scarabosse.TINT, "node": "Scarabosse", "at": Vector3(Scarabosse.SPOT.x, 0, Scarabosse.SPOT.y), "head": Scarabosse.head,
		"state": State.ACTIVE, "title": Textes.field(ID, "titre"), "goals": [], "hint": Textes.field(ID, "indice")}
	match Game.brood:
		0:
			q.state = State.OPEN
			q.calls = true
			q.title = Textes.field(ID, "titre_debut")
			q.hint = Textes.field(ID, "indice_debut")
		1:
			var found := Game.eggs.size()
			q.goals = [[Textes.field(ID, "objectif"), found, Phoenix.LIST.size()]]
			if Game.eggs.values().has(1):
				q.calls = true
				q.hint = Textes.field(ID, "indice_trouve")
		_:
			q.state = State.DONE
			q.hint = Textes.field(ID, "indice_fini")
	return q


static func _beetle() -> Dictionary:
	var id: String = "scarabert." + Game.STEPS[Game.quest]
	var q := {"who": Beetle.TITLE, "tint": Beetle.TINT, "node": "Beetle", "at": Vector3(Beetle.SPOT.x, 0, Beetle.SPOT.y), "head": Beetle.head,
		"state": State.ACTIVE, "title": Textes.field(id, "titre"), "goals": [], "hint": Textes.field(id, "indice")}
	match Game.quest:
		0:
			q.state = State.OPEN
			q.calls = true
			return q
		Game.AT_FORGE:
			q.node = "Scarabraise"
			q.at = Vector3(ScarabTown.FORGE.x, 0, ScarabTown.FORGE.y)
			q.calls = true
			return q
		5:
			if Game.cave_open:
				q.hint = Textes.field(id, "indice_ouvert")
		Game.QUEST_DONE:
			q.state = State.DONE
			return q
	var ready := true
	var all := Game.wanted()
	for fish: String in all:
		var need: int = all[fish]
		# Ce qui est dans le sac compte déjà : il ne reste qu'à le lui porter.
		var have := mini(need, int(Game.given.get(fish, 0)) + _in_bags(fish))
		ready = ready and have == need
		q.goals.append([FishDB.get_fish(FishDB.index_of(fish)).name, have, need])
	if ready:
		q.calls = true
		q.hint = Textes.field("scarabert.fini", "indice_pret")
	return q

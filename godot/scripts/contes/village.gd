class_name Village
extends Conte
## Le début, au centre : la moule de Papy Râble, le terrier de Gibelotte, le casino, et la disquette de Papa que garde
## le marchand. Le marchand est dans hud.gd, Papy dans papy.gd, Lionel dans casino/lionel.gd, la fouille dans
## chez_gibelotte.gd ; ici, l'étape, le journal et ce qui se passe devant la porte de Gibelotte.
## Titres et indices : [conte.village.étape] de quetes.txt.

enum { ATTENDS, MOULE, TERRIER, CRABE, FOUILLE, CASINO, MARCHAND, DISCRETS, FINI }
## L'entrée du casino, en écailles.
const PRICE := 1000
## Ce qu'on trouve chez elle, et combien de poissons discrets veut le marchand.
const FINDS := ["photo", "billet", "echarpe"]
const CATCH := 3
## Le Lac Carotte : la moule, le crabe, et de quoi faire les trois discrets.
const LAKE := 0
const DOOR := "Hameau/gibelotte/Door"
const DUSK := 20.5
const DAWN := 5.0


# --- Où on en est ------------------------------------------------------------------------

static func now() -> int:
	return FINI if Game.items.has("disquette_1") or Game.zone_open(Pays.VOLCAN) else at("village")


## Lionel laisse passer.
static func paid() -> bool:
	return Game.story.has("village.paye") or now() == FINI


static func night() -> bool:
	return Game.time_of_day >= DUSK or Game.time_of_day < DAWN


static func searched() -> int:
	return FINDS.filter(func(one): return Game.story.has("village." + one)).size()


static func quiet_ones() -> int:
	return mini(CATCH, int(Game.story.get("village.discrets", 0)))


## Prend un de ces poissons dans les sacs de l'équipe, le moins cher.
static func take(id: String) -> void:
	for seat in Party.size():
		var slots: Array = range(Game.kits[seat].bag.size()).filter(func(i): return Game.kits[seat].bag[i].id == id)
		if slots:
			slots.sort_custom(func(a, b): return Game.price(Game.kits[seat].bag[a]) < Game.price(Game.kits[seat].bag[b]))
			Game.as_player(seat, Game._drop.bind(slots[0]))
			Game.changed.emit()
			return


## L'étape du moment dans le journal. « lake » : le guidage mène à ce lac plutôt qu'à « node ».
static func page() -> Dictionary:
	var step := now()
	var keeper := ["Le marchand", Color("f2a35c"), "ShopkeeperTalk", Vector3(-28, 0, -14.5), Quests._keeper_head]
	var papy: Vector2 = Hameau.HOMES.papy[0]
	var home: Vector2 = Hameau.HOMES.gibelotte[0]
	var friend := ["Gibelotte", Color("9fb0d0"), DOOR, Vector3(home.x, 0, home.y + 5.0), Habitant.head.bind("gibelotte")]
	var who: Array = keeper
	match step:
		MOULE: who = ["Papy Râble", Color("8fc06a"), "Hameau/papy/Papy", Vector3(papy.x + 3.0, 0, papy.y + 7.0), Habitant.head.bind("papy")]
		TERRIER, CRABE, FOUILLE: who = friend
		CASINO: who = [Lionel.TITLE, Color("f0a048"), "Casino", CasinoBuilding.SPOT, Lionel.head]
	var id := "conte.village.%d" % step
	var q := {"who": who[0], "tint": who[1], "node": who[2], "at": who[3], "head": who[4], "state": Quests.State.ACTIVE, "tale": "village",
		"title": Textes.field(id, "titre"), "goals": [], "hint": "", "calls": true}
	var ready := true
	match step:
		MOULE, CRABE:
			var fish := "moule" if step == MOULE else "crabe"
			var have := mini(1, Quests._in_bags(fish))
			q.goals = [[FishDB.get_fish(FishDB.index_of(fish)).name, have, 1]]
			ready = have == 1
		FOUILLE: q.goals = [[Textes.field(id, "objectif"), searched(), FINDS.size()]]
		CASINO: ready = paid()
		DISCRETS:
			q.goals = [[Textes.field(id, "objectif"), quiet_ones(), CATCH]]
			ready = quiet_ones() == CATCH
	q.hint = Textes.field(id, "indice" if ready else "indice_avant", {"lac": Game.lake_name(LAKE), "prix": PRICE})
	if not ready and step != CASINO:
		q.calls = false
		q.lake = LAKE
		q.at = Vector3(FishDB.LAKES[LAKE][2].x, 0, FishDB.LAKES[LAKE][2].y)
	return q


# --- Le monde ------------------------------------------------------------------------------

var _bouncer: Lionel


func _build() -> void:
	(world.get_node(DOOR) as Interactable).interacted.connect(func(_by): _act(func():
		# Le nuage de ses pensées a l'écran pour lui.
		world.hud.set_overlay_visible(false)
		await _door()
		world.hud.set_overlay_visible(true)))
	_arrange()


func _landed(id: String, _lake: int) -> void:
	# Un plus rare fait aussi bien l'affaire.
	if now() == DISCRETS and FishDB.get_fish(FishDB.index_of(id)).rarity >= FishDB.Rarity.DISCRETS and quiet_ones() < CATCH:
		note("discrets", quiet_ones() + 1)


func _arrange() -> void:
	(world.get_node(DOOR) as Interactable).prompt = "[E]   " + ("Entrer" if now() >= FOUILLE else "Regarder")
	# Lionel garde l'entrée tant qu'on n'a pas payé ; ensuite il est à sa place, dedans.
	if not paid() and not _bouncer:
		_bouncer = Lionel.new()
		_bouncer.plant(world.casino, world, Vector3(0, 0.12, 1.35))
		_bouncer.scale = Vector3.ONE * 0.8
		Props.pillar(_bouncer, Vector3.ZERO, 0.95, 3.0)
		_bouncer.listen()
	elif paid() and _bouncer and not _bouncer.talking:
		_bouncer.queue_free()
		_bouncer = null


## On veut entrer au casino : Lionel demande son prix. Vrai s'il laisse passer.
func entrance() -> bool:
	if Dialogue.active or world.travelling or not _bouncer or _bouncer.talking:
		return false
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	world.hud.set_overlay_visible(false)
	_bouncer.talking = true
	_bouncer._actor.converse()
	var words := {"prix": PRICE, "manque": PRICE - Game.scales}
	if not noted("lionel"):
		note("lionel")
		await Dialogue.say(Lionel.TITLE, Textes.lines("lionel.entree", words))
	var pays := await Dialogue.ask(Lionel.TITLE, Textes.question("lionel.prix", words), Textes.answers("lionel.prix", words)) == 0
	var enough := Game.scales >= PRICE
	if pays and enough:
		Game.scales -= PRICE
		Music.sfx("coins")
	await Dialogue.say(Lionel.TITLE, Textes.lines("lionel.paye" if pays and enough else "lionel.trop_court" if pays else "lionel.reviens", words))
	_bouncer._actor.release()
	world.hud.set_overlay_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if pays and enough:
		world.casino.swing_doors(1.2)
		note("paye")
	player.set_controls_enabled(true)
	if _bouncer:
		_bouncer.talking = false
	_arrange()
	return pays and enough


# --- La porte de Gibelotte --------------------------------------------------------------------

func _door() -> void:
	if now() < TERRIER:
		await Dialogue.say("Chez Gibelotte", Textes.lines("voisins.gibelotte"), 0.8)
		return
	if now() == TERRIER:
		await Dialogue.think(Textes.lines("village.ferme"))
		reach(CRABE)
	if now() == CRABE:
		if not Quests._in_bags("crabe"):
			await Dialogue.think(Textes.lines("village.pas_de_crabe"))
			return
		if not night():
			if await Dialogue.wonder(Textes.question("village.trop_tot"), Textes.answers("village.trop_tot")) != 0:
				return
			await fade(func():
				Game.time_of_day = 21.5
				world.day_night.apply(Game.time_of_day))
		await _pick_the_lock()
		reach(FOUILLE)
	await fade(func(): world.settle_in(ChezGibelotte.new()))


## Le crabe travaille : une pince dans la serrure, un tour, et la porte cède.
func _pick_the_lock() -> void:
	var door: Node3D = world.get_node(DOOR)
	var lock := door.global_position + door.global_basis * Vector3(0.78, 0.25, -0.44)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 44.0
	cam.look_at_from_position(lock + door.global_basis * Vector3(1.0, 0.75, 2.6), lock)
	world.hud.set_overlay_visible(false)
	world.player.hide()
	cam.make_current()
	# Une lampe de poche, sinon on ne voit pas la serrure.
	var torch := Props.lamp(world, lock + door.global_basis * Vector3(0.3, 0.9, 1.5), Color("ffcf8a"), 4.5, 2.2)
	var crab := FishSprite.make("crabe", 0.85)
	crab.name = "Crabe"
	world.add_child(crab)
	crab.global_basis = door.global_basis
	crab.global_position = lock + door.global_basis * Vector3(0.0, -1.2, 0.5)
	take("crabe")
	await crab.create_tween().tween_property(crab, "global_position", lock + door.global_basis * Vector3(0, 0, 0.22), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).finished
	for i in 5:
		Music.foley("griffes", -6.0, 1.2 + 0.12 * i)
		var twist := crab.create_tween()
		twist.tween_property(crab, "rotation:z", 0.34 if i % 2 else -0.34, 0.13)
		await twist.finished
		await wait(0.12)
	Music.sfx("lever")
	crab.rotation.z = 0.0
	var leaf: Node3D = door.get_parent().find_child("Battant", true, false)
	leaf.create_tween().tween_property(leaf, "rotation:y", -0.45, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	crab.create_tween().tween_property(crab, "global_position", crab.global_position + door.global_basis * Vector3(0.75, -0.95, 0.6), 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await wait(0.8)
	await Dialogue.think(Textes.lines("village.ouvert"))
	leaf.rotation.y = 0.0
	cam.queue_free()
	crab.queue_free()
	torch.queue_free()
	world.player.camera.make_current()
	world.player.show()
